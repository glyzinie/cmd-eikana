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

@MainActor var statusItem = NSStatusBar.system.statusItem(
  withLength: CGFloat(NSStatusItem.variableLength))

@main
@MainActor
@objc(AppDelegate)
class AppDelegate: NSObject, NSApplicationDelegate {

  var preferenceWindowController: PreferenceWindowController?
  let keyEvent = KeyEvent()
  var permissionsController: PermissionsController?

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    // テストホストでは実際のログイン項目、ユーザー設定や権限に触れない。
    let environment = ProcessInfo.processInfo.environment
    guard environment["CMD_EIKANA_TESTING"] != "1",
      environment["XCTestConfigurationFilePath"] == nil
    else { return }

    ////////////////////////////
    // 保存データの読み込み
    ////////////////////////////

    let userDefaults = UserDefaults.standard
    userDefaults.register(defaults: ["showIcon": true])
    LoginItem.shared.configureAtLaunch(
      currentVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)

    // 除外アプリ設定
    if let exclusionAppsListData = userDefaults.object(forKey: "exclusionApps")
      as? [[AnyHashable: Any]]
    {
      for val in exclusionAppsListData {
        if let exclusionApps = AppData(dictionary: val) {
          exclusionAppsList.append(exclusionApps)
        }
      }

      for val in exclusionAppsList {
        exclusionAppsDict[val.id] = val.name
      }
    }

    // ショートカット設定
    if let keyMappingListData = userDefaults.array(forKey: "mappings") {
      keyMappingList = keyMappingListData.compactMap { value in
        guard let dictionary = value as? [AnyHashable: Any] else { return nil }
        return KeyMapping(dictionary: dictionary)
      }
    } else {
      if let oneShotModifiersData = userDefaults.array(forKey: "oneShotModifiers") {
        // v2.0.xからの引き継ぎ
        keyMappingList = oneShotModifiersData.compactMap { value in
          guard let dictionary = value as? [AnyHashable: Any] else { return nil }
          return KeyMapping(legacyDictionary: dictionary)
        }
        userDefaults.removeObject(forKey: "oneShotModifiers")
      } else {
        // 初期設定（左右のコマンドキー単体で英数/かな）
        keyMappingList = [
          KeyMapping(input: KeyboardShortcut(keyCode: 55), output: KeyboardShortcut(keyCode: 102)),
          KeyMapping(input: KeyboardShortcut(keyCode: 54), output: KeyboardShortcut(keyCode: 104)),
        ]
      }

      saveKeyMappings()
    }
    keyMappingListToShortcutList()

    ////////////////////////////
    // UIの初期化
    ////////////////////////////

    preferenceWindowController = PreferenceWindowController.getInstance()

    let menu = NSMenu()
    statusItem.button?.title = "⌘"
    statusItem.menu = menu
    statusItem.isVisible = userDefaults.bool(forKey: "showIcon")

    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"

    menu.addItem(
      withTitle: "About cmd-eikana \(version)", action: #selector(AppDelegate.open(_:)),
      keyEquivalent: ""
    )
    menu.addItem(
      withTitle: "Preferences...", action: #selector(AppDelegate.openPreferencesSerector(_:)),
      keyEquivalent: "")
    menu.addItem(
      withTitle: NSLocalizedString("permission.menu.title", comment: "Permissions menu item"),
      action: #selector(AppDelegate.showPermissions(_:)), keyEquivalent: "")
    menu.addItem(NSMenuItem.separator())
    menu.addItem(
      withTitle: "Restart", action: #selector(AppDelegate.restart(_:)), keyEquivalent: "")
    menu.addItem(withTitle: "Quit", action: #selector(AppDelegate.quit(_:)), keyEquivalent: "")

    keyEvent.start()

    let permissionsController = PermissionsController(
      environment: .live(),
      presenter: PermissionAlertPresenter(),
      watcher: keyEvent
    )
    self.permissionsController = permissionsController
    permissionsController.start()
  }

  func applicationWillTerminate(_ aNotification: Notification) {
    permissionsController?.stop()
  }

  func applicationDidResignActive(_ notification: Notification) {
    activeKeyTextField?.blur()
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    preferenceWindowController?.showAndActivate(self)
    return false
  }

  // 保存されたUserDefaultを全削除する。
  func resetUserDefault() {
    guard let appDomain = Bundle.main.bundleIdentifier else { return }
    UserDefaults.standard.removePersistentDomain(forName: appDomain)
  }

  @IBAction func open(_ sender: NSButton) {
    if let checkURL = URL(string: "https://glyzinie.github.io/cmd-eikana/") {
      if NSWorkspace.shared.open(checkURL) {
        print("url successfully opened")
      }
    } else {
      print("invalid url")
    }
  }
  @IBAction func openPreferencesSerector(_ sender: NSButton) {
    preferenceWindowController?.showAndActivate(self)
  }
  @IBAction func showPermissions(_ sender: Any?) {
    permissionsController?.showPermissionGuide(force: true)
  }

  @IBAction func launch(_ sender: NSButton) {
    if sender.state.rawValue == 0 {
      sender.state = NSControl.StateValue(rawValue: 1)
    } else {
      sender.state = NSControl.StateValue(rawValue: 0)
    }
  }

  @IBAction func restart(_ sender: NSButton) {
    let url = URL(fileURLWithPath: Bundle.main.resourcePath!)
    let path = url.deletingLastPathComponent().deletingLastPathComponent().absoluteString
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = [path]
    do {
      try task.run()
    } catch {
      print("failed to restart app: \(error)")
    }
    NSApplication.shared.terminate(self)
  }

  @IBAction func quit(_ sender: NSButton) {
    NSApplication.shared.terminate(self)
  }
}
