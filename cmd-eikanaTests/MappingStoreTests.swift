import CoreGraphics
import Foundation
import Testing

@testable import cmd_eikana

@MainActor
struct MappingStoreTests {
  private let storage = TestDefaults()

  @Test func initialMappingsAreSavedOnceAndDeletingAllSurvivesRelaunch() {
    let store = MappingStore(defaults: storage.defaults)
    #expect(store.count == 2)
    #expect(store.shortcut(at: 0, for: .input)?.keyCode == 55)
    #expect(store.shortcut(at: 0, for: .output)?.keyCode == 102)
    #expect(store.shortcut(at: 1, for: .input)?.keyCode == 54)
    #expect(store.shortcut(at: 1, for: .output)?.keyCode == 104)
    #expect(storage.defaults.array(forKey: "mappings")?.count == 2)

    store.apply(.remove, at: 1)
    store.apply(.remove, at: 0)
    #expect(store.bindings.action(for: KeyStroke(keyCode: 55)) == .passThrough)
    #expect(MappingStore(defaults: storage.defaults).count == 0)
  }

  @Test func legacyRowsAreMigratedOnceWithoutDroppingValidRows() {
    let legacy: [Any] = [
      ["input": -1, "output": createShortcutDictionary(keyCode: 102)],
      "invalid",
      ["input": 54, "output": createShortcutDictionary(keyCode: 104, flags: 131_072)],
    ]
    storage.defaults.set(legacy, forKey: "oneShotModifiers")
    let store = MappingStore(defaults: storage.defaults)
    #expect(store.count == 1)
    #expect(store.isEnabled(at: 0))
    #expect(storage.defaults.object(forKey: "oneShotModifiers") == nil)
    let restored = MappingStore(defaults: storage.defaults)
    #expect(restored.shortcut(at: 0, for: .input)?.keyCode == 54)
    #expect(restored.shortcut(at: 0, for: .output)?.flags == .maskShift)
  }

  @Test func currentFormatTakesPrecedenceAndSkipsMalformedRowsIndividually() {
    let mapping = KeyMapping(input: createShortcut(keyCode: 8), output: createShortcut(keyCode: 9))
    storage.defaults.set(["invalid", mapping.toDictionary()] as [Any], forKey: "mappings")
    storage.defaults.set([], forKey: "oneShotModifiers")
    let store = MappingStore(defaults: storage.defaults)
    #expect(store.count == 1)
    #expect(store.shortcut(at: 0, for: .input)?.keyCode == 8)
    #expect(store.shortcut(at: 0, for: .output)?.keyCode == 9)
  }

  @Test func editingReordersFiltersAndPersistsTheBindingsUsedForInput() {
    let store = MappingStore(defaults: storage.defaults)
    let input = createShortcut(keyCode: 55)
    store.setShortcut(input, at: 1, for: .input)
    #expect(store.bindings.action(for: KeyStroke(keyCode: 54)) == .passThrough)
    #expect(store.bindings.action(for: input.stroke).output(flags: [])?.keyCode == 102)
    store.apply(.top, at: 1)
    #expect(store.bindings.action(for: input.stroke).output(flags: [])?.keyCode == 104)
    store.setEnabled(false, at: 0)
    #expect(store.bindings.action(for: input.stroke).output(flags: [])?.keyCode == 102)
    store.setShortcut(createShortcut(keyCode: 9), at: 1, for: .output)
    store.add()

    let restored = MappingStore(defaults: storage.defaults)
    #expect(restored.count == 3)
    #expect(!restored.isEnabled(at: 0))
    #expect(restored.shortcut(at: 0, for: .output)?.keyCode == 104)
    #expect(restored.bindings.action(for: input.stroke).output(flags: [])?.keyCode == 9)
    #expect(restored.isEnabled(at: 2))
  }

  @Test func unchangedRowsDoNotRewriteSavedMappings() {
    // 未知のフィールドが残っていれば、不要な再保存は行われていない。
    var row = KeyMapping(input: createShortcut(keyCode: 55), output: createShortcut(keyCode: 102))
      .toDictionary()
    row["extra"] = "preserved"
    storage.defaults.set([row], forKey: "mappings")
    let store = MappingStore(defaults: storage.defaults)
    for operation in [KeyMapping.Operation.top, .up, .down, .bottom] {
      #expect(store.apply(operation, at: 0) == nil)
    }
    store.setEnabled(true, at: 0)
    store.setShortcut(createShortcut(keyCode: 55), at: 0, for: .input)
    store.setShortcut(createShortcut(keyCode: 102), at: 0, for: .output)
    let saved = storage.defaults.array(forKey: "mappings")?.first as? [String: Any]
    #expect(saved?["extra"] as? String == "preserved")
  }

  @Test func uncommittedEditsAndDetachedCellsCannotChangeStoredValues() throws {
    let store = MappingStore(defaults: storage.defaults)
    let edit = try #require(store.shortcut(at: 0, for: .input))
    edit.keyCode = 8
    #expect(store.shortcut(at: 0, for: .input)?.keyCode == 55)
    store.setShortcut(edit, at: 0, for: .input)
    edit.keyCode = 9
    for row in [-1, store.count] {
      store.setEnabled(false, at: row)
      store.setShortcut(edit, at: row, for: .input)
      store.apply(.remove, at: row)
      #expect(store.shortcut(at: row, for: .input) == nil)
    }
    #expect(store.count == 2)
    #expect(store.shortcut(at: 0, for: .input)?.keyCode == 8)
    #expect(
      store.bindings.action(for: KeyStroke(keyCode: 8)).output(flags: [])?.keyCode == 102)
  }
}
