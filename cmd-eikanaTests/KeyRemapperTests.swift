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
    let action = bindings.action(for: KeyStroke(keyCode: 55))
    #expect(action.output(flags: [])?.keyCode == 102)
  }

  @Test func disabledMappingIsSkipped() {
    let bindings = KeyBindings([rule(55, 102, enabled: false)])
    #expect(bindings.action(for: KeyStroke(keyCode: 55)) == .passThrough)
  }

  @Test func mixedMappingsAreFilteredByKeyAndEnabledState() {
    let bindings = KeyBindings([rule(55, 102), rule(54, 104, enabled: false), rule(56, 103)])
    #expect(bindings.action(for: KeyStroke(keyCode: 55)).output(flags: [])?.keyCode == 102)
    #expect(bindings.action(for: KeyStroke(keyCode: 54)) == .passThrough)
    #expect(bindings.action(for: KeyStroke(keyCode: 56)).output(flags: [])?.keyCode == 103)
  }

  @Test func emptyListPassesThrough() {
    #expect(KeyBindings([]).action(for: KeyStroke(keyCode: 55)) == .passThrough)
  }

  @Test func sameKeyUsesFirstMatchingEnabledRuleInTableOrder() {
    let modified = rule(8, 9)
    modified.input.flags = .maskShift
    let bindings = KeyBindings([rule(8, 1, enabled: false), modified, rule(8, 10)])
    let shifted = KeyStroke(keyCode: 8, flags: [.maskShift, .maskCommand])
    let first = bindings.action(for: shifted).output(flags: shifted.flags)
    #expect(first?.keyCode == 9)
    #expect(first?.flags == .maskCommand)
    #expect(bindings.action(for: KeyStroke(keyCode: 8)).output(flags: [])?.keyCode == 10)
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
    let command = KeyStroke(keyCode: 55, flags: [.maskCommand, .maskAlphaShift])
    let release = KeyStroke(keyCode: 55, flags: .maskAlphaShift)
    let before = commandBindings(output: 102)
    let after = commandBindings(output: 104)
    let down = remapper.handle(command, phase: .flagsChanged, mode: .normal, bindings: before)
    let up = remapper.handle(release, phase: .flagsChanged, mode: .normal, bindings: after)
    #expect(down == .passThrough)
    #expect(up.output(flags: release.flags)?.keyCode == 102)
    #expect(up.output(flags: release.flags)?.flags == .maskAlphaShift)
  }

  @Test func cancellationDiscardsOnlyThePendingTap() {
    var remapper = KeyRemapper()
    let bindings = commandBindings(output: 102)
    let down = KeyStroke(keyCode: 55, flags: .maskCommand)
    let up = KeyStroke(keyCode: 55)
    _ = remapper.handle(down, phase: .flagsChanged, mode: .normal, bindings: bindings)
    remapper.cancelTap()
    let cancelled = remapper.handle(up, phase: .flagsChanged, mode: .normal, bindings: bindings)
    #expect(cancelled == .passThrough)
    _ = remapper.handle(down, phase: .flagsChanged, mode: .normal, bindings: bindings)
    let next = remapper.handle(up, phase: .flagsChanged, mode: .normal, bindings: bindings)
    #expect(next.output(flags: [])?.keyCode == 102)
  }

  @Test func overlappingSidesOfEveryModifierCancelBothTapsButAllowTheNextTap() {
    let pairs: [(CGKeyCode, CGKeyCode, CGEventFlags)] = [
      (55, 54, .maskCommand), (56, 60, .maskShift), (59, 62, .maskControl),
      (58, 61, .maskAlternate),
    ]
    for (left, right, flag) in pairs {
      let bindings = KeyBindings(
        [left, right].map {
          KeyMapping(input: createShortcut(keyCode: $0), output: createShortcut())
        })
      for (first, second) in [(left, right), (right, left)] {
        var remapper = KeyRemapper()
        func change(_ key: CGKeyCode, _ held: CGEventFlags) -> KeyRemapper.Action {
          remapper.handle(
            KeyStroke(keyCode: key, flags: held), phase: .flagsChanged, mode: .normal,
            bindings: bindings)
        }
        #expect(change(first, flag) == .passThrough)
        #expect(change(second, flag) == .passThrough)
        #expect(change(first, flag) == .passThrough)
        #expect(change(second, []) == .passThrough)
        #expect(change(second, flag) == .passThrough)
        #expect(change(second, []).output(flags: [])?.keyCode == 0)
      }
    }
  }

  @Test func compiledRulesDoNotChangeWhenTheOriginalMappingIsEdited() {
    let mapping = KeyMapping(input: createShortcut(keyCode: 8), output: createShortcut(keyCode: 9))
    let bindings = KeyBindings([mapping])
    mapping.input.flags = .maskShift
    mapping.output.keyCode = 10
    let action = bindings.action(for: KeyStroke(keyCode: 8))
    #expect(action == .remap(9, removing: [], adding: []))
  }

  @Test func repeatingAndReleasingDoNotQueryTheCurrentInputMode() {
    var remapper = KeyRemapper()
    let input = KeyStroke(keyCode: 8)
    let bindings = KeyBindings([])
    var checks = 0
    func mode() -> KeyRemapper.Mode {
      checks += 1
      return .normal
    }
    for phase in [KeyRemapper.Phase.down, .repeated, .up, .up] {
      _ = remapper.handle(input, phase: phase, mode: mode(), bindings: bindings)
    }
    #expect(checks == 1)
  }

  @Test func changingModesNeverReinterpretsARepeatOrRelease() {
    var remapper = KeyRemapper()
    let input = createShortcut(keyCode: 8)
    let stroke = input.stroke
    let bindings = KeyBindings([KeyMapping(input: input, output: createShortcut(keyCode: 9))])
    let first = remapper.handle(stroke, phase: .down, mode: .normal, bindings: bindings)
    let repeated = remapper.handle(stroke, phase: .repeated, mode: .recording, bindings: bindings)
    let up = remapper.handle(stroke, phase: .up, mode: .excluded, bindings: bindings)
    #expect(first == .remap(9, removing: [], adding: []))
    #expect(repeated == first)
    #expect(up == first)
    let orphan = remapper.handle(stroke, phase: .repeated, mode: .normal, bindings: bindings)
    #expect(orphan == .passThrough)
  }

  @Test func overlappingKeysKeepIndependentActionsAndDuplicateDownReplacesTheOldOne() {
    var remapper = KeyRemapper()
    let bindings = KeyBindings([
      KeyMapping(input: createShortcut(keyCode: 1), output: createShortcut(keyCode: 9)),
      KeyMapping(
        input: createShortcut(keyCode: 2),
        output: createShortcut(keyCode: KeyboardShortcut.disabledKeyCode)),
      KeyMapping(input: createShortcut(keyCode: 55), output: createShortcut(keyCode: 102)),
    ])
    func handle(
      _ code: CGKeyCode, _ phase: KeyRemapper.Phase, _ mode: KeyRemapper.Mode = .normal
    ) -> KeyRemapper.Action {
      remapper.handle(KeyStroke(keyCode: code), phase: phase, mode: mode, bindings: bindings)
    }
    let remapped = KeyRemapper.Action.remap(9, removing: [], adding: [])
    #expect(handle(1, .down) == remapped)
    #expect(handle(2, .down) == .suppress)
    #expect(handle(3, .down) == .passThrough)
    #expect(handle(2, .up) == .suppress)
    #expect(handle(1, .repeated) == remapped)
    #expect(handle(1, .down, .recording) == .record)
    #expect(handle(3, .up) == .passThrough)
    #expect(handle(1, .up) == .suppress)
    #expect(handle(1, .up) == .passThrough)

    // 重複した押下が残っていると、次の単押しが成立しない。
    let command = KeyStroke(keyCode: 55, flags: .maskCommand)
    _ = remapper.handle(command, phase: .flagsChanged, mode: .normal, bindings: bindings)
    #expect(handle(55, .flagsChanged).output(flags: [])?.keyCode == 102)
  }
}
