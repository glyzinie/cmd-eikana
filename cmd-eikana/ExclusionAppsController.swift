//
//  ExclusionAppsController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

@objc(ExclusionAppsController)
class ExclusionAppsController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
  @IBOutlet weak var tableView: NSTableView!

  var applications: ApplicationList? {
    didSet { tableView?.reloadData() }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    NotificationCenter.default.addObserver(
      self, selector: #selector(reloadApplications(_:)),
      name: NSApplication.didBecomeActiveNotification, object: nil)
  }

  func numberOfRows(in tableView: NSTableView) -> Int {
    applications?.count ?? 0
  }

  func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int)
    -> Any?
  {
    guard let item = applications?.item(at: row) else { return nil }
    switch tableColumn?.identifier.rawValue {
    case "checkbox": return item.isExcluded
    case "appName": return item.name
    case "appId": return item.id
    default: return nil
    }
  }

  func tableView(
    _ tableView: NSTableView, setObjectValue object: Any?, for tableColumn: NSTableColumn?, row: Int
  ) {
    guard tableColumn?.identifier.rawValue == "checkbox", let value = object as? NSNumber else {
      return
    }
    applications?.setExcluded(value.boolValue, at: row)
    tableView.reloadData()
  }

  @objc private func reloadApplications(_ notification: Notification) {
    tableView.reloadData()
  }
}
