import Core
import SwiftUI

/// Three short pages that show what Briefs and the news do and how to use them. One golden line runs
/// through all of them: it underlines the subject you type, stretches into a story's timeline, then
/// becomes the newsreader's voice.
struct FeatureTour: View {
    enum Page: Int, CaseIterable, Identifiable {
        case ask, story, news
        var id: Int { rawValue }
    }

    /// Called with `true` when the reader wants to try Briefs right away.
    let finish: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var page: Page = .ask
    @State private var replays = 0

    var body: some View {
        VStack(spacing: 0) {
            top
            TourStage(page: page, replays: replays)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .onTapGesture { replays += 1 }
                .accessibilityHidden(true)
            words
        }
        .foregroundStyle(.white)
        .background {
            LinearGradient(colors: [Color(red: 0.04, green: 0.09, blue: 0.22), Color(red: 0.02, green: 0.22, blue: 0.62)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            let across = value.predictedEndTranslation.width * (layoutDirection == .rightToLeft ? -1 : 1)
            guard abs(across) > 90, abs(across) > abs(value.translation.height) else { return }
            move(across < 0 ? 1 : -1)
        })
        .sensoryFeedback(.selection, trigger: page)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func move(_ step: Int) {
        guard let next = Page(rawValue: page.rawValue + step) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.9)) { page = next }
    }

    private var stepNumber: Int { page.rawValue + 1 }
    private var stepTotal: Int { Page.allCases.count }

    private var top: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(Page.allCases) { item in
                    Capsule()
                        .fill(item == page ? Theme.goldFill : .white.opacity(0.28))
                        .frame(width: item == page ? 26 : 8, height: 8)
                }
            }
            .animation(reduceMotion ? nil : Motion.bouncy, value: page)
            .accessibilityElement()
            .accessibilityLabel(Text("Step \(stepNumber) of \(stepTotal)"))
            Spacer()
            Button("Skip") { finish(false) }
                .font(.headline)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("tour.skip")
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.largeTitle.weight(.heavy))
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .fixedSize(horizontal: false, vertical: true)
            .id(page)
            .transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
            .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            Button(page == .news ? "Try it now" : "Next") {
                if page == .news { finish(true) } else { move(1) }
            }
            .buttonStyle(TourButtonStyle())
            .accessibilityIdentifier("tour.next")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    private var title: LocalizedStringKey {
        switch page {
        case .ask: "Name anything"
        case .story: "Get the whole story"
        case .news: "Hear today’s news"
        }
    }

    private var detail: LocalizedStringKey {
        switch page {
        case .ask: "Open Briefs and type a subject. Quick gives you the idea, Exam covers every side of it. Tap a small number to see where a line comes from."
        case .story: "Type something in the news. See how it began, what changed it, and what happened in the last days."
        case .news: "Pick a field or your country and press play. Lock your iPhone and keep listening. It’s free."
        }
    }
}

private struct TourButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableButtonStyle(scale: 0.97).makeBody(configuration: configuration)
            .font(.headline)
            .foregroundStyle(Theme.navy)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.goldFill, in: .capsule)
    }
}

// MARK: The drawing

/// An offset from the leading side: plain offsets don't follow a right-to-left layout.
private struct Shift: ViewModifier {
    let x: CGFloat
    let y: CGFloat
    @Environment(\.layoutDirection) private var direction

    func body(content: Content) -> some View {
        content.offset(x: direction == .rightToLeft ? -x : x, y: y)
    }
}

private extension View {
    func shifted(x: CGFloat, y: CGFloat = 0) -> some View { modifier(Shift(x: x, y: y)) }
}

/// Plays one short scene for each page, once. A tap plays it again.
private struct TourStage: View {
    let page: FeatureTour.Page
    let replays: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far the scene has got. Each beat is one state change, and the last one is the still picture.
    @State private var beat = 0
    @State private var typed = 0

