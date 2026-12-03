import SwiftUI

/// The JustSummarize logo as vector art, traced from the brand icon. Numbers are in the
/// coordinates of the supplied artwork, whose icon square starts at (163, 155) and measures
/// 699 points, so the mark stays sharp at any size and can write itself.
public enum LogoGeometry {
    static let side: CGFloat = 699
    static let origin = CGPoint(x: 163, y: 155)
    static let lineStart: CGFloat = 545

    /// The three lines alone, as a small mark.
    public static func glyph(in rect: CGRect) -> Path {
        var path = Path()
        let bar = rect.height * 0.2
        for (index, width) in [1.0, 0.82, 0.58].enumerated() {
            let y = rect.minY + CGFloat(index) * (rect.height - bar) / 2
            path.addRoundedRect(in: CGRect(x: rect.minX, y: y, width: rect.width * width, height: bar),
                                cornerSize: CGSize(width: bar / 2, height: bar / 2))
        }
        return path
    }

    /// Maps a point of the artwork into `rect`.
    static func point(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        let unit = min(rect.width, rect.height) / side
        return CGPoint(x: rect.minX + (x - origin.x) * unit, y: rect.minY + (y - origin.y) * unit)
    }

    /// One of the three summary lines, which fade towards the trailing edge.
    public struct Line: Sendable, Identifiable {
        public let id: Int
        let top: CGFloat
        let height: CGFloat
        let width: CGFloat
        let fade: [(CGFloat, Double)]

        /// Position as fractions of the icon square.
        public var unitFrame: CGRect {
            CGRect(x: (LogoGeometry.lineStart - LogoGeometry.origin.x) / LogoGeometry.side,
                   y: (top - LogoGeometry.origin.y) / LogoGeometry.side,
                   width: width / LogoGeometry.side,
                   height: height / LogoGeometry.side)
        }
    }

    public static let lines: [Line] = [
        Line(id: 0, top: 428, height: 21.5, width: 220,
             fade: [(0, 1), (0.38, 0.96), (0.52, 0.78), (0.66, 0.52), (0.80, 0.26), (1, 0)]),
        Line(id: 1, top: 490, height: 21.5, width: 205,
             fade: [(0, 1), (0.27, 0.96), (0.50, 0.76), (0.66, 0.48), (0.83, 0.22), (1, 0)]),
        Line(id: 2, top: 552.5, height: 20.5, width: 168,
             fade: [(0, 1), (0.21, 0.95), (0.50, 0.60), (0.74, 0.28), (1, 0)]),
    ]

    static func letter(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { point(x, y, in: rect) }
        var path = Path()
        path.move(to: p(391, 332))
        path.addLine(to: p(464, 332))
        path.addQuadCurve(to: p(465.5, 333.5), control: p(465.5, 332))
        path.addLine(to: p(465.5, 556))
        path.addCurve(to: p(388, 643), control1: p(465.5, 610), control2: p(436, 643))
        path.addCurve(to: p(309, 573), control1: p(338, 643), control2: p(309, 612))
        path.addLine(to: p(309, 570))
        path.addQuadCurve(to: p(311, 568), control: p(309, 568))
        path.addLine(to: p(347, 568))
        path.addQuadCurve(to: p(349, 570), control: p(349, 568))
        path.addLine(to: p(349, 573))
        path.addCurve(to: p(389, 609), control1: p(349, 595), control2: p(363, 609))
        path.addCurve(to: p(429, 558), control1: p(416, 609), control2: p(429, 592))
        path.addLine(to: p(429, 363.5))
        path.addLine(to: p(391, 363.5))
        path.addQuadCurve(to: p(389.5, 362), control: p(389.5, 363.5))
        path.addLine(to: p(389.5, 333.5))
        path.addQuadCurve(to: p(391, 332), control: p(389.5, 332))
        path.closeSubpath()
        return path
    }

    /// The path a pen would take: the serif, down the stem and round into the hook.
    static func penStroke(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { point(x, y, in: rect) }
        var path = Path()
        path.move(to: p(390, 347.75))
        path.addLine(to: p(447.25, 347.75))
        path.addLine(to: p(447.25, 558))
        path.addCurve(to: p(389, 626), control1: p(447.25, 603), control2: p(423, 626))
        path.addCurve(to: p(329, 573), control1: p(351, 626), control2: p(329, 603))
        path.addLine(to: p(329, 562))
        return path
    }
}

