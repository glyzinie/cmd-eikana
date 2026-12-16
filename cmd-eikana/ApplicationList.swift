//
//  ApplicationList.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Foundation

/// 除外したアプリだけを保存する。最近使ったアプリは起動中の候補として扱う。
@MainActor
final class ApplicationList {
  private let defaults: UserDefaults
  private var excluded: [AppData] = []
  private var excludedIDs: Set<String> = []
  private var recent: [AppData] = []

  // 除外の照合はアプリの切り替え時と設定の変更時だけ行う。
  var activeBundleID: String? {
    didSet { isActiveAppExcluded = isExcluded(activeBundleID) }
  }
  private(set) var isActiveAppExcluded = false

  init(defaults: UserDefaults) {
    self.defaults = defaults
    for value in defaults.array(forKey: "exclusionApps") ?? [] {
      guard let dictionary = value as? [AnyHashable: Any],
        let app = AppData(dictionary: dictionary), excludedIDs.insert(app.id).inserted
      else { continue }
      excluded.append(app)
    }
  }

  func isExcluded(_ id: String?) -> Bool {
    guard let id else { return false }
    return excludedIDs.contains(id)
  }

  func remember(id: String, name: String) {
    guard !isExcluded(id) else { return }
    if let index = recent.firstIndex(where: { $0.id == id }) {
      recent[index].name = name
      if index == 0 { return }
      addRecent(recent.remove(at: index))
    } else {
      addRecent(AppData(name: name, id: id))
    }
  }

  private func addRecent(_ app: AppData) {
    recent.insert(app, at: 0)
    if recent.count > 10 { recent.removeLast() }
  }

  var count: Int { excluded.count + recent.count }

  func item(at row: Int) -> (name: String, id: String, isExcluded: Bool)? {
    guard (0..<count).contains(row) else { return nil }
    let isExcluded = row < excluded.count
    let app = isExcluded ? excluded[row] : recent[row - excluded.count]
    return (app.name, app.id, isExcluded)
  }

  func setExcluded(_ value: Bool, at row: Int) {
    guard let item = item(at: row), value != item.isExcluded else { return }
    if value {
      excluded.append(recent.remove(at: row - excluded.count))
      excludedIDs.insert(item.id)
    } else {
      excludedIDs.remove(item.id)
      addRecent(excluded.remove(at: row))
    }
    if activeBundleID == item.id { isActiveAppExcluded = value }
    persist()
  }

  private func persist() {
    defaults.set(excluded.map { $0.toDictionary() }, forKey: "exclusionApps")
  }
}
