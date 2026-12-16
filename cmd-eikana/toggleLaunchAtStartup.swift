//
//  toggleLaunchAtStartup.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Foundation
import ServiceManagement

/// バージョンアップ時に自動起動設定を再登録すべきか判定する
/// - Parameters:
///   - lastVersion: 前回起動時のバージョン（初回起動時はnil）
///   - currentVersion: 現在のバージョン
///   - launchAtStartupEnabled: 自動起動設定がオンか
/// - Returns: 再登録すべきならtrue
func shouldReregisterLaunchAtStartup(
  lastVersion: String?,
  currentVersion: String?,
  launchAtStartupEnabled: Bool
) -> Bool {
  launchAtStartupEnabled && lastVersion != currentVersion
}

@MainActor
final class LoginItem {
  // 既存ユーザーの設定キーは綴りを含めて維持する。
  private static let enabledKey = "lunchAtStartup"
  private static let versionKey = "lastLaunchVersion"

  static func live(defaults: UserDefaults) -> LoginItem {
    let service = SMAppService.loginItem(identifier: "net.cmd-eikana-helper")
    return LoginItem(
      defaults: defaults, readStatus: { service.status },
      register: { try service.register() }, unregister: { try service.unregister() })
  }

  private let defaults: UserDefaults
  private let readStatus: () -> SMAppService.Status
  private let register: () throws -> Void
  private let unregister: () throws -> Void
  private var previousStatus: SMAppService.Status?
  private(set) var lastError: String?

  init(
    defaults: UserDefaults, readStatus: @escaping () -> SMAppService.Status,
    register: @escaping () throws -> Void, unregister: @escaping () throws -> Void
  ) {
    self.defaults = defaults
    self.readStatus = readStatus
    self.register = register
    self.unregister = unregister
  }

  func configureAtLaunch(currentVersion: String?) {
    let lastVersion = defaults.string(forKey: Self.versionKey)
    let firstLaunch = defaults.object(forKey: Self.enabledKey) == nil
    let migrate = shouldReregisterLaunchAtStartup(
      lastVersion: lastVersion,
      currentVersion: currentVersion,
      launchAtStartupEnabled: defaults.bool(forKey: Self.enabledKey))
    if firstLaunch || migrate {
      setEnabled(true)
    } else {
      refresh()
    }
    if lastVersion != currentVersion { defaults.set(currentVersion, forKey: Self.versionKey) }
  }

  @discardableResult
  func refresh() -> SMAppService.Status {
    updateStatus(readStatus())
  }

  private func updateStatus(_ status: SMAppService.Status) -> SMAppService.Status {
    if let previousStatus, status != previousStatus { lastError = nil }
    previousStatus = status
    let enabled = status == .enabled
    if defaults.object(forKey: Self.enabledKey) as? Bool != enabled {
      defaults.set(enabled, forKey: Self.enabledKey)
    }
    return status
  }

  @discardableResult
  func setEnabled(_ enabled: Bool) -> SMAppService.Status {
    lastError = nil
    let status = readStatus()
    let registered = status == .enabled || status == .requiresApproval
    guard enabled != registered else { return updateStatus(status) }
    do {
      if enabled {
        try register()
      } else {
        try unregister()
      }
    } catch {
      lastError = error.localizedDescription
    }
    // 承認待ち・登録失敗の場合もOSが返す状態を表示、保存する。
    return refresh()
  }
}
