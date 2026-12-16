//
//  PermissionsControllerTests.swift
//  cmd-eikanaTests
//

import Testing

@testable import cmd_eikana

@MainActor
private final class RecordingPermissionPresenter: PermissionGuidePresenting {
  var statuses: [KeyEventPermissionStatus] = []

  func present(status: KeyEventPermissionStatus) {
    statuses.append(status)
  }
}

@MainActor
@Suite(.serialized)
struct PermissionsControllerTests {

  private func makeEnvironment(
    splitPermissions: Bool = true,
    axTrusted: Bool,
    listenEventAccess: Bool = false,
    postEventAccess: Bool = false,
    requestPermissions: @escaping () -> Void = {}
  ) -> PermissionsController.Environment {
    PermissionsController.Environment(
      splitPermissions: { splitPermissions },
      axTrusted: { axTrusted },
      listenEventAccess: { listenEventAccess },
      postEventAccess: { postEventAccess },
      requestPermissions: requestPermissions
    )
  }

  @Test func notGrantedShowsGuideAndDoesNotStartWatching() {
    let presenter = RecordingPermissionPresenter()
    var requested = false
    var watchCount = 0

    let controller = PermissionsController(
      environment: makeEnvironment(
        axTrusted: false,
        requestPermissions: { requested = true }
      ),
      presenter: presenter,
      startWatching: {
        watchCount += 1
        return false
      }
    )

    controller.start()
    defer { controller.stop() }

    #expect(requested)
    #expect(presenter.statuses == [.notGranted])
    #expect(watchCount == 0)
  }

  @Test func grantedStartsWatchingWithoutShowingGuide() {
    let presenter = RecordingPermissionPresenter()
    var watchCount = 0

    let controller = PermissionsController(
      environment: makeEnvironment(
        axTrusted: true,
        postEventAccess: true
      ),
      presenter: presenter,
      startWatching: {
        watchCount += 1
        return true
      }
    )

    controller.start()
    defer { controller.stop() }

    #expect(presenter.statuses.isEmpty)
    #expect(watchCount == 1)
    #expect(controller.status == .granted)
  }

  @Test func limitedShowsLimitedGuideAndStartsTapForDetection() {
    let presenter = RecordingPermissionPresenter()
    var watchCount = 0

    let controller = PermissionsController(
      environment: makeEnvironment(
        axTrusted: true,
        postEventAccess: false
      ),
      presenter: presenter,
      startWatching: {
        watchCount += 1
        return true
      }
    )

    controller.start()
    defer { controller.stop() }

    #expect(presenter.statuses == [.limited])
    #expect(watchCount == 1)
    #expect(controller.status == .limited)

    controller.recordEventReceived()
    #expect(controller.status == .granted)
  }

  @Test func guideIsShownOnlyOnceUnlessForced() {
    let presenter = RecordingPermissionPresenter()

    let controller = PermissionsController(
      environment: makeEnvironment(axTrusted: false),
      presenter: presenter,
      startWatching: { false }
    )

    controller.start()
    defer { controller.stop() }

    controller.showPermissionGuide()
    #expect(presenter.statuses == [.notGranted])

    controller.showPermissionGuide(force: true)
    #expect(presenter.statuses == [.notGranted, .notGranted])
  }
}
