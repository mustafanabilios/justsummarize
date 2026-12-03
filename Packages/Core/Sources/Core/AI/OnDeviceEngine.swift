import Foundation
import FoundationModels

// Property order matters: fields stream in the order they are declared.
@Generable
struct GeneratedSummary {
    @Guide(description: "The single most important idea of the source, as exactly one sentence")
    var goldenLine: String
    @Guide(description: "Is it worth reading or watching in full? 0 means skip, 10 means essential", .range(0...10))
    var worthScore: Int
    @Guide(description: "One short line explaining the score")
    var worthReason: String
    @Guide(description: "The summary, written in the requested mode and length")
    var summary: String
    @Guide(description: "Key points, one sentence each", .count(3...7))
    var keyPoints: [String]
    @Guide(description: "Important names or terms", .maximumCount(6))
    var keyTerms: [String]
}

@Generable
struct GeneratedAnswer {
    @Guide(description: "The answer, based only on the passages")
    var answer: String
    @Guide(description: "Short quotes copied exactly from the passages", .maximumCount(3))
    var quotes: [String]
}

@Generable
struct GeneratedCard {
    @Guide(description: "A question that tests one idea")
    var question: String
    @Guide(description: "A short answer taken from the source")
    var answer: String
}

@Generable
struct GeneratedDeck {
    @Guide(description: "The flashcards", .maximumCount(15))
    var cards: [GeneratedCard]
}

public enum DeviceModel {
    public static var status: OnDeviceStatus {
        switch SystemLanguageModel.default.availability {
        case .available: .available
        case .unavailable(.deviceNotEligible): .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled): .appleIntelligenceNotEnabled
        case .unavailable: .modelNotReady
        }
    }

    public static func supports(languageCode: String) -> Bool {
        SystemLanguageModel.default.supportsLocale(Locale(identifier: languageCode))
    }

    static var contextSize: Int {
        if #available(iOS 26.4, *) { return SystemLanguageModel.default.contextSize }
        return 4096
    }

    /// Loads model resources ahead of the first request. Call when an input screen appears.
    public static func prewarm() {
        guard status == .available else { return }
        LanguageModelSession().prewarm()
    }
}

public struct OnDeviceEngine: SummarizationEngine {
    public var kind: EngineKind { .onDevice }

    public init() {}

    public func summarize(_ request: SummarizeRequest) -> AsyncThrowingStream<EngineEvent, any Error> {
        engineStream { continuation in
            let options = request.options
            let language = request.language
            let title = request.document.title
            let instructions = Prompts.summaryInstructions(options: options, language: language)
            let summarizer = MapReduceSummarizer(chunkTokens: Chunker.chunkTokens(forContextSize: DeviceModel.contextSize))

            let result = try await summarizer.run(
                request.document.text,
                single: { text in
                    try await Self.generate(instructions: instructions,
                                            prompt: Prompts.summaryPrompt(title: title, text: text),
                                            continuation: continuation)
                },
                map: { chunk, running, index, total in
                    let session = LanguageModelSession(instructions: Prompts.chunkInstructions(mode: options.mode, language: language))
                    let response = try await session.respond(
                        to: Prompts.chunkPrompt(chunk: chunk, runningNotes: running, index: index, total: total),
                        options: GenerationOptions(temperature: 0.2, maximumResponseTokens: 320))
                    return response.content
                },
                reduce: { notes in
                    try await Self.generate(instructions: instructions,
                                            prompt: Prompts.reducePrompt(title: title, notes: notes),
                                            continuation: continuation)
                },
                classify: { Self.classify($0) },
                progress: { continuation.yield(.progress($0)) }
            )
            continuation.yield(.final(Self.finish(result, mode: options.mode)))
        }
    }

    static func finish(_ result: SummaryResult, mode: SummaryMode) -> SummaryResult {
        var clean = result.sanitized()
        if mode == .guidelines, !clean.summary.contains(Prompts.guidelinesFooter) {
            clean.summary += "\n\n" + localized(Prompts.guidelinesFooter)
        }
        return clean
    }

    static func classify(_ error: any Error) -> GenerationFailureKind {
        GenerationFailureKind.classify(String(describing: error))
    }

    private static func generate(instructions: String, prompt: String,
                                 continuation: AsyncThrowingStream<EngineEvent, any Error>.Continuation) async throws -> SummaryResult {
        let session = LanguageModelSession(instructions: instructions)
        let stream = session.streamResponse(to: prompt, generating: GeneratedSummary.self,
                                            options: GenerationOptions(temperature: 0.3))
        var latest = PartialSummary()
        for try await snapshot in stream {
            let content = snapshot.content
            latest = PartialSummary(goldenLine: content.goldenLine, worthScore: content.worthScore,
                                    worthReason: content.worthReason, summary: content.summary,
                                    keyPoints: content.keyPoints ?? [], keyTerms: content.keyTerms ?? [])
            continuation.yield(.partial(latest))
        }
        guard let golden = latest.goldenLine, let score = latest.worthScore, let summary = latest.summary else {
            throw AppError.generationFailed
        }
        return SummaryResult(goldenLine: golden, worthScore: score, worthReason: latest.worthReason ?? "",
                             summary: summary, keyPoints: latest.keyPoints, keyTerms: latest.keyTerms)
    }

    public func answer(question: String, source: String, history: [AskTurn], language: String) async throws -> AskAnswer {
        var budget = 1500
        while true {
            let passages = PassageRetriever.passages(from: source, question: question, tokenBudget: budget)
            do {
                let session = LanguageModelSession(instructions: Prompts.askInstructions(language: language))
                let response = try await session.respond(
                    to: Prompts.askPrompt(passages: passages, history: history, question: question),
                    generating: GeneratedAnswer.self)
                return AskAnswer(answer: response.content.answer,
                                 quotes: QuoteVerifier.verified(response.content.quotes, in: source))
            } catch {
                if Self.classify(error) == .contextExceeded, budget > 400 {
                    budget /= 2
                    continue
                }
                throw Self.classify(error).appError
            }
        }
    }

    public func flashcards(from text: String, count: Int, language: String) async throws -> [FlashcardDraft] {
        var input = Chunker(maxTokens: 1800).chunks(for: text).first ?? text
        var retried = false
        while true {
            do {
                let session = LanguageModelSession(instructions: Prompts.flashcardInstructions(count: count, language: language))
                let response = try await session.respond(to: Prompts.flashcardPrompt(text: input), generating: GeneratedDeck.self)
                return response.content.cards.prefix(count).map { FlashcardDraft(question: $0.question, answer: $0.answer) }
            } catch {
                guard !retried else { throw Self.classify(error).appError }
                retried = true
                input = String(input.prefix(input.count / 2))
            }
        }
    }
}
