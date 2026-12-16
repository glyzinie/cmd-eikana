import Cocoa
import Testing

@testable import cmd_eikana

@MainActor
struct AboutPanelTests {
  @Test func includesTheBuildAndShortCommitFromTheBundle() {
    _ = NSApplication.shared
    let options = AboutPanel.options(info: [
      "CFBundleShortVersionString": "0.0.1",
      "CFBundleVersion": "41.1",
      "CmdEikanaCommit": "e1a52514d5f4ef7086252a8e37615eb611ebba77",
    ])
    #expect(options[.applicationVersion] as? String == "0.0.1")
    #expect(options[.version] as? String == "41.1 · e1a5251")
  }

  @Test func localBuildUsesBundleVersionWithoutAnUnresolvedPlaceholder() {
    _ = NSApplication.shared
    let local = AboutPanel.options(info: ["CFBundleVersion": "20"])
    #expect(local[.version] as? String == "20")
    for revision in ["", "$(CMD_EIKANA_COMMIT)", "abc123", "not-a-sha"] {
      let options = AboutPanel.options(info: ["CFBundleVersion": "20", "CmdEikanaCommit": revision])
      #expect(options[.version] as? String == "20")
    }
  }

  @Test func creditsLinkToWebsiteRepositoryAndBothUpstreamProjects() throws {
    _ = NSApplication.shared
    let options = AboutPanel.options(info: [:])
    let credits = try #require(options[.credits] as? NSAttributedString)
    var links: [String] = []
    credits.enumerateAttribute(.link, in: NSRange(location: 0, length: credits.length)) {
      attribute, _, _ in
      if let url = attribute as? URL { links.append(url.absoluteString) }
    }
    #expect(
      links == [
        "https://cmd-eikana.net/",
        "https://github.com/glyzinie/cmd-eikana",
        "https://github.com/dominion525/cmd-eikana",
        "https://github.com/iMasanari/cmd-eikana",
      ])
  }
}
