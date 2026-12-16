//
//  AppData.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

class AppData: NSObject {
  var name: String
  var id: String

  init(name: String, id: String) {
    self.name = name
    self.id = id

    super.init()
  }

  override convenience init() {
    self.init(name: "", id: "")
  }

  convenience init?(dictionary: [AnyHashable: Any]) {
    guard let name = dictionary["name"] as? String, let id = dictionary["id"] as? String else {
      return nil
    }
    self.init(name: name, id: id)
  }

  func toDictionary() -> [AnyHashable: Any] {
    return [
      "name": self.name,
      "id": self.id,
    ]
  }
}
