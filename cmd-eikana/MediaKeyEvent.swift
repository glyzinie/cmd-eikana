//
//  MediaKeyEvent.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

struct MediaKeyEvent {
  let shortcut: KeyboardShortcut
  let keyDown: Bool
  let isRepeat: Bool

  init?(_ event: CGEvent) {
    guard event.type.rawValue == UInt32(NX_SYSDEFINED),
      let nsEvent = NSEvent(cgEvent: event), nsEvent.subtype.rawValue == 8
    else { return nil }

    let data = nsEvent.data1
    let mediaCode = (data & 0xffff_0000) >> 16
    guard let code = CGKeyCode(exactly: Int(KeyboardShortcut.mediaKeyOffset) + mediaCode) else {
      return nil
    }
    shortcut = KeyboardShortcut(keyCode: code, flags: event.flags)
    keyDown = ((data & 0xff00) >> 8) == 0xa
    isRepeat = data & 1 != 0
  }
}
