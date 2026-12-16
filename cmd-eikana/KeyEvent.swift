//
//  KeyEvent.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

@preconcurrency import Cocoa
@preconcurrency import CoreGraphics

@MainActor
final class KeyEvent: NSObject {
  private let mappings: MappingStore
  private let applications: ApplicationList
  private let recorder: ShortcutRecorder
  private var activeBundleID: String?
  private var inputMode: KeyRemapper.Mode {
    if applications.isExcluded(activeBundleID) { return .excluded }
    return recorder.isRecording ? .recording : .normal
  }

  private var remapper = KeyRemapper()
  private var eventTap: CFMachPort?
  private var runLoopSource: CFRunLoopSource?
  private var globalMouseMonitor: Any?
  private var localMouseMonitor: Any?
  var onKeyboardEvent: (() -> Void)?

  init(mappings: MappingStore, applications: ApplicationList, recorder: ShortcutRecorder) {
    self.mappings = mappings
    self.applications = applications
    self.recorder = recorder
    super.init()
  }

  func startTrackingApplications() {
    NSWorkspace.shared.notificationCenter.addObserver(
      self,
      selector: #selector(setActiveApp(_:)),
      name: NSWorkspace.didActivateApplicationNotification,
      object: nil)
    let app = NSWorkspace.shared.frontmostApplication
    updateActiveApp(id: app?.bundleIdentifier, name: app?.localizedName)
  }

  @objc private func setActiveApp(_ notification: Notification) {
    let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    updateActiveApp(id: app?.bundleIdentifier, name: app?.localizedName)
  }

  func updateActiveApp(id: String?, name: String?) {
    if activeBundleID != id { remapper.cancelTap() }
    activeBundleID = id

    guard let id, let name, id != Bundle.main.bundleIdentifier else { return }
    applications.remember(id: id, name: name)
  }

  var isWatching: Bool {
    guard let eventTap else { return false }
    return CFMachPortIsValid(eventTap) && CGEvent.tapIsEnabled(tap: eventTap)
  }

  func startWatching() -> Bool {
    if isWatching { return true }
    stopWatching()

    let mask = [
      CGEventType.keyDown.rawValue, CGEventType.keyUp.rawValue,
      CGEventType.flagsChanged.rawValue, UInt32(NX_SYSDEFINED),
    ]
    .reduce(CGEventMask(0)) { $0 | (1 << $1) }

    guard
      let tap = CGEvent.tapCreate(
        tap: .cgSessionEventTap,
        place: .headInsertEventTap,
        options: .defaultTap,
        eventsOfInterest: mask,
        callback: { proxy, type, event, refcon in
          guard let refcon else { return Unmanaged.passUnretained(event) }
          let handler = Unmanaged<KeyEvent>.fromOpaque(refcon).takeUnretainedValue()
          return MainActor.assumeIsolated {
            let pass = handler.handle(type: type, event: event) { $0.tapPostEvent(proxy) }
            return pass ? Unmanaged.passUnretained(event) : nil
          }
        },
        userInfo: Unmanaged.passUnretained(self).toOpaque()
      )
    else { return false }

    guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
      CFMachPortInvalidate(tap)
      return false
    }
    eventTap = tap
    runLoopSource = source
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    guard isWatching else {
      stopWatching()
      return false
    }

    // ドラッグを妨げないよう、マウス操作の検出にはNSEventを使う。
    let mouseMask: NSEvent.EventTypeMask = [
      .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
      .otherMouseDown, .otherMouseUp, .scrollWheel,
    ]
    globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseMask) { [weak self] _ in
      self?.remapper.cancelTap()
    }
    localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseMask) { [weak self] event in
      self?.remapper.cancelTap()
      return event
    }
    return true
  }

  func stopWatching() {
    if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
    if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
    globalMouseMonitor = nil
    localMouseMonitor = nil
    if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
    if let eventTap { CFMachPortInvalidate(eventTap) }
    runLoopSource = nil
    eventTap = nil
    remapper = KeyRemapper()
  }

  // true は元のイベントを後続に渡す。追加のイベントは同じタップの直後に送る。
  func handle(type: CGEventType, event: CGEvent, post: (CGEvent) -> Void) -> Bool {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      remapper = KeyRemapper()
      if let eventTap { CGEvent.tapEnable(tap: eventTap, enable: true) }
      return true
    }

    guard let input = Input(type: type, event: event) else {
      remapper.cancelTap()
      return true
    }
    if input.source == .keyboard { onKeyboardEvent?() }

    let action = remapper.handle(
      input.stroke, phase: input.phase, mode: inputMode, bindings: mappings.bindings)
    if case .passThrough = action { return true }
    if case .record = action {
      recorder.record(KeyboardShortcut(input.stroke), inputOnly: input.source != .keyboard)
    }

    // 修飾キー自体は常に通し、単押し成立時だけ追加のキーを送出する。
    guard let output = action.output(flags: input.stroke.flags) else {
      return input.source == .modifier
    }
    switch input.source {
    case .modifier:
      if let down = output.event(keyDown: true), let up = output.event(keyDown: false) {
        post(down)
        post(up)
      }
      return true
    case .media:
      if let generated = output.event(keyDown: input.phase != .up) { post(generated) }
      return false
    case .keyboard:
      event.setIntegerValueField(.keyboardEventKeycode, value: Int64(output.keyCode))
      event.flags = output.flags
      return true
    }
  }

  private struct Input {
    enum Source { case keyboard, modifier, media }

    let source: Source
    let stroke: KeyStroke
    let phase: KeyRemapper.Phase

    init?(type: CGEventType, event: CGEvent) {
      switch type {
      case .keyDown, .keyUp, .flagsChanged:
        guard let code = CGKeyCode(exactly: event.getIntegerValueField(.keyboardEventKeycode))
        else { return nil }
        stroke = KeyStroke(keyCode: code, flags: event.flags)
        if type == .flagsChanged {
          source = .modifier
          phase = .flagsChanged
        } else {
          source = .keyboard
          let down = type == .keyDown
          let repeated = down && event.getIntegerValueField(.keyboardEventAutorepeat) != 0
          phase = .key(down: down, repeating: repeated)
        }
      default:
        guard let media = MediaKeyEvent(event) else { return nil }
        source = .media
        stroke = media.stroke
        phase = .key(down: media.keyDown, repeating: media.isRepeat)
      }
    }
  }
}
