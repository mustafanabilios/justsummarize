import XCTest
@testable import CoreLogic

private struct FakeError: Error, CustomStringConvertible { let description: String }

private actor Counter {
    private(set) var value = 0
    func next() -> Int { value += 1; return value }
}

final class MapReduceTests: XCTestCase {
    private let result = SummaryResult(goldenLine: "g", worthScore: 5, worthReason: "r", summary: "s", keyPoints: ["a"])
    private let classify: MapReduceSummarizer.Classify = { GenerationFailureKind.classify(String(describing: $0)) }
    private let longText = Array(repeating: "A reasonably long sentence about the topic at hand.", count: 800).joined(separator: "\n")

    func testShortTextUsesSinglePass() async throws {
        let result = self.result
        let output = try await MapReduceSummarizer(chunkTokens: 2200).run(
            "short text", single: { _ in result }, map: { _, _, _, _ in XCTFail("no map"); return "" },
            reduce: { _ in XCTFail("no reduce"); return result }, classify: classify)
        XCTAssertEqual(output, result)
    }

    func testContextOverflowShrinksChunksInsteadOfFailing() async throws {
        let result = self.result
        let output = try await MapReduceSummarizer(chunkTokens: 2200).run(
            longText, single: { _ in result },
            map: { chunk, _, _, _ in
                if TokenEstimator.estimate(chunk) > 1200 { throw FakeError(description: "exceededContextWindowSize(ctx)") }
                return "note"
            },
            reduce: { _ in result }, classify: classify)
        XCTAssertEqual(output, result)
    }

    func testPersistentOverflowThrowsTypedError() async {
        let result = self.result
        do {
            _ = try await MapReduceSummarizer(chunkTokens: 2200).run(
                longText, single: { _ in result }, map: { _, _, _, _ in throw FakeError(description: "contextSizeExceeded") },
                reduce: { _ in result }, classify: classify)
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? AppError, .sourceTooLarge)
        }
    }

    func testOtherFailureIsRetriedExactlyOnce() async {
        let result = self.result
        let counter = Counter()
        do {
            _ = try await MapReduceSummarizer(chunkTokens: 2200).run(
                "short", single: { _ in _ = await counter.next(); throw FakeError(description: "decodingFailure") },
                map: { _, _, _, _ in "" }, reduce: { _ in result }, classify: classify)
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? AppError, .generationFailed)
        }
        let attempts = await counter.value
        XCTAssertEqual(attempts, 2)
    }

    func testGuardrailIsNotRetried() async {
        let result = self.result
        let counter = Counter()
        do {
            _ = try await MapReduceSummarizer(chunkTokens: 2200).run(
                "short", single: { _ in _ = await counter.next(); throw FakeError(description: "guardrailViolation") },
                map: { _, _, _, _ in "" }, reduce: { _ in result }, classify: classify)
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? AppError, .guardrail)
        }
        let attempts = await counter.value
        XCTAssertEqual(attempts, 1)
    }
}
