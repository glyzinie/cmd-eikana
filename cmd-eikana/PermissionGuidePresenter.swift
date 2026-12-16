//
//  PermissionGuidePresenter.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa

@MainActor
final class PermissionAlertPresenter: PermissionGuidePresenting {
  func present(status: KeyEventPermissionStatus) {
    let alert = NSAlert()
    let key = "permission.\(status.rawValue)"
    alert.messageText = NSLocalizedString("\(key).title", comment: "Permission alert title")
    alert.informativeText = NSLocalizedString(
      "\(key).informative", comment: "Permission alert body")

    NSApp.activate(ignoringOtherApps: true)
    if status == .granted || status == .monitoringFailed {
      alert.addButton(withTitle: NSLocalizedString("permission.ok", comment: "OK button"))
      alert.runModal()
      return
    }

    alert.addButton(
      withTitle: NSLocalizedString(
        "permission.openSettings", comment: "Open System Settings button"))
    alert.addButton(withTitle: NSLocalizedString("permission.later", comment: "Later button"))
    if alert.runModal() == .alertFirstButtonReturn {
      PermissionSettingsOpener.open(status)
    }
  }
}
