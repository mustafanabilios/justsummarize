import Core
import SwiftUI

/// The welcome scene: a pile of long material flies in, then distils into one line while
/// the clock rolls from hours to seconds. It plays once (tap to replay) and then rests.
struct DistillHero: View {
    private enum Phase: Int {
        case empty, piled, distilling, distilled
    }

    private struct Item: Identifiable {
        let id: Int
        let kind: SourceKind
        let minutes: Int
        let x: CGFloat
        let y: CGFloat
        let angle: Double
    }

    private static let items = [
        Item(id: 0, kind: .article, minutes: 12, x: -88, y: -92, angle: -11),
        Item(id: 1, kind: .pdf, minutes: 45, x: 86, y: -72, angle: 9),
        Item(id: 2, kind: .youtube, minutes: 28, x: -80, y: 14, angle: 7),
        Item(id: 3, kind: .audio, minutes: 52, x: 84, y: 34, angle: -8),
        Item(id: 4, kind: .scan, minutes: 9, x: -4, y: 96, angle: 3),
    ]

    private static let readSeconds = 20.0

    @State private var phase: Phase = .empty
    @State private var run = 0
    @State private var bursts = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var languageCode: String {
        SampleContent.isArabic(Locale.current.language.languageCode?.identifier) ? "ar" : "en"
    }

    private var totalSeconds: Double { Double(Self.items.map(\.minutes).reduce(0, +) * 60) }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                BurstRing(trigger: bursts)
                    .frame(width: 130, height: 130)
                ForEach(Self.items) { card($0) }
                if phase == .distilled {
                    goldenLine
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 290)
            clock
        }
        .contentShape(.rect)
        .onTapGesture { run += 1 }
        .task(id: run) { await play() }
        .sensoryFeedback(.impact(weight: .medium), trigger: bursts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Everything long, distilled to what matters."))
    }

    private func card(_ item: Item) -> some View {
        let isIn = phase != .empty
        let isGathered = phase == .distilling || phase == .distilled
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: item.kind.symbol)
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.bounce, value: phase == .piled)
                Text(verbatim: TimeText.long(minutes: Double(item.minutes)))
                    .font(.caption.weight(.bold))
            }
            ForEach(0..<3, id: \.self) { line in
                Capsule()
                    .fill(Theme.surfaceMuted)
                    .frame(width: line == 2 ? 46 : 82, height: 6)
            }
        }
        .padding(13)
        .foregroundStyle(Theme.ink)
        .background(Theme.surface, in: .rect(cornerRadius: 18, style: .continuous))
        .shadow(color: Theme.shadow, radius: 14, y: 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .rotationEffect(.degrees(isGathered ? item.angle * 12 : item.angle))
        .scaleEffect(isGathered ? 0.1 : (isIn ? 1 : 1.6))
        .offset(x: isGathered ? 0 : (isIn ? item.x : item.x * 3), y: isGathered ? 0 : (isIn ? item.y : item.y - 260))
        .opacity(phase == .piled || phase == .distilling ? 1 : 0)
        .animation(reduceMotion ? nil : Motion.stagger(item.id * 2, base: Motion.playful), value: phase)
    }

    private var goldenLine: some View {
        VStack(spacing: 12) {
            Label("Golden Line", systemImage: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.gold)
                .symbolEffect(.bounce, value: bursts)
            RevealText(SampleContent.result(languageCode: languageCode).goldenLine, delay: 0.25)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentLanguage(languageCode)
        }
        .padding(20)
        .frame(maxWidth: 310)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .glassSurface()
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radius)
                .stroke(LinearGradient(colors: [Theme.goldFill, Theme.accentFill], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 2)
        }
        .shadow(color: Theme.accentFill.opacity(0.28), radius: 24)
    }

    /// Rolls from the length of the pile down to the time it takes to read one line.
    private var clock: some View {
        let isShort = phase == .distilled
        return Label {
            Text(verbatim: isShort ? TimeText.short(seconds: Self.readSeconds) : TimeText.long(minutes: totalSeconds / 60))
                .font(.title2.weight(.heavy))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
        } icon: {
            Image(systemName: isShort ? "bolt.fill" : "clock.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .foregroundStyle(isShort ? Theme.accent : .secondary)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Theme.accent.opacity(isShort ? 0.14 : 0.05), in: .capsule)
        .opacity(phase == .empty ? 0 : 1)
        .scaleEffect(isShort ? 1.08 : 1)
        .animation(reduceMotion ? nil : Motion.playful, value: phase)
    }

    private func play() async {
        guard !reduceMotion else {
            phase = .distilled
            return
        }
        phase = .empty
        do {
            try await Task.sleep(for: .milliseconds(180))
            phase = .piled
            try await Task.sleep(for: .milliseconds(1500))
            phase = .distilling
            try await Task.sleep(for: .milliseconds(620))
            withAnimation(Motion.playful) { phase = .distilled }
            bursts += 1
        } catch {
            // Cancelled because the screen went away.
        }
    }
}
