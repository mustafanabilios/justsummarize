import Core
import SwiftData
import SwiftUI
import UIKit

/// A brief in two depths: the grasp in half a minute, or everything an exam would ask. It opens on
/// the first lines while the rest is being written, and becomes the saved brief in place.
struct BriefScreen: View {
    enum Depth: String, CaseIterable, Identifiable {
        case quick, full
        var id: String { rawValue }
    }

    private enum Sheet: Identifiable {
        case ask, flashcards
        case sources(Int?)
        var id: String {
            switch self {
            case .ask: "ask"
            case .flashcards: "flashcards"
            case .sources: "sources"
            }
        }
    }

    let id: UUID
    /// The saved brief, or `nil` while it is still being written.
    let summary: Summary?
    let brief: Brief
    /// The writing, while it goes on or if it broke off.
    var job: BriefJob?
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var depth: Depth = .quick
    @State private var sheet: Sheet?
    @State private var copies = 0
    @State private var didCopy = false
    @State private var isConfirmingDelete = false
    @State private var revealed: Set<Int> = []
    @Namespace private var highlight

    private var player: ReadingPlayer { model.news.player }
    private var readingID: String { id.uuidString }
    private var language: String { summary?.languageCode ?? job?.language ?? brief.language ?? "en" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header.entrance(0)
                    GoldenLineCard(text: brief.takeaway, language: language).entrance(1)
                    if brief.isHealth { healthNotice }
                    depthSwitch.entrance(2)
                    Group {
                        switch depth {
                        case .quick: quick
                        case .full: full(proxy)
                        }
                    }
                    .contentLanguage(language)
                    .transition(.opacity)
                    if let job, summary == nil { WritingStatus(job: job, isOpening: depth == .full && brief.sections.isEmpty && brief.timeline.isEmpty) }
                    footnote
                }
                .padding(Theme.spacing)
            }
        }
        .pageBackground()
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "source" else { return .systemAction }
            sheet = .sources(Int(url.host() ?? ""))
            return .handled
        })
        .safeAreaInset(edge: .bottom) {
            // Ask, Flashcards and the rest work on the finished brief.
            if summary != nil { actionBar.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)) }
        }
        .animation(reduceMotion ? nil : Motion.bouncy, value: summary != nil)
        .sensoryFeedback(.success, trigger: summary != nil) { old, new in !old && new }
        .toolbar { toolbar }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { value in
            switch value {
            case .ask: if let summary { AskView(summary: summary) }
            case .flashcards: if let summary { FlashcardsView(summary: summary) }
            case .sources(let number):
                BriefSources(brief: brief, highlighted: number)
                    .presentationDetents([.medium, .large])
            }
        }
        .confirmationDialog("Delete this summary?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive) {
                if player.isCurrent(readingID) { player.stop() }
                dismiss()
                if let summary { SummaryStore.delete(summary, in: context) }
            }
        }
    }

    // MARK: Top

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: brief.title)
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .contentLanguage(language)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("brief.title")
            HStack(spacing: 16) {
                if let summary {
                    Text(summary.createdAt, format: .dateTime.day().month().year())
                        .foregroundStyle(Theme.inkSecondary)
                }
                Button {
                    sheet = .sources(nil)
                } label: {
                    Text("Sources: \(brief.sources.count)")
                        .fontWeight(.semibold)
                        .underline()
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("brief.sources")
            }
            .font(.footnote)
        }
    }

    private var healthNotice: some View {
        Label("For study, not for treatment decisions. Check doses against a current guideline.", systemImage: "exclamationmark.shield")
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceMuted, in: .rect(cornerRadius: 14, style: .continuous))
    }

    private var depthSwitch: some View {
        HStack(spacing: 0) {
            ForEach(Depth.allCases) { value in
                let isOn = value == depth
                Button {
                    withAnimation(reduceMotion ? nil : Motion.morph) { depth = value }
                } label: {
                    VStack(spacing: 1) {
                        Text(title(value)).font(.headline)
                        Text(subtitle(value)).font(.caption)
                            .opacity(0.8)
                    }
                    .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background {
                        if isOn {
                            Capsule().fill(Theme.accentFill).matchedGeometryEffect(id: "depth", in: highlight)
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.97))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("brief.depth.\(value.rawValue)")
            }
        }
        .padding(4)
        .background(Theme.surfaceMuted, in: .capsule)
        .sensoryFeedback(.selection, trigger: depth)
    }

    private func title(_ value: Depth) -> LocalizedStringKey {
        switch value {
        case .quick: "Quick"
        case .full: brief.kind == .story ? "Full story" : "Exam"
        }
    }

    private func subtitle(_ value: Depth) -> LocalizedStringKey {
        switch value {
        case .quick: "Get it in 30 seconds"
        case .full: brief.kind == .story ? "From the start to today" : "Every side, in few words"
        }
    }

    // MARK: Quick

    private var quick: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(brief.quick.enumerated()), id: \.offset) { index, line in
                Text(text(line))
                    .font(.title3)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .entrance(index)
                if index < brief.quick.count - 1 { Divider().overlay(Theme.line) }
            }
            if brief.kind == .story, let newest = brief.latest.first {
                block("Latest") { dated(newest) }
            }
        }
        .foregroundStyle(Theme.ink)
    }

    // MARK: Full

    private func full(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            if brief.sections.count > 2 { contents(proxy) }
            if !brief.timeline.isEmpty { block("How it unfolded") { timeline } }
            if !brief.latest.isEmpty {
                block("Latest") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(brief.latest.enumerated()), id: \.offset) { _, line in dated(line) }
                    }
                }
            }
            ForEach(Array(brief.sections.enumerated()), id: \.offset) { index, section in
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: section.title)
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Array(section.points.enumerated()), id: \.offset) { _, line in point(line) }
                }
                .id("section-\(index)")
            }
            if !brief.traps.isEmpty { traps }
            if !brief.questions.isEmpty { block("Test yourself") { questions } }
        }
        .foregroundStyle(Theme.ink)
    }

    /// Jumps to a section: an exam brief has up to ten.
    private func contents(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(brief.sections.enumerated()), id: \.offset) { index, section in
                    Button {
                        withAnimation(reduceMotion ? nil : Motion.gentle) { proxy.scrollTo("section-\(index)", anchor: .top) }
                    } label: {
                        Text(verbatim: section.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 44)
                            .background(Theme.accentSoft, in: .capsule)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(.horizontal, Theme.spacing)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.spacing)
    }

    private func block(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func point(_ line: BriefLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Circle().fill(Theme.accentFill).frame(width: 5, height: 5).offset(y: -3).accessibilityHidden(true)
            Text(text(line)).lineSpacing(3)
        }
    }

    private func dated(_ line: BriefLine) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let date = line.date {
                Text(verbatim: Self.readable(date))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.gold)
            }
            Text(text(line)).lineSpacing(3)
        }
    }

    /// A line from the first event to the newest, because here order is the point.
    private var timeline: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(brief.timeline.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(index == brief.timeline.count - 1 ? Theme.goldFill : Theme.accentFill)
                            .frame(width: 11, height: 11)
                            .padding(.top, 4)
                        if index < brief.timeline.count - 1 {
                            Rectangle().fill(Theme.line).frame(width: 2).frame(maxHeight: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    dated(line).padding(.bottom, 20)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var traps: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Easy to get wrong", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Theme.gold)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(brief.traps.enumerated()), id: \.offset) { _, line in
                Text(text(line)).lineSpacing(3)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.goldSoft, in: .rect(cornerRadius: Theme.radius, style: .continuous))
    }

    private var questions: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(brief.questions.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: item.question).font(.headline)
                    if revealed.contains(index) {
                        Text(text(BriefLine(text: item.answer, sources: item.sources)))
                            .lineSpacing(3)
                            .transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
                    } else {
                        Button("Show the answer") {
                            withAnimation(reduceMotion ? nil : Motion.gentle) { _ = revealed.insert(index) }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }

    private var footnote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Written by AI from the sources named. It can contain mistakes: tap a number to open its source.")
            if brief.usesWikipedia { Text("Includes material from Wikipedia, CC BY-SA 4.0.") }
        }
        .font(.footnote)
        .foregroundStyle(Theme.inkSecondary)
    }

    // MARK: Text

    /// The line with its source numbers as small links, and what comes before a colon in bold.
    private func text(_ line: BriefLine) -> AttributedString {
        let isRightToLeft = OutputLanguages.isRightToLeft(language)
        var out = AttributedString()
        if let colon = line.text.firstIndex(of: ":"), line.text[..<colon].split(separator: " ").count <= 5,
           line.text.index(after: colon) < line.text.endIndex, line.text[line.text.index(after: colon)] == " " {
            var name = AttributedString(line.text[...colon])
            name.inlinePresentationIntent = .stronglyEmphasized
            out += name + AttributedString(line.text[line.text.index(after: colon)...])
        } else {
            out += AttributedString(line.text)
        }
        // Right-to-left marks keep the numbers at the end of the line after a Latin word such as "ATP".
        let edge = isRightToLeft ? "\u{200F}" : ""
        if !line.sources.isEmpty { out += AttributedString(edge) }
        for number in line.sources {
            var mark = AttributedString("\u{2009}\(number)\(edge)")
            mark.link = URL(string: "source://\(number)")
            mark.font = .caption2.weight(.bold)
            mark.baselineOffset = 6
            mark.foregroundColor = Theme.accent
            out += mark
        }
        return out
    }

    /// "2026-12-29" in the reader's own style; anything looser ("May 2014") as it is.
    static func readable(_ date: String) -> String {
        guard let value = try? Date(date, strategy: .iso8601.year().month().day()) else { return date }
        // The same calendar and digits as the years beside it, whatever the iPhone's region uses.
        var locale = Locale.Components(locale: .current)
        locale.numberingSystem = Locale.NumberingSystem("latn")
        return value.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: Locale(components: locale),
                                                calendar: Calendar(identifier: .gregorian), timeZone: .gmt))
    }

    // MARK: Actions

    private var actionBar: some View {
        let isOn = player.isCurrent(readingID)
        return HStack(spacing: 0) {
            action(isOn && player.state == .playing ? "Pause" : "Listen", symbol: isOn && player.state == .playing ? "pause.fill" : "headphones",
                   tint: isOn ? Theme.accent : Theme.inkSecondary) { listen() }
                .accessibilityIdentifier("brief.listen")
            action("Ask", symbol: "bubble.left.and.text.bubble.right") { sheet = .ask }
            action("Flashcards", symbol: "rectangle.on.rectangle.angled") { sheet = .flashcards }
            ShareLink(item: brief.plainText(labels: .current)) { label("Share", symbol: "square.and.arrow.up", tint: Theme.inkSecondary) }
            action(didCopy ? "Copied" : "Copy", symbol: didCopy ? "checkmark" : "doc.on.doc", tint: didCopy ? Theme.accent : Theme.inkSecondary) { copy() }
        }
        .padding(.horizontal, 6)
        .glassSurface(Capsule(), interactive: false)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: copies)
    }

    private func action(_ title: LocalizedStringKey, symbol: String, tint: Color = Theme.inkSecondary,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) { label(title, symbol: symbol, tint: tint) }
            .buttonStyle(PressableButtonStyle(scale: 0.9))
    }

    private func label(_ title: LocalizedStringKey, symbol: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.body)
                .frame(height: 22)
                .contentTransition(.symbolEffect(.replace))
            Text(title)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .foregroundStyle(tint)
        .contentShape(.rect)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if let summary {
                Button {
                    summary.isFavorite.toggle()
                    try? context.save()
                } label: {
                    Image(systemName: summary.isFavorite ? "heart.fill" : "heart")
                        .symbolEffect(.bounce.up, value: summary.isFavorite)
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(summary.isFavorite ? Theme.favorite : Theme.inkSecondary)
                }
                .accessibilityLabel(summary.isFavorite ? "Remove from favorites" : "Add to favorites")
                Menu {
                    Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle").foregroundStyle(Theme.inkSecondary)
                }
                .accessibilityLabel("More")
            }
        }
    }

    private func listen() {
        if player.isCurrent(readingID) {
            player.toggle()
            return
        }
        let reading = Reading(id: readingID, title: brief.title, language: language, timeline: NewsTimeline(texts: brief.spoken))
        Task { await player.play(reading, recording: nil) }
    }

    private func copy() {
        UIPasteboard.general.string = brief.plainText(labels: .current)
        copies += 1
        model.settings.hasSharedOrCopied = true
        withAnimation(Motion.playful) { didCopy = true }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(Motion.snappy) { didCopy = false }
        }
    }
}

