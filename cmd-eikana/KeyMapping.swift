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

  override init() {
    input = KeyboardShortcut()
    output = KeyboardShortcut()
    self.enable = true
    super.init()
  }

  init?(dictionary: [AnyHashable: Any]) {
    if let inputKeyDic = dictionary["input"] as? [AnyHashable: Any],
      let inputKey = KeyboardShortcut(dictionary: inputKeyDic),
      let outputKeyDic = dictionary["output"] as? [AnyHashable: Any],
      let outputKey = KeyboardShortcut(dictionary: outputKeyDic),
      let enable = dictionary["enable"] as? Bool
    {

      self.input = inputKey
      self.output = outputKey
      self.enable = enable

      super.init()
    } else {
      return nil
    }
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
}
