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

@MainActor var activeAppsList: [AppData] = []
@MainActor var exclusionAppsList: [AppData] = []
@MainActor var exclusionAppsDict: [String: String] = [:]

// 押している間に設定や修飾キーが変わっても、解放するキーは変えない。
private enum KeyAction {
  case passThrough
  case suppress
  case remap(CGKeyCode, removing: CGEventFlags, adding: CGEventFlags)

  func output(flags: CGEventFlags) -> KeyboardShortcut? {
    guard case .remap(let code, let removing, let adding) = self else { return nil }
    return KeyboardShortcut(keyCode: code, flags: flags.subtracting(removing).union(adding))
  }
}

@MainActor
final class KeyEvent: NSObject {
  private var activeBundleID: String?
  private var isExclusionApp: Bool {
    guard let activeBundleID else { return false }
    return exclusionAppsDict[activeBundleID] != nil
  }

  private let mappings: (CGKeyCode) -> [KeyMapping]
  private var pressedKeys: [CGKeyCode: KeyAction] = [:]
  private var pressedModifiers: Set<CGKeyCode> = []
  private var modifierTap: (code: CGKeyCode, action: KeyAction)?
  private var eventTap: CFMachPort?
  private var runLoopSource: CFRunLoopSource?
  private var globalMouseMonitor: Any?
  private var localMouseMonitor: Any?
  var onKeyboardEvent: (() -> Void)?

  init(mappings: @escaping (CGKeyCode) -> [KeyMapping] = { shortcutList[$0] ?? [] }) {
    self.mappings = mappings
    super.init()
  }

  func start() {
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
    if activeBundleID != id { modifierTap = nil }
    activeBundleID = id

    guard let id, let name, id != Bundle.main.bundleIdentifier, !isExclusionApp else { return }
    activeAppsList.removeAll { $0.id == id }
    activeAppsList.insert(AppData(name: name, id: id), at: 0)
    if activeAppsList.count > 10 { activeAppsList.removeLast() }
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
      self?.modifierTap = nil
    }
    localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseMask) { [weak self] event in
      self?.modifierTap = nil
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
    resetPressedKeys()
  }

  private func resetPressedKeys() {
    pressedKeys.removeAll()
    pressedModifiers.removeAll()
    modifierTap = nil
  }

  // true は元のイベントを後続に渡す。追加のイベントは同じタップの直後に送る。
  func handle(type: CGEventType, event: CGEvent, post: (CGEvent) -> Void) -> Bool {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      resetPressedKeys()
      if let eventTap { CGEvent.tapEnable(tap: eventTap, enable: true) }
      return true
    }

    if let media = MediaKeyEvent(event) {
      guard let code = CGKeyCode(exactly: 1000 + media.keyCode) else { return true }
      let action = keyAction(
        code: code, flags: media.flags, down: media.keyDown,
        repeating: media.isRepeat, media: true)
      if case .passThrough = action { return true }
      if let output = action.output(flags: media.flags),
        let generated = output.event(keyDown: media.keyDown)
      {
        post(generated)
      }
      return false
    }

    guard type == .keyDown || type == .keyUp || type == .flagsChanged,
      let code = CGKeyCode(exactly: event.getIntegerValueField(.keyboardEventKeycode))
    else {
      modifierTap = nil
      return true
    }
    if type == .flagsChanged {
      handleModifier(code: code, flags: event.flags, post: post)
      return true
    }

    onKeyboardEvent?()
    let action = keyAction(
      code: code, flags: event.flags, down: type == .keyDown,
      repeating: event.getIntegerValueField(.keyboardEventAutorepeat) != 0, media: false)
    if case .passThrough = action { return true }
    guard let output = action.output(flags: event.flags) else { return false }
    event.setIntegerValueField(.keyboardEventKeycode, value: Int64(output.keyCode))
    event.flags = output.flags
    return true
  }

  private func keyAction(
    code: CGKeyCode, flags: CGEventFlags, down: Bool, repeating: Bool, media: Bool
  ) -> KeyAction {
    modifierTap = nil
    if !down {
      return pressedKeys.removeValue(forKey: code) ?? .passThrough
    }
    if repeating { return pressedKeys[code] ?? .passThrough }
    guard !isExclusionApp else {
      pressedKeys[code] = nil
      return .passThrough
    }

    let shortcut = KeyboardShortcut(keyCode: code, flags: flags)
    let action: KeyAction
    if let field = activeKeyTextField {
      if !media || field.isAllowModifierOnly { field.capture(shortcut) }
      action = .suppress
    } else {
      action = lookup(shortcut)
    }
    pressedKeys[code] = action
    return action
  }

  private func handleModifier(code: CGKeyCode, flags: CGEventFlags, post: (CGEvent) -> Void) {
    let prior = modifierTap
    modifierTap = nil
    guard let mask = modifierMasks[code] else { return }

    // 左右で同じフラグを共有するため、片方だけを離した場合も記録から判定する。
    let wasPressed = pressedModifiers.remove(code) != nil
    if !flags.contains(mask) || wasPressed {
      guard let prior, prior.code == code, !isExclusionApp, activeKeyTextField == nil,
        let output = prior.action.output(flags: flags),
        let down = output.event(keyDown: true), let up = output.event(keyDown: false)
      else { return }
      post(down)
      post(up)
      return
    }

    let sameModifierHeld = pressedModifiers.contains { modifierMasks[$0] == mask }
    pressedModifiers.insert(code)
    guard !isExclusionApp else { return }

    let shortcut = KeyboardShortcut(keyCode: code, flags: flags)
    if let field = activeKeyTextField {
      if field.isAllowModifierOnly { field.capture(shortcut) }
      return
    }
    guard pressedKeys.isEmpty, !sameModifierHeld else { return }
    modifierTap = (code, lookup(shortcut, modifier: mask))
  }

  private func lookup(_ shortcut: KeyboardShortcut, modifier: CGEventFlags = []) -> KeyAction {
    for mapping in mappings(shortcut.keyCode) where shortcut.isCover(mapping.input) {
      if !modifier.isEmpty {
        // 単押しと明示的な複合修飾キーを区別する。Caps Lockのロック状態は許容する。
        let held: CGEventFlags = [
          .maskCommand, .maskShift, .maskControl, .maskAlternate, .maskSecondaryFn,
        ]
        let extra = shortcut.flags.intersection(held).subtracting(modifier).subtracting(
          mapping.input.flags)
        if !extra.isEmpty { continue }
      }
      if mapping.output.keyCode == 999 { return .suppress }
      return .remap(
        mapping.output.keyCode, removing: mapping.input.flags, adding: mapping.output.flags)
    }
    return .passThrough
  }
}

let modifierMasks: [CGKeyCode: CGEventFlags] = [
  54: CGEventFlags.maskCommand,
  55: CGEventFlags.maskCommand,
  56: CGEventFlags.maskShift,
  60: CGEventFlags.maskShift,
  59: CGEventFlags.maskControl,
  62: CGEventFlags.maskControl,
  58: CGEventFlags.maskAlternate,
  61: CGEventFlags.maskAlternate,
  63: CGEventFlags.maskSecondaryFn,
  57: CGEventFlags.maskAlphaShift,
]
