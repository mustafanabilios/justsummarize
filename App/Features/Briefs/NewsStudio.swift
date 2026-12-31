import Core
import SwiftUI

/// The news desk at night: one dark surface on a light page, with the bulletin's own wave across it.
struct NewsStudio: View {
    let desk: NewsDesk
    /// Called when Briefs haven't been allowed yet.
    let askConsent: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case transcript, settings
        var id: String { rawValue }
    }

    private var isAllowed: Bool { model.settings.hasBriefConsent || MockEngine.isTestRun }
    private var player: ReadingPlayer { desk.player }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            fields
            Group {
                if !isAllowed {
                    invitation
                } else {
                    switch desk.phase {
                    case .idle, .loading: loading
                    case .ready(let edition): bulletin(edition)
                    case .failed(let error): failure(error)
                    }
                }
            }
            .padding(.horizontal, 20)
            .transition(.opacity)
        }
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.04, green: 0.09, blue: 0.22), Color(red: 0.05, green: 0.17, blue: 0.42)],
                                     startPoint: .top, endPoint: .bottom))
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: desk.phase)
        .animation(reduceMotion ? nil : Motion.bouncy, value: player.state)
        .animation(reduceMotion ? nil : Motion.bouncy, value: desk.isPreparing)
        .sheet(item: $sheet) { value in
            switch value {
            case .transcript:
                if let edition = desk.edition { NewsTranscript(edition: edition, desk: desk) }
            case .settings:
                NewsSettings()
                    .presentationDetents([.medium, .large])
            }
        }
        .onChange(of: model.settings.newsField) { _, _ in desk.refresh() }
        .onChange(of: model.settings.newsCountry) { _, _ in desk.refresh() }
        .onChange(of: model.settings.briefLanguage) { _, _ in desk.refresh() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("briefs.news")
    }

    private var header: some View {
        HStack {
            Text("Today’s news")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                sheet = .settings
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .accessibilityLabel("News settings")
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, -6)
    }

    private var fields: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(NewsField.allCases) { field in
                        let isOn = field == model.settings.newsField
                        Button {
                            withAnimation(Motion.snappy) { model.settings.newsField = field }
                        } label: {
                            Text(verbatim: field == .country ? countryName : localized(field.titleKey))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isOn ? Theme.navy : .white)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .background(isOn ? Theme.goldFill : .white.opacity(0.1), in: .capsule)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                        .id(field)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .sensoryFeedback(.selection, trigger: model.settings.newsField)
            .onChange(of: model.settings.newsField, initial: true) { _, field in
                withAnimation(Motion.snappy) { proxy.scrollTo(field, anchor: .center) }
            }
        }
    }

    private var countryName: String {
        Locale.current.localizedString(forRegionCode: model.settings.newsCountry) ?? localized(NewsField.country.titleKey)
    }

    // MARK: States

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("The last 24 hours of a field, read to you in under five minutes.")
                .font(.title2.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
            Button("Hear today’s bulletin", action: askConsent)
                .buttonStyle(GoldButtonStyle())
                .accessibilityIdentifier("news.start")
        }
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Gathering the last 24 hours…")
                .font(.title2.weight(.heavy))
            HStack(spacing: 10) {
                ProgressView().tint(.white)
                Text("The first listener of the day waits a little. After that it’s instant.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(minHeight: 170, alignment: .topLeading)
    }

    private func failure(_ error: AppError) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: error.message)
                .font(.title3.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Button("Try again") { desk.refresh(force: true) }
                .buttonStyle(GoldButtonStyle())
        }
    }

    // MARK: Bulletin

    private func bulletin(_ edition: NewsEdition) -> some View {
        let isOn = player.isCurrent(edition.id)
        let timeline = NewsTimeline(edition)
        let story = isOn ? player.story : nil
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: story.map { edition.stories[$0].title } ?? edition.title)
                    .font(.title2.weight(.heavy))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(story ?? -1)
                    .transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
                    .contentLanguage(edition.language)
                    .accessibilityIdentifier("news.title")
                Text("Stories: \(edition.stories.count). About \(minutes(timeline)) min.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .frame(minHeight: 92, alignment: .topLeading)
            .animation(reduceMotion ? nil : Motion.gentle, value: story)

            Wave(edition: edition, timeline: timeline, playhead: isOn ? player.playhead : 0)

            controls(edition, isOn: isOn)

            if desk.isPreparing {
                Button("Start now with my iPhone’s voice") { desk.useDeviceVoice() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.goldFill)
                    .frame(minHeight: 44)
            }

            HStack(spacing: 12) {
                Button {
                    sheet = .transcript
                } label: {
                    Label("Read it, with sources", systemImage: "text.alignleft")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("news.read")
                Spacer(minLength: 0)
                Text("AI voice")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private func controls(_ edition: NewsEdition, isOn: Bool) -> some View {
        HStack {
            Menu {
                Picker("Speed", selection: Binding(get: { player.rate }, set: { player.setRate($0) })) {
                    ForEach(ReadingPlayer.rates, id: \.self) { Text(verbatim: "\($0.formatted())×").tag($0) }
                }
            } label: {
                Text(verbatim: "\(player.rate.formatted())×")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .frame(width: 52, height: 44)
            }
            .accessibilityLabel("Speed")
            Spacer()
            step("backward.end.fill", label: "Previous story", by: -1, isOn: isOn)
            Button {
                desk.toggle()
            } label: {
                ZStack {
                    Circle().fill(Theme.goldFill)
                    if desk.isPreparing || (isOn && player.isWaiting) {
                        ProgressView().tint(Theme.navy)
                    } else {
                        Image(systemName: isOn && player.state == .playing ? "pause.fill" : "play.fill")
                            .font(.title.weight(.bold))
                            .foregroundStyle(Theme.navy)
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 72, height: 72)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.88))
            .sensoryFeedback(.impact(flexibility: .soft), trigger: player.state)
            .accessibilityLabel(isOn && player.state == .playing ? "Pause" : "Play")
            .accessibilityIdentifier("news.play")
            .padding(.horizontal, 10)
            step("forward.end.fill", label: "Next story", by: 1, isOn: isOn)
            Spacer()
            Color.clear.frame(width: 52, height: 44)
        }
        // Transport controls keep their order in every language.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func step(_ symbol: String, label: LocalizedStringKey, by step: Int, isOn: Bool) -> some View {
        Button {
            player.skip(step)
        } label: {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 48, height: 48)
                .contentShape(.circle)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.86))
        .disabled(!isOn)
        .opacity(isOn ? 1 : 0.4)
        .accessibilityLabel(Text(label))
    }

    private func minutes(_ timeline: NewsTimeline) -> Int { max(1, Int((timeline.estimatedSeconds / 60).rounded())) }
}