    private static let lastBeat = 7
    private var code: String { Bundle.main.preferredLocalizations.first ?? "en" }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            // The line sits a third of the way down for the subject, lower for a story, in the middle for the voice.
            let height: CGFloat = page == .ask ? 0.3 : page == .story ? 0.62 : 0.52
            ZStack {
                switch page {
                case .ask: AskScene(beat: beat, word: String(subject.prefix(typed)), code: code, size: size).transition(scene)
                case .story: StoryScene(beat: beat, code: code, size: size, lineY: size.height * height).transition(scene)
                case .news: NewsScene(beat: beat, code: code, size: size).transition(scene)
                }
                GoldenThread(shape: Double(page.rawValue), drawn: page == .ask && beat == 0 ? 0.02 : 1)
                    .stroke(Theme.goldFill, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    .frame(height: 150)
                    .padding(.horizontal, 24)
                    .position(x: size.width / 2, y: size.height * height)
                    // The line reads in the direction of the language, like the words on it.
                    .environment(\.layoutDirection, .leftToRight)
                    .flipsForRightToLeftLayoutDirection(true)
            }
        }
        .task(id: "\(page.rawValue)-\(replays)") { await play() }
    }

    private var subject: String { BriefSamples.text("title", language: code) }
    private var scene: AnyTransition { reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94)) }

    private func play() async {
        guard !reduceMotion else {
            typed = subject.count
            beat = Self.lastBeat
            return
        }
        beat = 0
        typed = 0
        do {
            // The line takes its new shape first.
            try await Task.sleep(for: .milliseconds(page == .ask ? 450 : 750))
            if page == .ask {
                withAnimation(.smooth(duration: 0.7)) { beat = 1 }
                for count in 1...subject.count {
                    try await Task.sleep(for: .milliseconds(62))
                    typed = count
                }
                try await Task.sleep(for: .milliseconds(280))
            }
            for next in (page == .ask ? 2 : 1)...Self.lastBeat {
                withAnimation(Motion.bouncy) { beat = next }
                try await Task.sleep(for: .milliseconds(page == .news ? 850 : 520))
            }
        } catch {
            // Another page or a replay took over.
        }
    }
}

/// A line that can be three things: flat (0), a path that rises in steps (1), or a wave (2).
private struct GoldenThread: Shape {
    var shape: Double
    var drawn: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(shape, drawn) }
        set { shape = newValue.first; drawn = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let count = 160
        var path = Path()
        for index in 0...count {
            let x = Double(index) / Double(count)
            let story = Self.climb(x)
            // Quiet at both ends, like a sentence.
            let voice = sin(x * .pi * 34) * sin(x * .pi) * (0.45 + 0.55 * abs(sin(x * 9.3)))
            let y = shape < 1 ? story * shape : story * (2 - shape) + voice * (shape - 1)
            let point = CGPoint(x: rect.minX + rect.width * x, y: rect.midY - rect.height / 2 * y)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path.trimmedPath(from: 0, to: drawn)
    }

    /// From low at the beginning to high today, from -0.8 to 0.8.
    static func climb(_ x: Double) -> Double { -0.8 + 1.6 * (x * x * (3 - 2 * x)) + 0.12 * sin(x * .pi * 4) }
}

/// A subject is typed, sources come together under it, and lines with numbers are written.
private struct AskScene: View {
    let beat: Int
    let word: String
    let code: String
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(verbatim: word.isEmpty ? " " : word)
                .font(.largeTitle.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.interpolate)
                .frame(width: size.width - 48, height: 50, alignment: .bottomLeading)
                .shifted(x: 24, y: size.height * 0.3 - 60)
            sources
            page.shifted(x: 24, y: size.height * 0.3 + 26)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// Named things, because a brief is only as good as what it was read from.
    private var sources: some View {
        let names: [(LocalizedStringKey, CGFloat, CGFloat)] = [("Encyclopedia", -0.24, 0.2), ("Guideline", 0.22, 0.12), ("Review article", 0.02, 0.34)]
        return ZStack {
            ForEach(names.indices, id: \.self) { index in
                Text(names[index].0)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.navy)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.sky, in: .capsule)
                    .rotationEffect(.degrees(beat < 3 ? [-7, 5, -3][index] : 0))
                    .scaleEffect(beat < 2 ? 0.4 : beat == 2 ? 1 : 0.5)
                    .opacity(beat == 2 ? 1 : 0)
                    .shifted(x: beat < 3 ? size.width * names[index].1 : 0, y: beat < 3 ? size.height * names[index].2 : size.height * 0.1)
                    .animation(Motion.stagger(index * 2), value: beat)
            }
        }
        .frame(width: size.width, height: size.height * 0.7)
        .offset(y: size.height * 0.2)
    }

    private var page: some View {
        let isExam = beat >= 6
        let widths: [CGFloat] = [0.92, 0.8, 0.87, 0.64, 0.9, 0.72, 0.83]
        let shown = isExam ? widths.count : max(0, min(beat - 2, 3))
        return VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 0) {
                depth("Quick", isOn: !isExam)
                depth("Exam", isOn: isExam)
            }
            .background(.white.opacity(0.12), in: .capsule)
            .opacity(beat >= 3 ? 1 : 0)
            ForEach(0..<shown, id: \.self) { index in
                HStack(spacing: 8) {
                    Capsule()
                        .fill(.white.opacity(index == 0 ? 0.95 : 0.6))
                        .frame(width: (size.width - 100) * widths[index], height: 9)
                    Text((index % 3) + 1, format: .number)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(Theme.goldFill)
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(Motion.bouncy, value: beat)
    }

    private func depth(_ title: LocalizedStringKey, isOn: Bool) -> some View {
        Text(title)
            .font(.footnote.weight(.bold))
            .foregroundStyle(isOn ? Theme.navy : .white)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(isOn ? .white : .clear, in: .capsule)
    }
}

