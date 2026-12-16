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

@MainActor var shortcutList: [CGKeyCode: [KeyMapping]] = [:]

@MainActor var keyMappingList: [KeyMapping] = []

@MainActor
func saveKeyMappings() {
  UserDefaults.standard.set(keyMappingList.map { $0.toDictionary() }, forKey: "mappings")
}

@MainActor
func keyMappingListToShortcutList() {
  shortcutList = Dictionary(grouping: keyMappingList.filter(\.enable)) { $0.input.keyCode }
}

@objc(ShortcutsController)
class ShortcutsController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
  @IBOutlet weak var tableView: NSTableView!

  override func mouseDown(with event: NSEvent) {
    activeKeyTextField?.blur()
  }

  func numberOfRows(in tableView: NSTableView) -> Int {
    return keyMappingList.count
  }

  func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView?
  {
    let id = tableColumn!.identifier

    if let cell = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView {
      if id.rawValue == "input" || id.rawValue == "output" {
        let value = id.rawValue == "input" ? keyMappingList[row].input : keyMappingList[row].output

        let textField = cell.subviews[0] as! KeyTextField

        textField.stringValue = value.toString()
        textField.shortcut = value
        textField.saveAddress = (row: row, id: id.rawValue)
        textField.isAllowModifierOnly = id.rawValue == "input"
      }
      if id.rawValue == "mapping-menu" {
        let button = cell.subviews[0] as! MappingMenu

        button.row = row

        button.target = self
        button.action = #selector(ShortcutsController.performMenuAction(_:))
      }
      if id.rawValue == "enable" {
        let button = cell.subviews[0] as! NSButton

        button.state = keyMappingList[row].enable ? .on : .off
        button.tag = row
        button.target = self
        button.action = #selector(ShortcutsController.toggleEnable(_:))
      }

      return cell
    }
    return nil
  }
  @objc func toggleEnable(_ sender: NSButton) {
    keyMappingList[sender.tag].enable.toggle()
    tableRreload()
  }

  @objc func performMenuAction(_ sender: MappingMenu) {
    guard let row = sender.row, let tag = sender.selectedItem?.tag,
      let operation = MappingMenu.Operation(rawValue: tag)
    else { return }
    activeKeyTextField?.blur()
    operation.apply(to: &keyMappingList, row: row)
    tableRreload()
  }

  func tableRreload() {
    tableView.reloadData()
    keyMappingListToShortcutList()
    saveKeyMappings()
  }

  @IBAction func quit(_ sender: AnyObject) {
    NSApplication.shared.terminate(self)
  }

  @IBAction func addRow(_ sender: AnyObject) {
    keyMappingList.append(KeyMapping())
    tableRreload()
  }
}
