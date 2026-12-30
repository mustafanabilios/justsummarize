import Core
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    private enum Sheet: String, Identifiable {
        case record, youtube, camera, triage
        var id: String { rawValue }
    }

    private enum ImportKind { case pdf, audio }

    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @State private var input = ""
    @State private var mode: SummaryMode?
    @State private var sheet: Sheet?
    @State private var importKind: ImportKind = .pdf
    @State private var isImporting = false
    @State private var isChoosingScan = false
    @State private var isPickingPhotos = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var paywall: PaywallReason?
    @State private var sendCount = 0
    @State private var isCasting = false
    /// Links handed to Triage when the composer holds a pile rather than one source.
    @State private var triageText = ""
    @Environment(\.summarizeSource) private var summarizeSource
    @FocusState private var isEditing: Bool
    @Namespace private var zoom

    @Query(HomeView.recentDescriptor) private var recent: [Summary]

    private static var recentDescriptor: FetchDescriptor<Summary> {
        var descriptor = FetchDescriptor<Summary>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 5
        return descriptor
    }

    private var selectedMode: SummaryMode { mode ?? model.settings.defaultMode }

    private var options: SummaryOptions {
        var options = model.settings.defaultOptions
        options.mode = selectedMode
        return options
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.homePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero.entrance(0)
                    ChipBar(values: SummaryMode.allCases, selection: selectedMode, title: \.titleKey,
                            symbol: { $0.symbol }) { mode = $0 }
                        .padding(.horizontal, -Theme.spacing)
                        .entrance(1)
                    sourceTiles.entrance(2)
                    TriageEntry {
                        triageText = ""
                        sheet = .triage
                    }
                    .entrance(3)
                    if !model.isUnlimited, model.balance <= CreditRules.lowBalance {
                        LowBalanceCard(balance: model.balance) { paywall = model.balance == 0 ? .outOfCredits : .topUp }
                            .entrance(3)
                    }
                    if model.settings.savedSeconds >= 60 {
                        TimeSavedBadge(seconds: model.settings.savedSeconds).entrance(3)
                    }
                    recentSection
                }
                .padding(Theme.spacing)
            }
            .scrollDismissesKeyboard(.interactively)
            .dockClearance()
            .background(AmbientBackground(step: sendCount))
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    LogoLockup(size: 32)
                        .foregroundStyle(Theme.ink)
                        .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)
                if !model.isUnlimited {
                    ToolbarItem(placement: .topBarTrailing) {
                        CreditPill(balance: model.balance) { paywall = .topUp }
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .onChange(of: model.homeCommand, initial: true) { _, command in
                guard let command else { return }
                model.homeCommand = nil
                switch command {
                case .pdf:
                    importKind = .pdf
                    isImporting = true
                case .record:
                    sheet = .record
                }
            }
            .navigationDestination(for: UUID.self) { id in
                SummaryLoader(id: id)
                    .navigationTransition(.zoom(sourceID: id, in: zoom))
            }
            .fileImporter(isPresented: $isImporting,
                          allowedContentTypes: importKind == .pdf ? [.pdf] : [.audio, .mpeg4Audio]) { result in
                guard case .success(let url) = result else { return }
                switch importKind {
                case .pdf: start(.pdfFile(url))
                case .audio: start(.audio(url, language: model.settings.spokenLanguage))
                }
            }
            .photosPicker(isPresented: $isPickingPhotos, selection: $photos, maxSelectionCount: 8, matching: .images)
            .onChange(of: photos) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    var images: [Data] = []
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
                    }
                    photos = []
                    if !images.isEmpty { start(.images(images)) }
                }
            }
            .sheet(item: $sheet) { value in
                switch value {
                case .record:
                    RecordView(onFinish: { url in
                        sheet = nil
                        start(.audio(url, language: model.settings.spokenLanguage))
                    }, onImport: {
                        sheet = nil
                        importKind = .audio
                        isImporting = true
                    })
                case .youtube:
                    YouTubeInputView { link in
                        sheet = nil
                        start(.raw(link))
                    }
                case .camera:
                    DocumentCamera { images in
                        sheet = nil
                        if !images.isEmpty { start(.images(images)) }
                    }
                    .ignoresSafeArea()
                case .triage:
                    TriageView(text: triageText)
                        .presentationDetents([.large])
                }
            }
            .confirmationDialog("Scan a page", isPresented: $isChoosingScan) {
                if DocumentCamera.isSupported {
                    Button("Use camera") { sheet = .camera }
                }
                Button("Choose photos") { isPickingPhotos = true }
            }
            .paywallSheet($paywall)
            .onAppear {
                model.refreshUsage()
                DeviceModel.prewarm()
            }
        }
    }

    /// The Bright Blue card that holds the one thing this page is for.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Read less. Know more.")
                    .font(.footnote.weight(.bold))
                    .opacity(0.9)
                Text("What should we shorten today?")
                    .font(.title.weight(.heavy))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.trailing, 36)
            inputCard
        }
        .heroSurface()
    }

    /// A well set into the blue card, drawn in the card's own colour. It darkens the blue a
    /// step instead of dropping a white sheet on it, so the page keeps one voice.
    private var inputCard: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let isEmpty = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let isPile = Triage.isPile(input)
        let isSubject = !isPile && subject != nil
        return VStack(alignment: .leading, spacing: 12) {
            TextField("", text: $input,
                      prompt: Text("Paste a link or text, or name a subject").foregroundStyle(.white.opacity(0.62)),
                      axis: .vertical)
                .lineLimit(2...7)
                .focused($isEditing)
                .font(.body)
                .foregroundStyle(.white)
                .tint(Theme.goldFill)
                .accessibilityIdentifier("home.input")
            HStack(spacing: 8) {
                // The clipboard is read only when the user taps this system button.
                PasteButton(payloadType: String.self) { @Sendable strings in
                    Task { @MainActor in
                        withAnimation(Motion.bouncy) { input = strings.joined(separator: "\n") }
                    }
                }
                .buttonBorderShape(.capsule)
                .tint(Theme.accentFill)
                .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1).allowsHitTesting(false))
                if !input.isEmpty {
                    Button {
                        withAnimation(Motion.snappy) { input = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.white.opacity(0.7))
                    .accessibilityLabel("Clear")
                    .transition(.scale.combined(with: .opacity))
                }
                Spacer()
                Button {
                    cast()
                } label: {
                    Label(isPile ? LocalizedStringKey("Triage") : isSubject ? LocalizedStringKey("Brief me") : LocalizedStringKey("Summarize"),
                          systemImage: isPile ? "rectangle.stack.fill" : isSubject ? "text.magnifyingglass" : "arrow.up")
                        .symbolEffect(.bounce.up, value: sendCount)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(HeroSendStyle())
                .overlay { BurstRing(trigger: sendCount, color: Theme.goldFill).frame(width: 90, height: 90) }
                .disabled(isEmpty)
                .accessibilityIdentifier("home.summarize")
            }
        }
        .padding(14)
        .background(Theme.accentDeep.opacity(0.55), in: shape)
        .overlay(shape.strokeBorder(isCasting ? Theme.goldFill : .white.opacity(isEditing ? 0.7 : 0.2),
                                    lineWidth: isCasting ? 3 : isEditing ? 1.5 : 1))
        .shadow(color: Theme.goldFill.opacity(isCasting ? 0.7 : 0), radius: isCasting ? 26 : 0)
        .isSummarizeSource(in: summarizeSource)
        .scaleEffect(isCasting ? 1.04 : 1)
        .animation(Motion.playful, value: isCasting)
        .animation(Motion.bouncy, value: isEditing)
        .animation(Motion.snappy, value: input.isEmpty)
    }

    private var sourceTiles: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10)], spacing: 10) {
            SourceTile(title: "PDF", symbol: "doc.richtext.fill") {
                importKind = .pdf
                isImporting = true
            }
            SourceTile(title: "Scan", symbol: "doc.viewfinder.fill") { isChoosingScan = true }
            SourceTile(title: "Record", symbol: "mic.fill") { sheet = .record }
            SourceTile(title: "YouTube", symbol: "play.rectangle.fill") { sheet = .youtube }
        }
    }

    @ViewBuilder
    private var recentSection: some View {
        if recent.isEmpty {
            VStack(spacing: 12) {
                WritingLogo(size: 72)
                Text("Your summaries will appear here.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let sample = Bundle.main.url(forResource: "Sample", withExtension: "pdf") {
                    Button("Try a sample PDF") { start(.pdfFile(sample)) }
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .entrance(4)
        } else {
            Text("Recent").font(.title3.weight(.bold)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            // At most five rows, so there is nothing to load lazily.
            VStack(spacing: 12) {
                ForEach(Array(recent.enumerated()), id: \.element.id) { index, summary in
                    NavigationLink(value: summary.id) {
                        SummaryRow(summary: summary).card()
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.97))
                    .accessibilityIdentifier("home.recent")
                    .matchedTransitionSource(id: summary.id, in: zoom)
                    .entrance(index + 4)
                    .scrollDepth()
                }
            }
        }
    }

    /// A few words that aren't a link are a subject to look up, not a text to shorten.
    private var subject: String? {
        guard case .text(let text) = LinkParser.parse(input), text.count < IngestedDocument.minimumCharacters else { return nil }
        return BriefTopic.subject(from: text)
    }

    /// The moment of pressing Summarize: the card gathers light, then opens into the scene.
    private func cast() {
        guard !isCasting else { return }
        isEditing = false
        // Two or more links are a reading pile: Triage ranks them instead of summarizing the first.
        if Triage.isPile(input) {
            triageText = input
            input = ""
            sheet = .triage
            return
        }
        if let subject {
            input = ""
            model.openBriefs(topic: subject)
            return
        }
        guard model.canSummarize else {
            paywall = .outOfCredits
            return
        }
        let value = input
        sendCount += 1
        isCasting = true
        Task {
            try? await Task.sleep(for: .milliseconds(320))
            start(.raw(value))
            try? await Task.sleep(for: .milliseconds(500))
            isCasting = false
        }
    }

    private func start(_ jobInput: JobInput) {
        guard model.canSummarize else {
            paywall = .outOfCredits
            return
        }
        model.startJob(jobInput, options: options, context: context)
        if case .raw = jobInput { input = "" }
    }
}

private struct SourceTile: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.bounce.up.byLayer, value: taps)
                    .frame(width: 46, height: 46)
                    .background(Theme.accentSoft, in: .circle)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
            .raised()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9))
    }
}

