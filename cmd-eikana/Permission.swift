//
//  Permission.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa

enum KeyEventPermissionStatus: Equatable {
  case granted
  case notGranted
  case limited
  case pending
}

func resolveKeyEventPermissionStatus(
  splitPermissions: Bool,
  axTrusted: Bool,
  listenEventAccess: Bool,
  postEventAccess: Bool,
  heardEvent: Bool,
  trustedAtLaunch: Bool
) -> KeyEventPermissionStatus {
  if !splitPermissions {
    return axTrusted && listenEventAccess ? .granted : .notGranted
  }

  guard axTrusted else { return .notGranted }

  // macOS 27.3 以降では、フルコントロール（Override System Protections）の場合に
  // PostEvent が許可され、イベントタップに実際のイベントが届く。
  // Choose Apps では AXIsProcessTrusted が true でも PostEvent は false のままで、
  // イベントタップは作れてもイベントが届かない。
  if postEventAccess || heardEvent {
    return .granted
  }

  return trustedAtLaunch ? .limited : .pending
}

@MainActor
enum PermissionSettingsOpener {
  private static let settingsURLs = [
    "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
    "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility",
  ]

  static func open() {
    for urlString in settingsURLs {
      if let url = URL(string: urlString), NSWorkspace.shared.open(url) {
        return
      }
    }
  }
}
