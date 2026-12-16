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
    let storyboard = NSStoryboard(name: "Main", bundle: Bundle(for: self))
    guard
      let controller = storyboard.instantiateController(withIdentifier: "Preference")
        as? PreferenceWindowController
    else { preconditionFailure("Main.storyboard: PreferenceWindowController") }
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
    let tabBar = PreferenceLayout.configureTabs(tabs)
    tabBar?.target = self
    tabBar?.action = #selector(selectTab(_:))
    for (index, item) in tabs.tabViewItems.enumerated() {
      let symbol: String
      switch item.viewController {
      case let shortcuts as ShortcutsController:
        symbol = "keyboard"
        shortcuts.configure(mappings: mappings, recorder: recorder)
      case let exclusions as ExclusionAppsController:
        symbol = "app.badge"
        exclusions.applications = applications
      case let controller as ViewController:
        symbol = "gearshape"
        controller.settings = general
      default:
        continue
      }
      tabBar?.setImage(
        NSImage(systemSymbolName: symbol, accessibilityDescription: nil), forSegment: index)
    }
    window?.title = "cmd-eikana"
    window?.titlebarAppearsTransparent = true
    window?.setContentSize(NSSize(width: 620, height: 384))
    window?.contentMinSize = NSSize(width: 580, height: 346)
  }

  @objc private func selectTab(_ sender: NSSegmentedControl) {
    guard let tabs = contentViewController as? NSTabViewController,
      tabs.tabViewItems.indices.contains(sender.selectedSegment)
    else { return }
    // AppKit がタブごとのフォーカスを記憶する前に、キー入力を確定する。
    recorder.finish()
    tabs.selectedTabViewItemIndex = sender.selectedSegment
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
