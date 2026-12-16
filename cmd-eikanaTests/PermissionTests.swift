import Cocoa
import Testing

@testable import cmd_eikana

struct PermissionTests {
  private var permissions = KeyEventPermissions(
    splitPermissions: true, axTrusted: true, allApplicationsTrusted: true,
    listenEventAccess: true, postEventAccess: true)

  @Test func legacyShowsTheMissingPermission() {
    var state = permissions
    state.splitPermissions = false
    state.axTrusted = false
    state.listenEventAccess = false
    state.postEventAccess = false
    #expect(state.missingPermission == .legacyAccessibility)
    state.axTrusted = true
    #expect(state.missingPermission == .inputMonitoring)
    #expect(state.missingPermission?.settingsPane == "Privacy_ListenEvent")
    state.listenEventAccess = true
    #expect(state.missingPermission == nil)
  }

  @Test func splitPermissionsRequiresAccessibilityTrust() {
    var state = permissions
    state.axTrusted = false
    #expect(state.missingPermission == .notGranted)
  }

  @Test func chooseAppsIsInsufficientEvenWithPostingAccess() {
    var state = permissions
    state.allApplicationsTrusted = false
    #expect(state.missingPermission == .limited)
  }

  @Test func receivingInputDoesNotReplacePostingAccess() {
    var state = permissions
    state.postEventAccess = false
    #expect(state.missingPermission == .pending)
  }

  @Test func fullOverrideCanStartTapToConfirmKeyboardInput() {
    var state = permissions
    state.listenEventAccess = false
    #expect(state.missingPermission == nil)
    #expect(KeyEventPermissionStatus.waitingForInput.settingsPane == "Privacy_ListenEvent")
  }

  @MainActor
  @Test func permissionGuideIdentifiesTheRunningCopyAndOffersRelevantSettings() {
    _ = NSApplication.shared
    let presenter = PermissionAlertPresenter()
    let panes: [(KeyEventPermissionStatus, String?)] = [
      (.granted, nil), (.monitoringFailed, nil),
      (.notGranted, "Privacy_Accessibility"), (.legacyAccessibility, "Privacy_Accessibility"),
      (.limited, "Privacy_Accessibility"), (.pending, "Privacy_Accessibility"),
      (.inputMonitoring, "Privacy_ListenEvent"), (.waitingForInput, "Privacy_ListenEvent"),
    ]
    for (status, pane) in panes {
      let alert = presenter.makeAlert(status: status)
      #expect(alert.informativeText.contains(Bundle.main.bundleURL.path))
      #expect(status.settingsPane == pane)
      #expect(alert.buttons.count == (pane == nil ? 1 : 2))
    }
  }
}
