import Core
import SwiftUI

/// The four pages and the morphing dock above them. Pages stay alive once visited, so
/// scroll positions and navigation survive a tab change.
struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visited: Set<AppTab> = [.home]
    @State private var visits: [AppTab: Int] = [:]
    @State private var showsEngineMenu = false

    /// The dock steps aside for detail screens, which have their own controls.
    private var showsDock: Bool {
        switch model.tab {
        case .home: model.homePath.isEmpty
        case .briefs: model.briefsPath.isEmpty
        case .history: model.historyPath.isEmpty
        case .you: true
        }
    }

    var body: some View {
        @Bindable var model = model
        ZStack {
            ForEach(AppTab.allCases) { tab in
                if tab == model.tab || visited.contains(tab) {
                    let isCurrent = tab == model.tab
                    page(tab)
                        .environment(\.entranceToken, visits[tab, default: 0])
                        .opacity(isCurrent ? 1 : 0)
                        .scaleEffect(isCurrent || reduceMotion ? 1 : 0.96)
                        .offset(x: isCurrent || reduceMotion ? 0 : (tab.rawValue < model.tab.rawValue ? -48 : 48))
                        .allowsHitTesting(isCurrent)
                        .accessibilityHidden(!isCurrent)
                        .zIndex(isCurrent ? 1 : 0)
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.morph, value: model.tab)
        .overlay {
            ZStack(alignment: .bottom) {
                if showsDock {
                    // The page fades out beneath the dock, so the glass stays legible.
                    // It runs to the very edge of the screen: a clear layer takes the whole width and the
                    // safe area, and the fade hangs from its bottom.
                    Color.clear
                        .overlay(alignment: .bottom) {
                            LinearGradient(stops: [.init(color: Theme.background.opacity(0), location: 0),
                                                   .init(color: Theme.background.opacity(0.55), location: 0.3),
                                                   .init(color: Theme.background.opacity(0.96), location: 0.62),
                                                   .init(color: Theme.background, location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: 146)
                        }
                        .ignoresSafeArea(.container, edges: .bottom)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                if showsEngineMenu {
                    // Softens the page and closes the menu on a tap anywhere else.
                    Rectangle()
                        .fill(Theme.background.opacity(0.6))
                        .ignoresSafeArea()
                        .onTapGesture { withAnimation(Motion.morph) { showsEngineMenu = false } }
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
                if showsDock {
                    MorphDock(selection: $model.tab, showsEngineMenu: $showsEngineMenu)
                        .padding(.horizontal, Theme.spacing)
                        .padding(.bottom, 6)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            // The keyboard covers the dock instead of pushing it up.
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .animation(reduceMotion ? nil : Motion.morph, value: showsDock)
        // Watched here, because a brief can finish while another page is in front.
        .onChange(of: model.briefJob?.phase) { _, phase in
            if case .done(let id) = phase { model.finishBrief(id) }
        }
        // The first lines open the page; the rest is written while it is read.
        .onChange(of: model.briefJob?.draft != nil) { _, hasDraft in
            if hasDraft { model.openDraft() }
        }
        .onChange(of: model.tab) { _, tab in
            if tab == .briefs { model.offerTour() }
            showsEngineMenu = false
            visited.insert(tab)
            visits[tab, default: 0] += 1
        }
    }

    @ViewBuilder
    private func page(_ tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .briefs: BriefsView()
        case .history: HistoryView()
        case .you: YouView()
        }
    }
}

extension View {
    /// Keeps the end of a page reachable above the floating dock.
    func dockClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: MorphDock.height + 16)
        }
    }
}
