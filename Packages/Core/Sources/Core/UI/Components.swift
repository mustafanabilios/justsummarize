import SwiftUI

/// Lays summary content out in the direction of its own language, so an English summary
/// stays left-aligned inside the Arabic interface.
private struct ContentLanguage: ViewModifier {
    let code: String

    func body(content: Content) -> some View {
        content
            .environment(\.layoutDirection, OutputLanguages.isRightToLeft(code) ? .rightToLeft : .leftToRight)
            .environment(\.locale, Locale(identifier: code))
    }
}

extension View {
    public func contentLanguage(_ code: String) -> some View { modifier(ContentLanguage(code: code)) }
}

public struct ScoreGauge: View {
    private let score: Int
    private let size: CGFloat
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var scale: CGFloat = 1

    public init(score: Int, size: CGFloat = 64) {
        self.score = score
        self.size = size
    }

    public var body: some View {
        let verdict = WorthVerdict(score: score)
        ZStack {
            Circle().stroke(Theme.line, lineWidth: size * 0.085)
            Circle()
                .trim(from: 0, to: CGFloat(shown) / 10)
                .stroke(verdict.tint, style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(shown, format: .number)
                .font(size < 56 ? Font.headline.weight(.semibold) : Font.title2.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(shown)))
                .minimumScaleFactor(0.5)
        }
        .frame(width: size * min(scale, 1.5), height: size * min(scale, 1.5))
        .onAppear { update(score) }
        .onChange(of: score) { _, value in update(value) }
        .sensoryFeedback(.success, trigger: shown)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Worth-It Score"))
        .accessibilityValue(Text(verbatim: "\(score)/10, \(localized(verdict.titleKey))"))
    }

    private func update(_ value: Int) {
        if reduceMotion {
            shown = value
        } else {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.78).delay(0.15)) { shown = value }
        }
    }
}

public struct VerdictBadge: View {
    private let score: Int
    private let isPlain: Bool

    /// `isPlain` drops the tinted capsule, for places where the verdict is read inline.
    public init(score: Int, isPlain: Bool = false) {
        self.score = score
        self.isPlain = isPlain
    }

    public var body: some View {
        let verdict = WorthVerdict(score: score)
        Label {
            Text(LocalizedStringKey(verdict.titleKey))
        } icon: {
            Image(systemName: verdict.symbol)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(verdict.tint)
        .padding(.horizontal, isPlain ? 0 : 10)
        .padding(.vertical, isPlain ? 0 : 5)
        .background(isPlain ? Color.clear : verdict.tint.opacity(0.13), in: .capsule)
    }
}

public struct EngineBadge: View {
    private let kind: EngineKind
    private let isPlain: Bool

    /// `isPlain` shows it as a quiet line of text instead of a tinted capsule.
    public init(_ kind: EngineKind, isPlain: Bool = false) {
        self.kind = kind
        self.isPlain = isPlain
    }

    public var body: some View {
        let isSample = MockEngine.isPreviewSample
        Label {
            if isSample {
                Text("Sample, not real AI")
            } else {
                Text(kind == .onDevice ? "On-device" : "Cloud")
            }
        } icon: {
            Image(systemName: isSample ? "testtube.2" : kind == .onDevice ? "iphone.gen3" : "cloud.fill")
                .symbolEffect(.bounce, value: kind)
        }
        .font(isPlain ? .footnote : .caption.weight(.semibold))
        .padding(.horizontal, isPlain ? 0 : 10)
        .padding(.vertical, isPlain ? 0 : 6)
        .background(isPlain ? Color.clear : (isSample ? Theme.goldSoft : Theme.accentSoft), in: .capsule)
        .foregroundStyle(isSample ? Theme.gold : (isPlain ? Theme.inkSecondary : Theme.accent))
        .accessibilityHint(Text(hint))
    }

    private var hint: LocalizedStringKey {
        if MockEngine.isPreviewSample { return "A built-in sample for previewing the app." }
        return kind == .onDevice ? "Your text never left this iPhone." : "Processed by our secure server."
    }
}

public struct GoldenLineCard: View {
    private let text: String
    private let language: String
    @State private var barShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(text: String, language: String) {
        self.text = text
        self.language = language
    }

