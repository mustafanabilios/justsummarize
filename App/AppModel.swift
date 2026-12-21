import Core
import Observation
import SwiftData
import SwiftUI

/// The three pages, in the order the dock shows them.
enum AppTab: Int, CaseIterable, Identifiable {
    case home, history, you

    var id: Int { rawValue }

    var identifier: String {
        switch self {
        case .home: "home"
        case .history: "history"
        case .you: "you"
        }
    }
}

/// A quick action chosen in the dock, carried out by the Home page.
enum HomeCommand {
    case pdf, record
}

/// Requests that arrive from outside the view tree (intents, links).
@MainActor
@Observable
final class DeepLinkCenter {
    static let shared = DeepLinkCenter()
    var openLastSummary = false
    private init() {}
}

@MainActor
@Observable
final class AppModel {
    let settings = AppSettings.shared
    let purchases = PurchasesService()
    let credits = SharedContainer.credits
    let account = AccountService.shared
    let sync = SyncService.shared

    var tab: AppTab = .home
    var homePath: [UUID] = []
    var historyPath: [UUID] = []
    var homeCommand: HomeCommand?
    var activeJob: SummaryJob?
    /// Bumped whenever the library or balance may have changed, so counts are read again.
    private(set) var usageRevision = 0
    @ObservationIgnored private var didBootstrap = false

    var balance: Int { purchases.balance }
    var isUnlimited: Bool { purchases.isUnlimited }
    var canSummarize: Bool { isUnlimited || balance > 0 }

    func refreshUsage() {
        purchases.reload()
        usageRevision += 1
        sync.request()
    }

    /// Signs out of Apple. The library stays on this iPhone and stops syncing.
    func signOut() {
        account.signOut()
        sync.resetState()
    }

    /// This version's What's New notes, waiting to be shown once the splash has gone.
    private(set) var pendingWhatsNew: [ReleaseNote] = []

    /// Decides whether this launch shows What's New. Screenshot and test runs skip it unless
    /// they ask for it with -showWhatsNew.
    func prepareWhatsNew() {
        let current = AppConfig.appVersion
        var decision = WhatsNew.decide(current: current, lastSeen: settings.whatsNewSeenVersion,
                                       hasOnboarded: settings.hasOnboarded)
        if LaunchArguments.has("-showWhatsNew") {
            decision = .show
        } else if LaunchArguments.has("-skipOnboarding"), decision == .show {
            decision = .record
        }
        switch decision {
        case .show: pendingWhatsNew = WhatsNew.notes(for: current)
        case .record: settings.whatsNewSeenVersion = current
        case .nothing: break
        }
    }

    /// The sheet was closed: it doesn't come back until the next version.
    func finishWhatsNew() {
        pendingWhatsNew = []
        settings.whatsNewSeenVersion = AppConfig.appVersion
    }

    /// Work deferred until after the first frame.
    func bootstrap(context: ModelContext) async {
        guard !didBootstrap else { return }
        didBootstrap = true
        settings.sessionCount += 1
        if LaunchArguments.has("-skipOnboarding") { settings.hasOnboarded = true }
        prepareWhatsNew()
        if LaunchArguments.has("-seedDemoData") { DemoData.seed(in: context) }
        await LegacyMigration.runIfNeeded(settings: settings, context: context)
        sync.onLibraryChanged = { [weak self] in self?.usageRevision += 1 }
        await purchases.start()
        await account.checkCredential()
        sync.request()
    }

    func startJob(_ input: JobInput, options: SummaryOptions? = nil, context: ModelContext) {
        activeJob = SummaryJob(input: input, options: options ?? settings.defaultOptions, context: context,
                               settings: settings, credits: credits)
    }

    func openSummary(_ id: UUID) {
        activeJob = nil
        tab = .home
        homePath = [id]
    }

    func handle(_ url: URL, context: ModelContext) {
        if url.isFileURL {
            if url.pathExtension.lowercased() == "pdf" { startJob(.pdfFile(url), context: context) }
            return
        }
        guard url.scheme == AppConfig.urlScheme, url.host == "summary",
              let id = UUID(uuidString: url.lastPathComponent) else { return }
        openSummary(id)
    }

    func openLatestSummary(context: ModelContext) {
        if let latest = SummaryStore.latest(in: context) { openSummary(latest.id) }
    }
}
