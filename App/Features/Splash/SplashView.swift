import Core
import SwiftUI

/// The launch scene tells the product in one breath: a full page of text is condensed to
/// three lines while the J writes itself. It plays once per cold launch, lasts under three
/// seconds and can be tapped away.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasPage = false
    @State private var isCondensed = false
    @State private var writing = 0.0
    @State private var lines = 0.0
    @State private var isSettled = false
    @State private var isFinished = false

    private static let tile: CGFloat = 230

    private struct Row: Identifiable {
        let id: Int
        let width: CGFloat
    }

    /// The "long document", as fractions of the tile.
    private static let page: [Row] = [0.64, 0.56, 0.68, 0.42, 0.66, 0.60, 0.47, 0.68, 0.53, 0.63, 0.31]
        .enumerated()
        .map { Row(id: $0.offset, width: $0.element) }

    var body: some View {
        ZStack {
            // The same colour as the system launch screen, so the hand-off is invisible.
            Theme.background.ignoresSafeArea()
            VStack(spacing: 30) {
                ZStack {
                    LogoTile(size: Self.tile, writing: writing, lines: lines)
                    document
                    shine
                }
                .environment(\.layoutDirection, .leftToRight)
                .scaleEffect(isSettled ? 1 : 0.95)

                VStack(spacing: 8) {
                    if isSettled {
                        RevealText("JustSummarize")
                            .font(.title.weight(.bold))
                            .foregroundStyle(Theme.ink)
                            .environment(\.layoutDirection, .leftToRight)
                        RevealText(localized("Read less. Know more."), delay: 0.25)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .frame(height: 70, alignment: .top)
            }
        }
        .contentShape(.rect)
        .onTapGesture { finish() }
        .task { await play() }
        .sensoryFeedback(.impact(weight: .light), trigger: isSettled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "JustSummarize"))
    }

    /// Rows of text that fly into the three logo lines and dissolve there.
    private var document: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Self.page) { row in
                let target = LogoGeometry.lines[row.id % LogoGeometry.lines.count].unitFrame
                let width = isCondensed ? target.width : row.width
                let height = isCondensed ? target.height : 0.027
                let x = isCondensed ? target.minX : 0.16
                let y = isCondensed ? target.minY : 0.17 + CGFloat(row.id) * 0.064
                Capsule()
                    // Grey text turns blue as it is condensed.
                    .fill(isCondensed ? Theme.accentFill : Theme.inkSecondary.opacity(0.34))
                    .frame(width: Self.tile * width, height: Self.tile * height)
                    .scaleEffect(x: hasPage ? 1 : 0, anchor: .leading)
                    .offset(x: Self.tile * x, y: Self.tile * y)
                    .opacity(hasPage && !isCondensed ? 1 : 0)
                    .animation(.snappy(duration: 0.28).delay(Double(row.id) * 0.028), value: hasPage)
                    .animation(.spring(response: 0.52, dampingFraction: 0.82).delay(Double(row.id) * 0.018), value: isCondensed)
            }
        }
        .frame(width: Self.tile, height: Self.tile, alignment: .topLeading)
    }

    /// One pass of light across the finished icon.
    private var shine: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: Self.tile * 0.4, height: Self.tile * 1.6)
            .rotationEffect(.degrees(20))
            .offset(x: isSettled ? Self.tile : -Self.tile)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.85), value: isSettled)
            .frame(width: Self.tile, height: Self.tile)
            .clipShape(.rect(cornerRadius: Self.tile * 0.225, style: .continuous))
            .opacity(reduceMotion ? 0 : 1)
            .allowsHitTesting(false)
    }

    private func play() async {
        do {
            guard !reduceMotion else {
                writing = 1
                lines = 1
                isSettled = true
                try await Task.sleep(for: .milliseconds(700))
                finish()
                return
            }
            try await Task.sleep(for: .milliseconds(120))
            hasPage = true
            try await Task.sleep(for: .milliseconds(620))
            isCondensed = true
            try await Task.sleep(for: .milliseconds(240))
            withAnimation(.easeInOut(duration: 0.82)) { writing = 1 }
            try await Task.sleep(for: .milliseconds(180))
            withAnimation(.easeOut(duration: 0.7)) { lines = 1 }
            try await Task.sleep(for: .milliseconds(660))
            withAnimation(Motion.playful) { isSettled = true }
            try await Task.sleep(for: .milliseconds(1000))
            finish()
        } catch {
            // Cancelled: the splash was dismissed by a tap.
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        onFinish()
    }
}
