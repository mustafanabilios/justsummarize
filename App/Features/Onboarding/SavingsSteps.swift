import Core
import SwiftUI

/// The proof right after the live demo: both reading times, to scale.
struct SpeedCard: View {
    let originalSeconds: Double
    let summarySeconds: Double
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var savedSeconds: Double { max(0, originalSeconds - summarySeconds) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TimeBar(title: "Reading the original", value: TimeText.short(seconds: originalSeconds),
                    fraction: 1, tint: .secondary, isShown: isShown, order: 0)
            TimeBar(title: "Reading this summary", value: TimeText.short(seconds: summarySeconds),
                    fraction: originalSeconds > 0 ? summarySeconds / originalSeconds : 0,
                    tint: Theme.accent, isShown: isShown, order: 4)
            Label("You just saved about \(TimeText.short(seconds: savedSeconds))", systemImage: "bolt.fill")
                .font(.headline)
                .foregroundStyle(Theme.gold)
                .symbolEffect(.bounce, value: isShown)
        }
        .padding(Theme.spacing)
        .glassSurface()
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onAppear { isShown = true }
        .sensoryFeedback(.success, trigger: isShown)
        .accessibilityElement(children: .combine)
    }
}

/// A labelled bar that grows to its share of the longest time.
private struct TimeBar: View {
    let title: LocalizedStringKey
    let value: String
    let fraction: Double
    let tint: Color
    let isShown: Bool
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(verbatim: value).monospacedDigit().contentTransition(.numericText())
            }
            .font(.footnote.weight(.semibold))
            GeometryReader { proxy in
                Capsule()
                    .fill(tint)
                    .frame(width: max(10, proxy.size.width * (isShown || reduceMotion ? min(max(fraction, 0), 1) : 0)))
                    .animation(reduceMotion ? nil : Motion.stagger(order, base: .spring(response: 0.8, dampingFraction: 0.82)),
                               value: isShown)
                    .animation(reduceMotion ? nil : Motion.bouncy, value: fraction)
            }
            .frame(height: 10)
        }
    }
}

/// What the week costs today, in the user's own numbers.
struct LoadStep: View {
    @Binding var itemsPerWeek: Double
    @Binding var minutesPerItem: Double
    let savings: TimeSavings
    let next: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("How much lands on you each week?")
                    .font(.largeTitle.weight(.bold))
                    .entrance(0)
                Dial(title: "Long things to read or watch", symbol: "tray.full.fill",
                     value: $itemsPerWeek, range: 2...40, step: 1)
                    .entrance(1)
                Dial(title: "Minutes each one takes", symbol: "clock.fill",
                     value: $minutesPerItem, range: 5...60, step: 5)
                    .entrance(2)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Right now that is about \(TimeText.long(minutes: savings.currentMinutesPerWeek)) a week.")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: savings.currentMinutesPerWeek))
                    WeekBlocks(minutes: savings.currentMinutesPerWeek)
                    Text("Each square is half an hour.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .card()
                .animation(Motion.snappy, value: savings)
                .entrance(3)
            }
            .padding(Theme.spacing)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Show my time back", action: next)
                .buttonStyle(PrimaryButtonStyle())
                .padding(Theme.spacing)
                .accessibilityIdentifier("onboarding.load.continue")
        }
    }
}

private struct Dial: View {
    let title: LocalizedStringKey
    let symbol: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Label {
                    Text(title).font(.headline)
                } icon: {
                    Image(systemName: symbol)
                        .foregroundStyle(Theme.accent)
                        .symbolEffect(.bounce, value: value)
                }
                Spacer()
                Text(Int(value.rounded()), format: .number)
                    .font(.largeTitle.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText(value: value))
                    .animation(Motion.snappy, value: value)
            }
            Slider(value: $value, in: range, step: step) { Text(title) }
                .frame(minHeight: 44)
        }
        .card()
        .sensoryFeedback(.selection, trigger: value)
    }
}

