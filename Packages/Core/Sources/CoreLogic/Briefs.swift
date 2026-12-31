import Foundation

// Wire format shared with `backend/src/briefs.ts` and `backend/src/news.ts`.

public enum BriefKind: String, Codable, Sendable, CaseIterable, Identifiable {
    /// The server decides from the subject.
    case auto
    /// A settled subject, covered the way an exam asks for it.
    case topic
    /// Something still unfolding: how it began, its turning points and the newest events.
    case story

    public var id: String { rawValue }
}

public struct BriefSource: Codable, Sendable, Equatable {
    public var title: String
    public var url: String
    public var publisher: String
    public var date: String?

    public init(title: String, url: String, publisher: String, date: String? = nil) {
        self.title = title
        self.url = url
        self.publisher = publisher
        self.date = date
    }
}

public struct BriefLine: Codable, Sendable, Equatable {
    public var text: String
    /// Numbers of `Brief.sources`, from 1.
    public var sources: [Int]
    public var date: String?

    public init(text: String, sources: [Int], date: String? = nil) {
        self.text = text
        self.sources = sources
        self.date = date
    }
}

public struct BriefSection: Codable, Sendable, Equatable {
    public var title: String
    public var points: [BriefLine]

    public init(title: String, points: [BriefLine]) {
        self.title = title
        self.points = points
    }
}

public struct BriefQuestion: Codable, Sendable, Equatable {
    public var question: String
    public var answer: String
    public var sources: [Int]

    public init(question: String, answer: String, sources: [Int]) {
        self.question = question
        self.answer = answer
        self.sources = sources
    }
}

public struct Brief: Codable, Sendable, Equatable {
    public var kind: BriefKind
    public var title: String
    public var takeaway: String
    public var quick: [BriefLine]
    public var sections: [BriefSection]
    public var traps: [BriefLine]
    public var questions: [BriefQuestion]
    public var timeline: [BriefLine]
    public var latest: [BriefLine]
    public var isHealth: Bool
    public var sources: [BriefSource]
    public var engine: String?
    /// Added on the device: the language it was asked for in.
    public var language: String?

    public init(kind: BriefKind, title: String, takeaway: String, quick: [BriefLine] = [], sections: [BriefSection] = [],
                traps: [BriefLine] = [], questions: [BriefQuestion] = [], timeline: [BriefLine] = [], latest: [BriefLine] = [],
                isHealth: Bool = false, sources: [BriefSource] = [], engine: String? = nil, language: String? = nil) {
        self.kind = kind
        self.title = title
        self.takeaway = takeaway
        self.quick = quick
        self.sections = sections
        self.traps = traps
        self.questions = questions
        self.timeline = timeline
        self.latest = latest
        self.isHealth = isHealth
        self.sources = sources
        self.engine = engine
        self.language = language
    }

    /// What a voice reads: the takeaway, then the short version, the story so far and the newest events.
    public var spoken: [String] {
        let short = quick.map(\.text).joined(separator: " ")
        let unfolded = timeline.map { [$0.date, $0.text].compactMap { $0 }.joined(separator: ": ") }
        guard kind == .story else { return [takeaway, short] }
        return [takeaway] + unfolded + latest.map(\.text)
    }

    /// Whether any source is Wikipedia, whose licence asks to be named.
    public var usesWikipedia: Bool { sources.contains { $0.publisher == "Wikipedia" } }

    /// The whole brief as text: what Ask and Flashcards read, and what is shared.
    public func plainText(labels: Labels, includesSources: Bool = true) -> String {
        var out: [String] = [title, takeaway]
        func block(_ heading: String, _ lines: [String]) {
            guard !lines.isEmpty else { return }
            out.append(([heading] + lines.map { "• \($0)" }).joined(separator: "\n"))
        }
        func dated(_ line: BriefLine) -> String { [line.date, line.text].compactMap { $0 }.joined(separator: ": ") }
        block(labels.quick, quick.map(\.text))
        block(labels.timeline, timeline.map(dated))
        for section in sections { block(section.title, section.points.map(\.text)) }
        block(labels.latest, latest.map(dated))
        block(labels.traps, traps.map(\.text))
        for item in questions { out.append("\(item.question)\n\(item.answer)") }
        if includesSources { block(labels.sources, sources.map { "\($0.publisher): \($0.title) \($0.url)" }) }
        return out.joined(separator: "\n\n")
    }