/// The bulletin as a wave drawn from its own words, with a gap where each story begins.
private struct Wave: View {
    let edition: NewsEdition
    let timeline: NewsTimeline
    let playhead: Double
    private static let count = 56

    var body: some View {
        let heights = NewsTimeline.bars(for: edition, count: Self.count)
        GeometryReader { proxy in
            bars(heights).foregroundStyle(.white.opacity(0.28))
            bars(heights)
                .foregroundStyle(Theme.goldFill)
                .mask(alignment: .leading) {
                    Rectangle().frame(width: proxy.size.width * playhead)
                }
        }
        .frame(height: 54)
        .accessibilityHidden(true)
    }

    private func bars(_ heights: [Double]) -> some View {
        HStack(spacing: 0) {
            ForEach(heights.indices, id: \.self) { index in
                Capsule()
                    .frame(width: 3, height: startsStory(index) ? 5 : 54 * heights[index])
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func startsStory(_ index: Int) -> Bool {
        let from = Double(index) / Double(Self.count), to = Double(index + 1) / Double(Self.count)
        return timeline.segments.contains { $0.story != nil && $0.start > from && $0.start <= to }
    }
}

struct GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableButtonStyle(scale: 0.96).makeBody(configuration: configuration)
            .font(.headline)
            .foregroundStyle(Theme.navy)
            .padding(.horizontal, 20)
            .frame(minHeight: 50)
            .background(Theme.goldFill, in: .capsule)
    }
}

/// The bulletin to read, each story with where it comes from.
struct NewsTranscript: View {
    let edition: NewsEdition
    let desk: NewsDesk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(verbatim: edition.title)
                            .font(.title.weight(.heavy))
                            .accessibilityAddTraits(.isHeader)
                        if !edition.intro.isEmpty {
                            Text(verbatim: edition.intro).foregroundStyle(Theme.inkSecondary)
                        }
                    }
                    ForEach(Array(edition.stories.enumerated()), id: \.offset) { index, story in
                        section(story, isRead: desk.player.isCurrent(edition.id) && desk.player.story == index)
                            .onTapGesture { desk.open(story: index) }
                    }
                    Text("Written and read by AI from the sources named. It can contain mistakes, so open the source before relying on it.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                }
                .foregroundStyle(Theme.ink)
                .padding(20)
                .contentLanguage(edition.language)
            }
            .pageBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Play", systemImage: desk.player.isCurrent(edition.id) && desk.player.state == .playing ? "pause.fill" : "play.fill") { desk.toggle() }
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDragIndicator(.visible)
    }

    private func section(_ story: NewsStory, isRead: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: story.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(isRead ? Theme.accent : Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: story.text)
                .lineSpacing(5)
                .textSelection(.enabled)
            FlowLayout(spacing: 14) {
                ForEach(Array(story.sources.enumerated()), id: \.offset) { _, source in
                    if let url = URL(string: source.url) {
                        Link(destination: url) {
                            Text(verbatim: source.publisher)
                                .font(.footnote.weight(.semibold))
                                .underline()
                                .foregroundStyle(Theme.accent)
                                .frame(minHeight: 36)
                        }
                    }
                }
            }
        }
        .contentShape(.rect)
        .animation(Motion.gentle, value: isRead)
    }
}

