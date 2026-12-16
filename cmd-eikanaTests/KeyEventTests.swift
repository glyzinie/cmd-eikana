import Cocoa
import Testing

@testable import cmd_eikana

@MainActor
private final class EventRecorder {
  private let storage = TestDefaults()
  let mappings: MappingStore
  let applications: ApplicationList
  let recorder = ShortcutRecorder()
  let handler: KeyEvent
  var posted: [CGEvent] = []

  init(_ rules: [KeyMapping], mouseEventCount: @escaping () -> UInt32 = { 0 }) {
    let defaults = storage.defaults
    defaults.set(rules.map { $0.toDictionary() }, forKey: "mappings")
    mappings = MappingStore(defaults: defaults)
    applications = ApplicationList(defaults: defaults)
    handler = KeyEvent(
      mappings: mappings, applications: applications, recorder: recorder,
      mouseEventCount: mouseEventCount)
  }

  @discardableResult
  func send(_ event: CGEvent) -> CGEvent? {
    let pass = handler.handle(type: event.type, event: event) { posted.append($0) }
    return pass ? event : nil
  }

  @discardableResult
  func key(
    _ code: CGKeyCode, _ type: CGEventType, _ flags: CGEventFlags = [], repeating: Bool = false
  ) -> CGEvent? {
    let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: type == .keyDown)!
    event.type = type
    event.flags = flags
    if repeating { event.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
    return send(event)
  }

  @discardableResult
  func volumeUp(down: Bool) -> CGEvent? {
    let event = NSEvent.otherEvent(
      with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
      context: nil, subtype: 8, data1: (down ? 0xa : 0xb) << 8, data2: -1)!
    return send(event.cgEvent!)
  }
}

@MainActor
struct KeyEventTests {
  private func mapping(_ code: CGKeyCode, _ output: CGKeyCode, _ flags: CGEventFlags = [])
    -> KeyMapping
  {
    KeyMapping(
      input: KeyboardShortcut(keyCode: code, flags: flags),
      output: KeyboardShortcut(keyCode: output))
  }

  @Test(arguments: [CGKeyCode(55), 54])
  func commandAloneLeavesModifierEventsIntact(code: CGKeyCode) throws {
    let output: CGKeyCode = code == 55 ? 102 : 104
    let events = EventRecorder([mapping(code, output)])
    events.key(code, .flagsChanged, .maskCommand)
    let released = try #require(events.key(code, .flagsChanged))
    #expect(released.type == .flagsChanged)
    #expect(KeyboardShortcut(released).keyCode == code)
    #expect(events.posted.map(\.type) == [.keyDown, .keyUp])
    #expect(events.posted.map { KeyboardShortcut($0).keyCode } == [output, output])
  }

  @Test func commandWithShiftIsNotASingleTap() {
    let events = EventRecorder([mapping(54, 104)])
    events.key(56, .flagsChanged, .maskShift)
    events.key(54, .flagsChanged, [.maskShift, .maskCommand])
    events.key(54, .flagsChanged, .maskShift)
    events.key(56, .flagsChanged)
    events.key(54, .flagsChanged, .maskCommand)
    events.key(56, .flagsChanged, [.maskShift, .maskCommand])
    events.key(56, .flagsChanged, .maskCommand)
    events.key(54, .flagsChanged)
    #expect(events.posted.isEmpty)
  }

  @Test func explicitlyMappedModifierCombinationStillWorks() throws {
    let events = EventRecorder([mapping(54, 104), mapping(54, 102, [.maskCommand, .maskShift])])
    events.key(56, .flagsChanged, .maskShift)
    events.key(54, .flagsChanged, [.maskShift, .maskCommand])
    events.key(54, .flagsChanged, .maskShift)
    let output = try #require(events.posted.first)
    #expect(KeyboardShortcut(output).keyCode == 102)
    #expect(!output.flags.contains(.maskShift))
  }

  @Test func overlappingCommandKeysDoNotTriggerEitherMapping() {
    let events = EventRecorder([mapping(55, 102), mapping(54, 104)])
    events.key(55, .flagsChanged, .maskCommand)
    events.key(54, .flagsChanged, .maskCommand)
    events.key(55, .flagsChanged, .maskCommand)
    events.key(54, .flagsChanged)
    #expect(events.posted.isEmpty)
  }

