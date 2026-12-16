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
  guard lastVersion != currentVersion else { return false }
  return launchAtStartupEnabled
}

@MainActor
final class LoginItem {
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
    // 既存ユーザーの設定キーは綴りを含めて維持する。
    let firstLaunch = defaults.object(forKey: "lunchAtStartup") == nil
    let migrate = shouldReregisterLaunchAtStartup(
      lastVersion: defaults.string(forKey: "lastLaunchVersion"),
      currentVersion: currentVersion,
      launchAtStartupEnabled: defaults.bool(forKey: "lunchAtStartup"))
    if firstLaunch || migrate {
      setEnabled(true)
    } else {
      refresh()
    }
    defaults.set(currentVersion, forKey: "lastLaunchVersion")
  }

  @discardableResult
  func refresh() -> SMAppService.Status {
    let status = readStatus()
    if let previousStatus, status != previousStatus { lastError = nil }
    previousStatus = status
    defaults.set(status == .enabled, forKey: "lunchAtStartup")
    return status
  }

  @discardableResult
  func setEnabled(_ enabled: Bool) -> SMAppService.Status {
    lastError = nil
    let status = readStatus()
    let registered = status == .enabled || status == .requiresApproval
    do {
      if enabled && !registered {
        try register()
      } else if !enabled && registered {
        try unregister()
      }
    } catch {
      lastError = error.localizedDescription
    }
    // 承認待ち・登録失敗の場合もOSが返す状態を表示、保存する。
    return refresh()
  }
}
