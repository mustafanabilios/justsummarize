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
    @State private var showsWhatsNew = false
    /// Held here so the sheet keeps its rows while it slides away.
    @State private var whatsNewNotes: [ReleaseNote] = []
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
        .task { await model.bootstrap(context: context) }
        // After an update, What's New rises once the first page has made its entrance.
        .task(id: "\(isSplashing)-\(model.pendingWhatsNew.count)") {
            guard !isSplashing, !model.pendingWhatsNew.isEmpty, model.settings.hasOnboarded else { return }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled, model.activeJob == nil else { return }
            whatsNewNotes = model.pendingWhatsNew
            showsWhatsNew = true
        }
        .sheet(isPresented: $showsWhatsNew, onDismiss: { model.finishWhatsNew() }) {
            WhatsNewView(version: AppConfig.appVersion, notes: whatsNewNotes)
        }
        .onOpenURL { model.handle($0, context: context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshUsage() }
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
