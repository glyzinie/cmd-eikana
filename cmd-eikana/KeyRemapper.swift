//
//  KeyRemapper.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import CoreGraphics

/// 1 回の押下から解放までの状態を管理する。イベントの取得・送出や画面操作は行わない。
struct KeyRemapper {
  enum Phase {
    case down, repeated, up, flagsChanged

    static func key(down: Bool, repeating: Bool) -> Self {
      guard down else { return .up }
      return repeating ? .repeated : .down
    }
  }

  enum Mode {
    case normal, excluded, recording
  }

  enum Action: Equatable {
    case passThrough
    case suppress
    case record
    // 押下時の変換先を保持し、リピート・解放時の修飾フラグに同じ差分を適用する。
    case remap(CGKeyCode, removing: CGEventFlags, adding: CGEventFlags)

    func output(flags: CGEventFlags) -> KeyStroke? {
      guard case .remap(let code, let removing, let adding) = self else { return nil }
      return KeyStroke(keyCode: code, flags: flags.subtracting(removing).union(adding))
    }
  }

  private var pressedKeys: [(code: CGKeyCode, action: Action)] = []
  private var heldLeft: CGEventFlags = []
  private var heldRight: CGEventFlags = []
  private var pendingTap: (code: CGKeyCode, action: Action, mouseEvents: UInt32)?

  mutating func cancelTap() {
    pendingTap = nil
  }

  mutating func handle(
    _ shortcut: KeyStroke, phase: Phase, mode: @autoclosure () -> Mode, bindings: KeyBindings,
    mouseEventCount: () -> UInt32 = { 0 }
  ) -> Action {
    if phase == .flagsChanged {
      return modifierAction(
        shortcut, mode: mode(), bindings: bindings, mouseEventCount: mouseEventCount)
    }

    cancelTap()
    let code = shortcut.keyCode
    // 同時押しは少数なので配列を使う。重複した押下は以前の判定を置き換える。
    if let index = pressedKeys.firstIndex(where: { $0.code == code }) {
      if phase == .repeated { return pressedKeys[index].action }
      let previous = pressedKeys.remove(at: index)
      if phase == .up { return previous.action }
    } else if phase != .down {
      return .passThrough
    }

    // リピートと解放には押下時の判定を使うので、除外・編集中の確認は不要。
    switch mode() {
    case .excluded:
      return .passThrough
    case .recording:
      // 編集が先に終わっても、このキーのリピートと解放はアプリに渡さない。
      pressedKeys.append((code, .suppress))
      return .record
    case .normal:
      let action = bindings.action(for: shortcut)
      pressedKeys.append((code, action))
      return action
    }
  }

  private mutating func modifierAction(
    _ shortcut: KeyStroke, mode: Mode, bindings: KeyBindings, mouseEventCount: () -> UInt32
  ) -> Action {
    let prior = pendingTap
    cancelTap()
    let code = shortcut.keyCode
    guard let (mask, right) = shortcut.modifier else { return .passThrough }

    // 左右の押下状態を別々に持ち、片方だけを離した場合も解放として扱う。
    let wasPressed = right ? heldRight.remove(mask) != nil : heldLeft.remove(mask) != nil
    if !shortcut.flags.contains(mask) || wasPressed {
      guard let prior, prior.code == code, mode == .normal, prior.mouseEvents == mouseEventCount()
      else { return .passThrough }
      return prior.action
    }

    let sameModifierHeld = (right ? heldLeft : heldRight).contains(mask)
    if right {
      heldRight.insert(mask)
    } else {
      heldLeft.insert(mask)
    }
    if mode == .recording { return .record }
    guard mode == .normal, pressedKeys.isEmpty, !sameModifierHeld else { return .passThrough }
    let action = bindings.action(for: shortcut, modifierTap: true)
    if action != .passThrough { pendingTap = (code, action, mouseEventCount()) }
    return .passThrough
  }
}

/// 設定変更時に有効な行だけをキーコード別にまとめる。編集可能なモデルへの参照は残さない。
struct KeyBindings {
  private struct Rule {
    let required: CGEventFlags
    let action: KeyRemapper.Action
  }

  private var byCode: [CGKeyCode: [Rule]] = [:]

  init(_ mappings: [KeyMapping]) {
    for mapping in mappings where mapping.enable {
      let input = mapping.input.stroke
      let output = mapping.output.stroke
      let action: KeyRemapper.Action
      if output.keyCode == KeyboardShortcut.disabledKeyCode {
        action = .suppress
      } else {
        action = .remap(output.keyCode, removing: input.flags, adding: output.flags)
      }
      byCode[input.keyCode, default: []].append(Rule(required: input.modifiers, action: action))
    }
  }

  func action(for shortcut: KeyStroke, modifierTap: Bool = false) -> KeyRemapper.Action {
    guard let rules = byCode[shortcut.keyCode] else { return .passThrough }
    let held = shortcut.modifiers
    for rule in rules where held.isSuperset(of: rule.required) {
      // 修飾キー単押しでは、明示した組み合わせ以外は通す。Caps Lockのロック状態は許容する。
      if modifierTap && !held.subtracting(rule.required).isSubset(of: .maskAlphaShift) { continue }
      return rule.action
    }
    return .passThrough
  }
}
