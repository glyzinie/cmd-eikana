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
  @IBOutlet weak var detailLabel: NSTextField!

  private let emptyLabel = PreferenceLayout.note(
    NSLocalizedString("exclusions.empty", comment: "No recent apps"))

  var applications: ApplicationList? {
    didSet { reloadApplications() }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    configureLayout()
    NotificationCenter.default.addObserver(
      self, selector: #selector(applicationDidBecomeActive(_:)),
      name: NSApplication.didBecomeActiveNotification, object: nil)
  }

  override func viewWillAppear() {
    super.viewWillAppear()
    reloadApplications()
  }

  private func configureLayout() {
    guard let tableView, let detailLabel else { return }
    PreferenceLayout.styleNote(detailLabel)
    tableView.tableColumn(withIdentifier: .init("checkbox"))?.title =
      NSLocalizedString("exclusions.exclude", comment: "Exclude checkbox column")
    PreferenceLayout.installTable(
      tableView, in: view,
      title: NSLocalizedString("exclusions.title", comment: "Excluded apps heading"),
      detail: detailLabel, emptyLabel: emptyLabel, rowHeight: 18, fixedColumns: ["checkbox"])
    for column in tableView.tableColumns {
      guard let cell = column.dataCell as? NSTextFieldCell else { continue }
      column.headerCell.alignment = .left
      if column.identifier.rawValue == "appId" {
        cell.textColor = .secondaryLabelColor
        cell.font = .systemFont(ofSize: 12)
        cell.lineBreakMode = .byTruncatingMiddle
      }
    }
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
    reloadApplications()
  }

  @objc private func applicationDidBecomeActive(_ notification: Notification) {
    guard view.window?.isVisible == true else { return }
    reloadApplications()
  }

  private func reloadApplications() {
    guard let tableView else { return }
    tableView.reloadData()
    PreferenceLayout.updateEmptyState(of: tableView, label: emptyLabel)
  }
}
