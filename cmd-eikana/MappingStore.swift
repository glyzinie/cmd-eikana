//
//  MappingStore.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Foundation

/// 表示順がそのまま適用順になる。変更時にだけ検索用の一覧と保存データを更新する。
@MainActor
final class MappingStore {
  private let defaults: UserDefaults
  private var rows: [KeyMapping]
  private(set) var bindings: KeyBindings

  init(defaults: UserDefaults) {
    self.defaults = defaults
    // 保存済みの空配列も有効な設定。初期値に戻すのは初回だけ。
    if let saved = defaults.array(forKey: "mappings") {
      rows = Self.decode(saved, using: KeyMapping.init(dictionary:))
    } else {
      let legacy = defaults.array(forKey: "oneShotModifiers")
      if let legacy {
        rows = Self.decode(legacy, using: KeyMapping.init(legacyDictionary:))
      } else {
        rows = [
          KeyMapping(input: KeyboardShortcut(keyCode: 55), output: KeyboardShortcut(keyCode: 102)),
          KeyMapping(input: KeyboardShortcut(keyCode: 54), output: KeyboardShortcut(keyCode: 104)),
        ]
      }
      defaults.set(rows.map { $0.toDictionary() }, forKey: "mappings")
      if legacy != nil { defaults.removeObject(forKey: "oneShotModifiers") }
    }
    bindings = KeyBindings(rows)
  }

  private static func decode(
    _ values: [Any], using decodeRow: ([AnyHashable: Any]) -> KeyMapping?
  ) -> [KeyMapping] {
    values.compactMap { value in
      guard let dictionary = value as? [AnyHashable: Any] else { return nil }
      return decodeRow(dictionary)
    }
  }

  var count: Int { rows.count }

  func isEnabled(at row: Int) -> Bool {
    rows.indices.contains(row) && rows[row].enable
  }

  func shortcut(at row: Int, for field: KeyMapping.Field) -> KeyboardShortcut? {
    guard rows.indices.contains(row) else { return nil }
    let shortcut = field == .input ? rows[row].input : rows[row].output
    // 編集中の変更が確定前に適用されないよう、参照型の値はコピーして受け渡す。
    return KeyboardShortcut(keyCode: shortcut.keyCode, flags: shortcut.flags)
  }

  func setShortcut(_ shortcut: KeyboardShortcut, at row: Int, for field: KeyMapping.Field) {
    guard rows.indices.contains(row) else { return }
    let current = field == .input ? rows[row].input : rows[row].output
    guard current.keyCode != shortcut.keyCode || current.flags != shortcut.flags else { return }
    let value = KeyboardShortcut(keyCode: shortcut.keyCode, flags: shortcut.flags)
    switch field {
    case .input: rows[row].input = value
    case .output: rows[row].output = value
    }
    save()
  }

  func setEnabled(_ enabled: Bool, at row: Int) {
    guard rows.indices.contains(row), rows[row].enable != enabled else { return }
    rows[row].enable = enabled
    save()
  }

  func add() {
    rows.append(KeyMapping())
    save()
  }

  func apply(_ operation: KeyMapping.Operation, at row: Int) {
    guard rows.indices.contains(row) else { return }
    operation.apply(to: &rows, row: row)
    save()
  }

  private func save() {
    bindings = KeyBindings(rows)
    defaults.set(rows.map { $0.toDictionary() }, forKey: "mappings")
  }
}
