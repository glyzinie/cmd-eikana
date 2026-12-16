import CoreGraphics
import Foundation
import Testing

@testable import cmd_eikana

struct KeyBindingsTests {
  private func rule(_ input: CGKeyCode, _ output: CGKeyCode, enabled: Bool = true) -> KeyMapping {
    KeyMapping(
      input: createShortcut(keyCode: input), output: createShortcut(keyCode: output),
      enable: enabled)
  }

  @Test func enabledMappingIsApplied() {
    let bindings = KeyBindings([rule(55, 102)])
    let action = bindings.action(for: createShortcut(keyCode: 55))
    #expect(action.output(flags: [])?.keyCode == 102)
  }

  @Test func disabledMappingIsSkipped() {
    let bindings = KeyBindings([rule(55, 102, enabled: false)])
    #expect(bindings.action(for: createShortcut(keyCode: 55)) == .passThrough)
  }

  @Test func mixedMappingsAreFilteredByKeyAndEnabledState() {
    let bindings = KeyBindings([rule(55, 102), rule(54, 104, enabled: false), rule(56, 103)])
    #expect(bindings.action(for: createShortcut(keyCode: 55)).output(flags: [])?.keyCode == 102)
    #expect(bindings.action(for: createShortcut(keyCode: 54)) == .passThrough)
    #expect(bindings.action(for: createShortcut(keyCode: 56)).output(flags: [])?.keyCode == 103)
  }

  @Test func emptyListPassesThrough() {
    #expect(KeyBindings([]).action(for: createShortcut(keyCode: 55)) == .passThrough)
  }

  @Test func sameKeyUsesFirstMatchingEnabledRuleInTableOrder() {
    let modified = rule(8, 9)
    modified.input.flags = .maskShift
    let bindings = KeyBindings([rule(8, 1, enabled: false), modified, rule(8, 10)])
    let shifted = KeyboardShortcut(keyCode: 8, flags: [.maskShift, .maskCommand])
    let first = bindings.action(for: shifted).output(flags: shifted.flags)
    #expect(first?.keyCode == 9)
    #expect(first?.flags == .maskCommand)
    #expect(bindings.action(for: createShortcut(keyCode: 8)).output(flags: [])?.keyCode == 10)
  }
}

struct KeyRemapperTests {
  private func commandBindings(output: CGKeyCode) -> KeyBindings {
    KeyBindings([
      KeyMapping(input: createShortcut(keyCode: 55), output: createShortcut(keyCode: output))
    ])
  }

  @Test func modifierTapUsesTheBindingFromKeyDownEvenAfterAnEdit() {
    var remapper = KeyRemapper()
    let command = KeyboardShortcut(keyCode: 55, flags: [.maskCommand, .maskAlphaShift])
    let release = KeyboardShortcut(keyCode: 55, flags: .maskAlphaShift)
    let before = commandBindings(output: 102)
    let after = commandBindings(output: 104)
    let down = remapper.handle(command, phase: .flagsChanged, mode: .normal, bindings: before)
    let up = remapper.handle(release, phase: .flagsChanged, mode: .normal, bindings: after)
    #expect(down == .passThrough)
    #expect(up.output(flags: release.flags)?.keyCode == 102)
    #expect(up.output(flags: release.flags)?.flags == .maskAlphaShift)
  }

  @Test func mouseActivityCancelsOnlyThePendingTap() {
    var remapper = KeyRemapper()
    let bindings = commandBindings(output: 102)
    let down = KeyboardShortcut(keyCode: 55, flags: .maskCommand)
    let up = KeyboardShortcut(keyCode: 55)
    _ = remapper.handle(down, phase: .flagsChanged, mode: .normal, bindings: bindings)
    remapper.cancelTap()
    let cancelled = remapper.handle(up, phase: .flagsChanged, mode: .normal, bindings: bindings)
    #expect(cancelled == .passThrough)
    _ = remapper.handle(down, phase: .flagsChanged, mode: .normal, bindings: bindings)
    let next = remapper.handle(up, phase: .flagsChanged, mode: .normal, bindings: bindings)
    #expect(next.output(flags: [])?.keyCode == 102)
  }

  @Test func compiledRulesDoNotChangeWhenTheOriginalMappingIsEdited() {
    let mapping = KeyMapping(input: createShortcut(keyCode: 8), output: createShortcut(keyCode: 9))
    let bindings = KeyBindings([mapping])
    mapping.input.flags = .maskShift
    mapping.output.keyCode = 10
    let action = bindings.action(for: createShortcut(keyCode: 8))
    #expect(action == .remap(9, removing: [], adding: []))
  }

  @Test func changingModesNeverReinterpretsARepeatOrRelease() {
    var remapper = KeyRemapper()
    let input = createShortcut(keyCode: 8)
    let bindings = KeyBindings([KeyMapping(input: input, output: createShortcut(keyCode: 9))])
    let first = remapper.handle(input, phase: .down, mode: .normal, bindings: bindings)
    let repeated = remapper.handle(input, phase: .repeated, mode: .recording, bindings: bindings)
    let up = remapper.handle(input, phase: .up, mode: .excluded, bindings: bindings)
    #expect(first == .remap(9, removing: [], adding: []))
    #expect(repeated == first)
    #expect(up == first)
    let orphan = remapper.handle(input, phase: .repeated, mode: .normal, bindings: bindings)
    #expect(orphan == .passThrough)
  }
}
