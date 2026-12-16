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
      menu.addItems(withTitles: ["…", "Remove"])
      menu.lastItem?.tag = 5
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

  @Test func windowConnectsAllTabsToTheSameSettingsAndRecorder() throws {
    _ = NSApplication.shared
    let mappings = MappingStore(defaults: storage.defaults)
    let applications = ApplicationList(defaults: storage.defaults)
    let shortcuts = ShortcutsController()
    let table = ShortcutTable(frame: NSRect(x: 0, y: 0, width: 400, height: 120))
    for column in ["input", "output", "enable", "mapping-menu"] {
      table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier(column)))
    }
    shortcuts.view = table
    shortcuts.tableView = table
    table.dataSource = shortcuts
    table.delegate = shortcuts

    let exclusions = ExclusionAppsController()
    let general = ViewController()
    let tabs = NSTabViewController()
    tabs.tabViewItems = [shortcuts, exclusions, general].map { NSTabViewItem(viewController: $0) }
    let window = NSWindow(contentViewController: tabs)
    let preferences = PreferenceWindowController(window: window)
    var visible = false
    let loginItem = LoginItem(
      defaults: storage.defaults, readStatus: { .notRegistered }, register: {}, unregister: {})
    let settings = GeneralSettings(defaults: storage.defaults, loginItem: loginItem) {
      visible = $0
    }
    preferences.configure(mappings: mappings, applications: applications, general: settings)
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
    #expect(input.stringValue == "Command_R")
    try #require(window.makeFirstResponder(input))
    try #require(preferences.recorder.isRecording)
    preferences.recorder.record(createShortcut(keyCode: 8), inputOnly: false)
    preferences.recorder.finish()
    #expect(!preferences.recorder.isRecording)
    #expect(mappings.shortcut(at: 1, for: .input)?.keyCode == 8)
    #expect(mappings.shortcut(at: 0, for: .input)?.keyCode == 55)

    let enable = try #require(
      table.view(atColumn: 2, row: 1, makeIfNecessary: true)?.subviews.first as? NSButton)
    enable.state = .off
    enable.sendAction(enable.action, to: enable.target)
    #expect(!mappings.isEnabled(at: 1))

    let menu = try #require(
      table.view(atColumn: 3, row: 0, makeIfNecessary: true)?.subviews.first as? MappingMenu)
    menu.selectItem(at: 1)
    menu.sendAction(menu.action, to: menu.target)
    #expect(table.numberOfRows == 1)
    #expect(mappings.shortcut(at: 0, for: .input)?.keyCode == 8)
    shortcuts.addRow(shortcuts)
    #expect(table.numberOfRows == 2)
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
