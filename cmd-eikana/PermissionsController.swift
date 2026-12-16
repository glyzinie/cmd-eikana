//
//  PermissionsController.swift
//  cmd-eikana
//
//  MIT License
//  Copyright (c) 2026 Wis
//

import Cocoa
@preconcurrency import ApplicationServices
@preconcurrency import CoreGraphics

@MainActor
protocol PermissionGuidePresenting: AnyObject {
  func present(status: KeyEventPermissionStatus)
}

@MainActor
final class PermissionsController: NSObject {
  struct Environment {
    var splitPermissions: () -> Bool
    var axTrusted: () -> Bool
    var listenEventAccess: () -> Bool
    var postEventAccess: () -> Bool
    var requestPermissions: () -> Void
  }

  private let environment: Environment
  private let presenter: PermissionGuidePresenting
  private let startWatching: () -> Bool

  private var timer: Timer?
  private var trustedAtLaunch = false
  private var hasHeardEvent = false
  private var guideShown = false

  init(
    environment: Environment,
    presenter: PermissionGuidePresenting,
    startWatching: @escaping () -> Bool
  ) {
    self.environment = environment
    self.presenter = presenter
    self.startWatching = startWatching
    super.init()
  }

  var status: KeyEventPermissionStatus {
    resolveKeyEventPermissionStatus(
      splitPermissions: environment.splitPermissions(),
      axTrusted: environment.axTrusted(),
      listenEventAccess: environment.listenEventAccess(),
      postEventAccess: environment.postEventAccess(),
      heardEvent: hasHeardEvent,
      trustedAtLaunch: trustedAtLaunch)
  }

  func start() {
    trustedAtLaunch = environment.axTrusted()
    environment.requestPermissions()

    let current = status
    if environment.splitPermissions(), current != .granted {
      showPermissionGuide()
    }

    if current == .granted {
      if !startWatching() {
        scheduleTimer()
      }
    } else {
      if current == .limited || current == .pending {
        _ = startWatching()
      }
      scheduleTimer()
    }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
  }

  func recordEventReceived() {
    hasHeardEvent = true
  }

  func showPermissionGuide(force: Bool = false) {
    if !force && guideShown {
      return
    }
    guideShown = true
    presenter.present(status: status)
  }

  private func scheduleTimer() {
    guard timer == nil else { return }
    timer = Timer.scheduledTimer(
      timeInterval: 1.0,
      target: self,
      selector: #selector(PermissionsController.checkPermission(_:)),
      userInfo: nil,
      repeats: true)
  }

  @objc private func checkPermission(_ timer: Timer) {
    let current = status
    switch current {
    case .granted:
      if startWatching() {
        stop()
      }
    case .limited, .pending:
      // Choose Apps でも AXIsProcessTrusted は true になるため、
      // タップを作って実際にイベントが届くかでフルコントロールを判定する。
      if environment.axTrusted() {
        _ = startWatching()
      }
    case .notGranted:
      break
    }
  }
}

extension PermissionsController.Environment {
  @MainActor
  static func live() -> Self {
    Self(
      splitPermissions: {
        if #available(macOS 27.3, *) {
          return true
        }
        return false
      },
      axTrusted: {
        AXIsProcessTrusted()
      },
      listenEventAccess: {
        CGPreflightListenEventAccess()
      },
      postEventAccess: {
        CGPreflightPostEventAccess()
      },
      requestPermissions: {
        if !CGPreflightListenEventAccess() {
          _ = CGRequestListenEventAccess()
        }

        if #available(macOS 27.3, *) {
          if !CGPreflightPostEventAccess() {
            _ = CGRequestPostEventAccess()
          }
          // kAXTrustedCheckOptionTargetBundleIdentifier / kAXTrustedCheckTargetAllApplications
          // は macOS 27.3 SDK で追加されたため、SDK 27.0 (Xcode 27.1) でもビルドできるよう
          // 文字列キーと値で指定する。
          let options: [String: Any] = [
            "AXTrustedCheckOptionPrompt": true,
            "AXTrustedCheckOptionTargetBundleIdentifier": "*",
          ]
          _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        } else {
          let options: CFDictionary = ["AXTrustedCheckOptionPrompt": true] as NSDictionary
          _ = AXIsProcessTrustedWithOptions(options)
        }
      }
    )
  }
}
