//
//  GeneralSettings.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Foundation

/// 一般設定。アイコンの表示状態はメニューと設定画面で同じ値を使う。
@MainActor
final class GeneralSettings {
  let loginItem: LoginItem
  private let defaults: UserDefaults
  private let onShowIconChange: (Bool) -> Void

  var showIcon: Bool {
    get { defaults.object(forKey: "showIcon") as? Bool ?? true }
    set {
      guard showIcon != newValue else { return }
      defaults.set(newValue, forKey: "showIcon")
      onShowIconChange(newValue)
    }
  }

  init(defaults: UserDefaults, loginItem: LoginItem, onShowIconChange: @escaping (Bool) -> Void) {
    self.defaults = defaults
    self.loginItem = loginItem
    self.onShowIconChange = onShowIconChange
    onShowIconChange(showIcon)
  }
}
