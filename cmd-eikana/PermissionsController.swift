//
//  PermissionsController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

@preconcurrency import ApplicationServices
import Cocoa
@preconcurrency import CoreGraphics

@MainActor
protocol PermissionGuidePresenting: AnyObject {
  func present(status: KeyEventPermissionStatus)
}

@MainActor
protocol KeyEventWatching: AnyObject {
  var isWatching: Bool { get }
  var onKeyboardEvent: (() -> Void)? { get set }
  var onWatchFailure: (() -> Void)? { get set }
  func startWatching() -> Bool
  func stopWatching()
}

extension KeyEvent: KeyEventWatching {}

@MainActor
final class PermissionsController {
  struct Environment {
    var permissions: () -> KeyEventPermissions
    var requestPermissions: () -> Void
  }

  private let environment: Environment
  private let presenter: PermissionGuidePresenting
  private let watcher: KeyEventWatching

  private var timer: Timer?
  private var previousPermissions: KeyEventPermissions?
  private var systemSettingsActive = false
  private var retries = 0
  private var guideShown = false
  private(set) var status: KeyEventPermissionStatus = .notGranted

  init(environment: Environment, presenter: PermissionGuidePresenting, watcher: KeyEventWatching) {
    self.environment = environment
    self.presenter = presenter
    self.watcher = watcher
  }

  isolated deinit {
    if timer != nil { stop() }
  }

  func start() {
    watcher.onWatchFailure = { [weak self] in self?.recheck() }
    environment.requestPermissions()
    refresh()
    if previousPermissions?.splitPermissions == true, !status.isMonitoring {
      showPermissionGuide()
    }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    watcher.onKeyboardEvent = nil
    watcher.onWatchFailure = nil
    watcher.stopWatching()
    previousPermissions = nil
    retries = 0
    systemSettingsActive = false
    status = .notGranted
  }

  func showPermissionGuide(force: Bool = false) {
    if !force && guideShown { return }
    if force { recheck() }
    guideShown = true
    presenter.present(status: status)
  }

  func setSystemSettingsActive(_ active: Bool) {
    guard systemSettingsActive != active else { return }
    systemSettingsActive = active
    recheck()
  }

  /// 権限設定の変更やスリープ解除、監視の中断時は定期チェックを待たない。
  func recheck() {
    guard previousPermissions != nil else { return }
    retries = 0
    refresh()
  }

  func refresh() {
    let permissions = environment.permissions()
    let changed = previousPermissions != permissions
    if changed && previousPermissions != nil {
      // 作成時に許可されなかったイベント種別は、既存のタップには追加されない。
      watcher.stopWatching()
    } else if status.isMonitoring && watcher.isWatching {
      // 同じタップが動いている間は、入力確認の結果や待機中の通知を維持する。
      scheduleTimer()
      return
    }
    previousPermissions = permissions

    let previousStatus = status
    status = resolveStatus(for: permissions)
    if changed || status != previousStatus || status.isMonitoring {
      retries = 0
    } else {
      retries = min(retries + 1, 20)
    }
    // 受信確認が必要な間だけ通知を受け取り、最初の入力で解除する。
    if status == .waitingForInput {
      watcher.onKeyboardEvent = { [weak self] in
        guard let self, self.status == .waitingForInput else { return }
        self.status = .granted
        self.watcher.onKeyboardEvent = nil
      }
    } else {
      watcher.onKeyboardEvent = nil
    }
    scheduleTimer()
  }

  private func resolveStatus(for permissions: KeyEventPermissions) -> KeyEventPermissionStatus {
    if let missing = permissions.missingPermission { return missing }

    guard watcher.isWatching || watcher.startWatching() else {
      // フルコントロールだけで監視できなかった場合は、入力監視の設定へ案内する。
      return permissions.listenEventAccess ? .monitoringFailed : .inputMonitoring
    }
    // 27.3では入力監視の事前確認がfalseでも、フルコントロールで受信できる場合がある。
    return permissions.listenEventAccess ? .granted : .waitingForInput
  }

  var checkInterval: TimeInterval {
    if status.isMonitoring { return systemSettingsActive ? 10 : 60 }
    // 許可操作の直後は毎秒、状態が変わらなければ段階的に間隔を広げる。
    if retries < 10 { return 1 }
    if retries < 20 || systemSettingsActive { return 5 }
    return 30
  }

  private func scheduleTimer() {
    let interval = checkInterval
    guard timer?.timeInterval != interval else { return }
    timer?.invalidate()
    // メインスレッドのタイマーが監視処理を保持し続けないようにする。
    timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.refresh() }
    }
    timer?.tolerance = interval * 0.2
  }
}

extension PermissionsController.Environment {
  // SDK 27.0 でもビルドできるよう、27.3 で追加された全アプリ指定を文字列で渡す。
  private static func checkTrust(allApplications: Bool, prompt: Bool) -> Bool {
    var options: [String: Any] = ["AXTrustedCheckOptionPrompt": prompt]
    if allApplications {
      options["AXTrustedCheckOptionTargetBundleIdentifier"] = "*"
    }
    return AXIsProcessTrustedWithOptions(options as CFDictionary)
  }

  @MainActor
  static func live() -> Self {
    let split: Bool
    if #available(macOS 27.3, *) {
      split = true
    } else {
      split = false
    }

    return Self(
      permissions: {
        let trusted = AXIsProcessTrusted()
        let allApps = trusted && (!split || checkTrust(allApplications: true, prompt: false))
        let canPost = split && allApps && CGPreflightPostEventAccess()
        return KeyEventPermissions(
          splitPermissions: split,
          axTrusted: trusted,
          allApplicationsTrusted: allApps,
          listenEventAccess: allApps && (!split || canPost) && CGPreflightListenEventAccess(),
          postEventAccess: canPost
        )
      },
      requestPermissions: {
        if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
        if split && !CGPreflightPostEventAccess() { _ = CGRequestPostEventAccess() }
        _ = checkTrust(allApplications: split, prompt: true)
      }
    )
  }
}
