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

/// 初めて開くまでウインドウを読み込まない。再表示には同じ画面を使う。
@MainActor
final class PreferenceWindowPresenter {
  let recorder = ShortcutRecorder()
  fileprivate let mappings: MappingStore
  fileprivate let applications: ApplicationList
  fileprivate let general: GeneralSettings

  private(set) var controller: PreferenceWindowController?
  private var memoryPressure: DispatchSourceMemoryPressure?
  private var lastFrame: NSRect?
  private var lastTab = 0

  init(mappings: MappingStore, applications: ApplicationList, general: GeneralSettings) {
    self.mappings = mappings
    self.applications = applications
    self.general = general
  }

  func controllerForDisplay() -> PreferenceWindowController {
    if let controller { return controller }
    let storyboard = NSStoryboard(
      name: "Main", bundle: Bundle(for: PreferenceWindowController.self))
    guard
      let controller = storyboard.instantiateController(withIdentifier: "Preference")
        as? PreferenceWindowController
    else { preconditionFailure("Main.storyboard: PreferenceWindowController") }
    controller.configure(self)
    if let lastFrame, let window = controller.window {
      window.setFrame(lastFrame, display: false)
    }
    if lastTab != 0, let tabs = controller.contentViewController as? NSTabViewController,
      tabs.tabViewItems.indices.contains(lastTab)
    {
      tabs.selectedTabViewItemIndex = lastTab
    }
    self.controller = controller

    let source = DispatchSource.makeMemoryPressureSource(
      eventMask: [.warning, .critical], queue: .main)
    source.setEventHandler { [weak self] in self?.discardClosedWindow() }
    source.activate()
    memoryPressure = source
    return controller
  }

  /// メモリが不足したときだけ閉じた画面を手放す。編集中・最小化中の画面は残す。
  func discardClosedWindow() {
    guard let controller, let window = controller.window, !window.isVisible,
      !window.isMiniaturized, !recorder.isRecording
    else { return }
    lastFrame = window.frame
    lastTab =
      (controller.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex ?? 0
    self.controller = nil
    memoryPressure?.cancel()
    memoryPressure = nil
  }
}

@objc(PreferenceWindowController)
class PreferenceWindowController: NSWindowController, NSWindowDelegate {
  private weak var presenter: PreferenceWindowPresenter?

  func configure(_ presenter: PreferenceWindowPresenter) {
    self.presenter = presenter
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
        shortcuts.configure(mappings: presenter.mappings, recorder: presenter.recorder)
      case let exclusions as ExclusionAppsController:
        symbol = "app.badge"
        exclusions.applications = presenter.applications
      case let controller as ViewController:
        symbol = "gearshape"
        controller.settings = presenter.general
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
    presenter?.recorder.finish()
    tabs.selectedTabViewItemIndex = sender.selectedSegment
  }

  func windowWillClose(_ notification: Notification) {
    presenter?.recorder.finish()
  }

  func showAndActivate(_ sender: AnyObject?) {
    showWindow(sender)
    window?.makeKeyAndOrderFront(sender)
    NSApp.activate(ignoringOtherApps: true)
  }

  override func mouseDown(with event: NSEvent) {
    presenter?.recorder.finish()
  }
}
