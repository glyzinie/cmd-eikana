//
//  KeyboardShortcut.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

/// イベント処理ではキーの値だけを扱い、編集中のショートカットを参照しない。
struct KeyStroke: Equatable {
  let keyCode: CGKeyCode
  let flags: CGEventFlags

  init(keyCode: CGKeyCode, flags: CGEventFlags = []) {
    self.keyCode = keyCode
    self.flags = flags
  }

  // 左右のキーコードは異なるが、イベントの修飾フラグは共通。
  var modifier: (flag: CGEventFlags, right: Bool)? {
    switch keyCode {
    case 54, 55: return (.maskCommand, keyCode == 54)
    case 56, 60: return (.maskShift, keyCode == 60)
    case 59, 62: return (.maskControl, keyCode == 62)
    case 58, 61: return (.maskAlternate, keyCode == 61)
    case 63: return (.maskSecondaryFn, false)
    case 57: return (.maskAlphaShift, false)
    default: return nil
    }
  }

  private static let supportedModifiers: CGEventFlags = [
    .maskCommand, .maskShift, .maskControl, .maskAlternate, .maskSecondaryFn, .maskAlphaShift,
  ]

  // 押したキー自身のフラグとデバイス固有のビットは表示・照合の対象外。
  var modifiers: CGEventFlags {
    let held = flags.intersection(Self.supportedModifiers)
    guard !held.isEmpty else { return [] }
    return held.subtracting(modifier?.flag ?? [])
  }

  func event(keyDown: Bool) -> CGEvent? {
    let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: keyDown)
    event?.flags = flags
    return event
  }
}

final class KeyboardShortcut: NSObject {
  // 設定ファイルでは通常のキーコードと同じ欄に無効化とメディアキーも保存する。
  static let disabledKeyCode: CGKeyCode = 999
  static let mediaKeyOffset: CGKeyCode = 1000

  var keyCode: CGKeyCode
  var flags: CGEventFlags

  var stroke: KeyStroke { KeyStroke(keyCode: keyCode, flags: flags) }
  var modifiers: CGEventFlags { stroke.modifiers }

  init(keyCode: CGKeyCode, flags: CGEventFlags = []) {
    self.keyCode = keyCode
    self.flags = flags
    super.init()
  }

  override convenience init() {
    self.init(keyCode: 0)
  }

  convenience init(_ stroke: KeyStroke) {
    self.init(keyCode: stroke.keyCode, flags: stroke.flags)
  }

  convenience init(_ event: CGEvent) {
    self.init(
      keyCode: CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)), flags: event.flags)
  }

  convenience init?(dictionary: [AnyHashable: Any]) {
    guard let rawCode = dictionary["keyCode"] as? Int, let code = CGKeyCode(exactly: rawCode),
      let rawFlags = dictionary["flags"] as? Int, let flags = UInt64(exactly: rawFlags)
    else { return nil }
    self.init(keyCode: code, flags: CGEventFlags(rawValue: flags))
  }

  func toDictionary() -> [AnyHashable: Any] {
    [
      "keyCode": Int(keyCode),
      "flags": Int(flags.rawValue),
    ]
  }

  func toString() -> String {
    guard let key = keyCodeDictionary[keyCode] else { return "" }
    let held = modifiers
    guard !held.isEmpty else { return key }
    var prefix = ""
    if held.contains(.maskSecondaryFn) { prefix += "(fn)" }
    if held.contains(.maskAlphaShift) { prefix += "⇪" }
    if held.contains(.maskCommand) { prefix += "⌘" }
    if held.contains(.maskShift) { prefix += "⇧" }
    if held.contains(.maskControl) { prefix += "⌃" }
    if held.contains(.maskAlternate) { prefix += "⌥" }
    return prefix + key
  }

  func isCommandDown() -> Bool { modifiers.contains(.maskCommand) }
  func isShiftDown() -> Bool { modifiers.contains(.maskShift) }
  func isControlDown() -> Bool { modifiers.contains(.maskControl) }
  func isAlternateDown() -> Bool { modifiers.contains(.maskAlternate) }
  func isSecondaryFnDown() -> Bool { modifiers.contains(.maskSecondaryFn) }
  func isCapslockDown() -> Bool { modifiers.contains(.maskAlphaShift) }

  func isCover(_ shortcut: KeyboardShortcut) -> Bool {
    modifiers.isSuperset(of: shortcut.modifiers)
  }
}

private func modifierName(_ name: String, symbol: String, right: Bool) -> String {
  let format =
    right
    ? NSLocalizedString("key.right", value: "Right %@ (%@)", comment: "Right modifier and symbol")
    : NSLocalizedString("key.left", value: "Left %@ (%@)", comment: "Left modifier and symbol")
  return String(format: format, name, symbol)
}

