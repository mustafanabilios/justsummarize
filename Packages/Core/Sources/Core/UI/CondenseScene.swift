import SwiftUI

/// What happens between "Summarize" and the result, told as one scene: the reader's own
/// page is swept by light, words lift off it and sink into the logo, whose three lines fill
/// as the work advances, and the Golden Line comes out of it.
///
/// All motion is tied to the work: the scene advances while a summary is being made, and
/// nothing moves once it is finished.
public struct CondenseScene: View {
    private enum Act: Equatable {
        case gather, golden, finale
    }

    private let job: SummaryJob
    private let isCompact: Bool
    private let onFinished: () -> Void

    @State private var act: Act = .gather
    @State private var wave = 0
    @State private var flights: [Flight] = []
    @State private var pageLines: [String] = []
    @State private var words: [String] = []
    @State private var wordCount = 0
    @State private var isRightToLeft = false
    @State private var hasArrived = false
    @State private var absorbed = 0
    @State private var bursts = 0
    @State private var isFinished = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameter isCompact: for the Share Extension and onboarding, which have less room.
    public init(job: SummaryJob, isCompact: Bool = false, onFinished: @escaping () -> Void) {
        self.job = job
        self.isCompact = isCompact
        self.onFinished = onFinished
    }

    private var isWorking: Bool { job.phase == .idle || job.isRunning }

