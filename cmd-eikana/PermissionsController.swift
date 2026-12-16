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
  func startWatching() -> Bool
  func stopWatching()
}

extension KeyEvent: KeyEventWatching {}

@MainActor
final class PermissionsController: NSObject {
  struct Environment {
    var permissions: () -> KeyEventPermissions
    var requestPermissions: () -> Void
  }

  private let environment: Environment
  private let presenter: PermissionGuidePresenting
  private let watcher: KeyEventWatching

  private var timer: Timer?
  private var previousPermissions: KeyEventPermissions?
  private var guideShown = false
  private var receivedKeyboardEvent = false
  private(set) var status: KeyEventPermissionStatus = .notGranted

  init(environment: Environment, presenter: PermissionGuidePresenting, watcher: KeyEventWatching) {
    self.environment = environment
    self.presenter = presenter
    self.watcher = watcher
    super.init()
  }

  func start() {
    watcher.onKeyboardEvent = { [weak self] in
      guard let self, self.status == .waitingForInput else { return }
      self.receivedKeyboardEvent = true
      self.status = .granted
    }
    environment.requestPermissions()
    refresh()
    if previousPermissions?.splitPermissions == true, status != .granted, status != .waitingForInput
    {
      showPermissionGuide()
    }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    watcher.onKeyboardEvent = nil
    watcher.stopWatching()
    previousPermissions = nil
    receivedKeyboardEvent = false
    status = .notGranted
  }

  func showPermissionGuide(force: Bool = false) {
    if !force && guideShown { return }
    if force { refresh() }
    guideShown = true
    presenter.present(status: status)
  }

  @objc private func checkPermission(_ timer: Timer) {
    refresh()
  }

  func refresh() {
    let permissions = environment.permissions()
    if let previousPermissions, permissions != previousPermissions {
      // 作成時に許可されなかったイベント種別は、既存のタップには追加されない。
      watcher.stopWatching()
      receivedKeyboardEvent = false
    }
    previousPermissions = permissions

    if let missing = permissions.missingPermission {
      status = missing
    } else {
      let alreadyWatching = watcher.isWatching
      if !alreadyWatching { receivedKeyboardEvent = false }
      if !alreadyWatching && !watcher.startWatching() {
        // フルコントロールだけで監視できなかった場合は、入力監視の設定へ案内する。
        status = permissions.listenEventAccess ? .monitoringFailed : .inputMonitoring
      } else if !permissions.listenEventAccess && !receivedKeyboardEvent {
        // 27.3では入力監視の事前確認がfalseでも、フルコントロールで受信できる場合がある。
        status = .waitingForInput
      } else {
        status = .granted
      }
    }

    // 常駐中の権限変更も検出する。監視開始の再試行時のみ間隔を短くする。
    let interval: TimeInterval = watcher.isWatching ? 10 : 1
    guard timer?.timeInterval != interval else { return }
    timer?.invalidate()
    timer = Timer.scheduledTimer(
      timeInterval: interval, target: self, selector: #selector(checkPermission(_:)),
      userInfo: nil, repeats: true)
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
        return KeyEventPermissions(
          splitPermissions: split,
          axTrusted: trusted,
          allApplicationsTrusted: split
            ? checkTrust(allApplications: true, prompt: false) : trusted,
          listenEventAccess: CGPreflightListenEventAccess(),
          postEventAccess: split && CGPreflightPostEventAccess()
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
