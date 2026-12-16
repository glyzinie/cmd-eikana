import Testing

@testable import cmd_eikana

@MainActor
private final class PermissionFixture: PermissionGuidePresenting, KeyEventWatching {
  var permissions = KeyEventPermissions(
    splitPermissions: true, axTrusted: true, allApplicationsTrusted: true,
    listenEventAccess: true, postEventAccess: true)
  var statuses: [KeyEventPermissionStatus] = []
  var requested = false
  var isWatching = false
  var canStart = true
  var starts = 0
  var stops = 0
  var onKeyboardEvent: (() -> Void)?

  func present(status: KeyEventPermissionStatus) { statuses.append(status) }
  func startWatching() -> Bool {
    starts += 1
    isWatching = canStart
    return isWatching
  }
  func stopWatching() {
    stops += 1
    isWatching = false
  }

  func makeController() -> PermissionsController {
    PermissionsController(
      environment: .init(
        permissions: { self.permissions },
        requestPermissions: { self.requested = true }),
      presenter: self, watcher: self)
  }
}

@MainActor
struct PermissionsControllerTests {
  @Test func notGrantedShowsGuideAndDoesNotStartWatching() {
    let fixture = PermissionFixture()
    fixture.permissions.axTrusted = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(fixture.requested)
    #expect(fixture.statuses == [.notGranted])
    #expect(fixture.starts == 0)
  }

  @Test func grantedStartsWatchingWithoutShowingGuide() {
    let fixture = PermissionFixture()
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    controller.refresh()
    #expect(fixture.statuses.isEmpty)
    #expect(fixture.starts == 1)
    #expect(controller.status == .granted)
  }

  @Test func limitedPermissionsNeverStartAnIncompleteTap() {
    let fixture = PermissionFixture()
    fixture.permissions.allApplicationsTrusted = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    fixture.onKeyboardEvent?()
    #expect(controller.status == .limited)
    #expect(fixture.starts == 0)
    fixture.permissions.allApplicationsTrusted = true
    controller.refresh()
    #expect(fixture.starts == 1)
    #expect(controller.status == .granted)
  }

  @Test func failedWatchIsReportedAndRetried() {
    let fixture = PermissionFixture()
    fixture.canStart = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(controller.status == .monitoringFailed)
    controller.showPermissionGuide(force: true)
    #expect(fixture.statuses.last == .monitoringFailed)
    fixture.canStart = true
    controller.refresh()
    #expect(controller.status == .granted)
  }

  @Test func failedTapWithoutListeningAccessOffersInputMonitoringAndRecovers() {
    let fixture = PermissionFixture()
    fixture.permissions.listenEventAccess = false
    fixture.canStart = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(fixture.statuses == [.inputMonitoring])
    #expect(controller.status.settingsPane == "Privacy_ListenEvent")
    #expect(!fixture.isWatching)

    fixture.permissions.listenEventAccess = true
    fixture.canStart = true
    controller.refresh()
    #expect(fixture.isWatching)
    #expect(controller.status == .granted)
    #expect(fixture.starts == 2)
  }

  @Test func permissionsChangeInvalidatesKeyboardEvidenceAndRecreatesTap() {
    let fixture = PermissionFixture()
    fixture.permissions.listenEventAccess = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(controller.status == .waitingForInput)
    fixture.onKeyboardEvent?()
    #expect(controller.status == .granted)
    fixture.permissions.postEventAccess = false
    controller.refresh()
    fixture.onKeyboardEvent?()
    #expect(!fixture.isWatching)
    #expect(controller.status == .pending)
    fixture.permissions.postEventAccess = true
    controller.refresh()
    #expect(controller.status == .waitingForInput)
    #expect(fixture.starts == 2)
    fixture.permissions.listenEventAccess = true
    controller.refresh()
    #expect(fixture.starts == 3)
    #expect(controller.status == .granted)
  }

  @Test func disabledTapLosesEvidenceAndIsRetried() {
    let fixture = PermissionFixture()
    fixture.permissions.listenEventAccess = false
    let controller = fixture.makeController()
    controller.start()
    fixture.onKeyboardEvent?()
    fixture.isWatching = false
    controller.refresh()
    #expect(fixture.starts == 2)
    #expect(controller.status == .waitingForInput)
    controller.stop()
    #expect(!fixture.isWatching)
    #expect(fixture.onKeyboardEvent == nil)
  }

  @Test func guideIsShownOnlyOnceUnlessForced() {
    let fixture = PermissionFixture()
    fixture.permissions.axTrusted = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    controller.showPermissionGuide()
    #expect(fixture.statuses == [.notGranted])
    controller.showPermissionGuide(force: true)
    #expect(fixture.statuses == [.notGranted, .notGranted])
  }
}
