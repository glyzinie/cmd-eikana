//
//  AboutPanel.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa

@MainActor
enum AboutPanel {
  static func show() {
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(options: options(info: Bundle.main.infoDictionary ?? [:]))
  }

  static func options(info: [String: Any]) -> [NSApplication.AboutPanelOptionKey: Any] {
    var options: [NSApplication.AboutPanelOptionKey: Any] = [
      .applicationName: "cmd-eikana",
      .credits: credits(),
    ]
    if let icon = NSImage(named: "AppIcon") {
      options[.applicationIcon] = icon
    }
    if let version = info["CFBundleShortVersionString"] as? String {
      options[.applicationVersion] = version
    }
    if let build = info["CFBundleVersion"] as? String {
      // Xcodeからのローカルビルドではコミットが指定されないことがある。
      if let commit = info["CmdEikanaCommit"] as? String, commit.count >= 7,
        commit.allSatisfy(\.isHexDigit)
      {
        options[.version] = "\(build) · \(commit.prefix(7))"
      } else {
        options[.version] = build
      }
    }
    return options
  }

  private static func credits() -> NSAttributedString {
    let text = NSMutableAttributedString()
    func link(_ title: String, to address: String) {
      guard let url = URL(string: address) else { return }
      text.append(NSAttributedString(string: title, attributes: [.link: url]))
    }

    link(
      NSLocalizedString("about.website", comment: "Project website"), to: "https://cmd-eikana.net/")
    text.append(NSAttributedString(string: "   ·   "))
    link("GitHub", to: "https://github.com/glyzinie/cmd-eikana")
    text.append(
      NSAttributedString(
        string: "\n" + NSLocalizedString("about.fork", comment: "Direct fork parent") + " "))
    link("dominion525/cmd-eikana", to: "https://github.com/dominion525/cmd-eikana")
    text.append(
      NSAttributedString(
        string: "\n" + NSLocalizedString("about.original", comment: "Original project") + " "))
    link("iMasanari/cmd-eikana", to: "https://github.com/iMasanari/cmd-eikana")

    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.lineSpacing = 3
    text.addAttributes(
      [.paragraphStyle: style, .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)],
      range: NSRange(location: 0, length: text.length))
    return text
  }
}
