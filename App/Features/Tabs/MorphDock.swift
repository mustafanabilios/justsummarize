import Core
import SwiftData
import SwiftUI

/// A dock of four glass segments. The chosen one stretches into a capsule with its own
/// controls while the others shrink to circles; their contents dissolve into each other
/// as the glass flows.
struct MorphDock: View {
    static let height: CGFloat = 60

    @Binding var selection: AppTab
    @Binding var showsEngineMenu: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glass
    @Namespace private var highlight
    @State private var homeItem: HomeItem = .home
    @State private var taps: [AppTab: Int] = [:]
    @State private var savedCount = 0

    private enum HomeItem: CaseIterable, Identifiable {
        case home, pdf, record

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .home: "Home"
            case .pdf: "PDF"
            case .record: "Record"
            }
        }

        var symbol: String {
            switch self {
            case .home: "house.fill"
            case .pdf: "doc.richtext.fill"
            case .record: "mic.fill"
            }
        }
    }

    private var morph: AnyTransition {
        reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }

    var body: some View {
        GlassEffectContainer(spacing: 16) {
            HStack(spacing: 8) {
                segment(.home, title: "Home") { homeControls } collapsed: {
                    Image(systemName: "house.fill")
                        .font(.title2)
                        .symbolEffect(.bounce.down, value: taps[.home, default: 0])
                }
                segment(.briefs, title: "Briefs") { briefsCard } collapsed: {
                    // Shows that the news is still playing from any page.
                    Image(systemName: model.news.player.state == .playing ? "waveform" : "text.magnifyingglass")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(model.news.player.state == .playing ? Theme.accent : Theme.ink)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce.down, value: taps[.briefs, default: 0])
                }
                segment(.history, title: "History") { historyCard } collapsed: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title2.weight(.semibold))
                }
                segment(.you, title: "You") { youCard } collapsed: {
                    avatar
                }
            }
        }
        .frame(height: Self.height)
        .overlay(alignment: .bottomTrailing) {
            if showsEngineMenu {
                EngineMenu(selection: model.settings.enginePreference) { choice in
                    model.settings.enginePreference = choice
                    withAnimation(reduceMotion ? nil : Motion.morph) { showsEngineMenu = false }
                }
                // Opens upward: its bottom edge rests just above the dock, whatever its own height.
                .padding(.bottom, Self.height + 10)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.55, anchor: .bottomTrailing).combined(with: .opacity))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.selection, trigger: model.settings.enginePreference)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: showsEngineMenu)
        .onAppear { recount() }
        .onChange(of: selection) { _, _ in recount() }
        .onChange(of: model.usageRevision) { _, _ in recount() }
    }

    private func segment(_ tab: AppTab, title: LocalizedStringKey,
                         @ViewBuilder expanded: () -> some View,
                         @ViewBuilder collapsed: () -> some View) -> some View {
        let isOpen = selection == tab
        return ZStack {
            if isOpen {
                expanded()
                    .transition(morph)
            } else {
                Button {
                    select(tab)
                } label: {
                    collapsed()
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.circle)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.86))
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier("tab.\(tab.identifier)")
                .transition(morph)
            }
        }
        .frame(maxWidth: isOpen ? .infinity : Self.height)
        .frame(height: Self.height)
        .clipShape(.capsule)
        .glassSurface(Capsule(), interactive: true)
        .glassEffectID(tab.identifier, in: glass)
    }

    // MARK: Home: three controls with a sliding highlight

    private var homeControls: some View {
        HStack(spacing: 0) {
            ForEach(HomeItem.allCases) { item in
                let isOn = item == homeItem
                Button {
                    perform(item)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol)
                            .font(.title3)
                            .frame(height: 24)
                            .symbolEffect(.bounce.up.byLayer, value: isOn)
                        Text(item.title)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(isOn ? Theme.accent : Theme.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if isOn {
                            Capsule()
                                .fill(Theme.accentSoft)
                                .matchedGeometryEffect(id: "highlight", in: highlight)
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.88))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier(item == .home ? "tab.home" : item == .pdf ? "dock.pdf" : "dock.record")
            }
        }
        .padding(5)
    }

    private func perform(_ item: HomeItem) {
        withAnimation(reduceMotion ? nil : Motion.morph) { homeItem = item }
        switch item {
        case .home:
            model.homePath = []
            return
        case .pdf:
            model.homeCommand = .pdf
        case .record:
            model.homeCommand = .record
        }
        // The two actions are momentary: the highlight returns home.
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(reduceMotion ? nil : Motion.morph) { homeItem = .home }
        }
    }

    // MARK: Briefs: the page and the bulletin's play button

    private var briefsCard: some View {
        HStack(spacing: 8) {
            Button {
                model.briefsPath = []
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Briefs")
                        .font(.subheadline.weight(.bold))
                    Text(LocalizedStringKey(model.settings.newsField.titleKey))
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.96))
            .accessibilityAddTraits(.isSelected)
            .accessibilityIdentifier("tab.briefs")
            if model.news.edition != nil {
                Button {
                    model.news.toggle()
                } label: {
                    Image(systemName: isNewsPlaying ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .foregroundStyle(Theme.navy)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                        .background(Theme.goldFill, in: .circle)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.85))
                .accessibilityLabel(isNewsPlaying ? "Pause" : "Play")
                .transition(morph)
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .animation(reduceMotion ? nil : Motion.bouncy, value: model.news.edition != nil)
    }

    private var isNewsPlaying: Bool { model.news.player.state == .playing }

    // MARK: History: a card with the library's size

    private var historyCard: some View {
        Button {
            model.historyPath = []
            taps[.history, default: 0] += 1
        } label: {
            HStack(spacing: 10) {
                RewindIcon(trigger: taps[.history, default: 0])
                VStack(alignment: .leading, spacing: 1) {
                    Text("History")
                        .font(.subheadline.weight(.bold))
                    Text("Saved: \(savedCount)")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(savedCount)))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
            .contentShape(.capsule)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.96))
        .accessibilityAddTraits(.isSelected)
        .accessibilityIdentifier("tab.history")
    }

    // MARK: You: the avatar, the engine in use and a button that changes it

    private var avatar: some View {
        AvatarView(size: 44)
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(model.settings.enginePreference.tint)
                    .frame(width: 13, height: 13)
                    .overlay(Circle().stroke(Theme.surface, lineWidth: 2))
            }
    }

    private var youCard: some View {
        // The avatar is at the top of the page; here the words need its room.
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("You")
                    .font(.subheadline.weight(.bold))
                Text(model.settings.enginePreference.title)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .contentTransition(.interpolate)
            }
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isSelected)
            .accessibilityIdentifier("tab.you")
            Spacer(minLength: 0)
            Button {
                withAnimation(reduceMotion ? nil : Motion.playful) { showsEngineMenu.toggle() }
            } label: {
                Image(systemName: model.settings.enginePreference.symbol)
                    .font(.headline)
                    .foregroundStyle(model.settings.enginePreference.symbolColor)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
                    .background(model.settings.enginePreference.tint, in: .circle)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.85))
            .accessibilityLabel("AI engine")
            .accessibilityIdentifier("dock.engine")
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
    }

    private func select(_ tab: AppTab) {
        taps[tab, default: 0] += 1
        withAnimation(reduceMotion ? nil : Motion.morph) {
            showsEngineMenu = false
            homeItem = .home
            selection = tab
        }
    }

    private func recount() {
        let count = (try? context.fetchCount(FetchDescriptor<Summary>())) ?? 0
        withAnimation(Motion.snappy) { savedCount = count }
    }
}

