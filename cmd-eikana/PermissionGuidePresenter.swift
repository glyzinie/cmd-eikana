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
    let alert = makeAlert(status: status)
    NSApp.activate(ignoringOtherApps: true)
    if alert.runModal() == .alertFirstButtonReturn, let pane = status.settingsPane {
      PermissionSettingsOpener.open(pane)
    }
  }

  func makeAlert(status: KeyEventPermissionStatus) -> NSAlert {
    let alert = NSAlert()
    let key = "permission.\(status.rawValue)"
    alert.messageText = NSLocalizedString("\(key).title", comment: "Permission alert title")
    alert.informativeText = NSLocalizedString(
      "\(key).informative", comment: "Permission alert body")
    let location = NSLocalizedString(
      "permission.appLocation", value: "Running copy: %@", comment: "Path to the running app")
    alert.informativeText += "\n\n" + String(format: location, Bundle.main.bundleURL.path)

    if status.settingsPane == nil {
      alert.addButton(withTitle: NSLocalizedString("permission.ok", comment: "OK button"))
    } else {
      alert.addButton(
        withTitle: NSLocalizedString(
          "permission.openSettings", comment: "Open System Settings button"))
      alert.addButton(withTitle: NSLocalizedString("permission.later", comment: "Later button"))
    }
    return alert
  }
}
