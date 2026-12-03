import Foundation

// The library as one snapshot. Every device keeps its own copy and merges the snapshot in
// iCloud Drive with it: the newest change to each summary wins, and deletions are remembered
// so they reach the other devices.

public struct SyncFlashcard: Codable, Sendable, Equatable {
    public var id: UUID
    public var question: String
    public var answer: String
    public var order: Int
    public init(id: UUID, question: String, answer: String, order: Int) {
        self.id = id
        self.question = question
        self.answer = answer
        self.order = order
    }
}

public struct SyncMessage: Codable, Sendable, Equatable {
    public var id: UUID
    public var createdAt: Date
    public var isUser: Bool
    public var text: String
    public var quotes: [String]
    public init(id: UUID, createdAt: Date, isUser: Bool, text: String, quotes: [String]) {
        self.id = id
        self.createdAt = createdAt
        self.isUser = isUser
        self.text = text
        self.quotes = quotes
    }
}

public struct SyncSummary: Codable, Sendable, Equatable {
    public var id: UUID
    public var createdAt: Date
    public var title: String
    public var kind: String
    public var sourceURL: String?
    public var mode: String
    public var length: String
    public var language: String
    public var engine: String
    public var goldenLine: String
    public var worthScore: Int
    public var worthReason: String
    public var summary: String
    public var keyPoints: [String]
    public var keyTerms: [String]
    public var isFavorite: Bool
    public var tags: [String]
    public var sourceText: String?
    public var pageCount: Int?
    public var durationSeconds: Double?
    public var flashcards: [SyncFlashcard]
    public var messages: [SyncMessage]

    public init(id: UUID, createdAt: Date, title: String, kind: String, sourceURL: String?, mode: String, length: String,
                language: String, engine: String, goldenLine: String, worthScore: Int, worthReason: String, summary: String,
                keyPoints: [String], keyTerms: [String], isFavorite: Bool, tags: [String], sourceText: String?,
                pageCount: Int?, durationSeconds: Double?, flashcards: [SyncFlashcard], messages: [SyncMessage]) {
        self.id = id
        self.createdAt = createdAt
        self.title = title
        self.kind = kind
        self.sourceURL = sourceURL
        self.mode = mode
        self.length = length
        self.language = language
        self.engine = engine
        self.goldenLine = goldenLine
        self.worthScore = worthScore
        self.worthReason = worthReason
        self.summary = summary
        self.keyPoints = keyPoints
        self.keyTerms = keyTerms
        self.isFavorite = isFavorite
        self.tags = tags
        self.sourceText = sourceText
        self.pageCount = pageCount
        self.durationSeconds = durationSeconds
        self.flashcards = flashcards
        self.messages = messages
    }
}

public struct SyncRecord: Codable, Sendable, Equatable {
    public var updatedAt: Date
    public var summary: SyncSummary
    public init(updatedAt: Date, summary: SyncSummary) {
        self.updatedAt = updatedAt
        self.summary = summary
    }
}

public struct SyncTombstone: Codable, Sendable, Equatable {
    public var id: UUID
    public var deletedAt: Date
    public init(id: UUID, deletedAt: Date) {
        self.id = id
        self.deletedAt = deletedAt
    }
}

/// The name and picture shown on every device.
public struct SyncProfile: Codable, Sendable, Equatable {
    public var name: String?
    public var avatarJPEG: Data?
    public var updatedAt: Date
    public init(name: String?, avatarJPEG: Data?, updatedAt: Date) {
        self.name = name
        self.avatarJPEG = avatarJPEG
        self.updatedAt = updatedAt
    }
}

public struct SyncSnapshot: Codable, Sendable, Equatable {
    public static let currentVersion = 1
    public var version: Int
    public var records: [SyncRecord]
    public var deleted: [SyncTombstone]
    public var profile: SyncProfile?

    public init(version: Int = SyncSnapshot.currentVersion, records: [SyncRecord] = [], deleted: [SyncTombstone] = [],
                profile: SyncProfile? = nil) {
        self.version = version
        self.records = records
        self.deleted = deleted
        self.profile = profile
    }
}

/// What this device remembers about the last sync, to tell its own edits and deletions apart.
public struct SyncState: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        public var hash: String
        public var updatedAt: Date
        public init(hash: String, updatedAt: Date) {
            self.hash = hash
            self.updatedAt = updatedAt
        }
    }

    public var known: [String: Entry]
    public var deleted: [String: Date]
    public var profileUpdatedAt: Date?
    public init(known: [String: Entry] = [:], deleted: [String: Date] = [:], profileUpdatedAt: Date? = nil) {
        self.known = known
        self.deleted = deleted
        self.profileUpdatedAt = profileUpdatedAt
    }
}

public enum SyncCodec {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }

    /// A stable fingerprint of one summary's content (FNV-1a over its sorted JSON).
    public static func hash(_ summary: SyncSummary) -> String {
        let bytes = (try? encoder().encode(summary)) ?? Data()
        var value: UInt64 = 0xcbf29ce484222325
        for byte in bytes {
            value ^= UInt64(byte)
            value = value &* 0x100000001b3
        }
        return String(value, radix: 16)
    }

    /// Whole milliseconds, so a date survives a round trip through JSON unchanged.
    public static func stamp(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 * 1000).rounded() / 1000)
    }
}