  @Test func normalShortcutCancelsCommandTap() {
    let events = EventRecorder([mapping(55, 102)])
    events.key(55, .flagsChanged, .maskCommand)
    events.key(8, .keyDown, .maskCommand)
    events.key(8, .keyUp, .maskCommand)
    events.key(55, .flagsChanged)
    #expect(events.posted.isEmpty)
  }

  @Test func repeatAndReleaseKeepOriginalMapping() throws {
    let rule = mapping(8, 9, .maskCommand)
    let events = EventRecorder([rule])
    events.key(55, .flagsChanged, .maskCommand)
    let down = try #require(events.key(8, .keyDown, .maskCommand))
    events.key(55, .flagsChanged)
    events.mappings.setShortcut(KeyboardShortcut(keyCode: 31), at: 0, for: .output)
    let repeated = try #require(events.key(8, .keyDown, repeating: true))
    let up = try #require(events.key(8, .keyUp))
    #expect([down, repeated, up].map { KeyboardShortcut($0).keyCode } == [9, 9, 9])
    #expect(!down.flags.contains(.maskCommand))
    #expect(up.type == .keyUp)
    let next = try #require(events.key(8, .keyDown))
    #expect(KeyboardShortcut(next).keyCode == 8)
    events.key(8, .keyUp)
    let updated = try #require(events.key(8, .keyDown, .maskCommand))
    #expect(KeyboardShortcut(updated).keyCode == 31)
  }

  @Test func unmatchedPressDoesNotGetConvertedOnRelease() throws {
    let events = EventRecorder([mapping(8, 9, .maskCommand)])
    events.key(8, .keyDown)
    let up = try #require(events.key(8, .keyUp, .maskCommand))
    #expect(KeyboardShortcut(up).keyCode == 8)
    let orphan = try #require(events.key(8, .keyUp, .maskCommand))
    #expect(KeyboardShortcut(orphan).keyCode == 8)
  }

  @Test func disabledKeysSuppressBothEdges() {
    let events = EventRecorder([mapping(8, 999, .maskCommand), mapping(1000, 999)])
    #expect(events.key(8, .keyDown, .maskCommand) == nil)
    #expect(events.key(8, .keyUp) == nil)
    #expect(events.volumeUp(down: true) == nil)
    #expect(events.volumeUp(down: false) == nil)
    #expect(events.posted.isEmpty)
  }

  @Test func activeFieldConsumesReleaseEvenAfterEditingEnds() {
    _ = NSApplication.shared
    let events = EventRecorder([mapping(0, 1)])
    let field = KeyTextField(frame: .zero)
    events.recorder.begin(field)
    #expect(events.key(0, .keyDown) == nil)
    #expect(field.shortcut?.keyCode == 0)
    events.recorder.end(field)
    #expect(events.key(0, .keyUp) == nil)
  }

  @Test func ordinaryKeyHeldBeforeCommandPreventsSingleTap() {
    let events = EventRecorder([mapping(55, 102)])
    events.key(8, .keyDown)
    events.key(55, .flagsChanged, .maskCommand)
    events.key(55, .flagsChanged)
    events.key(8, .keyUp)
    #expect(events.posted.isEmpty)
  }

  @Test func onlyMappedModifierTapsCheckForInterveningMouseEvents() {
    var count = UInt32.max
    var reads = 0
    let events = EventRecorder([mapping(55, 102)]) {
      reads += 1
      return count
    }
    events.key(8, .keyDown)
    events.key(8, .keyUp)
    events.key(56, .flagsChanged, .maskShift)
    events.key(56, .flagsChanged)
    #expect(reads == 0)

    events.key(55, .flagsChanged, .maskCommand)
    count &+= 1
    events.key(55, .flagsChanged)
    #expect(reads == 2)
    #expect(events.posted.isEmpty)

    events.key(55, .flagsChanged, .maskCommand)
    events.key(55, .flagsChanged)
    #expect(reads == 4)
    #expect(events.posted.count == 2)
  }