    private var progress: Double {
        switch job.phase {
        case .done: 1
        case .summarizing: 0.34 + 0.62 * min(1, job.progress)
        case .reading: pageLines.isEmpty ? 0.1 : 0.28
        default: 0.04
        }
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = SceneLayout(size: proxy.size, isGathering: act == .gather)
            ZStack {
                page(layout)
                ForEach(flights) { flight in
                    FlyingWord(flight: flight)
                }
                core(layout)
                status(layout)
                if act != .gather { reveal(layout) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .task { [size = proxy.size] in await play(in: size) }
        }
        .foregroundStyle(Theme.onAccent)
        .background { backdrop.ignoresSafeArea() }
        .contentShape(.rect)
        // Once the summary is ready, a tap goes straight to it.
        .onTapGesture { if job.phase == .done { finish() } }
        .onChange(of: job.document != nil, initial: true) { _, _ in gatherSource() }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: absorbed)
        .sensoryFeedback(.impact(weight: .medium), trigger: act == .golden)
        .sensoryFeedback(.success, trigger: bursts)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.7, dampingFraction: 0.8), value: act)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: statusText))
        .accessibilityIdentifier("condense.scene")
    }

    // MARK: Backdrop

    /// Deep blue whose light shifts once with every wave of words.
    private var backdrop: some View {
        let phase = Float(wave)
        let middle = SIMD2<Float>(0.5 + 0.26 * sin(phase * 1.3), 0.5 + 0.2 * cos(phase * 0.9))
        return MeshGradient(width: 3, height: 3,
                            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], middle, [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                            colors: [Theme.accentFill, Theme.accentFill, Theme.accentDeep,
                                     Theme.accentDeep, act == .gather ? Theme.accentFill : Theme.sceneGlow, Theme.accentDeep,
                                     Theme.accentDeep, Theme.accentDeep, Theme.sceneNight])
            .animation(reduceMotion ? nil : .smooth(duration: 1.5), value: wave)
    }

    // MARK: The page being read

    private func page(_ layout: SceneLayout) -> some View {
        let isGone = act != .gather
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<layout.rows, id: \.self) { index in
                PageRow(text: index < pageLines.count ? pageLines[index] : nil,
                        placeholder: [0.9, 0.74, 0.96, 0.62, 0.88, 0.8][index % 6],
                        isShown: hasArrived, order: index)
                    .frame(maxHeight: .infinity)
            }
        }
        .environment(\.layoutDirection, isRightToLeft ? .rightToLeft : .leftToRight)
        .padding(16)
        .frame(width: layout.page.width, height: layout.page.height)
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
        .overlay { if !reduceMotion { ScanLight(trigger: wave, height: layout.page.height) } }
        .clipShape(.rect(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.28), radius: 30, y: 18)
        // The page is drawn into the logo once the answer is known.
        .scaleEffect(isGone ? 0.06 : hasArrived || reduceMotion ? 1 - progress * 0.06 : 0.72)
        .rotation3DEffect(.degrees(isGone || reduceMotion ? 0 : hasArrived ? 7 : 34), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .position(isGone ? layout.logo : layout.page.center)
        .opacity(isGone ? 0 : hasArrived || reduceMotion ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.74), value: hasArrived)
        .animation(reduceMotion ? nil : Motion.gentle, value: progress)
    }

    // MARK: The logo that swallows the words

    private func core(_ layout: SceneLayout) -> some View {
        ZStack {
            BurstRing(trigger: absorbed, color: .white.opacity(0.7))
            BurstRing(trigger: bursts, color: Theme.goldFill)
                .scaleEffect(1.5)
            Circle()
                .stroke(.white.opacity(0.16), lineWidth: 5)
                .padding(-14)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(AngularGradient(colors: [Theme.sky.opacity(0.2), .white], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * max(progress, 0.01))),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-14)
                .animation(reduceMotion ? nil : .smooth(duration: 0.9), value: progress)
            LogoTile(size: layout.logoSize, outline: .circle,
                     writing: reduceMotion || act != .gather ? 1 : min(1, progress * 2.6),
                     lines: reduceMotion || act != .gather ? 1 : max(0, progress * 1.5 - 0.35))
                .animation(reduceMotion ? nil : .smooth(duration: 1.1), value: progress)
                // Each wave of words lands with a small swallow.
                .keyframeAnimator(initialValue: 1.0, trigger: absorbed) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.12, duration: 0.14)
                        SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
                    }
                }
        }
        .frame(width: layout.logoSize, height: layout.logoSize)
        .position(layout.logo)
    }

    // MARK: Status

    private var statusText: String {
        switch act {
        case .finale: localized("Done")
        case .golden: localized("Here’s the heart of it")
        case .gather:
            if pageLines.isEmpty {
                localized("Opening your source")
            } else if job.phase == .summarizing {
                localized("Finding what matters")
            } else {
                String(localized: "Reading \(wordCount) words")
            }
        }
    }

    private func status(_ layout: SceneLayout) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: statusText)
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
                .contentTransition(.interpolate)
                .animation(Motion.gentle, value: statusText)
            if act == .gather, let title = job.document?.title, !title.isEmpty {
                Label {
                    Text(verbatim: title).lineLimit(1)
                } icon: {
                    Image(systemName: job.expectedKind.symbol)
                        .symbolEffect(.bounce, value: absorbed)
                }
                .font(.footnote.weight(.medium))
                .opacity(0.82)
            }
        }
        .padding(.horizontal, 24)
        .position(x: layout.size.width / 2, y: layout.statusY)
    }

    // MARK: The answer

    private func reveal(_ layout: SceneLayout) -> some View {
        VStack(spacing: 12) {
            if let golden = job.partial.goldenLine, !golden.isEmpty {
                RevealText(golden, delay: 0.25)
                    .font((isCompact ? Font.title3 : .title2).weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(22)
                    .background(Theme.surface, in: .rect(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.goldFill, lineWidth: 2))
                    .shadow(color: Theme.goldFill.opacity(0.45), radius: 28)
                    .contentLanguage(job.language)
            }
            ForEach(Array(job.partial.keyPoints.prefix(isCompact ? 2 : 3).enumerated()), id: \.offset) { index, point in
                HStack(spacing: 12) {
                    CreditGlyph()
                        .fill(.white)
                        .frame(width: 18, height: 13)
                    Text(verbatim: point)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.white.opacity(0.15), in: .rect(cornerRadius: 18, style: .continuous))
                .contentLanguage(job.language)
                .entrance(index + 5)
            }
        }
        .padding(.horizontal, 24)
        .frame(width: layout.size.width, height: layout.revealHeight, alignment: .top)
        .position(x: layout.size.width / 2, y: layout.revealTop + layout.revealHeight / 2)
        .scaleEffect(act == .finale && !reduceMotion ? 1.03 : 1)
        .transition(reduceMotion ? .opacity : .scale(scale: 0.2, anchor: .top).combined(with: .opacity))
    }

    // MARK: Choreography

    private func gatherSource() {
        guard let document = job.document, pageLines.isEmpty else { return }
        let text = String(document.text.prefix(40_000))
        pageLines = SourceSampler.lines(from: text, count: 14, length: 54)
        words = SourceSampler.words(from: text, limit: 36)
        wordCount = SourceSampler.wordCount(document.text)
        isRightToLeft = LanguageDetector.dominant(String(text.prefix(600)))?.hasPrefix("ar") == true
    }

    /// Lifts the next handful of words off the page and into the logo.
    private func send(in size: CGSize) {
        wave += 1
        guard !reduceMotion else { return }
        let layout = SceneLayout(size: size, isGathering: true)
        let columns: [CGFloat] = [0.24, 0.72, 0.46, 0.18, 0.66, 0.40]
        flights = (0..<6).map { index in
            let start = CGPoint(x: layout.page.minX + layout.page.width * columns[(index + wave) % columns.count],
                                y: layout.page.minY + layout.page.height * (CGFloat((index * 5 + wave * 2) % 12) + 0.5) / 12)
            let side: CGFloat = index.isMultiple(of: 2) ? -1 : 1
            let bend = CGPoint(x: (start.x + layout.logo.x) / 2 + side * layout.page.width * 0.42,
                               y: start.y + (layout.logo.y - start.y) * 0.18)
            let word = words.isEmpty ? nil : words[(wave * 6 + index) % words.count]
            return Flight(id: wave * 10 + index, word: word, from: start, bend: bend, to: layout.logo, delay: Double(index) * 0.09)
        }
        Task {
            try? await Task.sleep(for: .milliseconds(1050))
            guard act == .gather else { return }
            absorbed += 1
        }
    }

    private func play(in size: CGSize) async {
        do {
            hasArrived = true
            try await Task.sleep(for: .milliseconds(reduceMotion ? 100 : 520))
            // The first act plays long enough to be seen, even when the answer is instant.
            let waves = isCompact ? 1 : 2
            var sent = 0
            while sent < waves || (isWorking && (job.partial.goldenLine ?? "").isEmpty) {
                send(in: size)
                sent += 1
                try await Task.sleep(for: .milliseconds(reduceMotion ? 400 : 1450))
            }
            guard !(job.partial.goldenLine ?? "").isEmpty else {
                // A finished job with nothing to quote still moves on to its summary.
                if job.phase == .done { finish() }
                return
            }
            flights = []
            act = .golden
            try await Task.sleep(for: .milliseconds(reduceMotion ? 500 : 1700))
            while isWorking {
                try await Task.sleep(for: .milliseconds(250))
            }
            guard job.phase == .done else { return }
            act = .finale
            bursts += 1
            try await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 850))
            finish()
        } catch {
            // The scene went away.
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        onFinished()
    }
}

