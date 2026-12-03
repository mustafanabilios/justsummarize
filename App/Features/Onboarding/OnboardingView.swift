import Core
import SwiftData
import SwiftUI

struct OnboardingView: View {
    /// Hook, proof, personalize, the cost of today, the payoff, sign in, then the welcome gift.
    private enum Step: Int { case welcome, demo, personalize, load, savings, account, gift }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .welcome
    @State private var itemsPerWeek: Double = 10
    @State private var minutesPerItem: Double = 15

    private var savings: TimeSavings {
        TimeSavings(itemsPerWeek: Int(itemsPerWeek.rounded()), minutesPerItem: Int(minutesPerItem.rounded()))
    }

    var body: some View {
        ZStack {
            AmbientBackground(step: step.rawValue)
            VStack(spacing: 0) {
                if step != .gift {
                    StepBar(stepNumber: min(step.rawValue + 1, Step.account.rawValue), stepTotal: Step.account.rawValue)
                        .padding(.horizontal, Theme.spacing)
                        .padding(.top, 8)
                }
                ZStack {
                    page
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.bouncy, value: step)
    }

    @ViewBuilder
    private var page: some View {
        switch step {
        case .welcome:
            WelcomeStep { step = .demo }.transition(slide)
        case .demo:
            DemoStep { step = .personalize }.transition(slide)
        case .personalize:
            PersonalizeStep { typicalMinutes in
                minutesPerItem = typicalMinutes
                step = .load
            }
            .transition(slide)
        case .load:
            LoadStep(itemsPerWeek: $itemsPerWeek, minutesPerItem: $minutesPerItem, savings: savings) {
                step = .savings
            }
            .transition(slide)
        case .savings:
            SavingsStep(savings: savings) {
                model.settings.estimatedSavedMinutesPerWeek = savings.savedMinutesPerWeek
                model.settings.itemsPerWeek = Int(itemsPerWeek.rounded())
                step = model.account.isSignedIn ? .gift : .account
            }
            .transition(slide)
        case .account:
            SignInStep { step = .gift }.transition(slide)
        case .gift:
            WelcomeGift { complete() }.transition(slide)
        }
    }

    private var slide: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                              removal: .move(edge: .leading).combined(with: .opacity))
    }

    private func complete() {
        model.settings.hasOnboarded = true
    }
}

private struct StepBar: View {
    let stepNumber: Int
    let stepTotal: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...stepTotal, id: \.self) { index in
                Capsule()
                    .fill(Theme.accentSoft)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Theme.accentFill)
                            .scaleEffect(x: index <= stepNumber ? 1 : 0, anchor: .leading)
                    }
                    .frame(height: 5)
            }
        }
        .animation(Motion.gentle, value: stepNumber)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(stepNumber) of \(stepTotal)"))
    }
}

private struct WelcomeStep: View {
    let next: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                LogoLockup(size: 38)
                    .padding(.top, 12)
                    .entrance(0)
                DistillHero()
                RevealText(localized("Read less. Know more."), delay: 0.35)
                    .font(.largeTitle.weight(.heavy))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Summarize anything in seconds, privately, in your language.")
                    .font(.title3)
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .entrance(10)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .foregroundStyle(Theme.ink)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button("Try it now", action: next)
                .buttonStyle(PrimaryButtonStyle())
                .padding(Theme.spacing)
                .entrance(12)
                .accessibilityIdentifier("onboarding.try")
        }
    }
}

private struct DemoStep: View {
    let next: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var job: SummaryJob?
    @State private var isRevealed = false

    private var isReady: Bool { isRevealed && job?.phase == .done }

    private var languageCode: String { Locale.current.language.languageCode?.identifier ?? "en" }
    private var sampleCode: String { SampleContent.isArabic(languageCode) ? "ar" : "en" }

    private var originalSeconds: Double {
        ReadingTime.seconds(for: SampleContent.article(languageCode: languageCode).text, languageCode: sampleCode)
    }

