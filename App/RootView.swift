import Core
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSplashing = !LaunchArguments.has("-skipSplash")
    /// Links the Home input card to the processing scene that grows out of it.
    @Namespace private var summarizing
    /// The sheet carries its own notes, so it never opens on a stale, empty list.
    @State private var whatsNew: WhatsNewPage?
    private let links = DeepLinkCenter.shared

    var body: some View {
        @Bindable var model = model
        ZStack {
            Theme.background.ignoresSafeArea()
            // The first page appears as the splash leaves, so its entrance is seen.
            if !isSplashing {
                if model.settings.hasOnboarded {
                    MainTabView()
                        .transition(reduceMotion ? .opacity : .scale(scale: 1.04).combined(with: .opacity))
                } else {
                    OnboardingView()
                        .transition(.opacity)
                }
            } else {
                SplashView {
                    withAnimation(reduceMotion ? nil : Motion.gentle) { isSplashing = false }
                }
                .transition(reduceMotion ? .opacity : .scale(scale: 1.12).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .animation(Motion.gentle, value: model.settings.hasOnboarded)
        .environment(\.summarizeSource, summarizing)
        .fullScreenCover(item: $model.activeJob, onDismiss: { model.refreshUsage() }) { job in
            JobScreen(job: job)
                .environment(model)
                .navigationTransition(.zoom(sourceID: SummarizeSource.id, in: summarizing))
        }
        .task {
            await model.bootstrap(context: context)
            model.news.refresh()
            if LaunchArguments.has("-showTour"), model.pendingWhatsNew.isEmpty { model.offerTour() }
        }
        // After an update, What's New rises once the first page has made its entrance.
        .task(id: "\(isSplashing)-\(model.pendingWhatsNew.count)") {
            guard !isSplashing, !model.pendingWhatsNew.isEmpty, model.settings.hasOnboarded else { return }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled, model.activeJob == nil else { return }
            whatsNew = WhatsNewPage(version: AppConfig.appVersion, notes: model.pendingWhatsNew)
        }
        .sheet(item: $whatsNew, onDismiss: { model.finishWhatsNew() }) { page in
            WhatsNewView(version: page.version, notes: page.notes)
        }
        .fullScreenCover(isPresented: $model.showsTour) {
            FeatureTour { startsBrief in model.finishTour(startsBrief: startsBrief) }
        }
        .onOpenURL { model.handle($0, context: context) }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            model.refreshUsage()
            // Today's bulletin is fetched before the page is opened.
            model.news.refresh()
        }
        .onChange(of: links.openNews, initial: true) { _, requested in
            guard requested else { return }
            links.openNews = false
            model.briefsPath = []
            model.tab = .briefs
        }
        .onChange(of: links.openLastSummary, initial: true) { _, requested in
            guard requested else { return }
            links.openLastSummary = false
            model.openLatestSummary(context: context)
        }
    }
}

/// Where the processing scene zooms out of.
enum SummarizeSource {
    static let id = "summarize.source"
}

extension EnvironmentValues {
    @Entry var summarizeSource: Namespace.ID? = nil
}

extension View {
    @ViewBuilder
    func isSummarizeSource(in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedTransitionSource(id: SummarizeSource.id, in: namespace)
        } else {
            self
        }
    }
}
