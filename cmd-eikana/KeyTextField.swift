//
//  KeyTextField.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

/// 設定ウインドウごとに編集中の欄を追跡する。破棄されたセルは保持しない。
@MainActor
final class ShortcutRecorder {
  private weak var activeField: KeyTextField?

  var isRecording: Bool { activeField != nil }

  func begin(_ field: KeyTextField) {
    activeField = field
  }

  func end(_ field: KeyTextField) {
    if activeField === field { activeField = nil }
  }

  func record(_ shortcut: KeyboardShortcut, inputOnly: Bool) {
    guard let activeField, !inputOnly || activeField.field == .input else { return }
    activeField.capture(shortcut)
  }

  func finish() {
    guard let activeField else { return }
    activeField.window?.makeFirstResponder(nil)
    end(activeField)
  }
}

@objc(KeyTextField)
class KeyTextField: NSComboBox {
  weak var recorder: ShortcutRecorder?
  var field: KeyMapping.Field = .input
  var onCommit: ((KeyTextField, KeyboardShortcut) -> Void)?
  private(set) var shortcut: KeyboardShortcut?

  func capture(_ value: KeyboardShortcut) {
    shortcut = value
    stringValue = value.toString()
    toolTip = stringValue
  }

  // 無効な割り当てもそのまま編集できるよう、文字色だけを変える。
  func showMappingEnabled(_ enabled: Bool) {
    textColor = enabled ? .labelColor : .secondaryLabelColor
  }

  override func becomeFirstResponder() -> Bool {
    let became = super.becomeFirstResponder()
    if became { recorder?.begin(self) }
    return became
  }

  override func textDidEndEditing(_ obj: Notification) {
    super.textDidEndEditing(obj)
    recorder?.end(self)
    guard let value = Self.preset(named: stringValue) ?? shortcut else {
      stringValue = ""
      return
    }
    capture(value)
    onCommit?(self, value)
  }

  private static func preset(named name: String) -> KeyboardShortcut? {
    switch name {
    case "英数", "Eisuu":
      return KeyboardShortcut(keyCode: 102)
    case "かな", "Kana":
      return KeyboardShortcut(keyCode: 104)
    case "⇧かな", "Shift-Kana":
      return KeyboardShortcut(keyCode: 104, flags: .maskShift)
    case "前の入力ソースを選択", "select the previous input source",
      "Select the previous input source":
      return systemShortcut("60")
    case "入力メニューの次のソースを選択", "select next source in input menu",
      "Select next source in input menu":
      return systemShortcut("61")
    case "Disable", "無効":
      return KeyboardShortcut(keyCode: KeyboardShortcut.disabledKeyCode)
    default:
      return nil
    }
  }

  private static func systemShortcut(_ id: String) -> KeyboardShortcut? {
    let defaults = UserDefaults(suiteName: "com.apple.symbolichotkeys.plist")
    guard let shortcuts = defaults?.dictionary(forKey: "AppleSymbolicHotKeys"),
      let entry = shortcuts[id] as? [String: Any],
      let value = entry["value"] as? [String: Any],
      let parameters = value["parameters"] as? [Int], parameters.count >= 3,
      let code = CGKeyCode(exactly: parameters[1]), let flags = UInt64(exactly: parameters[2])
    else { return nil }
    return KeyboardShortcut(keyCode: code, flags: CGEventFlags(rawValue: flags))
  }
}