/// Dates light up along the line until it reaches today.
private struct StoryScene: View {
    let beat: Int
    let code: String
    let size: CGSize
    let lineY: CGFloat
    private static let stops: [(x: Double, key: String)] = [(0.04, "m1d"), (0.28, "m3d"), (0.52, "m4d"), (0.75, "m6d"), (0.97, "")]

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(verbatim: BriefSamples.text("m0", language: code))
                .font(.title.weight(.heavy))
                .lineLimit(2)
                .frame(width: size.width - 48, alignment: .topLeading)
                .shifted(x: 24, y: size.height * 0.08)
                .opacity(beat >= 1 ? 1 : 0)
            ForEach(Self.stops.indices, id: \.self) { index in
                stop(index)
            }
            if beat >= 6 {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Latest").font(.caption.weight(.heavy)).foregroundStyle(Theme.gold)
                    Text(verbatim: BriefSamples.text("m7", language: code))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(width: size.width * 0.58, alignment: .leading)
                .background(Theme.surface, in: .rect(cornerRadius: 18, style: .continuous))
                .frame(width: size.width - 48, alignment: .trailing)
                .shifted(x: 24, y: lineY + 22)
                .transition(.scale(scale: 0.7, anchor: .topTrailing).combined(with: .opacity))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func stop(_ index: Int) -> some View {
        let stop = Self.stops[index]
        let isLast = index == Self.stops.count - 1
        let isLit = beat >= index + 1
        let x = 24 + (size.width - 48) * stop.x
        let y = lineY - 75 * GoldenThread.climb(stop.x)
        return ZStack {
            Circle()
                .fill(isLast ? Theme.goldFill : .white)
                .overlay(Circle().stroke(Theme.navy, lineWidth: 3))
                .frame(width: isLast ? 26 : 18, height: isLast ? 26 : 18)
                .scaleEffect(isLit ? 1 : 0)
            Group {
                if isLast { Text("Today") } else { Text(verbatim: BriefSamples.text(stop.key, language: code)) }
            }
            .font(.footnote.weight(.heavy))
            .monospacedDigit()
            .foregroundStyle(isLast ? Theme.goldFill : .white)
            .fixedSize()
            // The last word stays inside the screen.
            .shifted(x: isLast ? -14 : index == 0 ? 10 : 0, y: -28)
            .opacity(isLit ? 1 : 0)
        }
        .frame(width: 80, height: 80)
        .shifted(x: x - 40, y: y - 40)
        .animation(Motion.playful, value: isLit)
    }
}

/// A field is chosen, the wave plays and the stories go by.
private struct NewsScene: View {
    let beat: Int
    let code: String
    let size: CGSize

    /// Beats 3 to 7: the reading goes from one side to the other.
    private var progress: Double { min(max(Double(beat - 2) / 5, 0), 1) }
    private var story: Int { beat < 4 ? 1 : beat < 6 ? 2 : 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                field("World", isOn: beat < 2)
                field("Tech & AI", isOn: beat >= 2)
                field("Health & Science", isOn: false)
            }
            .fixedSize()
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: beat >= 3 ? "pause.fill" : "play.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.navy)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 60, height: 60)
                    .background(Theme.goldFill, in: .circle)
                    .scaleEffect(beat == 3 ? 1.12 : 1)
                Text(verbatim: BriefSamples.text("n\(story)", language: code))
                    .font(.headline)
                    .lineLimit(2)
                    .id(story)
                    .transition(AnyTransition(.blurReplace))
                    .opacity(beat >= 3 ? 1 : 0)
            }
            .frame(height: 70)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, size.height * 0.07)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .overlay(alignment: .topLeading) {
            // The place in the reading.
            Capsule()
                .fill(.white)
                .frame(width: 4, height: 128)
                .shifted(x: 24 + (size.width - 52) * progress, y: size.height * 0.52 - 64)
                .opacity(beat >= 2 ? 1 : 0)
                .animation(.linear(duration: 0.85), value: progress)
        }
    }

    private func field(_ title: LocalizedStringKey, isOn: Bool) -> some View {
        Text(title)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(isOn ? Theme.navy : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(isOn ? Theme.goldFill : .white.opacity(0.12), in: .capsule)
    }
}