/// Where everything stands, for the space available.
private struct SceneLayout {
    let size: CGSize
    let page: CGRect
    let logo: CGPoint
    let logoSize: CGFloat
    let statusY: CGFloat
    let revealTop: CGFloat
    let revealHeight: CGFloat
    let rows: Int

    init(size: CGSize, isGathering: Bool) {
        self.size = size
        let height = max(size.height, 320)
        let pageWidth = min(320, size.width * 0.76)
        let pageHeight = height * 0.46
        let top = height * 0.045
        page = CGRect(x: (size.width - pageWidth) / 2, y: top, width: pageWidth, height: pageHeight)
        logoSize = min(116, height * 0.17)
        let gatherLogo = CGPoint(x: size.width / 2, y: page.maxY + height * 0.17)
        let revealLogo = CGPoint(x: size.width / 2, y: top + logoSize / 2 + 22)
        logo = isGathering ? gatherLogo : revealLogo
        statusY = isGathering ? min(height - 40, gatherLogo.y + logoSize / 2 + height * 0.09)
                              : revealLogo.y + logoSize / 2 + 46
        revealTop = revealLogo.y + logoSize / 2 + 84
        revealHeight = max(120, height - revealTop - 8)
        rows = max(6, min(14, Int((pageHeight - 32) / 22)))
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

/// A line of the source: a grey bar until the text is read, then the text itself.
private struct PageRow: View {
    let text: String?
    let placeholder: Double
    let isShown: Bool
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .leading) {
            if let text {
                Text(verbatim: text)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            } else {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Theme.surfaceMuted)
                        .frame(width: proxy.size.width * placeholder)
                }
                .frame(height: 7)
                .transition(.opacity)
            }
        }
        .opacity(isShown || reduceMotion ? 1 : 0)
        .offset(x: isShown || reduceMotion ? 0 : -18)
        .animation(reduceMotion ? nil : .snappy(duration: 0.4).delay(0.2 + Double(order) * 0.035), value: isShown)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.35).delay(Double(order) * 0.03), value: text)
    }
}

