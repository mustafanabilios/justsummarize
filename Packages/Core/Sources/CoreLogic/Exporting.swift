import Foundation

public struct ExportLabels: Sendable {
    public var goldenLine: String
    public var worthScore: String
    public var summary: String
    public var keyPoints: String
    public var keyTerms: String
    public var source: String
    public init(goldenLine: String = "Golden Line", worthScore: String = "Worth-It Score", summary: String = "Summary",
                keyPoints: String = "Key points", keyTerms: String = "Key terms", source: String = "Source") {
        self.goldenLine = goldenLine
        self.worthScore = worthScore
        self.summary = summary
        self.keyPoints = keyPoints
        self.keyTerms = keyTerms
        self.source = source
    }
}

extension SummaryResult {
    /// History imported from the previous app has no score; it is stored as a negative number.
    public var isRated: Bool { worthScore >= 0 }
}

public enum SummaryExporter {
    public static func markdown(title: String, result: SummaryResult, sourceURL: URL?, labels: ExportLabels = ExportLabels()) -> String {
        var lines = ["# \(title)", "", "## \(labels.goldenLine)", "> \(result.goldenLine)", ""]
        if result.isRated { lines += ["**\(labels.worthScore):** \(result.worthScore)/10 — \(result.worthReason)", ""] }
        lines += ["## \(labels.summary)", result.summary]
        if !result.keyPoints.isEmpty {
            lines += ["", "## \(labels.keyPoints)"] + result.keyPoints.map { "- \($0)" }
        }
        if !result.keyTerms.isEmpty {
            lines += ["", "## \(labels.keyTerms)", result.keyTerms.joined(separator: " · ")]
        }
        if let sourceURL { lines += ["", "\(labels.source): \(sourceURL.absoluteString)"] }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func plainText(title: String, result: SummaryResult, sourceURL: URL?, labels: ExportLabels = ExportLabels()) -> String {
        var lines = [title, "", result.goldenLine, ""]
        if result.isRated { lines += ["\(labels.worthScore): \(result.worthScore)/10 — \(result.worthReason)", ""] }
        lines.append(result.summary)
        if !result.keyPoints.isEmpty { lines += [""] + result.keyPoints.map { "• \($0)" } }
        if let sourceURL { lines += ["", sourceURL.absoluteString] }
        return lines.joined(separator: "\n")
    }
}
