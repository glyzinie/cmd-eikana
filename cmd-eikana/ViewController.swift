//
//  ViewController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa
import ServiceManagement

@objc(ViewController)
class ViewController: NSViewController {
  @IBOutlet weak var showIcon: NSButton!
  @IBOutlet weak var lunchAtStartup: NSButton!

  var settings: GeneralSettings?

  private let loginMessage = PreferenceLayout.note("")
  private lazy var settingsButton = NSButton(
    title: NSLocalizedString("login.openSettings", comment: "Open Login Items"),
    target: self, action: #selector(openLoginItems))

  override func viewDidLoad() {
    super.viewDidLoad()

    guard let showIcon, let lunchAtStartup else { return }
    let heading = PreferenceLayout.heading(
      NSLocalizedString("general.title", comment: "General settings heading"))
    let iconHint = PreferenceLayout.note(
      NSLocalizedString("general.iconHint", comment: "Reopen when the icon is hidden"))
    let separator = NSBox()
    separator.boxType = .separator
    func option(_ button: NSButton, detail: NSTextField) -> NSStackView {
      button.font = .systemFont(ofSize: 13, weight: .medium)
      let text = NSStackView(views: [detail])
      text.edgeInsets = NSEdgeInsets(top: 0, left: 22, bottom: 0, right: 0)
      return PreferenceLayout.stack([button, text], spacing: 4)
    }
    let options = PreferenceLayout.stack(
      [
        option(showIcon, detail: iconHint), separator, option(lunchAtStartup, detail: loginMessage),
      ],
      spacing: 16)
    let buttons = NSStackView(views: [settingsButton, NSView()])
    let content = PreferenceLayout.stack(
      [heading, PreferenceLayout.group(options, padding: 16), buttons], spacing: 14)
    PreferenceLayout.install(content, in: view, fillHeight: false)
    NotificationCenter.default.addObserver(
      self, selector: #selector(applicationDidBecomeActive(_:)),
      name: NSApplication.didBecomeActiveNotification, object: nil)
  }

  override func viewWillAppear() {
    super.viewWillAppear()
    guard let settings else { return }
    showIcon.state = settings.showIcon ? .on : .off
    displayLoginItem(settings.loginItem.refresh())
  }

  @objc private func applicationDidBecomeActive(_ notification: Notification) {
    guard view.window?.isVisible == true, let settings else { return }
    displayLoginItem(settings.loginItem.refresh())
  }

  private func displayLoginItem(_ status: SMAppService.Status) {
    lunchAtStartup.allowsMixedState = status == .requiresApproval
    switch status {
    case .requiresApproval:
      lunchAtStartup.state = .mixed
      loginMessage.stringValue = NSLocalizedString("login.approval", comment: "Login item approval")
    default:
      lunchAtStartup.state = status == .enabled ? .on : .off
      if let error = settings?.loginItem.lastError {
        let message = NSLocalizedString("login.failed", comment: "Failed to change login item")
        loginMessage.stringValue = "\(message) \(error)"
      } else {
        loginMessage.stringValue = NSLocalizedString(
          "general.loginHint", comment: "Launch at login")
      }
    }
    settingsButton.isHidden = status != .requiresApproval && settings?.loginItem.lastError == nil
  }

  @objc private func openLoginItems() {
    SMAppService.openSystemSettingsLoginItems()
  }

  @IBAction func clickShowIcon(_ sender: AnyObject) {
    settings?.showIcon = showIcon.state == .on
  }

  @IBAction func clickLunchAtStartup(_ sender: AnyObject) {
    guard let settings else { return }
    let enable = !lunchAtStartup.allowsMixedState && lunchAtStartup.state == .on
    displayLoginItem(settings.loginItem.setEnabled(enable))
  }
}
