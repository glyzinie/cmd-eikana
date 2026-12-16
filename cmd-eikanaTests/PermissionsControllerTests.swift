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
  var observations = 0
  var checks = 0
  var onWatchFailure: (() -> Void)?
  var onKeyboardEvent: (() -> Void)? {
    didSet {
      if onKeyboardEvent != nil { observations += 1 }
    }
  }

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
        permissions: {
          self.checks += 1
          return self.permissions
        },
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
    #expect(fixture.onKeyboardEvent == nil)
  }

  @Test func steadyMonitoringChecksLessOftenAndSettingsChangesRefreshImmediately() {
    let fixture = PermissionFixture()
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(controller.checkInterval == 60)
    for _ in 0..<100 { controller.setSystemSettingsActive(false) }
    #expect(fixture.checks == 1)
    controller.setSystemSettingsActive(true)
    #expect(fixture.checks == 2)
    #expect(controller.checkInterval == 10)
    #expect(fixture.starts == 1)
    fixture.permissions.postEventAccess = false
    controller.setSystemSettingsActive(false)
    #expect(fixture.checks == 3)
    #expect(controller.status == .pending)
    #expect(!fixture.isWatching)
    #expect(controller.checkInterval == 1)

    fixture.permissions.postEventAccess = true
    controller.recheck()
    #expect(fixture.isWatching)
    #expect(fixture.starts == 2)
    #expect(controller.checkInterval == 60)
  }

  @Test func prolongedDenialSlowsRetriesUntilUserActionOrRecovery() {
    let fixture = PermissionFixture()
    fixture.permissions.axTrusted = false
    let controller = fixture.makeController()
    defer { controller.stop() }
    controller.start()
    #expect(controller.checkInterval == 1)
    for _ in 0..<10 { controller.refresh() }
    #expect(controller.checkInterval == 5)
    for _ in 0..<10 { controller.refresh() }
    #expect(controller.checkInterval == 30)
    #expect(fixture.starts == 0)
    controller.showPermissionGuide(force: true)
    #expect(controller.checkInterval == 1)
    controller.setSystemSettingsActive(true)
    for _ in 0..<40 { controller.refresh() }
    #expect(controller.checkInterval == 5)
    fixture.permissions.axTrusted = true
    controller.setSystemSettingsActive(false)
    #expect(fixture.isWatching)
    #expect(controller.checkInterval == 60)
  }

  @Test func startingInSystemSettingsAndRestartingNeverDuplicatesTheWatcher() {
    let fixture = PermissionFixture()
    let controller = fixture.makeController()
    controller.setSystemSettingsActive(true)
    #expect(fixture.checks == 0)
    controller.start()
    #expect(controller.checkInterval == 10)
    #expect(fixture.starts == 1)
    controller.stop()
    controller.start()
    #expect(controller.checkInterval == 60)
    #expect(fixture.starts == 2)
    controller.stop()
    controller.setSystemSettingsActive(true)
    #expect(!fixture.isWatching)
    #expect(fixture.checks == 2)
  }

  @Test func timerDoesNotRetainMonitoringAfterTheLastOwnerGoesAway() {
    let fixture = PermissionFixture()
    fixture.permissions.listenEventAccess = false
    var controller: PermissionsController? = fixture.makeController()
    weak let reference = controller
    controller?.start()
    #expect(fixture.isWatching)
    #expect(fixture.onKeyboardEvent != nil)
    controller = nil
    #expect(reference == nil)
    #expect(!fixture.isWatching)
    #expect(fixture.stops == 1)
    #expect(fixture.onKeyboardEvent == nil)
    #expect(fixture.onWatchFailure == nil)
  }

  @Test func onlyTheFirstKeyboardEventIsNeededUntilTheTapChanges() throws {
    let fixture = PermissionFixture()
    fixture.permissions.listenEventAccess = false
    let controller = fixture.makeController()
    defer { controller.stop() }

    controller.start()
    controller.refresh()
    #expect(controller.status == .waitingForInput)
    #expect(fixture.observations == 1)
    let confirm = try #require(fixture.onKeyboardEvent)
    confirm()
    #expect(fixture.onKeyboardEvent == nil)
    controller.refresh()
    #expect(controller.status == .granted)
    #expect(fixture.onKeyboardEvent == nil)
    #expect(fixture.starts == 1)

    fixture.isWatching = false
    controller.refresh()
    #expect(controller.status == .waitingForInput)
    #expect(fixture.onKeyboardEvent != nil)
    #expect(fixture.observations == 2)
    fixture.permissions.axTrusted = false
    controller.refresh()
    #expect(fixture.onKeyboardEvent == nil)
    confirm()
    #expect(controller.status == .notGranted)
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

  @Test func interruptedMonitoringRetriesImmediatelyAndStopsWithTheController() throws {
    let fixture = PermissionFixture()
    let controller = fixture.makeController()
    controller.start()
    let interrupted = try #require(fixture.onWatchFailure)
    fixture.isWatching = false
    fixture.canStart = false
    interrupted()
    #expect(fixture.starts == 2)
    #expect(controller.status == .monitoringFailed)
    #expect(controller.checkInterval == 1)
    fixture.canStart = true
    controller.refresh()
    #expect(fixture.starts == 3)
    #expect(controller.status == .granted)
    controller.stop()
    #expect(fixture.onWatchFailure == nil)
    interrupted()
    #expect(fixture.starts == 3)
    #expect(!fixture.isWatching)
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