private struct LogoLetter: Shape {
    func path(in rect: CGRect) -> Path { LogoGeometry.letter(in: rect) }
}

/// Reveals the letter along the pen's path.
private struct LogoWriteMask: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        if progress >= 0.999 { return Path(rect) }
        let width = 64 * min(rect.width, rect.height) / LogoGeometry.side
        return LogoGeometry.penStroke(in: rect)
            .trimmedPath(from: 0, to: max(progress, 0))
            .strokedPath(StrokeStyle(lineWidth: width, lineCap: .square))
    }
}

/// The nib. It exists only while the letter is being written.
private struct LogoPenTip: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0.01, progress < 0.98,
              let tip = LogoGeometry.penStroke(in: rect).trimmedPath(from: 0, to: progress).currentPoint
        else { return Path() }
        let radius = 24 * min(rect.width, rect.height) / LogoGeometry.side
        return Path(ellipseIn: CGRect(x: tip.x - radius, y: tip.y - radius, width: radius * 2, height: radius * 2))
    }
}

/// A summary line growing from its leading edge. The three start one after another.
private struct LogoLineShape: Shape {
    let line: LogoGeometry.Line
    var growth: Double

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let local = min(1, max(0, growth * 1.6 - Double(line.id) * 0.3))
        guard local > 0 else { return Path() }
        let unit = min(rect.width, rect.height) / LogoGeometry.side
        let start = LogoGeometry.point(LogoGeometry.lineStart, line.top, in: rect)
        let frame = CGRect(x: start.x, y: start.y, width: line.width * unit * local, height: line.height * unit)
        let corner = 5 * unit
        return Path(roundedRect: frame,
                    cornerRadii: RectangleCornerRadii(topLeading: corner, bottomLeading: corner, bottomTrailing: 0, topTrailing: 0))
    }
}

private struct LogoPalette {
    let background: [Color]
    let glow: Color
    let ink: [Gradient.Stop]
    let lines: [Color]
    let shadow: Color
    let rim: Color

