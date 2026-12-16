//
//  Permission.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa

enum KeyEventPermissionStatus: String {
  case granted
  case notGranted
  case limited
  case pending
  case legacyAccessibility
  case inputMonitoring
  case waitingForInput
  case monitoringFailed

  var isMonitoring: Bool {
    self == .granted || self == .waitingForInput
  }

  var settingsPane: String? {
    switch self {
    case .granted, .monitoringFailed: return nil
    case .inputMonitoring, .waitingForInput: return "Privacy_ListenEvent"
    case .notGranted, .limited, .pending, .legacyAccessibility: return "Privacy_Accessibility"
    }
  }
}

struct KeyEventPermissions: Equatable {
  var splitPermissions: Bool
  var axTrusted: Bool
  var allApplicationsTrusted: Bool
  var listenEventAccess: Bool
  var postEventAccess: Bool

  // 許可されていても監視の開始に失敗し得る。稼働状態はコントローラで確認する。
  var missingPermission: KeyEventPermissionStatus? {
    if !splitPermissions {
      guard axTrusted else { return .legacyAccessibility }
      return listenEventAccess ? nil : .inputMonitoring
    }

    guard axTrusted else { return .notGranted }
    guard allApplicationsTrusted else { return .limited }
    guard postEventAccess else { return .pending }
    return nil
  }
}

@MainActor
enum PermissionSettingsOpener {
  private static let paneIdentifiers = [
    "com.apple.preference.security", "com.apple.settings.PrivacySecurity.extension",
  ]

  static func open(_ pane: String) {
    for identifier in paneIdentifiers {
      let urlString = "x-apple.systempreferences:\(identifier)?\(pane)"
      if let url = URL(string: urlString), NSWorkspace.shared.open(url) { return }
    }
  }
}
