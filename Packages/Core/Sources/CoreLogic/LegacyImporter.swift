import Foundation

public struct LegacySummary: Sendable, Equatable {
    public var title: String
    public var summary: String
    public var goldenLine: String
    public var keyPoints: [String]
    public var worthScore: Int?
    public var sourceURL: URL?
    public var createdAt: Date?
    public init(title: String, summary: String, goldenLine: String, keyPoints: [String], worthScore: Int? = nil, sourceURL: URL? = nil, createdAt: Date? = nil) {
        self.title = title
        self.summary = summary
        self.goldenLine = goldenLine
        self.keyPoints = keyPoints
        self.worthScore = worthScore
        self.sourceURL = sourceURL
        self.createdAt = createdAt
    }
}

/// Reads history left behind by the React Native app (AsyncStorage). It is deliberately
/// tolerant about shape: anything that looks like a saved summary is imported.
public enum LegacyImporter {
    private static let summaryKeys = ["summary", "summaryText", "content", "result"]

    /// - Parameters:
    ///   - manifest: contents of `manifest.json`.
    ///   - externalValue: loads values AsyncStorage kept in separate files (`null` in the manifest).
    public static func parse(manifest: Data, externalValue: (String) -> Data? = { _ in nil }) -> [LegacySummary] {
        guard let root = try? JSONSerialization.jsonObject(with: manifest) as? [String: Any] else { return [] }
        var results: [LegacySummary] = []
        var seen = Set<String>()
        for key in root.keys.sorted() {
            let data: Data?
            if let string = root[key] as? String {
                data = Data(string.utf8)
            } else {
                data = externalValue(key)
            }
            guard let data, let value = try? JSONSerialization.jsonObject(with: data) else { continue }
            collect(value, depth: 0) { item in
                if seen.insert(item.title + "\u{1}" + item.summary).inserted { results.append(item) }
            }
        }
        return results.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
    }

    private static func collect(_ value: Any, depth: Int, emit: (LegacySummary) -> Void) {
        guard depth < 6 else { return }
        if let array = value as? [Any] {
            for element in array { collect(element, depth: depth + 1, emit: emit) }
        } else if let object = value as? [String: Any] {
            if let item = summary(from: object) {
                emit(item)
            } else {
                for key in object.keys.sorted() {
                    if let nested = object[key] { collect(nested, depth: depth + 1, emit: emit) }
                }
            }
        }
    }

    private static func summary(from object: [String: Any]) -> LegacySummary? {
        // The summary may be a string, or an object nested under "summary" / "result".
        var body = object
        for key in ["result", "summary", "data"] {
            if let nested = object[key] as? [String: Any] {
                body = object.merging(nested) { _, new in new }
                break
            }
        }
        guard let text = summaryKeys.lazy.compactMap({ body[$0] as? String }).first,
              text.count >= 20 else { return nil }
        let hasContext = ["title", "url", "sourceUrl", "createdAt", "date", "timestamp", "goldenLine", "keyPoints"]
            .contains { body[$0] != nil }
        guard hasContext else { return nil }
        let title = (body["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? IngestedDocument.derivedTitle(from: text)
        let points = (body["keyPoints"] as? [String]) ?? (body["bullets"] as? [String]) ?? (body["points"] as? [String]) ?? []
        let score = ["worthScore", "worthyScore", "score"].lazy.compactMap { body[$0] as? NSNumber }.first?.doubleValue
        let urlString = (body["url"] as? String) ?? (body["sourceUrl"] as? String)
        return LegacySummary(
            title: title,
            summary: text,
            goldenLine: (body["goldenLine"] as? String) ?? "",
            keyPoints: points,
            worthScore: score.flatMap { $0 >= 0 && $0 <= 100 ? Int(($0 > 10 ? $0 / 10 : $0).rounded()) : nil },
            sourceURL: urlString.flatMap { $0.hasPrefix("http") ? URL(string: $0) : nil },
            createdAt: ["createdAt", "date", "timestamp"].lazy.compactMap { date(from: body[$0]) }.first
        )
    }

    private static func date(from value: Any?) -> Date? {
        if let number = value as? NSNumber {
            let raw = number.doubleValue
            guard raw > 0 else { return nil }
            return Date(timeIntervalSince1970: raw > 100_000_000_000 ? raw / 1000 : raw)
        }
        guard let string = value as? String else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: string)
    }
}
