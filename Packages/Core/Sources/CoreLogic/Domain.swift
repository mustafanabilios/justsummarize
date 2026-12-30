import Foundation

public enum SourceKind: String, Codable, Sendable, CaseIterable {
    case article, pdf, text, scan, youtube, audio
    /// A brief written from open sources about a named subject.
    case topic
}

public enum SummaryMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case tldr, keyPoints, study, research, guidelines, meeting

    public var id: String { rawValue }

    /// Modes that must show the medical disclaimer.
    public var showsMedicalNotice: Bool { self == .research || self == .guidelines }
}

public enum SummaryLength: String, Codable, Sendable, CaseIterable, Identifiable {
    case short, medium, detailed
    public var id: String { rawValue }
}

public enum EngineKind: String, Codable, Sendable {
    case onDevice, cloud
}

public enum EnginePreference: String, Codable, Sendable, CaseIterable, Identifiable {
    case auto, onDeviceOnly, cloudOnly
    public var id: String { rawValue }
}

public enum OutputLanguages {
    public static let auto = "auto"
    public static let supported: [String] = [
        "en", "ar", "es", "fr", "de", "pt-BR", "it", "nl", "tr", "ru", "pl", "sv",
        "uk", "zh-Hans", "zh-Hant", "ja", "ko", "hi", "ur", "fa", "id", "ms", "bn", "he",
    ]

    public static func isRightToLeft(_ code: String) -> Bool {
        let base = code.split(separator: "-").first.map(String.init) ?? code
        return ["ar", "he", "fa", "ur"].contains(base.lowercased())
    }

    public static func isArabic(_ code: String?) -> Bool {
        guard let code else { return false }
        return code.lowercased() == "ar" || code.lowercased().hasPrefix("ar-")
    }

    /// Resolves "auto" to the detected source language.
    public static func resolve(_ requested: String, sourceLanguage: String?) -> String {
        requested == auto ? (sourceLanguage ?? "en") : requested
    }
}

public struct SummaryOptions: Codable, Sendable, Equatable {
    public var mode: SummaryMode
    public var length: SummaryLength
    /// A language code, or `OutputLanguages.auto`.
    public var language: String

    public init(mode: SummaryMode = .keyPoints, length: SummaryLength = .medium, language: String = OutputLanguages.auto) {
        self.mode = mode
        self.length = length
        self.language = language
    }
}

public struct IngestedDocument: Codable, Sendable, Equatable {
    public var kind: SourceKind
    public var title: String
    public var text: String
    public var url: URL?
    public var pageCount: Int?
    public var durationSeconds: Double?

    public init(kind: SourceKind, title: String, text: String, url: URL? = nil, pageCount: Int? = nil, durationSeconds: Double? = nil) {
        self.kind = kind
        self.title = title
        self.text = text
        self.url = url
        self.pageCount = pageCount
        self.durationSeconds = durationSeconds
    }

    public static let minimumCharacters = 80

    public var isTooShort: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count < Self.minimumCharacters
    }

    /// A readable title when the source has none.
    public static func derivedTitle(from text: String, limit: Int = 60) -> String {
        let firstLine = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        guard firstLine.count > limit else { return firstLine }
        let cut = firstLine.prefix(limit)
        let atWord = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return atWord + "…"
    }
}

public enum WorthVerdict: String, Sendable, Equatable {
    case skip, skim, read

    public init(score: Int) {
        switch score {
        case ..<4: self = .skip
        case 4...6: self = .skim
        default: self = .read
        }
    }
}

public struct SummaryResult: Codable, Sendable, Equatable {
    public var goldenLine: String
    public var worthScore: Int
    public var worthReason: String
    public var summary: String
    public var keyPoints: [String]
    public var keyTerms: [String]

    public init(goldenLine: String, worthScore: Int, worthReason: String, summary: String, keyPoints: [String], keyTerms: [String] = []) {
        self.goldenLine = goldenLine
        self.worthScore = worthScore
        self.worthReason = worthReason
        self.summary = summary
        self.keyPoints = keyPoints
        self.keyTerms = keyTerms
    }

    private enum CodingKeys: String, CodingKey {
        case goldenLine, worthScore, worthReason, summary, keyPoints, keyTerms
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        goldenLine = try c.decode(String.self, forKey: .goldenLine)
        if let value = try? c.decode(Int.self, forKey: .worthScore) {
            worthScore = value
        } else {
            let value = try c.decode(Double.self, forKey: .worthScore)
            worthScore = value.isFinite ? Int(min(max(value, 0), 10).rounded()) : 0
        }
        worthReason = try c.decodeIfPresent(String.self, forKey: .worthReason) ?? ""
        summary = try c.decode(String.self, forKey: .summary)
        keyPoints = try c.decodeIfPresent([String].self, forKey: .keyPoints) ?? []
        keyTerms = try c.decodeIfPresent([String].self, forKey: .keyTerms) ?? []
    }

    /// Clamps and trims model output so the UI never has to.
    public func sanitized() -> SummaryResult {
        func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        func cleanList(_ list: [String], limit: Int) -> [String] {
            var seen = Set<String>()
            return list.map(clean)
                .map { $0.hasPrefix("• ") || $0.hasPrefix("- ") ? String($0.dropFirst(2)) : $0 }
                .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
                .prefix(limit)
                .map { $0 }
        }
        return SummaryResult(
            goldenLine: clean(goldenLine),
            worthScore: min(max(worthScore, 0), 10),
            worthReason: clean(worthReason),
            summary: clean(summary),
            keyPoints: cleanList(keyPoints, limit: 10),
            keyTerms: cleanList(keyTerms, limit: 8)
        )
    }
}

/// Progressive state of a summary while it is being generated.
public struct PartialSummary: Sendable, Equatable {
    public var goldenLine: String?
    public var worthScore: Int?
    public var worthReason: String?
    public var summary: String?
    public var keyPoints: [String]
    public var keyTerms: [String]

    public init(goldenLine: String? = nil, worthScore: Int? = nil, worthReason: String? = nil, summary: String? = nil, keyPoints: [String] = [], keyTerms: [String] = []) {
        self.goldenLine = goldenLine
        self.worthScore = worthScore
        self.worthReason = worthReason
        self.summary = summary
        self.keyPoints = keyPoints
        self.keyTerms = keyTerms
    }

    public init(_ result: SummaryResult) {
        // A negative score means "not rated", as with history imported from the previous app.
        self.init(goldenLine: result.goldenLine, worthScore: result.worthScore >= 0 ? result.worthScore : nil, worthReason: result.worthReason,
                  summary: result.summary, keyPoints: result.keyPoints, keyTerms: result.keyTerms)
    }

    public var isEmpty: Bool {
        goldenLine == nil && worthScore == nil && summary == nil && keyPoints.isEmpty
    }
}

public struct FlashcardDraft: Codable, Sendable, Equatable {
    public var question: String
    public var answer: String
    public init(question: String, answer: String) {
        self.question = question
        self.answer = answer
    }
}

public struct AskAnswer: Codable, Sendable, Equatable {
    public var answer: String
    public var quotes: [String]
    public init(answer: String, quotes: [String] = []) {
        self.answer = answer
        self.quotes = quotes
    }
}

public struct AskTurn: Codable, Sendable, Equatable {
    public var isUser: Bool
    public var text: String
    public init(isUser: Bool, text: String) {
        self.isUser = isUser
        self.text = text
    }
}
