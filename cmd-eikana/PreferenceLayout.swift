//
//  PreferenceLayout.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa

/// 設定の各タブで余白・見出し・一覧の配置を揃える。
@MainActor
enum PreferenceLayout {
  private static let inset: CGFloat = 24

  /// 標準のタブを本文と同じ幅に揃える。
  static func configureTabs(_ tabs: NSTabViewController) -> NSSegmentedControl? {
    tabs.tabStyle = .segmentedControlOnTop
    guard
      let bar = tabs.view.subviews.first(where: { $0 is NSSegmentedControl })
        as? NSSegmentedControl, bar.segmentCount == tabs.tabViewItems.count
    else { return nil }
    bar.role = .tabs
    bar.controlSize = .large
    bar.segmentDistribution = .fillEqually
    bar.widthAnchor.constraint(equalTo: tabs.view.widthAnchor, constant: -2 * inset).isActive = true
    return bar
  }

  static func heading(_ title: String) -> NSTextField {
    let label = NSTextField(labelWithString: title)
    label.font = .systemFont(ofSize: 17, weight: .semibold)
    return label
  }

  static func note(_ text: String) -> NSTextField {
    let label = NSTextField(wrappingLabelWithString: text)
    styleNote(label)
    return label
  }

  static func styleNote(_ label: NSTextField) {
    label.font = .systemFont(ofSize: 12)
    label.textColor = .secondaryLabelColor
    label.cell?.isScrollable = false
    label.cell?.wraps = true
    label.lineBreakMode = .byWordWrapping
  }

  static func stack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = spacing
    stack.distribution = .fill
    for view in views {
      view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }
    return stack
  }

  static func install(_ stack: NSStackView, in page: NSView, fillHeight: Bool) {
    stack.translatesAutoresizingMaskIntoConstraints = false
    page.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: inset),
      stack.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -inset),
      stack.topAnchor.constraint(equalTo: page.topAnchor, constant: 18),
      fillHeight
        ? stack.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -20)
        : stack.bottomAnchor.constraint(lessThanOrEqualTo: page.bottomAnchor, constant: -20),
    ])
  }

  static func group(_ child: NSView, padding: CGFloat) -> NSBox {
    let box = NSBox()
    box.boxType = .custom
    box.titlePosition = .noTitle
    box.borderColor = .separatorColor
    box.borderWidth = 1
    box.cornerRadius = 10
    box.fillColor = .controlBackgroundColor
    box.contentViewMargins = .zero
    child.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(child)
    NSLayoutConstraint.activate([
      child.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: padding),
      child.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -padding),
      child.topAnchor.constraint(equalTo: box.topAnchor, constant: padding),
      child.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -padding),
    ])
    return box
  }

  static func installTable(
    _ table: NSTableView, in page: NSView, title: String, detail: NSTextField,
    emptyLabel: NSTextField, rowHeight: CGFloat, fixedColumns: Set<String>, footer: NSView? = nil
  ) {
    guard let scroll = table.enclosingScrollView else { return }
    scroll.hasHorizontalScroller = false
    scroll.borderType = .noBorder
    scroll.wantsLayer = true
    scroll.layer?.cornerRadius = 9
    scroll.layer?.masksToBounds = true
    table.style = .fullWidth
    table.rowSizeStyle = .custom
    table.rowHeight = rowHeight
    // テキストセルと編集用ビューの高さが違っても、行全体の高さを揃える。
    table.intercellSpacing = NSSize(width: 4, height: 38 - rowHeight)
    table.usesAlternatingRowBackgroundColors = false
    table.gridColor = .separatorColor
    table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
    for column in table.tableColumns {
      let fixed = fixedColumns.contains(column.identifier.rawValue)
      column.maxWidth = .greatestFiniteMagnitude
      column.minWidth = fixed ? 64 : 120
      column.width = fixed ? 64 : 160
      column.resizingMask = fixed ? [] : column.resizingMask.union(.autoresizingMask)
      column.headerCell.alignment = .center
    }
    table.sizeToFit()

    let heading = heading(title)
    let list = group(scroll, padding: 1)
    list.setContentHuggingPriority(.defaultLow, for: .vertical)
    emptyLabel.translatesAutoresizingMaskIntoConstraints = false
    list.addSubview(emptyLabel)
    NSLayoutConstraint.activate([
      emptyLabel.centerXAnchor.constraint(equalTo: list.centerXAnchor),
      emptyLabel.centerYAnchor.constraint(
        equalTo: list.centerYAnchor, constant: (table.headerView?.frame.height ?? 0) / 2),
      emptyLabel.widthAnchor.constraint(lessThanOrEqualTo: list.widthAnchor, constant: -2 * inset),
    ])
    updateEmptyState(of: table, label: emptyLabel)
    var sections: [NSView] = [heading, detail, list]
    if let footer { sections.append(footer) }
    let content = stack(sections, spacing: 14)
    content.setCustomSpacing(5, after: heading)
    install(content, in: page, fillHeight: true)
  }

  static func updateEmptyState(of table: NSTableView, label: NSTextField) {
    let hasRows = table.numberOfRows > 0
    label.isHidden = hasRows
    table.gridStyleMask = hasRows ? .solidHorizontalGridLineMask : []
  }
}
