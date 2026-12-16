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
  @IBOutlet weak var addButton: NSButton!
  @IBOutlet weak var quitButton: NSButton!

  private var mappings: MappingStore?
  private var recorder: ShortcutRecorder?
  private let emptyLabel = PreferenceLayout.note(
    NSLocalizedString("mapping.empty", comment: "No mappings yet"))

  override func viewDidLoad() {
    super.viewDidLoad()
    guard let addButton, let quitButton, let tableView else { return }
    addButton.title = NSLocalizedString("mapping.add", comment: "Add a key mapping")
    addButton.bezelStyle = .push
    addButton.bezelColor = .controlAccentColor
    addButton.imagePosition = .imageLeading
    addButton.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil)
    quitButton.font = .systemFont(ofSize: NSFont.systemFontSize)
    let footer = NSStackView(views: [quitButton, NSView(), addButton])
    tableView.tableColumn(withIdentifier: .init("enable"))?.title =
      NSLocalizedString("mapping.enabled", comment: "Enabled column")
    tableView.tableColumn(withIdentifier: .init("mapping-menu"))?.title =
      NSLocalizedString("mapping.actions", comment: "Actions column")
    PreferenceLayout.installTable(
      tableView, in: view,
      title: NSLocalizedString("mapping.title", comment: "Key mappings heading"),
      detail: PreferenceLayout.note(
        NSLocalizedString("mapping.hint", comment: "How to edit mappings")),
      emptyLabel: emptyLabel, rowHeight: 34, fixedColumns: ["enable", "mapping-menu"],
      footer: footer)
  }

  func configure(mappings: MappingStore, recorder: ShortcutRecorder) {
    self.mappings = mappings
    self.recorder = recorder
    if let tableView {
      tableView.reloadData()
      PreferenceLayout.updateEmptyState(of: tableView, label: emptyLabel)
    }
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
      let cell = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView,
      let control = cell.subviews.first as? NSControl
    else { return nil }

    if cell.constraints.isEmpty {
      layout(control, in: cell, column: id.rawValue)
    }
    control.setAccessibilityLabel(tableColumn?.title)
    if let field = KeyMapping.Field(rawValue: id.rawValue),
      let value = mappings.shortcut(at: row, for: field),
      let editor = control as? KeyTextField
    {
      editor.recorder = recorder
      editor.field = field
      editor.showMappingEnabled(mappings.isEnabled(at: row))
      editor.capture(value)
      // セルは再利用されるので、作成時の行番号を保存しない。
      editor.onCommit = { [weak tableView] sender, shortcut in
        guard let tableView else { return }
        mappings.setShortcut(shortcut, at: tableView.row(for: sender), for: field)
      }
    } else if id.rawValue == "mapping-menu", let button = control as? MappingMenu {
      button.target = self
      button.action = #selector(performMenuAction(_:))
      button.toolTip = NSLocalizedString("mapping.actionsHint", comment: "Mapping menu tooltip")
    } else if id.rawValue == "enable", let button = control as? NSButton {
      button.state = mappings.isEnabled(at: row) ? .on : .off
      button.target = self
      button.action = #selector(toggleEnable(_:))
    }
    return cell
  }

  private func layout(_ control: NSControl, in cell: NSTableCellView, column: String) {
    control.translatesAutoresizingMaskIntoConstraints = false
    control.centerYAnchor.constraint(equalTo: cell.centerYAnchor).isActive = true
    if let editor = control as? KeyTextField {
      editor.font = .systemFont(ofSize: 13, weight: .medium)
      editor.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6).isActive = true
      if column == "input" {
        let arrow = NSImageView()
        arrow.image = NSImage(systemSymbolName: "arrow.right", accessibilityDescription: nil)
        arrow.contentTintColor = .secondaryLabelColor
        arrow.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(arrow)
        NSLayoutConstraint.activate([
          arrow.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
          arrow.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
          editor.trailingAnchor.constraint(equalTo: arrow.leadingAnchor, constant: -10),
        ])
      } else {
        editor.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6).isActive = true
      }
    } else {
      control.centerXAnchor.constraint(equalTo: cell.centerXAnchor).isActive = true
      if let menu = control as? MappingMenu {
        menu.item(at: 0)?.image = NSImage(
          systemSymbolName: "ellipsis.circle", accessibilityDescription: nil)
        menu.imagePosition = .imageOnly
        menu.widthAnchor.constraint(equalToConstant: 32).isActive = true
        menu.heightAnchor.constraint(equalToConstant: 24).isActive = true
      }
    }
  }

  @objc private func toggleEnable(_ sender: NSButton) {
    recorder?.finish()
    let row = tableView.row(for: sender)
    guard row >= 0 else { return }
    let enabled = sender.state == .on
    mappings?.setEnabled(enabled, at: row)
    for column in 0..<tableView.numberOfColumns {
      let cell = tableView.view(atColumn: column, row: row, makeIfNecessary: false)
      (cell?.subviews.first as? KeyTextField)?.showMappingEnabled(enabled)
    }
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
      if mappings.count == 0 { PreferenceLayout.updateEmptyState(of: tableView, label: emptyLabel) }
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
    if row == 0 { PreferenceLayout.updateEmptyState(of: tableView, label: emptyLabel) }
    tableView.scrollRowToVisible(row)
  }
}