/// The clock turns back once each time History opens or is tapped.
private struct RewindIcon: View {
    let trigger: Int
    @State private var turns = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "clock.arrow.circlepath")
            .font(.title3.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .rotationEffect(.degrees(reduceMotion ? 0 : turns))
            .frame(width: 44, height: 44)
            .background(Theme.accentSoft, in: .circle)
            .onAppear { spin() }
            .onChange(of: trigger) { _, _ in spin() }
            .accessibilityHidden(true)
    }

    private func spin() {
        withAnimation(.spring(response: 0.75, dampingFraction: 0.68)) { turns -= 360 }
    }
}

/// The engine choices, stepping in one after another along a diagonal.
private struct EngineMenu: View {
    let selection: EnginePreference
    let choose: (EnginePreference) -> Void
    private static let choices: [EnginePreference] = [.auto, .onDeviceOnly, .cloudOnly]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Self.choices.enumerated()), id: \.element) { index, choice in
                Button {
                    choose(choice)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: choice.symbol)
                            .font(.headline)
                            .foregroundStyle(choice.symbolColor)
                            .frame(width: 46, height: 46)
                            .background(choice.tint, in: .circle)
                        Text(choice.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        if choice == selection {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .frame(minHeight: 48)
                    .contentShape(.rect)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.92))
                .padding(.leading, CGFloat(index) * 20)
                .accessibilityAddTraits(choice == selection ? .isSelected : [])
                // Nearest to the finger first.
                .entrance(Self.choices.count - 1 - index)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .glassSurface(RoundedRectangle(cornerRadius: 30))
    }
}

extension EnginePreference {
    var title: LocalizedStringKey {
        switch self {
        case .auto: "Auto"
        case .onDeviceOnly: "On-device only"
        case .cloudOnly: "Cloud"
        }
    }

    var symbol: String {
        switch self {
        case .auto: "sparkles"
        case .onDeviceOnly: "iphone.gen3"
        case .cloudOnly: "cloud.fill"
        }
    }

    var tint: Color {
        switch self {
        case .auto: Theme.accentFill
        case .onDeviceOnly: Theme.goldFill
        case .cloudOnly: Theme.sky
        }
    }

    var symbolColor: Color {
        self == .auto ? Theme.onAccent : Theme.navy
    }
}
