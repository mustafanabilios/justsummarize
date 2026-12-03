import Foundation

public struct SummarizeRequest: Sendable {
    public var document: IngestedDocument
    public var options: SummaryOptions
    /// Resolved output language (never "auto").
    public var language: String

    public init(document: IngestedDocument, options: SummaryOptions, language: String) {
        self.document = document
        self.options = options
        self.language = language
    }
}

public enum EngineEvent: Sendable {
    case progress(Double)
    case partial(PartialSummary)
    case final(SummaryResult)
}

public protocol SummarizationEngine: Sendable {
    var kind: EngineKind { get }
    func summarize(_ request: SummarizeRequest) -> AsyncThrowingStream<EngineEvent, any Error>
    func answer(question: String, source: String, history: [AskTurn], language: String) async throws -> AskAnswer
    func flashcards(from text: String, count: Int, language: String) async throws -> [FlashcardDraft]
}

func engineStream(
    _ work: @escaping @Sendable (AsyncThrowingStream<EngineEvent, any Error>.Continuation) async throws -> Void
) -> AsyncThrowingStream<EngineEvent, any Error> {
    AsyncThrowingStream { continuation in
        let task = Task {
            do {
                try await work(continuation)
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
    }
}
