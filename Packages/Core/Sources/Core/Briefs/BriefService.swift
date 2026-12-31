import CoreLogic
import Foundation

/// Asks our server for briefs and news. Only a subject's name or a field is ever sent.
public struct BriefService: Sendable {
    private let client: CloudClient
    private let identity: CloudIdentity

    @MainActor
    public init(settings: AppSettings) throws {
        guard let url = AppConfig.cloudBaseURL else { throw AppError.cloudNotConfigured }
        // Writing takes up to a minute or two on a busy day.
        client = CloudClient(baseURL: url, timeout: 200)
        identity = settings.identity
    }

    /// The brief, with what is known of it so far while it is written.
    public func brief(topic: String, kind: BriefKind, language: String,
                      progress: @escaping @Sendable @MainActor (BriefEvent) -> Void) async throws -> Brief {
        let request = CloudBriefRequest(topic: topic, kind: kind, language: language,
                                        installId: identity.installId, appUserId: identity.appUserId)
        do {
            return try await live(request, progress: progress)
        } catch AppError.network {
            // iOS cuts the connection when the app is left. The server goes on writing, so asking
            // again usually finds the brief ready.
            return try await live(request, progress: progress)
        }
    }

    private func live(_ request: CloudBriefRequest, progress: @escaping @Sendable @MainActor (BriefEvent) -> Void) async throws -> Brief {
        let finished = Finished()
        try await client.lines("v1/brief/live", body: request, as: BriefEvent.self) { event in
            if let code = event.error { throw CloudErrorMapper.map(status: 502, code: code) }
            var event = event
            event.brief?.language = request.language
            if event.done == true { await finished.set(event.brief) } else { await progress(event) }
        }
        // A connection that closes before the end is a broken one.
        guard let brief = await finished.brief else { throw AppError.network }
        return brief
    }

    private actor Finished {
        var brief: Brief?
        func set(_ value: Brief?) { brief = value }
    }

    public func edition(field: NewsField, language: String, country: String) async throws -> NewsEdition {
        let response: CloudNewsResponse = try await client.get("v1/news", query: query(field, language, country))
        return response.edition
    }

    /// The newsreader's recording, as MP3.
    /// - Parameter part: 1 for the opening, 2 for what follows it.
    public func recording(field: NewsField, language: String, country: String, part: Int) async throws -> Data {
        try await client.data("v1/news/audio", query: query(field, language, country) + [URLQueryItem(name: "part", value: String(part))])
    }

    private func query(_ field: NewsField, _ language: String, _ country: String) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "field", value: field.rawValue), URLQueryItem(name: "lang", value: language)]
        if field == .country {
            items.append(URLQueryItem(name: "country", value: country))
            items.append(URLQueryItem(name: "installId", value: identity.installId))
        }
        return items
    }
}

/// The full briefs behind summaries of kind `.topic`: sources, dates and questions, one file each.
public enum BriefArchive {
    private static var folder: URL {
        let base = URL.applicationSupportDirectory.appending(path: "Briefs", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    private static func file(_ id: UUID) -> URL { folder.appending(path: "\(id.uuidString).json") }

    public static func save(_ brief: Brief, for id: UUID) {
        guard let data = try? JSONEncoder().encode(brief) else { return }
        try? data.write(to: file(id), options: .atomic)
    }

    public static func brief(for id: UUID) -> Brief? {
        (try? Data(contentsOf: file(id))).flatMap { try? JSONDecoder().decode(Brief.self, from: $0) }
    }

    public static func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: file(id))
    }
}

extension Brief.Labels {
    /// Headings in the app's language.
    public static var current: Brief.Labels {
        Brief.Labels(quick: localized("In short"), timeline: localized("How it unfolded"), latest: localized("Latest"),
                     traps: localized("Easy to get wrong"), sources: localized("Sources"))
    }
}