    /// Headings for `plainText`, in the app's language.
    public struct Labels: Sendable {
        public var quick, timeline, latest, traps, sources: String
        public init(quick: String, timeline: String, latest: String, traps: String, sources: String) {
            self.quick = quick
            self.timeline = timeline
            self.latest = latest
            self.traps = traps
            self.sources = sources
        }
    }

    /// The brief as an ordinary summary, so it lives in History, search, Ask and sync like the rest.
    /// The score is negative because a brief has no source to rate.
    public func summary(labels: Labels) -> SummaryResult {
        var body = self
        body.quick = []
        body.title = ""
        body.takeaway = ""
        let text = body.plainText(labels: labels, includesSources: false).trimmingCharacters(in: .whitespacesAndNewlines)
        return SummaryResult(goldenLine: takeaway, worthScore: -1, worthReason: "", summary: text, keyPoints: quick.map(\.text))
    }
}

public struct CloudBriefRequest: Codable, Sendable {
    public var topic: String
    public var kind: BriefKind
    public var language: String
    public var installId: String
    public var appUserId: String?

    public init(topic: String, kind: BriefKind, language: String, installId: String, appUserId: String? = nil) {
        self.topic = topic
        self.kind = kind
        self.language = language
        self.installId = installId
        self.appUserId = appUserId
    }
}

public struct CloudBriefResponse: Codable, Sendable {
    public var brief: Brief
}

/// One line of a brief that arrives while it is written: first the sources being read, then drafts
/// that only ever grow, then the finished brief, or what went wrong.
public struct BriefEvent: Codable, Sendable, Equatable {
    public struct Reading: Codable, Sendable, Equatable {
        public var title: String
        public var publisher: String

        public init(title: String, publisher: String) {
            self.title = title
            self.publisher = publisher
        }
    }

    public var reading: [Reading]?
    public var brief: Brief?
    public var done: Bool?
    public var error: String?

    public init(reading: [Reading]? = nil, brief: Brief? = nil, done: Bool? = nil, error: String? = nil) {
        self.reading = reading
        self.brief = brief
        self.done = done
        self.error = error
    }
}

public enum BriefTopic {
    public static let maximumLength = 200

    /// The subject to send, or `nil` when there is nothing to look up. A link or a long text is a
    /// source to summarize, not a subject.
    public static func subject(from input: String) -> String? {
        let text = input.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard text.count >= 2, text.count <= maximumLength, text.contains(where: \.isLetter) else { return nil }
        guard !text.lowercased().contains("http://"), !text.lowercased().contains("https://") else { return nil }
        return text
    }
}

// MARK: News

public enum NewsField: String, Codable, Sendable, CaseIterable, Identifiable {
    case world, politics, tech, health, planet, country
    public var id: String { rawValue }

    public var titleKey: String {
        switch self {
        case .world: "World"
        case .politics: "Politics & Law"
        case .tech: "Tech & AI"
        case .health: "Health & Science"
        case .planet: "Planet"
        case .country: "My country"
        }
    }

    public var symbol: String {
        switch self {
        case .world: "globe.europe.africa.fill"
        case .politics: "building.columns.fill"
        case .tech: "cpu.fill"
        case .health: "cross.case.fill"
        case .planet: "tornado"
        case .country: "mappin.and.ellipse"
        }
    }
}

public struct NewsStory: Codable, Sendable, Equatable {
    public var title: String
    public var text: String
    public var sources: [BriefSource]

    public init(title: String, text: String, sources: [BriefSource]) {
        self.title = title
        self.text = text
        self.sources = sources
    }
}

public struct NewsEdition: Codable, Sendable, Equatable {
    public var id: String
    public var field: NewsField
    public var language: String
    public var title: String
    public var intro: String
    public var stories: [NewsStory]
    public var close: String
    /// Whether the server has a newsreader's recording for this edition here.
    public var studio: Bool
    /// How many stories the first part of the recording holds; the rest is a second part.
    public var opening: Int?

