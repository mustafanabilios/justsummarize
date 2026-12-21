import Core
import SwiftData
import SwiftUI

/// Triage: paste a reading pile, get it back ranked by what deserves your time.
/// Each link becomes a Quick TL;DR with a Worth-It Score, and the list sorts itself
/// into read in full, the summary is enough, and safe to skip.
struct TriageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var session: TriageSession?
    @State private var paywall: PaywallReason?
    @State private var rejections = 0
    @State private var path: [UUID] = []

    init(text: String = "") {
        _text = State(initialValue: text)
    }

    private var links: [URL] { Triage.links(in: text) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let session {
                    results(session)
                } else {
                    composer
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .navigationTitle("Triage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        session?.cancel()
                        dismiss()
                    }
                    .accessibilityIdentifier("triage.close")
                }
                if let session, session.isComplete {
                    ToolbarItem(placement: .primaryAction) {
                        Button("New pile") {
                            withAnimation(Motion.snappy) {
                                self.session = nil
                                text = ""
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in SummaryLoader(id: id) }
            .paywallSheet($paywall) { model.refreshUsage() }
        }
        .interactiveDismissDisabled(session?.isRunning == true)
        .task {
            // Screenshots: a finished pile of invented links.
            if LaunchArguments.has("-demoTriage"), session == nil { session = DemoData.triage(in: context) }
        }
    }

    // MARK: Composer

    private var composer: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                Image(systemName: "rectangle.stack.badge.play.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.bounce, value: links.count)
                    .accessibilityHidden(true)
                Text("Too many tabs?")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Paste up to 20 links, articles or YouTube videos. We summarize each one and rank them by what’s worth your time.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .entrance(0)

            VStack(alignment: .leading, spacing: 10) {
                TextField("", text: $text, prompt: Text("One link per line, or paste a whole list"), axis: .vertical)
                    .lineLimit(5...12)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityIdentifier("triage.input")
                HStack(spacing: 8) {
                    // The clipboard is read only when the user taps this system button.
                    PasteButton(payloadType: String.self) { @Sendable strings in
                        Task { @MainActor in
                            withAnimation(Motion.bouncy) {
                                let pasted = strings.joined(separator: "\n")
                                text = text.isEmpty ? pasted : text + "\n" + pasted
                            }
                        }
                    }
                    .buttonBorderShape(.capsule)
                    .tint(Theme.accentFill)
                    Spacer()
                    Text("Links found: \(links.count)")
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(links.isEmpty ? .secondary : Theme.accent)
                        .contentTransition(.numericText(value: Double(links.count)))
                        .animation(Motion.snappy, value: links.count)
                }
            }
            .padding(Theme.spacing)
            .raised()
            .shake(trigger: rejections)
            .entrance(1)

            VStack(spacing: 10) {
                Button {
                    begin()
                } label: {
                    Text(links.count > 1 ? LocalizedStringKey("Triage \(links.count) links") : LocalizedStringKey("Triage links"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(text.isEmpty)
                .accessibilityIdentifier("triage.start")
                Text(costLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .entrance(2)
        }
        .padding(Theme.spacing)
    }

    private var costLine: LocalizedStringKey {
        model.isUnlimited
            ? LocalizedStringKey("Each link becomes a saved summary in your History.")
            : LocalizedStringKey("One credit per link we summarize, none for a link we can’t read. Credits: \(model.balance)")
    }

    private func begin() {
        let found = links
        guard !found.isEmpty else {
            rejections += 1
            return
        }
        guard model.canSummarize else {
            paywall = .outOfCredits
            return
        }
        let new = TriageSession(links: found)
        withAnimation(Motion.gentle) { session = new }
        new.start(model: model, context: context)
    }

    // MARK: Results

    private func results(_ session: TriageSession) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            TriageProgressCard(session: session)
            if let blocker = session.consentBlocker {
                CloudConsentCard(blocker: blocker,
                                 allow: { session.allowCloud(model: model, context: context) },
                                 onDeviceOnly: { session.stayOnDevice() })
            }
            ForEach([WorthVerdict.read, .skim, .skip], id: \.self) { verdict in
                let rows = session.items(for: verdict)
                if !rows.isEmpty {
                    section(verdict, rows: rows)
                }
            }
            if !session.pending.isEmpty {
                pendingSection(session.pending)
            }
            if !session.needingCredits.isEmpty {
                creditsSection(session)
            }
            if !session.failed.isEmpty {
                failedSection(session)
            }
        }
        .padding(Theme.spacing)
        .animation(Motion.gentle, value: session.items)
    }

    private func section(_ verdict: WorthVerdict, rows: [TriageSession.Item]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(LocalizedStringKey(verdict.triageTitleKey))
            } icon: {
                Image(systemName: verdict.symbol)
            }
            .font(.headline)
            .foregroundStyle(verdict.tint)
            .accessibilityAddTraits(.isHeader)
            ForEach(rows) { item in
                if let outcome = item.outcome {
                    NavigationLink(value: outcome.summaryID) {
                        TriageRow(item: item, outcome: outcome)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.97))
                    .accessibilityIdentifier("triage.result")
                    .transition(.asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity), removal: .opacity))
                }
            }
        }
    }

    private func pendingSection(_ rows: [TriageSession.Item]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("In the queue").font(.headline).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
            ForEach(rows) { item in
                HStack(spacing: 12) {
                    if item.state == .working {
                        ProgressView().controlSize(.small).frame(width: 22)
                    } else {
                        Image(systemName: "circle.dotted").foregroundStyle(.tertiary).frame(width: 22)
                    }
                    Text(verbatim: item.host).lineLimit(1).foregroundStyle(item.state == .working ? Theme.ink : .secondary)
                    Spacer(minLength: 0)
                }
                .font(.subheadline)
                .padding(.vertical, 4)
            }
        }
        .padding(Theme.spacing)
        .card()
    }

    private func creditsSection(_ session: TriageSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Waiting for credits: \(session.needingCredits.count)")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Add credits and we’ll carry on with the rest of the pile.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack {
                Button("Get credits") { paywall = .outOfCredits }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accentFill)
                if model.canSummarize, !session.isRunning {
                    Button("Continue") { session.start(model: model, context: context) }
                        .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.spacing)
        .card()
    }

    private func failedSection(_ session: TriageSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Couldn’t read", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Theme.danger)
                .accessibilityAddTraits(.isHeader)
            ForEach(session.failed) { item in
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: item.host).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        if case .failed(let error) = item.state {
                            Text(verbatim: error.message).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    Button("Try again") { session.retry(item.id, model: model, context: context) }
                        .font(.footnote.weight(.semibold))
                        .buttonStyle(.bordered)
                        .disabled(!model.canSummarize)
                }
                .padding(Theme.spacing)
                .card()
            }
        }
    }
}

