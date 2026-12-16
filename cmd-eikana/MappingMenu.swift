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
  typealias Operation = KeyMapping.Operation

  var selectedOperation: Operation? {
    selectedItem.flatMap { Operation(rawValue: $0.tag) }
  }
}