    public init(id: String, field: NewsField, language: String, title: String, intro: String, stories: [NewsStory], close: String,
                studio: Bool, opening: Int? = nil) {
        self.id = id
        self.field = field
        self.language = language
        self.title = title
        self.intro = intro
        self.stories = stories
        self.close = close
        self.studio = studio
        self.opening = opening
    }

    public static let languages = ["en", "ar", "es", "fr", "de", "pt-BR"]

    /// The parts of its recording, as ranges of `NewsTimeline.segments`.
    public var recordingParts: [Range<Int>] {
        let count = NewsTimeline(self).segments.count
        guard let opening, opening > 0, opening < stories.count else { return [0..<count] }
        let split = opening + (intro.isEmpty ? 0 : 1)
        return [0..<split, split..<count]
    }

    /// The day an edition belongs to: a new one starts at three in the morning UTC, as on the server.
    public static func day(_ date: Date = Date()) -> String {
        let parts = Calendar(identifier: .iso8601).dateComponents(in: TimeZone(identifier: "UTC") ?? .gmt, from: date.addingTimeInterval(-3 * 3600))
        let two = { (value: Int?) in value.map { $0 < 10 ? "0\($0)" : "\($0)" } ?? "00" }
        return "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))"
    }

    /// The bulletin's language for someone who reads `code`.
    public static func language(for code: String) -> String {
        let base = code.split(separator: "-").first.map(String.init) ?? code
        return languages.first { $0.split(separator: "-").first.map(String.init) == base } ?? "en"
    }
}

public struct CloudNewsResponse: Codable, Sendable {
    public var edition: NewsEdition
}

/// Where each story sits in a reading of the bulletin. The recording has no markers, so places
/// are worked out from the length of what is read.
public struct NewsTimeline: Sendable, Equatable {
    public struct Segment: Sendable, Equatable {
        /// `nil` for the introduction and the close.
        public var story: Int?
        public var text: String
        public var start: Double
        public var end: Double
    }

    /// Fractions of the whole, from 0 to 1.
    public let segments: [Segment]

    public init(_ edition: NewsEdition) {
        var parts: [(Int?, String)] = []
        if !edition.intro.isEmpty { parts.append((nil, edition.intro)) }
        parts += edition.stories.enumerated().map { ($0.offset, $0.element.text) }
        if !edition.close.isEmpty { parts.append((nil, edition.close)) }
        self.init(parts: parts)
    }

    public init(texts: [String]) {
        self.init(parts: texts.filter { !$0.isEmpty }.enumerated().map { ($0.offset, $0.element) })
    }

    private init(parts: [(Int?, String)]) {
        // A pause between stories counts like a few letters.
        let weights = parts.map { Double($0.1.count) + 12 }
        let total = max(weights.reduce(0, +), 1)
        var at = 0.0
        segments = zip(parts, weights).map { part, weight in
            defer { at += weight / total }
            return Segment(story: part.0, text: part.1, start: at, end: min(at + weight / total, 1))
        }
    }

    public func index(at fraction: Double) -> Int {
        segments.lastIndex { $0.start <= fraction + 0.0001 } ?? 0
    }

    public func story(at fraction: Double) -> Int? {
        segments.isEmpty ? nil : segments[index(at: fraction)].story
    }

    public func start(ofStory story: Int) -> Double {
        segments.first { $0.story == story }?.start ?? 0
    }

    /// Listening time at an even news pace, for a voice whose recording isn't here yet.
    public var estimatedSeconds: Double { segments.reduce(0) { $0 + Double($1.text.count) } / 14 }

    /// Heights for the wave drawing, from the words themselves so each edition has its own shape.
    public static func bars(for edition: NewsEdition, count: Int) -> [Double] {
        let text = Array((edition.intro + " " + edition.stories.map(\.text).joined(separator: " ")).unicodeScalars)
        guard !text.isEmpty, count > 0 else { return Array(repeating: 0.3, count: max(count, 0)) }
        return (0..<count).map { bar in
            let from = bar * text.count / count, to = max(from + 1, (bar + 1) * text.count / count)
            let window = text[from..<min(to, text.count)]
            let value = window.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }
            return 0.25 + 0.75 * Double(value) / 997
        }
    }
}
