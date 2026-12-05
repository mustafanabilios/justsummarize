import Foundation

/// Deterministic output for UI tests and screenshots only (the `-mockEngine` launch argument).
/// Customers can never reach it: iOS apps can't be launched with arguments outside Xcode.
public struct MockEngine: SummarizationEngine {
    public var kind: EngineKind { .onDevice }
    private let delay: Duration

    public init(delay: Duration = .milliseconds(120)) {
        self.delay = delay
    }

    /// Set by UI tests and screenshot capture.
    public static var isTestRun: Bool { CommandLine.arguments.contains("-mockEngine") }

    public static var isRequested: Bool { isTestRun }

    public func summarize(_ request: SummarizeRequest) -> AsyncThrowingStream<EngineEvent, any Error> {
        let delay = delay
        return engineStream { continuation in
            let result = Self.result(for: request)
            var partial = PartialSummary()
            partial.goldenLine = result.goldenLine
            continuation.yield(.partial(partial))
            try await Task.sleep(for: delay)
            partial.worthScore = result.worthScore
            partial.worthReason = result.worthReason
            continuation.yield(.partial(partial))
            try await Task.sleep(for: delay)
            partial.summary = result.summary
            continuation.yield(.partial(partial))
            for point in result.keyPoints {
                try await Task.sleep(for: delay)
                partial.keyPoints.append(point)
                continuation.yield(.partial(partial))
            }
            continuation.yield(.final(result))
        }
    }

    static func result(for request: SummarizeRequest) -> SummaryResult {
        if let language = SampleContent.sampleLanguage(of: request.document.text) {
            return SampleContent.result(languageCode: language)
        }
        let sentences = request.document.text.split(whereSeparator: { ".!?؟\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 20 }
        let first = sentences.first ?? String(request.document.text.prefix(120))
        return SummaryResult(goldenLine: first + ".", worthScore: min(10, 4 + sentences.count % 6),
                             worthReason: "A clear argument with practical steps.",
                             summary: sentences.prefix(3).joined(separator: ". ") + ".",
                             keyPoints: Array(sentences.dropFirst().prefix(4)), keyTerms: ["Sample"])
    }

    public func answer(question: String, source: String, history: [AskTurn], language: String) async throws -> AskAnswer {
        if let language = SampleContent.sampleLanguage(of: source) {
            try await Task.sleep(for: .milliseconds(900))
            return SampleContent.answer(languageCode: language)
        }
        let passage = PassageRetriever.passages(from: source, question: question, tokenBudget: 120).first ?? ""
        return AskAnswer(answer: "Based on the source: " + String(passage.prefix(160)), quotes: [])
    }

    public func flashcards(from text: String, count: Int, language: String) async throws -> [FlashcardDraft] {
        if let language = SampleContent.sampleLanguage(of: text) {
            return SampleContent.flashcards(languageCode: language)
        }
        return (1...max(count, 1)).map { FlashcardDraft(question: "Sample question \($0)", answer: String(text.prefix(80))) }
    }
}