  @Test func mediaReleaseIsPairedAndDoesNotProveKeyboardAccess() {
    let events = EventRecorder([mapping(1000, 9)])
    var count = 0
    events.handler.onKeyboardEvent = { count += 1 }
    #expect(events.volumeUp(down: true) == nil)
    #expect(events.volumeUp(down: false) == nil)
    #expect(events.posted.map(\.type) == [.keyDown, .keyUp])
    #expect(events.posted.map { KeyboardShortcut($0).keyCode } == [9, 9])
    #expect(count == 0)
    events.key(1, .keyDown)
    #expect(count == 1)
  }

  @Test func unrelatedSystemEventsPassThroughAndCancelACommandTap() throws {
    let events = EventRecorder([mapping(55, 102)])
    var keyboardEvents = 0
    events.handler.onKeyboardEvent = { keyboardEvents += 1 }
    events.key(55, .flagsChanged, .maskCommand)
    let event = try #require(
      NSEvent.otherEvent(
        with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, subtype: 0, data1: 0, data2: 0)?.cgEvent)
    #expect(events.send(event) === event)
    events.key(55, .flagsChanged)
    #expect(events.posted.isEmpty)
    #expect(keyboardEvents == 0)
  }

  @Test func appChangeRespectsExclusionAndExistingPress() throws {
    let events = EventRecorder([mapping(0, 1)])
    events.applications.remember(id: "test.excluded", name: "Excluded")
    events.applications.setExcluded(true, at: 0)
    events.key(0, .keyDown)
    events.handler.updateActiveApp(id: "test.excluded", name: nil)
    let up = try #require(events.key(0, .keyUp))
    #expect(KeyboardShortcut(up).keyCode == 1)
    let pass = try #require(events.key(0, .keyDown))
    #expect(KeyboardShortcut(pass).keyCode == 0)
    events.key(0, .keyUp)
    events.applications.setExcluded(false, at: 0)
    let down = try #require(events.key(0, .keyDown))
    #expect(KeyboardShortcut(down).keyCode == 1)
  }

  @Test func stoppedWatcherClearsPendingTap() {
    let events = EventRecorder([mapping(55, 102)])
    events.key(55, .flagsChanged, .maskCommand)
    events.handler.stopWatching()
    events.key(55, .flagsChanged)
    #expect(events.posted.isEmpty)
  }

  @Test func switchToAnotherAppCancelsPendingModifierEvenWhenBothAppsAreAllowed() {
    let events = EventRecorder([mapping(55, 102)])
    events.handler.updateActiveApp(id: "first", name: "First")
    events.key(55, .flagsChanged, .maskCommand)
    events.handler.updateActiveApp(id: "second", name: "Second")
    events.key(55, .flagsChanged)
    #expect(events.posted.isEmpty)
    #expect(events.applications.item(at: 0)?.id == "second")
  }

  @Test func outputFieldSkipsModifierAndMediaKeysButRecordsNormalShortcuts() {
    _ = NSApplication.shared
    let events = EventRecorder([mapping(55, 102)])
    let field = KeyTextField(frame: .zero)
    field.field = .output
    events.recorder.begin(field)
    #expect(events.key(55, .flagsChanged, .maskCommand) != nil)
    #expect(events.volumeUp(down: true) == nil)
    #expect(events.volumeUp(down: false) == nil)
    #expect(field.shortcut == nil)
    #expect(events.key(8, .keyDown, .maskCommand) == nil)
    #expect(field.stringValue == "⌘C")
    events.recorder.finish()
    #expect(events.key(8, .keyDown, repeating: true) == nil)
    #expect(events.key(8, .keyUp) == nil)
    #expect(events.key(55, .flagsChanged) != nil)
    #expect(events.posted.isEmpty)
  }

  @Test func disabledTapClearsHeldKeysAndPendingModifier() throws {
    let events = EventRecorder([mapping(8, 9), mapping(55, 102)])
    for type in [CGEventType.tapDisabledByTimeout, .tapDisabledByUserInput] {
      let event = try #require(events.key(8, .keyDown))
      _ = events.handler.handle(type: type, event: event) { events.posted.append($0) }
      let up = try #require(events.key(8, .keyUp))
      #expect(KeyboardShortcut(up).keyCode == 8)
      events.key(55, .flagsChanged, .maskCommand)
      _ = events.handler.handle(type: type, event: event) { events.posted.append($0) }
      events.key(55, .flagsChanged)
      #expect(events.posted.isEmpty)
    }
  }
}
