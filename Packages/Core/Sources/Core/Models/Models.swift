import Foundation
import SwiftData

@Model
public final class Summary {
    @Attribute(.unique) public var id: UUID
    public var createdAt: Date
    public var title: String
    public var sourceKindRaw: String
    public var sourceURLString: String?
    public var modeRaw: String
    public var lengthRaw: String
    public var languageCode: String
    public var engineRaw: String
    public var goldenLine: String
    public var worthScore: Int
    public var worthReason: String
    public var summaryText: String
    public var keyPoints: [String]
    public var keyTerms: [String]
    public var isFavorite: Bool
    /// Denormalized text the Library searches in the store.
    public var searchText: String

    /// Full source text lives in its own model so lists never load it.
    @Relationship(deleteRule: .cascade, inverse: \SourceDocument.summary) public var source: SourceDocument?
    @Relationship(deleteRule: .cascade, inverse: \Flashcard.summary) public var flashcards: [Flashcard] = []
    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.summary) public var messages: [ChatMessage] = []
    @Relationship(inverse: \Tag.summaries) public var tags: [Tag] = []

    public init(id: UUID = UUID(), createdAt: Date = Date(), title: String, kind: SourceKind, sourceURL: URL?,
                options: SummaryOptions, languageCode: String, engine: EngineKind, result: SummaryResult) {
        self.id = id
        self.createdAt = createdAt
        self.title = title
        sourceKindRaw = kind.rawValue
        sourceURLString = sourceURL?.absoluteString
        modeRaw = options.mode.rawValue
        lengthRaw = options.length.rawValue
        self.languageCode = languageCode
        engineRaw = engine.rawValue
        goldenLine = result.goldenLine
        worthScore = result.worthScore
        worthReason = result.worthReason
        summaryText = result.summary
        keyPoints = result.keyPoints
        keyTerms = result.keyTerms
        isFavorite = false
        searchText = ""
        rebuildSearchText()
    }

    public var kind: SourceKind { SourceKind(rawValue: sourceKindRaw) ?? .text }
    public var mode: SummaryMode { SummaryMode(rawValue: modeRaw) ?? .keyPoints }
    public var length: SummaryLength { SummaryLength(rawValue: lengthRaw) ?? .medium }
    public var engine: EngineKind { EngineKind(rawValue: engineRaw) ?? .cloud }
    public var sourceURL: URL? { sourceURLString.flatMap { URL(string: $0) } }

    public var result: SummaryResult {
        SummaryResult(goldenLine: goldenLine, worthScore: worthScore, worthReason: worthReason,
                      summary: summaryText, keyPoints: keyPoints, keyTerms: keyTerms)
    }

    public func apply(_ result: SummaryResult, options: SummaryOptions, languageCode: String, engine: EngineKind) {
        goldenLine = result.goldenLine
        worthScore = result.worthScore
        worthReason = result.worthReason
        summaryText = result.summary
        keyPoints = result.keyPoints
        keyTerms = result.keyTerms
        modeRaw = options.mode.rawValue
        lengthRaw = options.length.rawValue
        self.languageCode = languageCode
        engineRaw = engine.rawValue
        rebuildSearchText()
    }

    public func rebuildSearchText() {
        let parts = [title, goldenLine, summaryText] + keyPoints + keyTerms + tags.map(\.name)
        searchText = TextNormalizer.normalize(parts.joined(separator: " "))
    }
}

@Model
public final class SourceDocument {
    public var text: String
    public var pageCount: Int?
    public var durationSeconds: Double?
    public var summary: Summary?

    public init(text: String, pageCount: Int? = nil, durationSeconds: Double? = nil) {
        self.text = text
        self.pageCount = pageCount
        self.durationSeconds = durationSeconds
    }
}

@Model
public final class Flashcard {
    public var id: UUID
    public var question: String
    public var answer: String
    public var order: Int
    public var summary: Summary?

    public init(question: String, answer: String, order: Int) {
        id = UUID()
        self.question = question
        self.answer = answer
        self.order = order
    }
}

@Model
public final class ChatMessage {
    public var id: UUID
    public var createdAt: Date
    public var isUser: Bool
    public var text: String
    public var quotes: [String]
    public var summary: Summary?

    public init(isUser: Bool, text: String, quotes: [String] = []) {
        id = UUID()
        createdAt = Date()
        self.isUser = isUser
        self.text = text
        self.quotes = quotes
    }
}

@Model
public final class Tag {
    @Attribute(.unique) public var name: String
    public var summaries: [Summary] = []

    public init(name: String) {
        self.name = name
    }
}
