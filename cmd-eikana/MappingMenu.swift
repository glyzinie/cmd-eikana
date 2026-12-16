//
//  MappingMenu.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

@objc(MappingMenu)
class MappingMenu: NSPopUpButton {
  var row: Int?

  // Main.storyboard の各項目の tag。タイトルは表示のみに使う。
  enum Operation: Int {
    case top = 1
    case up = 2
    case down = 3
    case bottom = 4
    case remove = 5

    func apply(to mappings: inout [KeyMapping], row: Int) {
      guard mappings.indices.contains(row) else { return }
      let target: Int
      switch self {
      case .top: target = 0
      case .up: target = max(0, row - 1)
      case .down: target = min(mappings.count - 1, row + 1)
      case .bottom: target = mappings.count - 1
      case .remove:
        mappings.remove(at: row)
        return
      }
      let mapping = mappings.remove(at: row)
      mappings.insert(mapping, at: target)
    }
  }
}
