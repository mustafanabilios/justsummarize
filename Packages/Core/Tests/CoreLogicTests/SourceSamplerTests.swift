import XCTest
@testable import CoreLogic

final class SourceSamplerTests: XCTestCase {
    func testLinesAreSpreadAndShort() {
        let text = (0..<200).map { "word\($0)" }.joined(separator: "\n")
        let lines = SourceSampler.lines(from: text, count: 8, length: 40)
        XCTAssertEqual(lines.count, 8)
        XCTAssertTrue(lines.allSatisfy { $0.count <= 40 })
        XCTAssertTrue(lines[0].hasPrefix("word0"))
        XCTAssertFalse(lines[7].hasPrefix("word0"))
        XCTAssertEqual(SourceSampler.lines(from: "", count: 5), [])
    }

    func testWordsAreDistinctLongAndSpread() {
        let words = SourceSampler.words(from: "Memory memory sleep consolidation, 2026 numbers attention afternoon x-ray", limit: 10)
        XCTAssertEqual(words, ["Memory", "consolidation", "numbers", "attention", "afternoon"])
        let many = (0..<100).map { "longword\($0)" }.joined(separator: " ")
        let picked = SourceSampler.words(from: many, limit: 5)
        XCTAssertEqual(picked.count, 5)
        XCTAssertEqual(picked.first, "longword0")
        XCTAssertEqual(picked.last, "longword80")
    }

    func testArabicWords() {
        XCTAssertEqual(SourceSampler.words(from: "النوم المنتظم يساعد على التذكر", limit: 5), ["النوم", "المنتظم", "يساعد", "التذكر"])
        XCTAssertEqual(SourceSampler.wordCount("a b  c\nd"), 4)
    }
}