/// The end of a page that is still being written, or that stopped before its end.
private struct WritingStatus: View {
    let job: BriefJob
    /// Nothing of this depth has come yet.
    let isOpening: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        switch job.phase {
        case .writing, .done:
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(isOpening ? "The full version comes next." : "Still writing. New lines appear here.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                }
                SkeletonBlock(lines: 3, isFramed: false)
            }
            .accessibilityIdentifier("brief.writing")
        case .failed(let error):
            VStack(alignment: .leading, spacing: 10) {
                Text("The brief stopped before its end.").font(.headline)
                Text(verbatim: error.message)
                Text("Nothing was charged.")
                Button("Try again") {
                    // Back to the page, where it starts over.
                    model.briefsPath = []
                    job.start()
                }
                .buttonStyle(PrimaryButtonStyle(fillsWidth: false))
            }
            .font(.footnote)
            .foregroundStyle(Theme.inkSecondary)
            .card()
        }
    }
}

/// Where every number in the brief leads.
private struct BriefSources: View {
    let brief: Brief
    let highlighted: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(brief.sources.enumerated()), id: \.offset) { index, source in
                        row(index + 1, source)
                            .id(index + 1)
                            .listRowBackground(highlighted == index + 1 ? Theme.accentSoft : Theme.surface)
                    }
                    if brief.usesWikipedia, let license = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/") {
                        Link("Includes material from Wikipedia, CC BY-SA 4.0.", destination: license)
                            .font(.footnote)
                            .listRowBackground(Color.clear)
                    }
                }
                .scrollContentBackground(.hidden)
                .pageBackground()
                .onAppear { if let highlighted { proxy.scrollTo(highlighted, anchor: .center) } }
            }
            .navigationTitle("Sources")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        // The page's own link handler catches source numbers; here links leave for the web.
        .environment(\.openURL, OpenURLAction { _ in .systemAction })
    }

    @ViewBuilder
    private func row(_ number: Int, _ source: BriefSource) -> some View {
        if let url = URL(string: source.url) {
            Link(destination: url) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: "\(number)")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: source.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        Text(verbatim: source.publisher).font(.footnote).foregroundStyle(Theme.inkSecondary)
                    }
                    .multilineTextAlignment(.leading)
                }
                .padding(.vertical, 4)
            }
        }
    }
}
