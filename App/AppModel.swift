import Core
import Observation
import SwiftData
import SwiftUI

/// The four pages, in the order the dock shows them.
enum AppTab: Int, CaseIterable, Identifiable {
    case home, briefs, history, you

    var id: Int { rawValue }

    var identifier: String {
        switch self {
        case .home: "home"
        case .briefs: "briefs"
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
    /// The daily news reminder was tapped.
    var openNews = false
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
    let news = NewsDesk()

    var tab: AppTab = .home
    var homePath: [UUID] = []
    var briefsPath: [UUID] = []
    var historyPath: [UUID] = []
    var homeCommand: HomeCommand?
    var activeJob: SummaryJob?
    /// The brief being written, kept here so leaving the page doesn't stop it.
    private(set) var briefJob: BriefJob?
    @ObservationIgnored private var openedDraft: UUID?
    /// A subject typed on Home, waiting for the Briefs page to pick it up.
    var briefTopic: String?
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
        offerTour()
    }

    /// The Briefs tour is on screen.
    var showsTour = false

    /// Shows the tour once: after What's New for people who update, and with the first visit to
    /// Briefs for everyone else. Test runs see it only with -showTour.
    func offerTour() {
        guard !settings.hasSeenTour, !LaunchArguments.has("-skipOnboarding") || LaunchArguments.has("-showTour") else { return }
        Task {
            // One sheet leaves before the next one comes.
            try? await Task.sleep(for: .milliseconds(450))
            if !settings.hasSeenTour, activeJob == nil { showsTour = true }
        }
    }

    func finishTour(startsBrief: Bool) {
        settings.hasSeenTour = true
        showsTour = false
        guard startsBrief else { return }
        briefsPath = []
        tab = .briefs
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

    var isWritingBrief: Bool { briefJob?.phase == .writing }

    func startBrief(topic: String, kind: BriefKind, context: ModelContext) {
        briefJob?.cancel()
        let job = BriefJob(topic: topic, kind: kind, language: settings.briefLanguage, context: context,
                           settings: settings, credits: credits)
        briefJob = job
        job.start()
    }

    func dismissBriefJob() {
        briefJob?.cancel()
        briefJob = nil
    }

    /// The first lines are here: they open at once, if the Briefs page is in front.
    func openDraft() {
        guard let job = briefJob, tab == .briefs, briefsPath.isEmpty else { return }
        openedDraft = job.id
        briefsPath = [job.id]
    }

    /// The brief is saved: open it if its page is in front, otherwise leave it in the list.
    func finishBrief(_ id: UUID) {
        let wasOpened = openedDraft == id
        briefJob = nil
        refreshUsage()
        // Already on its page, or read and left before the end.
        guard !wasOpened else { return }
        Task {
            // The card leaves and the new row lands first: the page grows out of that row, and a push
            // during those changes can leave the transition unfinished.
            try? await Task.sleep(for: .milliseconds(450))
            if tab == .briefs, briefsPath.isEmpty, briefJob == nil { briefsPath = [id] }
        }
    }

    func openBriefs(topic: String) {
        briefsPath = []
        briefTopic = topic
        tab = .briefs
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
        // The App Store event about Briefs and the news leads here.
        if url.scheme == AppConfig.urlScheme, url.host == "briefs" {
            activeJob = nil
            briefsPath = []
            tab = .briefs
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
