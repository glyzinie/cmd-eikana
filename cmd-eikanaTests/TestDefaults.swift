import Foundation

/// テストごとに別のドメインを使い、アプリ本体の設定には触れない。
final class TestDefaults {
  private let name = "net.cmd-eikanaTests.\(UUID().uuidString)"
  let defaults: UserDefaults

  init() {
    defaults = UserDefaults(suiteName: name)!
  }

  deinit {
    defaults.removePersistentDomain(forName: name)
  }
}
