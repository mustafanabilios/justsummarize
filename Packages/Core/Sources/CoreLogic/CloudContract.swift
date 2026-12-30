import Foundation

/// Wire format shared with `backend/src/index.ts`.
public enum CloudStage: String, Codable, Sendable { case full, part, reduce }

public struct CloudIdentity: Codable, Sendable, Equatable {
    public var installId: String
    public var appUserId: String?
    public init(installId: String, appUserId: String?) {
        self.installId = installId
        self.appUserId = appUserId
    }
}

public struct CloudSummarizeRequest: Codable, Sendable {
    public var jobId: String
    public var stage: CloudStage
    public var title: String
    public var text: String
    public var mode: SummaryMode
    public var length: SummaryLength
    public var language: String
    public var part: Int?
    public var totalParts: Int?
    public var installId: String
    public var appUserId: String?
    public init(jobId: String, stage: CloudStage, title: String, text: String, mode: SummaryMode, length: SummaryLength, language: String, part: Int? = nil, totalParts: Int? = nil, installId: String, appUserId: String? = nil) {
        self.jobId = jobId
        self.stage = stage
        self.title = title
        self.text = text
        self.mode = mode
        self.length = length
        self.language = language
        self.part = part
        self.totalParts = totalParts
        self.installId = installId
        self.appUserId = appUserId
    }
}

public struct CloudSummarizeResponse: Codable, Sendable {
    public var result: SummaryResult?
    public var notes: String?
    public init(result: SummaryResult? = nil, notes: String? = nil) {
        self.result = result
        self.notes = notes
    }
}

public struct CloudAskRequest: Codable, Sendable {
    public var question: String
    public var passages: [String]
    public var history: [AskTurn]
    public var language: String
    public var installId: String
    public var appUserId: String?
    public init(question: String, passages: [String], history: [AskTurn], language: String, installId: String, appUserId: String? = nil) {
        self.question = question
        self.passages = passages
        self.history = history
        self.language = language
        self.installId = installId
        self.appUserId = appUserId
    }
}

public struct CloudFlashcardsRequest: Codable, Sendable {
    public var text: String
    public var count: Int
    public var language: String
    public var installId: String
    public var appUserId: String?
    public init(text: String, count: Int, language: String, installId: String, appUserId: String? = nil) {
        self.text = text
        self.count = count
        self.language = language
        self.installId = installId
        self.appUserId = appUserId
    }
}

public struct CloudFlashcardsResponse: Codable, Sendable {
    public var cards: [FlashcardDraft]
    public init(cards: [FlashcardDraft]) {
        self.cards = cards
    }
}

public struct CloudCaptionsResponse: Codable, Sendable {
    public var title: String
    public var text: String
    public var durationSeconds: Double?
    public var language: String?
    public init(title: String, text: String, durationSeconds: Double? = nil, language: String? = nil) {
        self.title = title
        self.text = text
        self.durationSeconds = durationSeconds
        self.language = language
    }
}

public struct CloudConfig: Codable, Sendable, Equatable {
    public var youtubeEnabled: Bool
    public init(youtubeEnabled: Bool) { self.youtubeEnabled = youtubeEnabled }
}

public struct CloudErrorBody: Codable, Sendable {
    public var error: String
    public init(error: String) {
        self.error = error
    }
}

public enum CloudErrorMapper {
    public static func map(status: Int, code: String?) -> AppError {
        switch code {
        case "rate_limited": .rateLimited
        case "too_large": .sourceTooLarge
        case "no_captions": .noCaptions
        case "no_subject": .noSubject
        case "no_sources": .noSources
        case "no_news": .noNews
        case "briefs_disabled": .briefsUnavailable
        case "youtube_disabled", "youtube_blocked": .youtubeUnavailable
        default:
            switch status {
            case 413: .sourceTooLarge
            case 429: .rateLimited
            case 400..<500: .invalidInput
            default: .serverUnavailable
            }
        }
    }
}

public enum CloudLimits {
    /// The Worker rejects larger bodies, so longer sources are sent in parts.
    public static let maximumCharacters = 120_000
    public static let partCharacters = 100_000
    public static let maximumParts = 8

    public static func parts(of text: String) throws -> [String] {
        guard text.count > maximumCharacters else { return [text] }
        // Size the chunker from this text's own token density.
        let density = Double(TokenEstimator.estimate(text)) / Double(max(text.count, 1))
        let tokens = Int(Double(partCharacters) * density)
        let parts = Chunker(maxTokens: tokens).chunks(for: text)
        guard parts.count <= maximumParts else { throw AppError.sourceTooLarge }
        return parts
    }
}
