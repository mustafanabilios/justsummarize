import Foundation

/// Talks to the Cloudflare Worker in `backend/`. No API secret ever ships in the app.
public struct CloudClient: Sendable {
    public let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL, timeout: TimeInterval = 60) {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration)
    }

    public func post<Body: Encodable & Sendable, Response: Decodable & Sendable>(_ path: String, body: Body) async throws -> Response {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await send(request)
    }

    public func get<Response: Decodable & Sendable>(_ path: String, query: [URLQueryItem] = []) async throws -> Response {
        var url = baseURL.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        return try await send(URLRequest(url: url))
    }

    /// An answer that comes line by line, one JSON value each, as the server writes it.
    public func lines<Body: Encodable & Sendable, Line: Decodable & Sendable>(_ path: String, body: Body, as type: Line.Type,
                                                                             each: @Sendable (Line) async throws -> Void) async throws {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        do {
            let (bytes, response) = try await session.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let decoder = JSONDecoder()
            guard (200..<300).contains(status) else {
                var text = ""
                for try await line in bytes.lines { text += line }
                throw CloudErrorMapper.map(status: status, code: (try? decoder.decode(CloudErrorBody.self, from: Data(text.utf8)))?.error)
            }
            for try await line in bytes.lines where !line.isEmpty {
                guard let value = try? decoder.decode(Line.self, from: Data(line.utf8)) else { throw AppError.serverUnavailable }
                try await each(value)
            }
        } catch let error as URLError {
            throw try Self.translated(error)
        }
    }

    private static func translated(_ error: URLError) throws -> AppError {
        switch error.code {
        case .cancelled: throw CancellationError()
        case .notConnectedToInternet, .dataNotAllowed: .offline
        default: .network
        }
    }

    /// The body as it comes, for audio.
    public func data(_ path: String, query: [URLQueryItem]) async throws -> Data {
        try await load(URLRequest(url: baseURL.appending(path: path).appending(queryItems: query)))
    }

    private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data = try await load(request)
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw AppError.serverUnavailable
        }
    }

    private func load(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw try Self.translated(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let code = (try? JSONDecoder().decode(CloudErrorBody.self, from: data))?.error
            throw CloudErrorMapper.map(status: status, code: code)
        }
        return data
    }
}

public struct CloudEngine: SummarizationEngine {
    public var kind: EngineKind { .cloud }
    private let client: CloudClient
    private let identity: CloudIdentity

    public init(baseURL: URL, identity: CloudIdentity) {
        client = CloudClient(baseURL: baseURL)
        self.identity = identity
    }

    public func summarize(_ request: SummarizeRequest) -> AsyncThrowingStream<EngineEvent, any Error> {
        let client = client
        let identity = identity
        return engineStream { continuation in
            let jobID = UUID().uuidString
            let parts = try CloudLimits.parts(of: request.document.text)
            func body(stage: CloudStage, text: String, part: Int? = nil) -> CloudSummarizeRequest {
                CloudSummarizeRequest(jobId: jobID, stage: stage, title: String(request.document.title.prefix(300)), text: text,
                                      mode: request.options.mode, length: request.options.length, language: request.language,
                                      part: part, totalParts: parts.count > 1 ? parts.count : nil,
                                      installId: identity.installId, appUserId: identity.appUserId)
            }
            let final: CloudSummarizeResponse
            if parts.count == 1 {
                continuation.yield(.progress(0.4))
                final = try await client.post("v1/summarize", body: body(stage: .full, text: parts[0]))
            } else {
                var notes: [String] = []
                for (index, part) in parts.enumerated() {
                    try Task.checkCancellation()
                    let response: CloudSummarizeResponse = try await client.post("v1/summarize", body: body(stage: .part, text: part, part: index))
                    notes.append(response.notes ?? "")
                    continuation.yield(.progress(0.8 * Double(index + 1) / Double(parts.count)))
                }
                let joined = String(notes.joined(separator: "\n").prefix(CloudLimits.maximumCharacters))
                final = try await client.post("v1/summarize", body: body(stage: .reduce, text: joined))
            }
            guard let result = final.result else { throw AppError.serverUnavailable }
            continuation.yield(.final(result.sanitized()))
        }
    }

    public func answer(question: String, source: String, history: [AskTurn], language: String) async throws -> AskAnswer {
        let passages = PassageRetriever.passages(from: source, question: question, tokenBudget: 6000, passageTokens: 300)
        let body = CloudAskRequest(question: String(question.prefix(1000)), passages: passages, history: Array(history.suffix(6)),
                                   language: language, installId: identity.installId, appUserId: identity.appUserId)
        let response: AskAnswer = try await client.post("v1/ask", body: body)
        return AskAnswer(answer: response.answer, quotes: QuoteVerifier.verified(response.quotes, in: source))
    }

    public func flashcards(from text: String, count: Int, language: String) async throws -> [FlashcardDraft] {
        let body = CloudFlashcardsRequest(text: String(text.prefix(20_000)), count: count, language: language,
                                          installId: identity.installId, appUserId: identity.appUserId)
        let response: CloudFlashcardsResponse = try await client.post("v1/flashcards", body: body)
        return response.cards
    }
}
