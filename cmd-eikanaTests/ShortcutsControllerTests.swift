//
//  ShortcutsControllerTests.swift
//  cmd-eikanaTests
//

import Cocoa
import ServiceManagement
import Testing

@testable import cmd_eikana

/// Storyboardのプロトタイプセルだけを置き換え、行の解決は実際のNSTableViewで確認する。
@MainActor
private final class ShortcutTable: NSTableView {
  private(set) var reloads = 0

  override func reloadData() {
    reloads += 1
    super.reloadData()
  }

  func attach(to controller: ShortcutsController) {
    for column in ["input", "output", "enable", "mapping-menu"] {
      addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier(column)))
    }
    controller.view = self
    controller.tableView = self
    dataSource = controller
    delegate = controller
  }

  override func makeView(withIdentifier identifier: NSUserInterfaceItemIdentifier, owner: Any?)
    -> NSView?
  {
    let cell = NSTableCellView()
    switch identifier.rawValue {
    case "input", "output":
      cell.addSubview(KeyTextField(frame: .zero))
    case "enable":
      cell.addSubview(NSButton(checkboxWithTitle: "", target: nil, action: nil))
    case "mapping-menu":
      let menu = MappingMenu(frame: .zero, pullsDown: true)
      menu.addItems(withTitles: ["…", "Remove", "Bottom"])
      menu.item(at: 1)?.tag = 5
      menu.item(at: 2)?.tag = 4
      cell.addSubview(menu)
    default:
      return nil
    }
    return cell
  }
}

@MainActor
struct ShortcutsControllerTests {
  private let storage = TestDefaults()

  @Test(
    .enabled(
      if: Bundle(for: PreferenceWindowController.self).url(
        forResource: "Main", withExtension: "storyboardc") != nil,
      "アプリに組み込まれたStoryboardを使用"))
  func storyboardConnectsPreferenceControlsAndRowMenu() throws {
    _ = NSApplication.shared
    let defaults = storage.defaults
    let mappings = MappingStore(defaults: defaults)
    let login = LoginItem(
      defaults: defaults, readStatus: { .notRegistered }, register: {}, unregister: {})
    let presenter = PreferenceWindowPresenter(
      mappings: mappings, applications: ApplicationList(defaults: defaults),
      general: GeneralSettings(defaults: defaults, loginItem: login) { _ in })
    #expect(presenter.controller == nil)
    let preferences = presenter.controllerForDisplay()
    #expect(presenter.controllerForDisplay() === preferences)
    let window = try #require(preferences.window)
    let tabs = try #require(preferences.contentViewController as? NSTabViewController)
    try #require(tabs.tabViewItems.count == 3)
    let shortcuts = try #require(tabs.tabViewItems[0].viewController as? ShortcutsController)
    _ = shortcuts.view
    let table = try #require(shortcuts.tableView)
    let add = try #require(shortcuts.addButton)
    #expect(shortcuts.quitButton?.action == #selector(ShortcutsController.quit(_:)))
    #expect(!add.title.isEmpty)
    try #require(add.sendAction(add.action, to: add.target))
    #expect(mappings.count == 3)
    try #require(table.numberOfRows == 3)
    let column = table.column(withIdentifier: .init("mapping-menu"))
    try #require(column >= 0)
    let menu = try #require(
      table.view(atColumn: column, row: 2, makeIfNecessary: true)?.subviews.first as? MappingMenu)
    #expect(menu.image != nil)
    try #require(menu.selectItem(withTag: KeyMapping.Operation.remove.rawValue))
    try #require(menu.sendAction(menu.action, to: menu.target))
    #expect(mappings.count == 2)
    #expect(table.numberOfRows == 2)

    let exclusions = try #require(tabs.tabViewItems[1].viewController as? ExclusionAppsController)
    _ = exclusions.view
    #expect(exclusions.detailLabel?.stringValue.isEmpty == false)
    #expect(exclusions.tableView?.numberOfRows == 0)
    let general = try #require(tabs.tabViewItems[2].viewController as? ViewController)
    _ = general.view
    #expect(general.showIcon?.action == #selector(ViewController.clickShowIcon(_:)))
    #expect(general.lunchAtStartup?.action == #selector(ViewController.clickLunchAtStartup(_:)))

