//
//  AppDelegate.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//  Copyright (c) 2025 Dominion525
//  Copyright (c) 2026 Wis
//

import Cocoa

@main
@MainActor
@objc(AppDelegate)
class AppDelegate: NSObject, NSApplicationDelegate {
  private var preferenceWindowController: PreferenceWindowController?
  private var permissionsController: PermissionsController?
  private lazy var statusItem = NSStatusBar.system.statusItem(
    withLength: NSStatusItem.variableLength)

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    // テストホストでは実際のログイン項目、ユーザー設定や権限に触れない。
    let environment = ProcessInfo.processInfo.environment
    guard environment["CMD_EIKANA_TESTING"] != "1",
      environment["XCTestConfigurationFilePath"] == nil
    else { return }

    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    let defaults = UserDefaults.standard
    let loginItem = LoginItem.live(defaults: defaults)
    loginItem.configureAtLaunch(currentVersion: version)

    configureMenu()
    let general = GeneralSettings(defaults: defaults, loginItem: loginItem) { [weak self] visible in
      self?.statusItem.isVisible = visible
    }
    let mappings = MappingStore(defaults: defaults)
    let applications = ApplicationList(defaults: defaults)
    let preferences = PreferenceWindowController.make(
      mappings: mappings, applications: applications, general: general)
    preferenceWindowController = preferences

    let keyEvent = KeyEvent(
      mappings: mappings, applications: applications, recorder: preferences.recorder)
    keyEvent.startTrackingApplications()
    let permissions = PermissionsController(
      environment: .live(), presenter: PermissionAlertPresenter(), watcher: keyEvent)
    permissionsController = permissions
    permissions.start()
  }

  private func configureMenu() {
    let menu = NSMenu()
    statusItem.button?.title = "⌘"
    statusItem.menu = menu
    menu.addItem(
      withTitle: NSLocalizedString("about.menu.title", comment: "About menu item"),
      action: #selector(openAbout(_:)), keyEquivalent: ""
    ).target = self
    menu.addItem(
      withTitle: "Preferences...", action: #selector(openPreferences(_:)), keyEquivalent: "")
    menu.addItem(
      withTitle: NSLocalizedString("permission.menu.title", comment: "Permissions menu item"),
      action: #selector(showPermissions(_:)), keyEquivalent: "")
    menu.addItem(.separator())
    menu.addItem(withTitle: "Restart", action: #selector(restart(_:)), keyEquivalent: "")
    menu.addItem(withTitle: "Quit", action: #selector(quit(_:)), keyEquivalent: "")
  }

  func applicationWillTerminate(_ aNotification: Notification) {
    permissionsController?.stop()
  }

  func applicationDidResignActive(_ notification: Notification) {
    preferenceWindowController?.recorder.finish()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    preferenceWindowController?.showAndActivate(self)
    return false
  }

  @IBAction func openAbout(_ sender: Any?) {
    preferenceWindowController?.recorder.finish()
    AboutPanel.show()
  }

  @objc private func openPreferences(_ sender: NSMenuItem) {
    preferenceWindowController?.showAndActivate(self)
  }

  @objc private func showPermissions(_ sender: NSMenuItem) {
    preferenceWindowController?.recorder.finish()
    permissionsController?.showPermissionGuide(force: true)
  }

  @objc private func restart(_ sender: NSMenuItem) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = [Bundle.main.bundleURL.absoluteString]
    do {
      try task.run()
    } catch {
      print("failed to restart app: \(error)")
      return
    }
    NSApplication.shared.terminate(self)
  }

  @objc private func quit(_ sender: NSMenuItem) {
    NSApplication.shared.terminate(self)
  }
}
