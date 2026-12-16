//
//  PreferenceWindowController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

@objc(PreferenceWindowController)
class PreferenceWindowController: NSWindowController, NSWindowDelegate {
  let recorder = ShortcutRecorder()

  static func make(
    mappings: MappingStore, applications: ApplicationList, general: GeneralSettings
  ) -> PreferenceWindowController {
    let storyboard = NSStoryboard(name: "Main", bundle: nil)
    guard
      let controller = storyboard.instantiateController(withIdentifier: "Preference")
        as? PreferenceWindowController
    else { preconditionFailure("Main.storyboard: PreferenceWindowController") }
    controller.window?.title = "cmd-eikana"
    controller.configure(mappings: mappings, applications: applications, general: general)
    return controller
  }

  func configure(
    mappings: MappingStore, applications: ApplicationList, general: GeneralSettings
  ) {
    guard let tabs = contentViewController as? NSTabViewController else {
      assertionFailure("Main.storyboard: NSTabViewController")
      return
    }
    for item in tabs.tabViewItems {
      switch item.viewController {
      case let shortcuts as ShortcutsController:
        shortcuts.configure(mappings: mappings, recorder: recorder)
      case let exclusions as ExclusionAppsController:
        exclusions.applications = applications
      case let controller as ViewController:
        controller.settings = general
      default:
        break
      }
    }
  }

  func showAndActivate(_ sender: AnyObject?) {
    showWindow(sender)
    window?.makeKeyAndOrderFront(sender)
    NSApp.activate(ignoringOtherApps: true)
  }

  override func mouseDown(with event: NSEvent) {
    recorder.finish()
  }
}