/// The way into Triage: a wide card under the source tiles, because a reading pile is a
/// different job from one source.
private struct TriageEntry: View {
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "rectangle.stack.badge.play.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.bounce.up.byLayer, value: taps)
                    .frame(width: 46, height: 46)
                    .background(Theme.accentSoft, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Triage a reading pile")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.ink)
                    Text("Paste up to 20 links. See which deserve your time.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .raised()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97))
        .accessibilityIdentifier("home.triage")
    }
}

/// Reading time the user has actually won back so far.
private struct TimeSavedBadge: View {
    let seconds: Double

    var body: some View {
        Label {
            Text("Time saved so far: \(TimeText.long(minutes: seconds / 60))")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: seconds))
        } icon: {
            Image(systemName: "hourglass.bottomhalf.filled")
                .foregroundStyle(Theme.gold)
                .symbolEffect(.bounce, value: seconds)
                .frame(width: 38, height: 38)
                .background(Theme.goldSoft, in: .circle)
        }
        .card()
        .animation(Motion.bouncy, value: seconds)
        .accessibilityElement(children: .combine)
    }
}

/// The balance, always one tap from the store. The number rolls when it changes.
private struct CreditPill: View {
    let balance: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 7) {
                CreditGlyph()
                    .fill(balance > CreditRules.lowBalance ? Theme.accentFill : Theme.goldFill)
                    .frame(width: 16, height: 12)
                Text(balance, format: .number)
                    .font(.subheadline.weight(.heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(balance)))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 13)
            .frame(minHeight: 36)
            .background(Theme.surface, in: .capsule)
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            .animation(Motion.bouncy, value: balance)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9))
        .accessibilityLabel(Text("Credits: \(balance). Add credits"))
        .accessibilityIdentifier("home.credits")
    }
}