/// How far the pile has got, and the shape of it so far.
private struct TriageProgressCard: View {
    let session: TriageSession

    var body: some View {
        let done = session.finished, total = session.total
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(session.isComplete ? LocalizedStringKey("Your pile, sorted") : LocalizedStringKey("Sorting your pile…"))
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(String(done)) of \(String(total))")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(done)))
            }
            ProgressView(value: Double(done), total: Double(max(total, 1)))
                .tint(Theme.accent)
            HStack(spacing: 14) {
                ForEach([WorthVerdict.read, .skim, .skip], id: \.self) { verdict in
                    Label {
                        Text(verbatim: String(session.items(for: verdict).count))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    } icon: {
                        Image(systemName: verdict.symbol)
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(verdict.tint)
                    .accessibilityLabel(Text(LocalizedStringKey(verdict.titleKey)))
                }
            }
            if session.isComplete, let minutes = savedMinutes {
                Text("Reading you can leave: \(TimeText.long(minutes: minutes))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(Theme.spacing)
        .glassSurface()
        .animation(Motion.gentle, value: done)
        .sensoryFeedback(.success, trigger: session.isComplete) { _, new in new }
        .accessibilityElement(children: .combine)
    }

    private var savedMinutes: Double? {
        let minutes = session.minutesSpared
        return minutes >= 1 ? minutes : nil
    }
}

private struct TriageRow: View {
    let item: TriageSession.Item
    let outcome: TriageSession.Outcome

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ScoreDisc(score: outcome.score)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: outcome.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !outcome.goldenLine.isEmpty {
                    Text(verbatim: outcome.goldenLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Text(verbatim: item.host)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card()
    }
}

/// The Worth-It Score as a small disc in its verdict colour.
private struct ScoreDisc: View {
    let score: Int

    var body: some View {
        let tint = WorthVerdict(score: score).tint
        Text(verbatim: String(score))
            .font(.headline.weight(.heavy))
            .monospacedDigit()
            .foregroundStyle(tint)
            .frame(width: 40, height: 40)
            .background(tint.opacity(0.13), in: .circle)
            .accessibilityLabel(Text("Worth-It Score: \(String(score))"))
    }
}

extension WorthVerdict {
    /// Section titles in Triage, which read as advice rather than a label.
    var triageTitleKey: String {
        switch self {
        case .read: "Worth reading in full"
        case .skim: "The summary is enough"
        case .skip: "Safe to skip"
        }
    }
}