    tabs.transitionOptions = []
    tabs.selectedTabViewItemIndex = 1
    window.setContentSize(NSSize(width: 750, height: 450))
    let frame = window.frame
    window.close()
    #expect(presenter.controllerForDisplay() === preferences)
    presenter.discardClosedWindow()
    #expect(presenter.controller == nil)
    let reopened = presenter.controllerForDisplay()
    #expect(reopened !== preferences)
    #expect(reopened.window?.frame.size == frame.size)
    #expect((reopened.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex == 1)
    reopened.window?.close()
  }

  @Test func windowConnectsAllTabsToTheSameSettingsAndRecorder() throws {
    _ = NSApplication.shared
    let mappings = MappingStore(defaults: storage.defaults)
    let applications = ApplicationList(defaults: storage.defaults)
    let shortcuts = ShortcutsController()
    let table = ShortcutTable(frame: NSRect(x: 0, y: 0, width: 400, height: 120))
    table.attach(to: shortcuts)

    let exclusions = ExclusionAppsController()
    exclusions.view = NSView()
    let general = ViewController()
    let tabs = NSTabViewController()
    tabs.transitionOptions = []
    tabs.tabViewItems = [shortcuts, exclusions, general].map { NSTabViewItem(viewController: $0) }
    let window = NSWindow(contentViewController: tabs)
    defer { window.orderOut(nil) }
    let controller = PreferenceWindowController(window: window)
    var visible = false
    let loginItem = LoginItem(
      defaults: storage.defaults, readStatus: { .notRegistered }, register: {}, unregister: {})
    let settings = GeneralSettings(defaults: storage.defaults, loginItem: loginItem) {
      visible = $0
    }
    let preferences = PreferenceWindowPresenter(
      mappings: mappings, applications: applications, general: settings)
    controller.configure(preferences)
    let tabBar = try #require(tabs.view.subviews.compactMap { $0 as? NSSegmentedControl }.first)
    #expect(tabBar.role == .tabs)
    #expect(tabBar.segmentCount == 3)
    #expect(tabBar.segmentDistribution == .fillEqually)
    #expect((0..<3).allSatisfy { tabBar.image(forSegment: $0) != nil })
    #expect(exclusions.applications === applications)
    #expect(general.settings === settings)
    #expect(visible)
    let toggle = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    general.showIcon = toggle
    toggle.state = .off
    general.clickShowIcon(toggle)
    #expect(!visible)
    #expect(storage.defaults.object(forKey: "showIcon") as? Bool == false)

    try #require(table.numberOfRows == 2)
    let input = try #require(
      table.view(atColumn: 0, row: 1, makeIfNecessary: true)?.subviews.first as? KeyTextField)
    #expect(input.recorder === preferences.recorder)
    #expect(input.field == .input)
    #expect(input.stringValue == createShortcut(keyCode: 54).toString())
    try #require(window.makeFirstResponder(input))
    try #require(preferences.recorder.isRecording)
    preferences.recorder.record(createShortcut(keyCode: 8), inputOnly: false)
    // タブを戻したとき、前に編集した欄で勝手にキー記録を再開しない。
    for index in [1, 0] {
      tabBar.selectedSegment = index
      try #require(tabBar.sendAction(tabBar.action, to: tabBar.target))
      #expect(tabs.selectedTabViewItemIndex == index)
      #expect(!preferences.recorder.isRecording)
    }
    #expect(mappings.shortcut(at: 1, for: .input)?.keyCode == 8)
    #expect(mappings.shortcut(at: 0, for: .input)?.keyCode == 55)

    let enable = try #require(
      table.view(atColumn: 2, row: 1, makeIfNecessary: true)?.subviews.first as? NSButton)
    enable.state = .off
    enable.sendAction(enable.action, to: enable.target)
    #expect(!mappings.isEnabled(at: 1))
    #expect(input.textColor == .secondaryLabelColor)

    let menu = try #require(
      table.view(atColumn: 3, row: 0, makeIfNecessary: true)?.subviews.first as? MappingMenu)
    menu.selectItem(at: 1)
    menu.sendAction(menu.action, to: menu.target)
    #expect(table.numberOfRows == 1)
    #expect(mappings.shortcut(at: 0, for: .input)?.keyCode == 8)
    shortcuts.addRow(shortcuts)
    #expect(table.numberOfRows == 2)
  }

  @Test func resizingTheListExpandsKeyColumnsAndKeepsControlsVisible() {
    _ = NSApplication.shared
    let page = NSView(frame: NSRect(x: 0, y: 0, width: 580, height: 320))
    let scroll = NSScrollView(frame: page.bounds)
    let table = NSTableView(frame: page.bounds)
    for name in ["enable", "input", "output", "mapping-menu"] {
      table.addTableColumn(NSTableColumn(identifier: .init(name)))
    }
    scroll.documentView = table
    let empty = PreferenceLayout.note("No mappings")
    PreferenceLayout.installTable(
      table, in: page, title: "Mappings", detail: PreferenceLayout.note("Hint"), emptyLabel: empty,
      rowHeight: 34, fixedColumns: ["enable", "mapping-menu"])
    page.layoutSubtreeIfNeeded()
    #expect(!empty.isHidden)
    #expect(!scroll.hasHorizontalScroller)
    let widths = table.tableColumns.map(\.width)
    page.setFrameSize(NSSize(width: 850, height: 500))
    page.layoutSubtreeIfNeeded()
    let wider = table.tableColumns.map(\.width)
    #expect(wider[0] == widths[0])
    #expect(wider[1] > widths[1])
    #expect(wider[2] > widths[2])
    #expect(wider[3] == widths[3])
    #expect(table.rect(ofColumn: 3).maxX <= scroll.contentSize.width)
  }

  @Test func rowChangesKeepEditorsBoundToTheirCurrentRowWithoutReloadingTheTable() throws {
    _ = NSApplication.shared
    let mappings = MappingStore(defaults: storage.defaults)
    let controller = ShortcutsController()
    let table = ShortcutTable(frame: NSRect(x: 0, y: 0, width: 400, height: 120))
    table.attach(to: controller)
    controller.configure(mappings: mappings, recorder: ShortcutRecorder())
    let window = NSWindow(contentViewController: controller)
    defer { window.orderOut(nil) }
    let input = try #require(
      table.view(atColumn: 0, row: 0, makeIfNecessary: true)?.subviews.first as? KeyTextField)
    let menu = try #require(
      table.view(atColumn: 3, row: 0, makeIfNecessary: true)?.subviews.first as? MappingMenu)
    let reloads = table.reloads

    controller.addRow(controller)
    #expect(table.numberOfRows == 3)
    menu.selectItem(withTag: 4)
    menu.sendAction(menu.action, to: menu.target)
    #expect(table.row(for: input) == 2)
    #expect(mappings.shortcut(at: 2, for: .input)?.keyCode == 55)
    input.onCommit?(input, createShortcut(keyCode: 8))
    #expect(mappings.shortcut(at: 2, for: .input)?.keyCode == 8)
    #expect(mappings.shortcut(at: 0, for: .input)?.keyCode == 54)

    menu.selectItem(withTag: 5)
    menu.sendAction(menu.action, to: menu.target)
    #expect(table.numberOfRows == 2)
    #expect(mappings.count == 2)
    #expect(table.reloads == reloads)
  }

  @Test func recorderFollowsFocusWithoutRetainingRemovedFields() {
    _ = NSApplication.shared
    let recorder = ShortcutRecorder()
    let previous = KeyTextField(frame: .zero)
    recorder.begin(previous)
    autoreleasepool {
      let current = KeyTextField(frame: .zero)
      recorder.begin(current)
      recorder.end(previous)
      recorder.record(createShortcut(keyCode: 55), inputOnly: true)
      #expect(current.shortcut?.keyCode == 55)
      #expect(previous.shortcut == nil)
    }
    #expect(!recorder.isRecording)
  }
}