    static func matching(_ scheme: ColorScheme) -> LogoPalette {
        if scheme == .dark {
            return LogoPalette(background: [rgb(0x2A2D37), rgb(0x23262F), rgb(0x1C1F27), rgb(0x13151B)],
                               glow: rgb(0x3A3D48),
                               ink: [.init(color: rgb(0xFFFFFF), location: 0), .init(color: rgb(0xDDE0EA), location: 0.46),
                                     .init(color: rgb(0xA9AEC0), location: 1)],
                               lines: [rgb(0xD5D8E3), rgb(0xC6CAD8), rgb(0xB7BCCC)],
                               shadow: .black.opacity(0.55), rim: .white.opacity(0.15))
        }
        return LogoPalette(background: [rgb(0xF9F9F8), rgb(0xF4F4F6), rgb(0xEEEEF2), rgb(0xE3E4EB)],
                           glow: rgb(0xFFFDF8),
                           ink: [.init(color: rgb(0x9C9EAA), location: 0), .init(color: rgb(0x868A99), location: 0.19),
                                 .init(color: rgb(0x707483), location: 0.46), .init(color: rgb(0x666B79), location: 0.61),
                                 .init(color: rgb(0x4E5361), location: 0.85), .init(color: rgb(0x424754), location: 1)],
                           lines: [rgb(0x7F8394), rgb(0x727687), rgb(0x6B6E7F)],
                           shadow: rgb(0x7E809C).opacity(0.34), rim: .white.opacity(0.95))
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The letter and its three lines, without a background.
public struct LogoMark: View {
    private let size: CGFloat
    private let writing: Double
    private let lines: Double
    private let scheme: ColorScheme?
    @Environment(\.colorScheme) private var systemScheme

    /// - Parameters:
    ///   - writing: how much of the letter has been written, 0 to 1.
    ///   - lines: how far the three lines have grown, 0 to 1.
    public init(size: CGFloat, writing: Double = 1, lines: Double = 1, scheme: ColorScheme? = nil) {
        self.size = size
        self.writing = writing
        self.lines = lines
        self.scheme = scheme
    }

    public var body: some View {
        let palette = LogoPalette.matching(scheme ?? systemScheme)
        let unit = size / LogoGeometry.side
        ZStack {
            ZStack {
                LogoLetter()
                    .fill(palette.shadow)
                    .offset(x: 13 * unit, y: 24 * unit)
                    .blur(radius: 17 * unit)
                LogoLetter()
                    .fill(palette.rim)
                    .offset(x: 1.2 * unit, y: 2 * unit)
                LogoLetter()
                    .fill(LinearGradient(stops: palette.ink, startPoint: UnitPoint(x: 0.2997, y: 0.3112),
                                         endPoint: UnitPoint(x: 0.5036, y: 0.515)))
            }
            .mask { LogoWriteMask(progress: writing) }
            LogoPenTip(progress: writing)
                .fill(Theme.accentFill)
            ForEach(LogoGeometry.lines) { line in
                let frame = line.unitFrame
                LogoLineShape(line: line, growth: lines)
                    .fill(LinearGradient(stops: line.fade.map { .init(color: palette.lines[line.id].opacity($0.1), location: $0.0) },
                                         startPoint: UnitPoint(x: frame.minX, y: 0.5),
                                         endPoint: UnitPoint(x: frame.maxX, y: 0.5)))
            }
        }
        .frame(width: size, height: size)
        // A logo never mirrors.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The app icon as a view: the mark on its tile.
public struct LogoTile: View {
    public enum Outline: Sendable {
        case squircle, circle
    }

    private let size: CGFloat
    private let outline: Outline
    private let writing: Double
    private let lines: Double
    private let scheme: ColorScheme?
    @Environment(\.colorScheme) private var systemScheme

    public init(size: CGFloat, outline: Outline = .squircle, writing: Double = 1, lines: Double = 1, scheme: ColorScheme? = nil) {
        self.size = size
        self.outline = outline
        self.writing = writing
        self.lines = lines
        self.scheme = scheme
    }

    public var body: some View {
        let palette = LogoPalette.matching(scheme ?? systemScheme)
        let shape = outline == .circle
            ? AnyShape(Circle())
            : AnyShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
        ZStack {
            shape.fill(LinearGradient(colors: palette.background, startPoint: UnitPoint(x: 0.15, y: 0),
                                      endPoint: UnitPoint(x: 0.8, y: 1)))
            shape.fill(RadialGradient(colors: [palette.glow.opacity(0.9), palette.glow.opacity(0)],
                                      center: UnitPoint(x: 0.1, y: 0.06), startRadius: 0, endRadius: size * 0.47))
            LogoMark(size: size, writing: writing, lines: lines, scheme: scheme)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(Color.primary.opacity(0.07), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.14), radius: size * 0.09, y: size * 0.045)
        .accessibilityHidden(true)
    }
}

/// A logo that writes itself when it appears, and again on each revisit of its page.
public struct WritingLogo: View {
    private let size: CGFloat
    private let outline: LogoTile.Outline
    @State private var writing = 0.0
    @State private var lines = 0.0
    @Environment(\.entranceToken) private var token
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat, outline: LogoTile.Outline = .squircle) {
        self.size = size
        self.outline = outline
    }

    public var body: some View {
        LogoTile(size: size, outline: outline, writing: reduceMotion ? 1 : writing, lines: reduceMotion ? 1 : lines)
            .onAppear { write() }
            .onChange(of: token) { _, _ in write() }
    }

    private func write() {
        guard !reduceMotion else { return }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) {
            writing = 0
            lines = 0
        }
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.easeInOut(duration: 0.9).delay(0.1)) { writing = 1 }
            withAnimation(.easeOut(duration: 0.8).delay(0.5)) { lines = 1 }
        }
    }
}

/// Icon and name side by side.
public struct LogoLockup: View {
    private let size: CGFloat

    public init(size: CGFloat = 30) {
        self.size = size
    }

    public var body: some View {
        HStack(spacing: 9) {
            LogoTile(size: size)
            Text(verbatim: "JustSummarize")
                .font(.headline)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .combine)
    }
}

/// The three lines of the logo as a small mark: a summary, and so a credit.
public struct CreditGlyph: Shape {
    public init() {}

    public nonisolated func path(in rect: CGRect) -> Path { LogoGeometry.glyph(in: rect) }
}
