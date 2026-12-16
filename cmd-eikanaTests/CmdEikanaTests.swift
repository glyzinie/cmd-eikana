//
//  CmdEikanaTests.swift
//  cmd-eikanaTests
//
//  Created by Satoshi MATSUMOTO on 2025/12/05.
//  Copyright © 2025 eikana. All rights reserved.
//

import CoreGraphics
import Foundation
import ServiceManagement
import Testing

@testable import cmd_eikana

struct CmdEikanaTests {
  @Test func rejectOutOfRangeKeysWithoutLosingOtherMappings() {
    let valid = KeyMapping(input: createShortcut(keyCode: 55), output: createShortcut(keyCode: 102))
    for code in [-1, 65536, Int.max] {
      let invalid = createShortcutDictionary(keyCode: code)
      #expect(KeyboardShortcut(dictionary: invalid) == nil)
      let legacy: [AnyHashable: Any] = ["input": code, "output": valid.output.toDictionary()]
      #expect(KeyMapping(legacyDictionary: legacy) == nil)
    }
    #expect(KeyboardShortcut(dictionary: createShortcutDictionary(flags: -1)) == nil)
    var invalid = valid.toDictionary()
    invalid["output"] = createShortcutDictionary(flags: -1)
    let decoded = [invalid, valid.toDictionary()].compactMap { KeyMapping(dictionary: $0) }
    #expect(decoded.count == 1)
    #expect(decoded.first?.input.keyCode == 55)
  }

  @Test func legacyMappingRetainsValidShortcut() throws {
    let original: [AnyHashable: Any] = [
      "input": 54, "output": createShortcutDictionary(keyCode: 104),
    ]
    let mapping = try #require(KeyMapping(legacyDictionary: original))
    #expect(mapping.input.keyCode == 54)
    #expect(mapping.output.keyCode == 104)
    #expect(mapping.enable)
  }

  @MainActor
  @Test func mappingMenuTagsWorkWithoutLocalizedTitles() throws {
    let expected: [[CGKeyCode]] = [
      [2, 0, 1, 3, 4], [0, 2, 1, 3, 4], [0, 1, 3, 2, 4],
      [0, 1, 3, 4, 2], [0, 1, 3, 4],
    ]
    for (offset, order) in expected.enumerated() {
      let action = try #require(MappingMenu.Operation(rawValue: offset + 1))
      var mappings = (0...4).map {
        KeyMapping(input: createShortcut(keyCode: CGKeyCode($0)), output: createShortcut())
      }
      action.apply(to: &mappings, row: 2)
      #expect(mappings.map(\.input.keyCode) == order)
    }
    #expect(MappingMenu.Operation(rawValue: 0) == nil)
  }
}

@MainActor
struct LoginItemTests {
  private func withDefaults(_ run: (UserDefaults) -> Void) {
    let name = "net.cmd-eikanaTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    run(defaults)
  }

  @Test func failedAutoRegistrationDoesNotSaveEnabled() {
    withDefaults { defaults in
      var attempts = 0
      let item = LoginItem(
        defaults: defaults, readStatus: { .notRegistered },
        register: {
          attempts += 1
          throw CocoaError(.fileNoSuchFile)
        }, unregister: {})
      item.configureAtLaunch(currentVersion: "1")
      #expect(attempts == 1)
      #expect(item.lastError != nil)
      #expect(!defaults.bool(forKey: "lunchAtStartup"))
    }
  }

  @Test func approvalAndExternalChangesFollowSystemState() {
    withDefaults { defaults in
      var state = SMAppService.Status.notRegistered
      let item = LoginItem(
        defaults: defaults, readStatus: { state },
        register: { state = .requiresApproval }, unregister: { state = .notRegistered })
      let pending = item.setEnabled(true)
      #expect(pending == .requiresApproval)
      #expect(!defaults.bool(forKey: "lunchAtStartup"))
      state = .enabled
      item.refresh()
      #expect(defaults.bool(forKey: "lunchAtStartup"))
      item.setEnabled(false)
      #expect(state == .notRegistered)
      #expect(!defaults.bool(forKey: "lunchAtStartup"))
    }
  }

  @Test func failedUnregisterKeepsEnabledState() {
    withDefaults { defaults in
      let item = LoginItem(
        defaults: defaults, readStatus: { .enabled }, register: {},
        unregister: { throw CocoaError(.fileWriteNoPermission) })
      item.setEnabled(false)
      #expect(defaults.bool(forKey: "lunchAtStartup"))
      #expect(item.lastError != nil)
    }
  }
}