/// Field, country, language and the daily reminder.
struct NewsSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var remindAt = Date()
    @State private var isReminding = false
    @State private var isRefused = false

    private static let regions: [String] = Locale.Region.isoRegions
        .map(\.identifier)
        .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }

    var body: some View {
        @Bindable var settings = model.settings
        NavigationStack {
            Form {
                Section {
                    Picker("Field", selection: $settings.newsField) {
                        ForEach(NewsField.allCases) { Label(LocalizedStringKey($0.titleKey), systemImage: $0.symbol).tag($0) }
                    }
                    Picker("Country", selection: $settings.newsCountry) {
                        ForEach(countries, id: \.code) { Text(verbatim: $0.name).tag($0.code) }
                    }
                    .pickerStyle(.navigationLink)
                    LanguagePicker(codes: languages)
                }
                .listRowBackground(Theme.surface)
                Section {
                    Toggle("Remind me every day", isOn: $isReminding)
                    if isReminding {
                        DatePicker("Time", selection: $remindAt, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    if isRefused { Text("Notifications are off for JustSummarize. You can turn them on in the Settings app.") }
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .pageBackground()
            .navigationTitle("News settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .onAppear {
            let minutes = model.settings.newsReminderMinutes ?? 7 * 60 + 30
            remindAt = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
            isReminding = model.settings.newsReminderMinutes != nil
        }
        .onChange(of: isReminding) { _, isOn in update(isOn) }
        .onChange(of: remindAt) { _, _ in if isReminding { update(true) } }
    }

    /// The bulletin's six languages, plus the one chosen for briefs when it is another.
    private var languages: [String] {
        let chosen = model.settings.briefLanguage
        return NewsEdition.languages + (NewsEdition.languages.contains(chosen) ? [] : [chosen])
    }

    private var countries: [(code: String, name: String)] {
        Self.regions
            .compactMap { code in Locale.current.localizedString(forRegionCode: code).map { (code, $0) } }
            .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
            .map { (code: $0.0, name: $0.1) }
    }

    private func update(_ isOn: Bool) {
        guard isOn else {
            model.settings.newsReminderMinutes = nil
            NewsReminder.cancel()
            return
        }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: remindAt)
        let minutes = (parts.hour ?? 7) * 60 + (parts.minute ?? 30)
        guard minutes != model.settings.newsReminderMinutes else { return }
        Task {
            if await NewsReminder.schedule(minutes: minutes) {
                model.settings.newsReminderMinutes = minutes
                isRefused = false
            } else {
                isRefused = true
                isReminding = false
            }
        }
    }
}
