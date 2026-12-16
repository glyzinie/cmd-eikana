//
//  KeyMapping.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

class KeyMapping: NSObject {
  var input: KeyboardShortcut
  var output: KeyboardShortcut
  var enable: Bool

  init(input: KeyboardShortcut, output: KeyboardShortcut, enable: Bool = true) {
    self.input = input
    self.output = output
    self.enable = enable

    super.init()
  }

  override convenience init() {
    self.init(input: KeyboardShortcut(), output: KeyboardShortcut())
  }

  convenience init?(dictionary: [AnyHashable: Any]) {
    guard let inputData = dictionary["input"] as? [AnyHashable: Any],
      let input = KeyboardShortcut(dictionary: inputData),
      let outputData = dictionary["output"] as? [AnyHashable: Any],
      let output = KeyboardShortcut(dictionary: outputData),
      let enable = dictionary["enable"] as? Bool
    else { return nil }
    self.init(input: input, output: output, enable: enable)
  }

  convenience init?(legacyDictionary: [AnyHashable: Any]) {
    guard let rawCode = legacyDictionary["input"] as? Int, let code = CGKeyCode(exactly: rawCode),
      let dictionary = legacyDictionary["output"] as? [AnyHashable: Any],
      let output = KeyboardShortcut(dictionary: dictionary)
    else { return nil }
    self.init(input: KeyboardShortcut(keyCode: code), output: output)
  }

  func toDictionary() -> [AnyHashable: Any] {
    return [
      "input": input.toDictionary(),
      "output": output.toDictionary(),
      "enable": enable,
    ]
  }

  enum Field: String {
    case input, output
  }

  subscript(field: Field) -> KeyboardShortcut {
    get { field == .input ? input : output }
    set {
      switch field {
      case .input: input = newValue
      case .output: output = newValue
      }
    }
  }

  enum RowChange: Equatable {
    case move(to: Int)
    case remove
  }

  // Main.storyboard の各項目の tag。タイトルは表示のみに使う。
  enum Operation: Int {
    case top = 1
    case up = 2
    case down = 3
    case bottom = 4
    case remove = 5

    /// 確定した変更だけをテーブルに反映できるよう、実際の移動先を返す。
    @discardableResult
    func apply(to mappings: inout [KeyMapping], row: Int) -> RowChange? {
      guard mappings.indices.contains(row) else { return nil }
      let target: Int
      switch self {
      case .top: target = 0
      case .up: target = max(0, row - 1)
      case .down: target = min(mappings.count - 1, row + 1)
      case .bottom: target = mappings.count - 1
      case .remove:
        mappings.remove(at: row)
        return .remove
      }
      guard target != row else { return nil }
      if abs(target - row) == 1 {
        mappings.swapAt(row, target)
      } else {
        let mapping = mappings.remove(at: row)
        mappings.insert(mapping, at: target)
      }
      return .move(to: target)
    }
  }
}
