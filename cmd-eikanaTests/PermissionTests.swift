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
}
