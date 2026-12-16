import Foundation
import Testing

@testable import cmd_eikana

@MainActor
struct ApplicationListTests {
  private let storage = TestDefaults()

  @Test func recentAppsAreUniqueMostRecentFirstAndNotSaved() {
    let apps = ApplicationList(defaults: storage.defaults)
    for index in 0...10 { apps.remember(id: "\(index)", name: "App \(index)") }
    #expect(apps.count == 10)
    #expect(apps.item(at: 0)?.id == "10")
    #expect(apps.item(at: 9)?.id == "1")
    apps.remember(id: "3", name: "Renamed")
    #expect(apps.count == 10)
    #expect(apps.item(at: 0)?.name == "Renamed")
    #expect(apps.item(at: 1)?.id == "10")
    apps.remember(id: "3", name: "Renamed")
    apps.remember(id: "3", name: "New Name")
    #expect(apps.count == 10)
    #expect(apps.item(at: 0)?.name == "New Name")
    #expect(apps.item(at: 1)?.id == "10")
    #expect(storage.defaults.object(forKey: "exclusionApps") == nil)
  }

  @Test func exclusionTakesEffectImmediatelyAndSurvivesRelaunch() {
    let apps = ApplicationList(defaults: storage.defaults)
    apps.remember(id: "first", name: "First")
    apps.remember(id: "second", name: "Second")
    apps.setExcluded(true, at: 1)
    apps.remember(id: "first", name: "First")
    #expect(apps.count == 2)
    #expect(apps.item(at: 0)?.id == "first")
    #expect(apps.item(at: 0)?.isExcluded == true)
    #expect(apps.isExcluded("first"))
    #expect(!apps.isExcluded("second"))
    #expect(!apps.isExcluded(nil))

    let restored = ApplicationList(defaults: storage.defaults)
    #expect(restored.count == 1)
    #expect(restored.isExcluded("first"))
    restored.setExcluded(false, at: 0)
    #expect(!restored.isExcluded("first"))
    #expect(restored.item(at: 0)?.isExcluded == false)
    #expect(ApplicationList(defaults: storage.defaults).count == 0)
  }

  @Test func activeAppExclusionTracksBothSwitchesAndEdits() {
    let apps = ApplicationList(defaults: storage.defaults)
    apps.remember(id: "editor", name: "Editor")
    apps.activeBundleID = "editor"
    #expect(!apps.isActiveAppExcluded)
    apps.setExcluded(true, at: 0)
    #expect(apps.isActiveAppExcluded)
    apps.activeBundleID = nil
    #expect(!apps.isActiveAppExcluded)
    apps.activeBundleID = "other"
    #expect(!apps.isActiveAppExcluded)
    apps.activeBundleID = "editor"
    #expect(apps.isActiveAppExcluded)
    apps.setExcluded(false, at: 0)
    #expect(!apps.isActiveAppExcluded)
  }

  @Test func removingAnExclusionKeepsTheTenMostRecentApps() {
    storage.defaults.set([["id": "old", "name": "Old"]], forKey: "exclusionApps")
    let apps = ApplicationList(defaults: storage.defaults)
    for i in 0..<10 { apps.remember(id: "\(i)", name: "App \(i)") }
    #expect(apps.count == 11)
    apps.setExcluded(false, at: 0)
    #expect(apps.count == 10)
    #expect(apps.item(at: 0)?.id == "old")
    #expect(apps.item(at: 1)?.id == "9")
    #expect(apps.item(at: 9)?.id == "1")
    #expect(ApplicationList(defaults: storage.defaults).count == 0)
  }

  @Test func malformedRowsDuplicatesAndStaleIndicesAreSafe() {
    let valid = ["name": "First", "id": "first"]
    storage.defaults.set(
      [valid, "invalid", ["id": "missingName"], valid] as [Any], forKey: "exclusionApps")
    let apps = ApplicationList(defaults: storage.defaults)
    apps.setExcluded(false, at: -1)
    apps.setExcluded(false, at: apps.count)
    apps.setExcluded(true, at: 0)
    #expect(apps.count == 1)
    #expect(apps.isExcluded("first"))
    #expect(apps.item(at: -1) == nil)
    #expect(apps.item(at: 1) == nil)
  }
}
