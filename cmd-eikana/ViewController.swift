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

  private let loginMessage = NSTextField(wrappingLabelWithString: "")
  private lazy var settingsButton = NSButton(
    title: NSLocalizedString("login.openSettings", comment: "Open Login Items"),
    target: self, action: #selector(openLoginItems))

  override func viewDidLoad() {
    super.viewDidLoad()

    loginMessage.textColor = .secondaryLabelColor
    loginMessage.translatesAutoresizingMaskIntoConstraints = false
    settingsButton.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(loginMessage)
    view.addSubview(settingsButton)
    NSLayoutConstraint.activate([
      loginMessage.topAnchor.constraint(equalTo: view.topAnchor, constant: 70),
      loginMessage.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
      loginMessage.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
      settingsButton.topAnchor.constraint(equalTo: loginMessage.bottomAnchor, constant: 8),
      settingsButton.leadingAnchor.constraint(equalTo: loginMessage.leadingAnchor),
    ])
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
        loginMessage.stringValue = ""
      }
    }
    settingsButton.isHidden = loginMessage.stringValue.isEmpty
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
