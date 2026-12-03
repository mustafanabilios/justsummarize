import Foundation

/// Deterministic output for previews, UI tests, and Simulators without Apple Intelligence.
public struct MockEngine: SummarizationEngine {
    public var kind: EngineKind { .onDevice }
    private let delay: Duration

    public init(delay: Duration = .milliseconds(120)) {
        self.delay = delay
    }

    /// Set by UI tests and screenshot capture.
    public static var isTestRun: Bool { CommandLine.arguments.contains("-mockEngine") }

    public static let previewKey = "preview.sampleEngine"

    /// In a preview build with neither Apple Intelligence nor a server, the sample engine
    /// stands in so every screen can still be tried. It is labelled as not real AI.
    public static var isPreviewSample: Bool {
        guard AppConfig.isPreviewBuild else { return false }
        if let chosen = SharedContainer.defaults.object(forKey: previewKey) as? Bool { return chosen }
        return AppConfig.cloudBaseURL == nil && DeviceModel.status != .available
    }

    public static var isRequested: Bool { isTestRun || isPreviewSample }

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
        let sentences = request.document.text.split(whereSeparator: { ".!?؟\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 20 }
        let first = sentences.first ?? String(request.document.text.prefix(120))
        return SummaryResult(goldenLine: first + ".", worthScore: min(10, 4 + sentences.count % 6),
                             worthReason: isTestRun ? "Sample score from the test engine." : localized("Sample result: this preview isn’t using real AI."),
                             summary: sentences.prefix(3).joined(separator: ". ") + ".",
                             keyPoints: Array(sentences.dropFirst().prefix(4)), keyTerms: ["Sample"])
    }

    public func answer(question: String, source: String, history: [AskTurn], language: String) async throws -> AskAnswer {
        let passage = PassageRetriever.passages(from: source, question: question, tokenBudget: 120).first ?? ""
        return AskAnswer(answer: "Based on the source: " + String(passage.prefix(160)), quotes: [])
    }

    public func flashcards(from text: String, count: Int, language: String) async throws -> [FlashcardDraft] {
        (1...max(count, 1)).map { FlashcardDraft(question: "Sample question \($0)", answer: String(text.prefix(80))) }
    }
}
