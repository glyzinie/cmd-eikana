//
//  PermissionTests.swift
//  cmd-eikanaTests
//

import Testing

@testable import cmd_eikana

struct PermissionTests {

  @Test func legacyRequiresAccessibilityAndInputMonitoring() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: false,
        axTrusted: true,
        listenEventAccess: true,
        postEventAccess: false,
        heardEvent: false,
        trustedAtLaunch: true
      ) == .granted)
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: false,
        axTrusted: true,
        listenEventAccess: false,
        postEventAccess: true,
        heardEvent: true,
        trustedAtLaunch: true
      ) == .notGranted)
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: false,
        axTrusted: false,
        listenEventAccess: true,
        postEventAccess: true,
        heardEvent: true,
        trustedAtLaunch: false
      ) == .notGranted)
  }

  @Test func splitPermissionsRequiresAccessibilityTrust() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: true,
        axTrusted: false,
        listenEventAccess: true,
        postEventAccess: true,
        heardEvent: true,
        trustedAtLaunch: false
      ) == .notGranted)
  }

  @Test func fullOverrideIsGrantedByPostEventAccess() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: true,
        axTrusted: true,
        listenEventAccess: false,
        postEventAccess: true,
        heardEvent: false,
        trustedAtLaunch: true
      ) == .granted)
  }

  @Test func heardEventProvesFullOverride() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: true,
        axTrusted: true,
        listenEventAccess: false,
        postEventAccess: false,
        heardEvent: true,
        trustedAtLaunch: false
      ) == .granted)
  }

  @Test func chooseAppsAtLaunchIsLimited() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: true,
        axTrusted: true,
        listenEventAccess: false,
        postEventAccess: false,
        heardEvent: false,
        trustedAtLaunch: true
      ) == .limited)
  }

  @Test func grantDuringSessionIsPendingUntilEventArrives() {
    #expect(
      resolveKeyEventPermissionStatus(
        splitPermissions: true,
        axTrusted: true,
        listenEventAccess: false,
        postEventAccess: false,
        heardEvent: false,
        trustedAtLaunch: false
      ) == .pending)
  }
}