    private var summarySeconds: Double {
        let partial = job?.partial ?? PartialSummary()
        let text = ([partial.goldenLine ?? "", partial.summary ?? ""] + partial.keyPoints).joined(separator: " ")
        return ReadingTime.seconds(for: text, languageCode: sampleCode)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Text("Watch it work")
                    .font(.largeTitle.weight(.bold))
                    .entrance(0)
                Label {
                    Text(verbatim: SampleContent.article(languageCode: languageCode).title)
                } icon: {
                    Image(systemName: "doc.text.fill")
                }
                .font(.headline)
                .foregroundStyle(.secondary)
                .contentLanguage(SampleContent.isArabic(languageCode) ? "ar" : "en")
                .entrance(1)
                if let job {
                    if isRevealed {
                        SummaryContentView(partial: job.partial, language: SampleContent.isArabic(languageCode) ? "ar" : "en",
                                           mode: .keyPoints, isStreaming: job.isRunning)
                    } else {
                        CondenseScene(job: job, isCompact: true) {
                            withAnimation(reduceMotion ? nil : Motion.bouncy) { isRevealed = true }
                        }
                        .containerRelativeFrame(.vertical) { height, _ in height * 0.74 }
                        .clipShape(.rect(cornerRadius: 30, style: .continuous))
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }
            .padding(Theme.spacing)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                if isReady {
                    SpeedCard(originalSeconds: originalSeconds, summarySeconds: summarySeconds)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
                Button(isReady ? "Continue" : "Skip", action: next)
                    .buttonStyle(PrimaryButtonStyle())
                    .contentTransition(.interpolate)
                    .accessibilityIdentifier("onboarding.continue")
            }
            .padding(Theme.spacing)
            .animation(reduceMotion ? nil : Motion.bouncy, value: isReady)
        }
        .task {
            guard job == nil else { return }
            let demo = SummaryJob(input: .document(SampleContent.article(languageCode: languageCode)),
                                  options: SummaryOptions(), context: context, settings: model.settings,
                                  prebaked: SampleContent.result(languageCode: languageCode), isDemo: true)
            job = demo
            demo.start()
        }
        .onDisappear { job?.cancel() }
    }
}

private enum Interest: String, CaseIterable, Identifiable {
    case articles, papers, youtube, lectures, work
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .articles: "Articles"
        case .papers: "PDFs & papers"
        case .youtube: "YouTube"
        case .lectures: "Lectures & voice"
        case .work: "Work docs"
        }
    }

    var symbol: String {
        switch self {
        case .articles: "newspaper.fill"
        case .papers: "doc.text.magnifyingglass"
        case .youtube: "play.rectangle.fill"
        case .lectures: "mic.fill"
        case .work: "briefcase.fill"
        }
    }

    var typicalMinutes: Double {
        switch self {
        case .articles: 10
        case .papers: 30
        case .youtube: 20
        case .lectures: 45
        case .work: 15
        }
    }

    /// A starting point for the next screen's slider, rounded to its five-minute steps.
    static func typicalMinutes(for chosen: Set<Interest>) -> Double {
        guard !chosen.isEmpty else { return 15 }
        let average = chosen.map(\.typicalMinutes).reduce(0, +) / Double(chosen.count)
        return (average / 5).rounded() * 5
    }

    static func defaultMode(for chosen: Set<Interest>) -> SummaryMode {
        if chosen.contains(.papers) { return .research }
        if chosen.contains(.lectures) { return .study }
        if chosen == [.work] { return .meeting }
        return .keyPoints
    }
}

private struct PersonalizeStep: View {
    let next: (Double) -> Void
    @Environment(AppModel.self) private var model
    @State private var chosen: Set<Interest> = []

    var body: some View {
        @Bindable var settings = model.settings
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("What will you summarize most?")
                    .font(.largeTitle.weight(.bold))
                    .entrance(0)
                ForEach(Array(Interest.allCases.enumerated()), id: \.element) { index, interest in
                    let isOn = chosen.contains(interest)
                    Button {
                        withAnimation(Motion.playful) {
                            if isOn { chosen.remove(interest) } else { chosen.insert(interest) }
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: interest.symbol)
                                .foregroundStyle(Theme.accent)
                                .frame(width: 30)
                                .symbolEffect(.bounce, value: isOn)
                            Text(interest.title).font(.headline)
                            Spacer()
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isOn ? Theme.accent : .secondary)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .padding(Theme.spacing)
                        .frame(minHeight: 60)
                        .foregroundStyle(Theme.ink)
                        .raised()
                        .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).stroke(Theme.accentFill, lineWidth: isOn ? 2.5 : 0))
                        .scaleEffect(isOn ? 1.02 : 1)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .entrance(index + 1)
                }
                LabeledContent("Summary language") {
                    Picker("Summary language", selection: $settings.outputLanguage) {
                        Text("Auto").tag(OutputLanguages.auto)
                        ForEach(OutputLanguages.supported, id: \.self) { code in
                            Text(verbatim: LanguageNames.native(code)).tag(code)
                        }
                    }
                    .labelsHidden()
                }
                .card()
                .entrance(7)
            }
            .padding(Theme.spacing)
        }
        .sensoryFeedback(.selection, trigger: chosen)
        .safeAreaInset(edge: .bottom) {
            Button("Continue") {
                settings.interests = chosen.map(\.rawValue)
                settings.defaultMode = Interest.defaultMode(for: chosen)
                next(Interest.typicalMinutes(for: chosen))
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(Theme.spacing)
            .accessibilityIdentifier("onboarding.personalize.continue")
        }
    }
}
