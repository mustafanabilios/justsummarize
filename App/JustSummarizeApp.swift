import Core
import SwiftData
import SwiftUI

@main
struct JustSummarizeApp: App {
    @State private var model: AppModel

    init() {
        LaunchArguments.apply()
        Theme.applyNavigationAppearance()
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.accent)
                .fontDesign(.rounded)
        }
        .modelContainer(Persistence.shared)
    }
}

/// Switches used only by UI tests and screenshot capture.
enum LaunchArguments {
    static func has(_ flag: String) -> Bool { CommandLine.arguments.contains(flag) }

    static func apply() {
        guard has("-resetState") else { return }
        for key in SharedContainer.defaults.dictionaryRepresentation().keys
        where ["settings.", "stats.", "usage.", "credits.", "entitlement.", "migration.", "preview.", "account.", "sync."].contains(where: key.hasPrefix) {
            SharedContainer.defaults.removeObject(forKey: key)
        }
        // A fresh ledger, so every test starts with the welcome gift.
        KeychainCreditStorage.erase()
    }
}
