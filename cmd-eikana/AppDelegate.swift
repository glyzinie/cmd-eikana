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
  private var keyEvent: KeyEvent?
  private var permissionsController: PermissionsController?
  private var statusItem: NSStatusItem?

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

    let general = GeneralSettings(defaults: defaults, loginItem: loginItem) { [weak self] visible in
      self?.setMenuVisible(visible)
    }
    let mappings = MappingStore(defaults: defaults)
    let applications = ApplicationList(defaults: defaults)
    let preferences = PreferenceWindowController.make(
      mappings: mappings, applications: applications, general: general)
    preferenceWindowController = preferences

    let keyEvent = KeyEvent(
      mappings: mappings, applications: applications, recorder: preferences.recorder)
    self.keyEvent = keyEvent
    let permissions = PermissionsController(
      environment: .live(), presenter: PermissionAlertPresenter(), watcher: keyEvent)
    permissionsController = permissions
    let workspace = NSWorkspace.shared
    workspace.notificationCenter.addObserver(
      self, selector: #selector(activeApplicationChanged(_:)),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    workspace.notificationCenter.addObserver(
      self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil)
    updateActiveApplication(workspace.frontmostApplication)
    permissions.start()
  }

  @objc private func activeApplicationChanged(_ notification: Notification) {
    let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    updateActiveApplication(app)
  }

  private func updateActiveApplication(_ app: NSRunningApplication?) {
    let id = app?.bundleIdentifier
    keyEvent?.updateActiveApp(id: id, name: app?.localizedName)
    permissionsController?.setSystemSettingsActive(id == "com.apple.systempreferences")
  }

  @objc private func didWake(_ notification: Notification) {
    permissionsController?.recheck()
  }

  private func setMenuVisible(_ visible: Bool) {
    if let statusItem {
      statusItem.isVisible = visible
      return
    }
    // アイコンを非表示にしている場合、起動時にはメニューも作らない。
    guard visible else { return }
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    self.statusItem = statusItem
    let menu = NSMenu()
    statusItem.button?.title = "⌘"
    statusItem.menu = menu
    addItem(
      to: menu,
      title: NSLocalizedString("about.menu.title", comment: "About menu item"),
      action: #selector(openAbout(_:)))
    addItem(
      to: menu,
      title: NSLocalizedString("preferences.menu.title", comment: "Preferences menu item"),
      action: #selector(openPreferences(_:)))
    addItem(
      to: menu,
      title: NSLocalizedString("permission.menu.title", comment: "Permissions menu item"),
      action: #selector(showPermissions(_:)))
    menu.addItem(.separator())
    addItem(to: menu, title: "Restart", action: #selector(restart(_:)))
    addItem(to: menu, title: "Quit", action: #selector(quit(_:)))
  }

  private func addItem(to menu: NSMenu, title: String, action: Selector) {
    let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
    item.target = self
  }

  func applicationWillTerminate(_ aNotification: Notification) {
    NSWorkspace.shared.notificationCenter.removeObserver(self)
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
