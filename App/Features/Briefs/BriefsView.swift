import Core
import SwiftData
import SwiftUI

/// Name anything and read it from open sources, or hear the last 24 hours of a field.
struct BriefsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var topic = ""
    @State private var kind: BriefKind = .auto
    @State private var paywall: PaywallReason?
    @State private var consent: ConsentStep?
    @State private var sendCount = 0
    @State private var tapped: UUID?
    @FocusState private var isEditing: Bool
    @Namespace private var zoom

    /// What to carry on with once Briefs are allowed.
    private enum ConsentStep: String, Identifiable {
        case brief, news
        var id: String { rawValue }
    }

    @Query(BriefsView.savedDescriptor) private var saved: [Summary]

    private static var savedDescriptor: FetchDescriptor<Summary> {
        let raw = SourceKind.topic.rawValue
        var descriptor = FetchDescriptor<Summary>(predicate: #Predicate { $0.sourceKindRaw == raw },
                                                  sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 6
        return descriptor
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.briefsPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    ask.entrance(0)
                    if let job = model.briefJob {
                        BriefJobCard(job: job, open: { model.briefsPath = [job.id] }, retry: job.start) {
                            withAnimation(Motion.bouncy) { model.dismissBriefJob() }
                        }
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.94, anchor: .top).combined(with: .opacity))
                    }
                    NewsStudio(desk: model.news) { consent = .news }
                        .entrance(1)
                    if !saved.isEmpty { savedSection }
                }
                .padding(Theme.spacing)
                // On the page's content only: around the navigation stack it would also animate the push.
                .animation(reduceMotion ? nil : Motion.bouncy, value: model.briefJob?.id)
            }
            .scrollDismissesKeyboard(.interactively)
            .dockClearance()
            .pageBackground()
            .navigationTitle("Briefs")
            .navigationDestination(for: UUID.self) { id in
                // Only a tapped row grows into its page. A brief that opens by itself is pushed plainly.
                if tapped == id {
                    SummaryLoader(id: id)
                        .navigationTransition(.zoom(sourceID: id, in: zoom))
                } else {
                    SummaryLoader(id: id)
                }
            }
            .paywallSheet($paywall)
            .sheet(item: $consent) { step in
                BriefConsentSheet {
                    model.settings.hasBriefConsent = true
                    consent = nil
                    switch step {
                    case .brief: send()
                    case .news: model.news.refresh()
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .onAppear { model.news.refresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.news.refresh() }
            }
            .onChange(of: model.briefTopic, initial: true) { _, value in
                guard let value else { return }
                model.briefTopic = nil
                topic = value
                send()
            }
        }
    }

    // MARK: Ask

    private static let examples = ["Acute gastroenteritis in children", "The war in Ukraine", "Inflation", "The French Revolution"]

    private var subject: String? { BriefTopic.subject(from: topic) }

    /// One line to write on, large enough to be the first thing read, with no box around it.
    private var ask: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Name anything. Get every side of it, with sources.")
                if !model.isUnlimited { Text("One credit a brief. The news is free.") }
            }
            .font(.subheadline)
            .foregroundStyle(Theme.inkSecondary)
            HStack(alignment: .bottom, spacing: 12) {
                TextField("", text: $topic, prompt: Text("What do you want to know?").foregroundStyle(Theme.inkSecondary.opacity(0.8)), axis: .vertical)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1...4)
                    .focused($isEditing)
                    .submitLabel(.search)
                    .onChange(of: topic) { _, value in
                        // Return on a multi-line field adds a line; here it means go.
                        guard value.contains("\n") else { return }
                        topic = value.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
                        send()
                    }
                    .accessibilityIdentifier("briefs.topic")
                Button {
                    send()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Theme.onAccent)
                        .symbolEffect(.bounce.up, value: sendCount)
                        .frame(width: 50, height: 50)
                        .background(Theme.hero, in: .circle)
                        .opacity(subject == nil ? 0.35 : 1)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.86))
                .disabled(subject == nil || model.isWritingBrief)
                .accessibilityLabel("Write the brief")
                .accessibilityIdentifier("briefs.send")
            }
            Rectangle()
                .fill(isEditing ? Theme.accentFill : Theme.line)
                .frame(height: 2)
                .animation(Motion.snappy, value: isEditing)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    kindMenu
                    ForEach(Self.examples, id: \.self) { key in
                        Button {
                            withAnimation(Motion.snappy) { topic = localized(key) }
                        } label: {
                            Text(LocalizedStringKey(key))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, 13)
                                .frame(minHeight: 44)
                                .background(Theme.surfaceMuted, in: .capsule)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.spacing)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.spacing)
        }
    }

    private var kindMenu: some View {
        Menu {
            Picker("Kind of brief", selection: $kind) {
                Label("Choose for me", systemImage: "sparkles").tag(BriefKind.auto)
                Label("Subject to study", systemImage: "graduationcap").tag(BriefKind.topic)
                Label("Story in the news", systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90").tag(BriefKind.story)
            }
            LanguagePicker()
            Button("How it works", systemImage: "questionmark.circle") { model.showsTour = true }
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.accentSoft, in: .circle)
        }
        .accessibilityLabel("Brief options")
    }

    private func send() {
        guard let subject, !model.isWritingBrief else { return }
        isEditing = false
        guard model.settings.hasBriefConsent || MockEngine.isTestRun else {
            consent = .brief
            return
        }
        guard model.canSummarize else {
            paywall = .outOfCredits
            return
        }
        sendCount += 1
        withAnimation(reduceMotion ? nil : Motion.bouncy) {
            model.startBrief(topic: subject, kind: kind, context: context)
            topic = ""
        }
    }

    // MARK: Saved

    private var savedSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Your briefs")
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(saved) { summary in
                Button {
                    tapped = summary.id
                    model.briefsPath.append(summary.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: summary.title)
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2)
                        Text(verbatim: summary.goldenLine)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .lineLimit(2)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    .contentShape(.rect)
                    .contentLanguage(summary.languageCode)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.98))
                .accessibilityIdentifier("briefs.saved")
                .matchedTransitionSource(id: summary.id, in: zoom)
                if summary.id != saved.last?.id { Divider().overlay(Theme.line) }
            }
        }
    }
}

