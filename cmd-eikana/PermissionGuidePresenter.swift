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

    switch status {
    case .granted:
      alert.messageText = NSLocalizedString(
        "permission.granted.title", comment: "Granted permission alert title")
      alert.informativeText = NSLocalizedString(
        "permission.granted.informative", comment: "Granted permission alert body")
      alert.addButton(withTitle: NSLocalizedString("permission.ok", comment: "OK button"))
      NSApp.activate(ignoringOtherApps: true)
      alert.runModal()
      return
    case .notGranted:
      alert.messageText = NSLocalizedString(
        "permission.notGranted.title", comment: "Permission required alert title")
      alert.informativeText = NSLocalizedString(
        "permission.notGranted.informative", comment: "Permission required alert body")
    case .limited:
      alert.messageText = NSLocalizedString(
        "permission.limited.title", comment: "Limited permission alert title")
      alert.informativeText = NSLocalizedString(
        "permission.limited.informative", comment: "Limited permission alert body")
    case .pending:
      alert.messageText = NSLocalizedString(
        "permission.pending.title", comment: "Pending permission alert title")
      alert.informativeText = NSLocalizedString(
        "permission.pending.informative", comment: "Pending permission alert body")
    }

    alert.addButton(
      withTitle: NSLocalizedString(
        "permission.openSettings", comment: "Open System Settings button"))
    alert.addButton(withTitle: NSLocalizedString("permission.later", comment: "Later button"))

    NSApp.activate(ignoringOtherApps: true)
    if alert.runModal() == .alertFirstButtonReturn {
      PermissionSettingsOpener.open()
    }
  }
}
