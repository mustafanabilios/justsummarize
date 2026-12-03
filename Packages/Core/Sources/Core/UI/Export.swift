import CoreText
import SwiftUI
import UIKit

public enum ShareCardTheme: String, CaseIterable, Identifiable, Sendable {
    case blue, night, warm
    public var id: String { rawValue }

    public var background: [Color] {
        switch self {
        case .blue: [Self.rgb(0x0061EF), Self.rgb(0x003C9E)]
        case .night: [Self.rgb(0x141C35), Self.rgb(0x060A17)]
        case .warm: [Self.rgb(0xF9F4F2), Self.rgb(0xF1E8E3)]
        }
    }

    public var foreground: Color { self == .warm ? Self.rgb(0x0E1A38) : .white }
    public var accent: Color {
        switch self {
        case .blue: Self.rgb(0xFFC56B)
        case .night: Self.rgb(0x78ADFF)
        case .warm: Self.rgb(0x0061EF)
        }
    }

    public var titleKey: String {
        switch self {
        case .blue: "Blue"
        case .night: "Night"
        case .warm: "Warm"
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The shareable image: Golden Line, three key points and a small mark.
public struct ShareCardView: View {
    private let result: SummaryResult
    private let title: String
    private let language: String
    private let theme: ShareCardTheme

    public init(result: SummaryResult, title: String, language: String, theme: ShareCardTheme) {
        self.result = result
        self.title = title
        self.language = language
        self.theme = theme
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(verbatim: title)
                .font(.footnote.weight(.semibold))
                .opacity(0.75)
                .lineLimit(2)
            Text(verbatim: result.goldenLine)
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Capsule().fill(theme.accent).frame(width: 44, height: 4)
            ForEach(Array(result.keyPoints.prefix(3).enumerated()), id: \.offset) { _, point in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(theme.accent).frame(width: 7, height: 7)
                    Text(verbatim: point).font(.subheadline).lineLimit(3)
                }
            }
            Spacer(minLength: 8)
            HStack {
                LogoTile(size: 28, scheme: theme == .night ? .dark : .light)
                Text(verbatim: "JustSummarize").font(.footnote.weight(.bold))
                Spacer()
                if result.isRated {
                    Text(verbatim: "\(result.worthScore)/10").font(.footnote.weight(.bold)).monospacedDigit()
                }
            }
        }
        .foregroundStyle(theme.foreground)
        .padding(28)
        .frame(width: 360, alignment: .leading)
        .frame(minHeight: 450)
        .background(LinearGradient(colors: theme.background, startPoint: .topLeading, endPoint: .bottomTrailing))
        .fontDesign(.rounded)
        .contentLanguage(language)
        .environment(\.dynamicTypeSize, .large)
    }
}

@MainActor
public enum ShareCardRenderer {
    public static func image(result: SummaryResult, title: String, language: String, theme: ShareCardTheme) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(result: result, title: title, language: language, theme: theme))
        renderer.scale = 3
        return renderer.uiImage
    }
}

@MainActor
public enum PDFExporter {
    private static let page = CGRect(x: 0, y: 0, width: 595, height: 842) // A4

    /// Writes a paginated A4 PDF and returns its location.
    public static func export(title: String, result: SummaryResult, language: String, sourceURL: URL?, labels: ExportLabels) throws -> URL {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = OutputLanguages.isRightToLeft(language) ? .rightToLeft : .leftToRight
        paragraph.alignment = .natural
        paragraph.paragraphSpacing = 8
        paragraph.lineSpacing = 3

        let document = NSMutableAttributedString()
        let ink = UIColor(red: 14 / 255, green: 26 / 255, blue: 56 / 255, alpha: 1)
        let blue = UIColor(red: 0, green: 97 / 255, blue: 239 / 255, alpha: 1)
        func add(_ text: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor? = nil) {
            document.append(NSAttributedString(string: text + "\n", attributes: [
                .font: UIFont.systemFont(ofSize: size, weight: weight),
                .paragraphStyle: paragraph,
                .foregroundColor: color ?? ink,
            ]))
        }
        add(title, size: 22, weight: .bold)
        add(labels.goldenLine, size: 12, weight: .semibold, color: blue)
        add(result.goldenLine, size: 16, weight: .semibold)
        if result.isRated { add("\(labels.worthScore): \(result.worthScore)/10 — \(result.worthReason)", size: 11) }
        add(labels.summary, size: 14, weight: .bold, color: blue)
        add(result.summary, size: 12)
        if !result.keyPoints.isEmpty {
            add(labels.keyPoints, size: 14, weight: .bold, color: blue)
            result.keyPoints.forEach { add("• " + $0, size: 12) }
        }
        if let sourceURL { add("\(labels.source): \(sourceURL.absoluteString)", size: 10) }

        let mark = ImageRenderer(content: LogoTile(size: 22, scheme: .light))
        mark.scale = 4
        let logo = mark.uiImage
        let framesetter = CTFramesetterCreateWithAttributedString(document)
        let textRect = page.insetBy(dx: 48, dy: 56)
        let data = UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var start = 0
            repeat {
                context.beginPage()
                drawFooter(logo: logo, ink: ink)
                let cg = context.cgContext
                cg.saveGState()
                cg.textMatrix = .identity
                cg.translateBy(x: 0, y: page.height)
                cg.scaleBy(x: 1, y: -1)
                let path = CGPath(rect: textRect, transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: start, length: 0), path, nil)
                CTFrameDraw(frame, cg)
                cg.restoreGState()
                let visible = CTFrameGetVisibleStringRange(frame)
                if visible.length == 0 { break }
                start += visible.length
            } while start < document.length
        }
        let safeName = title.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.prefix(6).joined(separator: " ")
        let url = URL.temporaryDirectory.appending(path: "\(safeName.isEmpty ? "Summary" : safeName).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func drawFooter(logo: UIImage?, ink: UIColor) {
        logo?.draw(in: CGRect(x: 48, y: page.height - 42, width: 22, height: 22))
        NSAttributedString(string: "JustSummarize", attributes: [
            .font: UIFont.systemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: ink,
        ]).draw(at: CGPoint(x: 77, y: page.height - 36))
    }
}

extension ExportLabels {
    public static var current: ExportLabels {
        ExportLabels(goldenLine: localized("Golden Line"), worthScore: localized("Worth-It Score"), summary: localized("Summary"),
                     keyPoints: localized("Key points"), keyTerms: localized("Key terms"), source: localized("Source"))
    }
}