/// The language of briefs and bulletins.
struct LanguagePicker: View {
    /// Bulletins are made in the app's six languages, briefs in all of them.
    var codes = OutputLanguages.supported
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Picker("Language", selection: $settings.briefLanguage) {
            ForEach(codes, id: \.self) { Text(verbatim: LanguageNames.native($0)).tag($0) }
        }
        .pickerStyle(.menu)
    }
}

/// A brief on its way. The rest of the page stays free: there is news to hear meanwhile.
private struct BriefJobCard: View {
    let job: BriefJob
    let open: () -> Void
    let retry: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: job.topic)
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(3)
                    note
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(job.phase == .writing ? "Cancel" : "Close")
            }
            switch job.phase {
            case .writing:
                if job.draft != nil {
                    Button("Read what’s ready", action: open)
                        .buttonStyle(PrimaryButtonStyle(fillsWidth: false))
                } else if job.reading.isEmpty {
                    SkeletonBlock(lines: 3, isFramed: false)
                } else {
                    // What is really being read, by name.
                    FlowLayout(spacing: 6) {
                        ForEach(Array(job.reading.enumerated()), id: \.offset) { index, source in
                            Text(verbatim: source.publisher)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Theme.accentSoft, in: .capsule)
                                .entrance(index)
                        }
                    }
                }
            case .failed:
                Button("Try again", action: retry)
                    .buttonStyle(PrimaryButtonStyle(fillsWidth: false))
            case .done:
                EmptyView()
            }
        }
        .card()
        .accessibilityIdentifier("briefs.job")
    }

    @ViewBuilder
    private var note: some View {
        switch job.phase {
        case .writing:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ProgressView().controlSize(.small)
                Text(job.reading.isEmpty ? "Finding open sources. The brief opens as soon as its first lines are written."
                                         : "Reading these sources. The brief opens as soon as its first lines are written.")
            }
        case .failed(let error):
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: error.message)
                Text("Nothing was charged.")
            }
        case .done:
            EmptyView()
        }
    }
}

/// Asked once, before the first brief or bulletin.
struct BriefConsentSheet: View {
    let allow: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("How Briefs work")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Our server looks the subject up in open sources, and an AI model writes the brief from them. News bulletins come from the same server.")
                Text("Outside the EEA, the UK and Switzerland, this uses Google’s free AI service. Google may use what it receives to improve its products, and its reviewers may read it. So type only the name of a subject, never anything personal.")
                Text("Your documents, summaries and questions are never part of this.")
                Button("Allow", action: allow)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 6)
                    .accessibilityIdentifier("briefs.allow")
                Button("Not now") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                if let privacy = AppConfig.privacyURL {
                    Link("Privacy Policy", destination: privacy)
                        .font(.footnote)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(24)
        }
        .pageBackground()
        .presentationDragIndicator(.visible)
    }
}