    public var body: some View {
        // A pull quote on the page itself: a thin amber rule and the line, with no card around it.
        VStack(alignment: .leading, spacing: 10) {
            Label("Golden Line", systemImage: "sparkle")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.gold)
            HStack(spacing: 14) {
                Capsule()
                    .fill(Theme.goldFill)
                    .frame(width: 3)
                    .scaleEffect(y: barShown || reduceMotion ? 1 : 0, anchor: .top)
                RevealText(text, delay: 0.1)
                    .font(.title3.weight(.medium))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentLanguage(language)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.ink)
        .onAppear { withAnimation(Motion.gentle.delay(0.1)) { barShown = true } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary.goldenLine")
    }
}

/// Placeholder lines while content is on its way. Static by design: no shimmer loop.
public struct SkeletonBlock: View {
    private let lines: Int
    private let isFramed: Bool

    public init(lines: Int = 3, isFramed: Bool = true) {
        self.lines = lines
        self.isFramed = isFramed
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<lines, id: \.self) { index in
                Capsule()
                    .fill(Theme.surfaceMuted)
                    .frame(height: 12)
                    .padding(.trailing, index == lines - 1 ? 90 : CGFloat(index % 2) * 28)
                    .entrance(index)
            }
        }
        .padding(isFramed ? Theme.spacing : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(OptionalCard(isOn: isFramed))
        .accessibilityHidden(true)
    }
}

private struct OptionalCard: ViewModifier {
    let isOn: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isOn { content.raised() } else { content }
    }
}

/// Wraps chips onto as many rows as needed.
public struct FlowLayout: Layout {
    private let spacing: CGFloat

    public init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(width: bounds.width, subviews: subviews)
        for (index, frame) in arrangement.frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                  proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: width.isFinite ? width : widest, height: y + rowHeight), frames)
    }
}

public enum ChipBarStyle: Sendable {
    /// Solid blue for the chosen option, outlined capsules for the rest.
    case prominent
    /// A pale blue wash for the chosen option and plain text for the rest. For reading screens.
    case quiet
}

/// A selectable capsule whose highlight slides between options.
public struct ChipBar<Value: Hashable & Identifiable>: View {
    private let style: ChipBarStyle
    private let values: [Value]
    private let selection: Value
    private let title: (Value) -> String
    private let symbol: (Value) -> String?
    private let select: (Value) -> Void
    @Namespace private var namespace

    public init(values: [Value], selection: Value, style: ChipBarStyle = .prominent, title: @escaping (Value) -> String,
                symbol: @escaping (Value) -> String? = { _ in nil }, select: @escaping (Value) -> Void) {
        self.style = style
        self.values = values
        self.selection = selection
        self.title = title
        self.symbol = symbol
        self.select = select
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(values) { value in
                        let isSelected = value == selection
                        Button {
                            select(value)
                        } label: {
                            HStack(spacing: 6) {
                                if style == .prominent, let name = symbol(value) {
                                    Image(systemName: name).symbolEffect(.bounce, value: isSelected)
                                }
                                Text(LocalizedStringKey(title(value)))
                            }
                            .font(.subheadline.weight(style == .quiet && !isSelected ? .medium : .semibold))
                            .foregroundStyle(foreground(isSelected))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background {
                                switch style {
                                case .prominent:
                                    if isSelected {
                                        Capsule().fill(Theme.accentFill).matchedGeometryEffect(id: "selection", in: namespace)
                                    } else {
                                        Capsule().fill(Theme.surface)
                                            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
                                    }
                                case .quiet:
                                    if isSelected {
                                        Capsule().fill(Theme.accentSoft).matchedGeometryEffect(id: "selection", in: namespace)
                                    }
                                }
                            }
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .id(value.id)
                    }
                }
                .padding(.horizontal, Theme.spacing)
                .animation(Motion.bouncy, value: selection)
            }
            .scrollIndicators(.hidden)
            .sensoryFeedback(.selection, trigger: selection)
            .onChange(of: selection) { _, value in
                withAnimation(Motion.snappy) { proxy.scrollTo(value.id, anchor: .center) }
            }
        }
    }

    private func foreground(_ isSelected: Bool) -> Color {
        switch style {
        case .prominent: isSelected ? Theme.onAccent : Theme.ink
        case .quiet: isSelected ? Theme.accent : Theme.inkSecondary
        }
    }
}
