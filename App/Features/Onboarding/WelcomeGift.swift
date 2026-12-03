import Core
import SwiftUI

/// The page after onboarding: not a paywall but a welcome. The logo writes itself and
/// the developer's gift of ten credits drops out of it, one summary at a time.
struct WelcomeGift: View {
    let onStart: () -> Void

    private enum Kind { case gift, returning, unlimited }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var writing = 0.0
    @State private var lines = 0.0
    @State private var landed = 0
    @State private var showsWords = false
    @State private var rolled = false

    // Sized so the whole welcome fits a standard iPhone without scrolling.
    private static let logo: CGFloat = 92
    private static let tokenSize = CGSize(width: 50, height: 38)
    private static let gap: CGFloat = 8
    private static let sceneSpacing: CGFloat = 14
    private static let columns = 5

    /// Read once, so the page doesn't change under the user as the ledger settles.
    @State private var kind: Kind = .gift
    @State private var tokens = CreditRules.welcomeGift

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                scene
                words
                if kind == .gift { examples }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .foregroundStyle(Theme.ink)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button("Start summarizing", action: onStart)
                .buttonStyle(PrimaryButtonStyle())
                .padding(Theme.spacing)
                .opacity(showsWords ? 1 : 0)
                .animation(Motion.gentle, value: showsWords)
                .accessibilityIdentifier("welcome.start")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: landed)
        .sensoryFeedback(.success, trigger: landed == tokens && tokens > 0)
        .task { await play() }
    }

    // MARK: The gift

    private var scene: some View {
        VStack(spacing: Self.sceneSpacing) {
            LogoTile(size: Self.logo, writing: writing, lines: lines)
                .zIndex(1)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.tokenSize.width), spacing: Self.gap), count: Self.columns),
                      spacing: Self.gap) {
                ForEach(0..<tokens, id: \.self) { index in
                    token(index)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(landed, format: .number)
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText(value: Double(landed)))
                Text(kind == .returning ? "credits left" : "credits")
                    .font(.title3.weight(.bold))
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func token(_ index: Int) -> some View {
        let isDown = index < landed
        let column = index % Self.columns
        let row = index / Self.columns
        // Where the logo's lines sit, relative to this token's place in the grid.
        let fromX = (CGFloat(Self.columns - 1) / 2 - CGFloat(column)) * (Self.tokenSize.width + Self.gap)
        let fromY = -(Self.sceneSpacing + Self.logo * 0.4 + CGFloat(row) * (Self.tokenSize.height + Self.gap))
        return RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Theme.surface)
            .overlay {
                CreditGlyph()
                    .fill(Theme.accentFill)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
            }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: Theme.accentFill.opacity(0.16), radius: 8, y: 4)
            .frame(width: Self.tokenSize.width, height: Self.tokenSize.height)
            .scaleEffect(isDown ? 1 : 0.3)
            .rotationEffect(.degrees(isDown ? 0 : Double(column - 2) * 14))
            .offset(x: isDown ? 0 : fromX, y: isDown ? 0 : fromY)
            .opacity(isDown ? 1 : 0)
            .animation(.spring(response: 0.55, dampingFraction: 0.68), value: isDown)
            .accessibilityHidden(true)
    }

    // MARK: Words

    @ViewBuilder
    private var words: some View {
        VStack(spacing: 12) {
            if showsWords {
                RevealText(headline)
                    .font(.largeTitle.weight(.heavy))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.body)
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .entrance(2)
                if kind == .gift {
                    Text("A welcome gift from the developer")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.goldSoft, in: .capsule)
                        .entrance(3)
                }
            }
        }
        .frame(minHeight: 150, alignment: .top)
    }

    private var headline: String {
        switch kind {
        case .gift: localized("Ten summaries, on us")
        case .returning, .unlimited: localized("Welcome back")
        }
    }

    private var message: LocalizedStringKey {
        switch kind {
        case .gift:
            "Everything is open: PDFs, links, YouTube, recordings, questions and flashcards. One credit is one summary, and a summary that fails costs nothing."
        case .returning:
            "Your credits were kept safe on this iPhone. Pick up where you left off."
        case .unlimited:
            "Your subscription is active, so summaries don’t use credits."
        }
    }

    // MARK: What one credit does

    private var examples: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What one credit does")
                .font(.headline)
            ExampleRow(symbol: "doc.richtext.fill", title: "A 40-page report", before: 80, after: 2, isRolled: rolled, order: 0)
            ExampleRow(symbol: "mic.fill", title: "An hour-long lecture", before: 60, after: 2, isRolled: rolled, order: 1)
            ExampleRow(symbol: "play.rectangle.fill", title: "A 25-minute video", before: 25, after: 1, isRolled: rolled, order: 2)
            Text("Rough examples. The time depends on the source.")
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary)
        }
        .card()
        .opacity(showsWords ? 1 : 0)
        .offset(y: showsWords || reduceMotion ? 0 : 24)
        .animation(Motion.gentle.delay(0.35), value: showsWords)
    }

    // MARK: Choreography

    private func play() async {
        let ledger = model.credits
        if model.isUnlimited {
            kind = .unlimited
            tokens = 0
        } else if ledger.state.revision > 1 || ledger.balance != CreditRules.welcomeGift {
            kind = .returning
            tokens = min(ledger.balance, CreditRules.welcomeGift)
        }
        guard !reduceMotion else {
            writing = 1
            lines = 1
            landed = kind == .returning ? ledger.balance : tokens
            showsWords = true
            rolled = true
            return
        }
        do {
            try await Task.sleep(for: .milliseconds(150))
            withAnimation(.easeInOut(duration: 0.85)) { writing = 1 }
            try await Task.sleep(for: .milliseconds(350))
            withAnimation(.easeOut(duration: 0.7)) { lines = 1 }
            try await Task.sleep(for: .milliseconds(650))
            for _ in 0..<tokens {
                withAnimation(Motion.snappy) { landed += 1 }
                try await Task.sleep(for: .milliseconds(95))
            }
            if kind == .returning, ledger.balance > landed {
                withAnimation(Motion.bouncy) { landed = ledger.balance }
            }
            try await Task.sleep(for: .milliseconds(250))
            showsWords = true
            try await Task.sleep(for: .milliseconds(1100))
            withAnimation(Motion.bouncy) { rolled = true }
        } catch {
            // The page went away.
        }
    }
}

/// A source and its reading time, which shrinks to the time of its summary.
private struct ExampleRow: View {
    let symbol: String
    let title: LocalizedStringKey
    let before: Double
    let after: Double
    let isRolled: Bool
    let order: Int

    var body: some View {
        let minutes = isRolled ? after : before
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.headline)
                .foregroundStyle(Theme.accent)
                .frame(width: 32, height: 32)
                .background(Theme.accentSoft, in: .rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 8)
            Text(verbatim: TimeText.long(minutes: minutes))
                .font(.subheadline.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(isRolled ? Theme.accent : Theme.inkSecondary)
                .contentTransition(.numericText(countsDown: true))
                .animation(Motion.stagger(order * 3, base: .spring(response: 0.7, dampingFraction: 0.8)), value: isRolled)
        }
        .accessibilityElement(children: .combine)
    }
}
