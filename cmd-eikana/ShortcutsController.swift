//
//  ShortcutsController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

@objc(ShortcutsController)
class ShortcutsController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
  @IBOutlet weak var tableView: NSTableView!

  private var mappings: MappingStore?
  private var recorder: ShortcutRecorder?

  func configure(mappings: MappingStore, recorder: ShortcutRecorder) {
    self.mappings = mappings
    self.recorder = recorder
    tableView?.reloadData()
  }

  override func mouseDown(with event: NSEvent) {
    recorder?.finish()
  }

  override func viewWillDisappear() {
    recorder?.finish()
    super.viewWillDisappear()
  }

  func numberOfRows(in tableView: NSTableView) -> Int {
    mappings?.count ?? 0
  }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView?
  {
    guard let mappings, let id = tableColumn?.identifier,
      let cell = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView
    else { return nil }

    if let field = KeyMapping.Field(rawValue: id.rawValue),
      let value = mappings.shortcut(at: row, for: field),
      let editor = cell.subviews.first as? KeyTextField
    {
      editor.recorder = recorder
      editor.field = field
      editor.capture(value)
      // セルは再利用されるので、作成時の行番号を保存しない。
      editor.onCommit = { [weak tableView] sender, shortcut in
        guard let tableView else { return }
        mappings.setShortcut(shortcut, at: tableView.row(for: sender), for: field)
      }
    } else if id.rawValue == "mapping-menu", let button = cell.subviews.first as? MappingMenu {
      button.target = self
      button.action = #selector(performMenuAction(_:))
    } else if id.rawValue == "enable", let button = cell.subviews.first as? NSButton {
      button.state = mappings.isEnabled(at: row) ? .on : .off
      button.target = self
      button.action = #selector(toggleEnable(_:))
    }
    return cell
  }

  @objc private func toggleEnable(_ sender: NSButton) {
    recorder?.finish()
    mappings?.setEnabled(sender.state == .on, at: tableView.row(for: sender))
  }

  @objc private func performMenuAction(_ sender: MappingMenu) {
    guard let mappings, let operation = sender.selectedOperation else { return }
    recorder?.finish()
    let row = tableView.row(for: sender)
    guard let change = mappings.apply(operation, at: row) else { return }
    switch change {
    case .move(let target):
      tableView.moveRow(at: row, to: target)
      tableView.scrollRowToVisible(target)
    case .remove:
      tableView.removeRows(at: IndexSet(integer: row), withAnimation: [])
    }
  }

  @IBAction func quit(_ sender: AnyObject) {
    NSApplication.shared.terminate(self)
  }

  @IBAction func addRow(_ sender: AnyObject) {
    guard let mappings else { return }
    recorder?.finish()
    let row = mappings.count
    mappings.add()
    tableView.insertRows(at: IndexSet(integer: row), withAnimation: [])
    tableView.scrollRowToVisible(row)
  }
}