/// A quiet note when two credits or fewer are left.
private struct LowBalanceCard: View {
    let balance: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                CreditGlyph()
                    .fill(Theme.gold)
                    .frame(width: 22, height: 16)
                    .frame(width: 42, height: 42)
                    .background(Theme.goldSoft, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(balance == 0 ? "No credits left" : balance == 1 ? "1 credit left" : "\(balance) credits left")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(balance)))
                    Text("Packs start at 50. Credits never expire.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer(minLength: 8)
                Text("Add credits")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.accent)
            }
            .card()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97))
        .accessibilityElement(children: .combine)
    }
}

struct SummaryRow: View {
    let summary: Summary

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: summary.kind.symbol)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 42, height: 42)
                .background(Theme.accentSoft, in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: summary.title).font(.headline).lineLimit(2)
                Text(verbatim: summary.goldenLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                HStack(spacing: 8) {
                    if summary.worthScore >= 0 { VerdictBadge(score: summary.worthScore) }
                    Text(summary.createdAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    if summary.isFavorite {
                        Image(systemName: "heart.fill").font(.caption).foregroundStyle(Theme.favorite).accessibilityLabel("Favorite")
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.ink)
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }
}

/// The send button on the blue card: a white capsule when there is something to send, and a
/// quiet frosted one before that, so it never looks broken.
private struct HeroSendStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HeroSendBody(configuration: configuration)
    }

    private struct HeroSendBody: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            PressableButtonStyle(scale: 0.96).makeBody(configuration: configuration)
                .font(.headline)
                .foregroundStyle(isEnabled ? Theme.accentFill : .white.opacity(0.6))
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background {
                    Capsule()
                        .fill(isEnabled ? Color.white : Color.white.opacity(0.16))
                        .shadow(color: .black.opacity(isEnabled ? 0.18 : 0), radius: 8, y: 4)
                }
                .contentShape(.capsule)
        }
    }
}