/// One pass of light down the page per wave.
private struct ScanLight: View {
    let trigger: Int
    let height: CGFloat

    private struct Beam {
        var y: Double = 0
        var opacity: Double = 0
    }

    var body: some View {
        let travel = height
        return VStack(spacing: 0) {
            LinearGradient(colors: [Theme.accentFill.opacity(0), Theme.accentFill.opacity(0.2)], startPoint: .top, endPoint: .bottom)
                .frame(height: 70)
            Theme.accentFill.frame(height: 2.5)
                .shadow(color: Theme.accentFill, radius: 8)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .keyframeAnimator(initialValue: Beam(), trigger: trigger) { view, beam in
            view.offset(y: -76 + (travel + 76) * beam.y).opacity(beam.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.y) {
                LinearKeyframe(0, duration: 0.01)
                CubicKeyframe(1, duration: 1.1)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(1, duration: 0.15)
                LinearKeyframe(1, duration: 0.75)
                LinearKeyframe(0, duration: 0.22)
            }
        }
        .allowsHitTesting(false)
    }
}

/// A word, or a stroke of text before any is known, on its way from the page to the logo.
private struct Flight: Identifiable, Equatable {
    let id: Int
    let word: String?
    let from: CGPoint
    let bend: CGPoint
    let to: CGPoint
    let delay: Double

    func point(at t: Double) -> CGPoint {
        let a = (1 - t) * (1 - t)
        let b = 2 * (1 - t) * t
        let c = t * t
        return CGPoint(x: a * from.x + b * bend.x + c * to.x, y: a * from.y + b * bend.y + c * to.y)
    }
}

private struct FlyingWord: View {
    let flight: Flight
    @State private var launched = false

    private struct Pose {
        var lift: Double = 0
        var travel: Double = 0
        var opacity: Double = 0
    }

    var body: some View {
        let flight = flight
        return chip
            .keyframeAnimator(initialValue: Pose(), trigger: launched) { view, pose in
                view
                    .scaleEffect(1 + 0.22 * pose.lift * (1 - pose.travel) - 0.7 * pose.travel)
                    .opacity(pose.opacity)
                    .position(flight.point(at: pose.travel))
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: flight.delay + 0.01)
                    LinearKeyframe(1, duration: 0.16)
                    LinearKeyframe(1, duration: 0.72)
                    LinearKeyframe(0, duration: 0.14)
                }
                KeyframeTrack(\.lift) {
                    LinearKeyframe(0, duration: flight.delay + 0.01)
                    SpringKeyframe(1, duration: 0.36, spring: .snappy)
                    LinearKeyframe(1, duration: 0.66)
                }
                KeyframeTrack(\.travel) {
                    LinearKeyframe(0, duration: flight.delay + 0.3)
                    CubicKeyframe(1, duration: 0.72)
                }
            }
            .onAppear { launched = true }
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var chip: some View {
        Group {
            if let word = flight.word {
                Text(verbatim: word)
                    .font(.footnote.weight(.heavy))
                    .lineLimit(1)
                    .fixedSize()
            } else {
                Capsule().fill(Theme.accentFill).frame(width: 40, height: 6).padding(.vertical, 5)
            }
        }
        .foregroundStyle(Theme.accentFill)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(.white, in: .capsule)
        .shadow(color: .white.opacity(0.55), radius: 10)
    }
}