/// One square per half hour, popping in and out as the sliders move.
private struct WeekBlocks: View {
    let minutes: Double
    private static let capacity = 80
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let filled = min(Self.capacity, Int((minutes / 30).rounded(.up)))
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 16), spacing: 4) {
            ForEach(0..<Self.capacity, id: \.self) { index in
                let isOn = index < filled
                RoundedRectangle(cornerRadius: 3)
                    .fill(isOn ? Theme.accentFill : Theme.surfaceMuted)
                    .aspectRatio(1, contentMode: .fit)
                    .scaleEffect(isOn ? 1 : 0.7)
                    .animation(reduceMotion ? nil : Motion.playful.delay(Double(index % 16) * 0.012), value: isOn)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The payoff: the saved time counts up, the ring fills and the week shrinks.
struct SavingsStep: View {
    let savings: TimeSavings
    let next: () -> Void
    /// 0 nothing, 1 today's week, 2 the saving, 3 what it buys.
    @State private var stage = 0
    @State private var bursts = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("Your time back")
                    .font(.largeTitle.weight(.bold))
                    .entrance(0)
                ring
                VStack(alignment: .leading, spacing: 12) {
                    TimeBar(title: "Without summaries", value: TimeText.long(minutes: savings.currentMinutesPerWeek),
                            fraction: 1, tint: .secondary, isShown: stage >= 1, order: 0)
                    TimeBar(title: "With JustSummarize", value: TimeText.long(minutes: savings.minutesPerWeekWithSummaries),
                            fraction: stage >= 2 ? 1 - savings.savedFraction : 1, tint: Theme.accent, isShown: stage >= 1, order: 3)
                }
                .card()
                .entrance(2)
                HStack(alignment: .top, spacing: 10) {
                    StatTile(symbol: "film.fill", number: savings.filmsPerMonth, caption: "films’ worth, every month",
                             isShown: stage >= 3, order: 0)
                    StatTile(symbol: "graduationcap.fill", number: savings.studySessionsPerMonth, caption: "study sessions, every month",
                             isShown: stage >= 3, order: 2)
                    StatTile(symbol: "briefcase.fill", number: savings.workdaysPerYear, caption: "workdays, every year",
                             isShown: stage >= 3, order: 4)
                }
                .fixedSize(horizontal: false, vertical: true)
                Text("Estimate from your answers: about one minute per summary, with 3 in 10 items still read in full.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .entrance(8)
            }
            .padding(Theme.spacing)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Win my time back", action: next)
                .buttonStyle(PrimaryButtonStyle())
                .padding(Theme.spacing)
                .accessibilityIdentifier("onboarding.savings.continue")
        }
        .task { await play() }
        .sensoryFeedback(.success, trigger: bursts)
    }

    private var ring: some View {
        let isRevealed = stage >= 2
        return ZStack {
            BurstRing(trigger: bursts)
                .frame(width: 190, height: 190)
            Circle()
                .stroke(Theme.accentSoft, lineWidth: 18)
            Circle()
                .trim(from: 0, to: isRevealed ? savings.savedFraction : 0)
                .stroke(AngularGradient(colors: [Theme.accentFill, Theme.sky, Theme.accentFill], center: .center),
                        style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(verbatim: TimeText.long(minutes: isRevealed ? savings.savedMinutesPerWeek : 0))
                    .font(.title.weight(.heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: isRevealed ? savings.savedMinutesPerWeek : 0))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("back every week")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(30)
        }
        .frame(width: 210, height: 210)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .scaleEffect(isRevealed || reduceMotion ? 1 : 0.9)
        .accessibilityElement(children: .combine)
    }

    private func play() async {
        guard !reduceMotion else {
            stage = 3
            return
        }
        do {
            try await Task.sleep(for: .milliseconds(350))
            stage = 1
            try await Task.sleep(for: .milliseconds(850))
            withAnimation(.spring(response: 1.1, dampingFraction: 0.8)) { stage = 2 }
            try await Task.sleep(for: .milliseconds(900))
            bursts += 1
            withAnimation(Motion.bouncy) { stage = 3 }
        } catch {
            // Cancelled because the screen went away.
        }
    }
}

private struct StatTile: View {
    let symbol: String
    let number: Int
    let caption: LocalizedStringKey
    let isShown: Bool
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let visible = isShown || reduceMotion
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce.up, value: isShown)
            Text(visible ? number : 0, format: .number)
                .font(.title.weight(.heavy))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(visible ? number : 0)))
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(Theme.ink)
        .raised()
        .scaleEffect(visible ? 1 : 0.7)
        .opacity(visible ? 1 : 0)
        .animation(reduceMotion ? nil : Motion.stagger(order, base: Motion.playful), value: isShown)
        .accessibilityElement(children: .combine)
    }
}