private let keyCodeDictionary: [CGKeyCode: String] = [
  0: "A",
  1: "S",
  2: "D",
  3: "F",
  4: "H",
  5: "G",
  6: "Z",
  7: "X",
  8: "C",
  9: "V",
  10: "DANISH_DOLLAR",
  11: "B",
  12: "Q",
  13: "W",
  14: "E",
  15: "R",
  16: "Y",
  17: "T",
  18: "1",
  19: "2",
  20: "3",
  21: "4",
  22: "6",
  23: "5",
  24: "=",
  25: "9",
  26: "7",
  27: "-",
  28: "8",
  29: "0",
  30: "]",
  31: "O",
  32: "U",
  33: "[",
  34: "I",
  35: "P",
  36: "⏎",
  37: "L",
  38: "J",
  39: "'",
  40: "K",
  41: ";",
  42: "\\",
  43: ",",
  44: "/",
  45: "N",
  46: "M",
  47: ".",
  48: "⇥",
  49: "Space",
  50: "`",
  51: "⌫",
  52: "Enter_POWERBOOK",
  53: "⎋",
  54: modifierName("Command", symbol: "⌘", right: true),
  55: modifierName("Command", symbol: "⌘", right: false),
  56: modifierName("Shift", symbol: "⇧", right: false),
  57: "Caps Lock",
  58: modifierName("Option", symbol: "⌥", right: false),
  59: modifierName("Control", symbol: "⌃", right: false),
  60: modifierName("Shift", symbol: "⇧", right: true),
  61: modifierName("Option", symbol: "⌥", right: true),
  62: modifierName("Control", symbol: "⌃", right: true),
  63: "Fn",
  64: "F17",
  65: "Keypad_Dot",
  67: "Keypad_Multiply",
  69: "Keypad_Plus",
  71: "Keypad_Clear",
  75: "Keypad_Slash",
  76: "⌤",
  78: "Keypad_Minus",
  79: "F18",
  80: "F19",
  81: "Keypad_Equal",
  82: "Keypad_0",
  83: "Keypad_1",
  84: "Keypad_2",
  85: "Keypad_3",
  86: "Keypad_4",
  87: "Keypad_5",
  88: "Keypad_6",
  89: "Keypad_7",
  90: "F20",
  91: "Keypad_8",
  92: "Keypad_9",
  93: "¥",
  94: "_",
  95: "Keypad_Comma",
  96: "F5",
  97: "F6",
  98: "F7",
  99: "F3",
  100: "F8",
  101: "F9",
  102: NSLocalizedString("key.eisu", value: "英数", comment: "Japanese Eisu key"),
  103: "F11",
  104: NSLocalizedString("key.kana", value: "かな", comment: "Japanese Kana key"),
  105: "F13",
  106: "F16",
  107: "F14",
  109: "F10",
  110: "App",
  111: "F12",
  113: "F15",
  114: "Help",
  115: "Home",  // "↖",
  116: "PgUp",
  117: "⌦",
  118: "F4",
  119: "End",  // "↘",
  120: "F2",
  121: "PgDn",
  122: "F1",
  123: "←",
  124: "→",
  125: "↓",
  126: "↑",
  127: "PC_POWER",
  128: "GERMAN_PC_LESS_THAN",
  130: "DASHBOARD",
  131: "Launchpad",
  144: "BRIGHTNESS_UP",
  145: "BRIGHTNESS_DOWN",
  160: "Expose_All",

  KeyboardShortcut.disabledKeyCode: NSLocalizedString(
    "key.disable", value: "Disable", comment: "Suppress a key"),
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_SOUND_UP): "Sound_up",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_SOUND_DOWN): "Sound_down",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_BRIGHTNESS_UP): "Brightness_up",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_BRIGHTNESS_DOWN): "Brightness_down",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_CAPS_LOCK): "CapsLock",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_HELP): "HELP",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_POWER_KEY): "PowerKey",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_MUTE): "mute",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_NUM_LOCK): "NUM_LOCK",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_CONTRAST_UP): "CONTRAST_UP",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_CONTRAST_DOWN): "CONTRAST_DOWN",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_LAUNCH_PANEL): "LAUNCH_PANEL",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_EJECT): "EJECT",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_VIDMIRROR): "VIDMIRROR",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_PLAY): "Play",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_NEXT): "NEXT",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_PREVIOUS): "PREVIOUS",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_FAST): "Fast",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_REWIND): "Rewind",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_ILLUMINATION_UP): "Illumination_up",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_ILLUMINATION_DOWN): "Illumination_down",
  KeyboardShortcut.mediaKeyOffset + UInt16(NX_KEYTYPE_ILLUMINATION_TOGGLE): "ILLUMINATION_TOGGLE",
]
