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

@MainActor var activeKeyTextField: KeyTextField?

@objc(KeyTextField)
class KeyTextField: NSComboBox {
  /// Custom delegate with other methods than NSTextFieldDelegate.
  var shortcut: KeyboardShortcut?
  var saveAddress: (row: Int, id: String)?
  var isAllowModifierOnly = true

  func capture(_ value: KeyboardShortcut) {
    shortcut = value
    stringValue = value.toString()
  }

  override func becomeFirstResponder() -> Bool {
    let became = super.becomeFirstResponder()
    if became {
      activeKeyTextField = self
    }
    return became
  }

  override func textDidEndEditing(_ obj: Notification) {
    super.textDidEndEditing(obj)

    switch self.stringValue {
    case "英数", "Eisuu":
      shortcut = KeyboardShortcut(keyCode: 102)
    case "かな", "Kana":
      shortcut = KeyboardShortcut(keyCode: 104)
    case "⇧かな", "Shift-Kana":
      shortcut = KeyboardShortcut(keyCode: 104, flags: CGEventFlags.maskShift)
    case "前の入力ソースを選択", "select the previous input source",
      "Select the previous input source":
      if let symbolichotkeys = UserDefaults(suiteName: "com.apple.symbolichotkeys.plist")?.object(
        forKey: "AppleSymbolicHotKeys") as? NSDictionary,
        let parameters = symbolichotkeys.value(forKeyPath: "60.value.parameters") as? [Int],
        parameters.count >= 3, let code = CGKeyCode(exactly: parameters[1]),
        let flags = UInt64(exactly: parameters[2])
      {
        shortcut = KeyboardShortcut(keyCode: code, flags: CGEventFlags(rawValue: flags))
      }
    case "入力メニューの次のソースを選択", "select next source in input menu",
      "Select next source in input menu":
      if let symbolichotkeys = UserDefaults(suiteName: "com.apple.symbolichotkeys.plist")?.object(
        forKey: "AppleSymbolicHotKeys") as? NSDictionary,
        let parameters = symbolichotkeys.value(forKeyPath: "61.value.parameters") as? [Int],
        parameters.count >= 3, let code = CGKeyCode(exactly: parameters[1]),
        let flags = UInt64(exactly: parameters[2])
      {
        shortcut = KeyboardShortcut(keyCode: code, flags: CGEventFlags(rawValue: flags))
      }
    case "Disable", "無効":
      shortcut = KeyboardShortcut(keyCode: CGKeyCode(999))
    default:
      break
    }

    if let shortcut = shortcut {
      self.stringValue = shortcut.toString()

      if let saveAddress = saveAddress {
        if saveAddress.id == "input" {
          keyMappingList[saveAddress.row].input = shortcut
        } else {
          keyMappingList[saveAddress.row].output = shortcut
        }
        keyMappingListToShortcutList()
      }
    } else {
      self.stringValue = ""
    }

    saveKeyMappings()

    if activeKeyTextField == self {
      activeKeyTextField = nil
    }
  }
  func blur() {
    self.window?.makeFirstResponder(nil)
    activeKeyTextField = nil
  }
}
