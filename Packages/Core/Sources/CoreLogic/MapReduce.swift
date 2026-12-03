import Foundation

/// Summarizes text of any length with a small context window, shrinking chunks when the
/// model reports that the window was exceeded.
public struct MapReduceSummarizer: Sendable {
    public typealias Single = @Sendable (_ text: String) async throws -> SummaryResult
    public typealias Map = @Sendable (_ chunk: String, _ runningNotes: String, _ index: Int, _ total: Int) async throws -> String
    public typealias Reduce = @Sendable (_ notes: String) async throws -> SummaryResult
    public typealias Classify = @Sendable (any Error) -> GenerationFailureKind
    public typealias Progress = @Sendable (Double) -> Void

    public var chunkTokens: Int
    public var minimumChunkTokens: Int

    public init(chunkTokens: Int, minimumChunkTokens: Int = 300) {
        self.chunkTokens = chunkTokens
        self.minimumChunkTokens = minimumChunkTokens
    }

    public func run(_ text: String, single: Single, map: Map, reduce: Reduce,
                    classify: Classify, progress: Progress = { _ in }) async throws -> SummaryResult {
        var budget = chunkTokens
        var retriedOtherFailure = false
        while true {
            do {
                return try await attempt(text, budget: budget, single: single, map: map, reduce: reduce, progress: progress)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                let kind = classify(error)
                switch kind {
                case .contextExceeded:
                    let next = budget / 2
                    guard next >= minimumChunkTokens else { throw AppError.sourceTooLarge }
                    budget = next
                case .other, .rateLimited:
                    guard !retriedOtherFailure else { throw kind.appError }
                    retriedOtherFailure = true
                    budget = max(minimumChunkTokens, budget * 3 / 4)
                case .guardrail, .unsupportedLanguage, .assetsUnavailable:
                    throw kind.appError
                }
            }
        }
    }

    private func attempt(_ text: String, budget: Int, single: Single, map: Map, reduce: Reduce,
                         progress: Progress) async throws -> SummaryResult {
        if TokenEstimator.estimate(text) <= budget {
            return try await single(text)
        }
        var notes = try await condense(text, budget: budget, map: map, progress: progress)
        // Very long sources can produce notes that are themselves too long.
        var rounds = 0
        while TokenEstimator.estimate(notes) > budget, rounds < 3 {
            notes = try await condense(notes, budget: budget, map: map, progress: { _ in })
            rounds += 1
        }
        if TokenEstimator.estimate(notes) > budget {
            notes = Chunker(maxTokens: budget).chunks(for: notes).first ?? notes
        }
        progress(0.85)
        return try await reduce(notes)
    }

    private func condense(_ text: String, budget: Int, map: Map, progress: Progress) async throws -> String {
        let chunks = Chunker(maxTokens: budget).chunks(for: text)
        var notes: [String] = []
        var running = ""
        for (index, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            let note = try await map(chunk, running, index, chunks.count)
            notes.append(note)
            running = String(note.prefix(400))
            progress(0.8 * Double(index + 1) / Double(chunks.count))
        }
        return notes.joined(separator: "\n")
    }
}
