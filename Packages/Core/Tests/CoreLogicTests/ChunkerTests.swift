import XCTest
@testable import CoreLogic

final class ChunkerTests: XCTestCase {
    func testShortTextIsOneChunk() {
        XCTAssertEqual(Chunker(maxTokens: 500).chunks(for: "One.\n\nTwo."), ["One.\nTwo."])
        XCTAssertTrue(Chunker(maxTokens: 500).chunks(for: "  \n ").isEmpty)
    }

    func testLatinChunksStayWithinBudget() {
        let text = Array(repeating: "This is a sentence about reading well and remembering more.", count: 600).joined(separator: " ")
        let chunks = Chunker(maxTokens: 2200).chunks(for: text)
        XCTAssertGreaterThan(chunks.count, 1)
        for chunk in chunks { XCTAssertLessThanOrEqual(TokenEstimator.estimate(chunk), 2200) }
        XCTAssertEqual(chunks.joined(separator: " ").split(separator: " ").count, text.split(separator: " ").count)
    }

    func testArabicCostsMoreTokensPerCharacter() {
        let arabic = String(repeating: "ق", count: 1000)
        let latin = String(repeating: "q", count: 1000)
        XCTAssertGreaterThan(TokenEstimator.estimate(arabic), TokenEstimator.estimate(latin))
        let text = Array(repeating: "هذه جملة عن القراءة الجيدة والتذكر.", count: 400).joined(separator: " ")
        for chunk in Chunker(maxTokens: 300).chunks(for: text) { XCTAssertLessThanOrEqual(TokenEstimator.estimate(chunk), 300) }
    }

    func testGiantUnbrokenWordIsHardSplit() {
        let chunks = Chunker(maxTokens: 50).chunks(for: String(repeating: "x", count: 5000))
        XCTAssertGreaterThan(chunks.count, 10)
        XCTAssertEqual(chunks.joined().filter { $0 == "x" }.count, 5000)
    }

    func testContextBudget() {
        XCTAssertEqual(Chunker.chunkTokens(forContextSize: 4096), 2211)
        XCTAssertGreaterThan(Chunker.chunkTokens(forContextSize: 8192), 4000)
    }
}
