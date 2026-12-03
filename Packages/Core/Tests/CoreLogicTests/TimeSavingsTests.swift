import XCTest
@testable import CoreLogic

final class TimeSavingsTests: XCTestCase {
    func testDefaultEstimate() {
        let savings = TimeSavings(itemsPerWeek: 10, minutesPerItem: 15)
        XCTAssertEqual(savings.currentMinutesPerWeek, 150)
        XCTAssertEqual(savings.minutesPerWeekWithSummaries, 55, accuracy: 0.001)
        XCTAssertEqual(savings.savedMinutesPerWeek, 95, accuracy: 0.001)
        XCTAssertEqual(savings.filmsPerMonth, 3)
        XCTAssertEqual(savings.studySessionsPerMonth, 8)
        XCTAssertEqual(savings.workdaysPerYear, 10)
    }

    func testInputsAreClampedAndNeverNegative() {
        let low = TimeSavings(itemsPerWeek: 0, minutesPerItem: 0)
        XCTAssertEqual(low.itemsPerWeek, 2)
        XCTAssertEqual(low.minutesPerItem, 5)
        XCTAssertGreaterThan(low.savedMinutesPerWeek, 0)
        let high = TimeSavings(itemsPerWeek: 500, minutesPerItem: 500)
        XCTAssertEqual(high.itemsPerWeek, 40)
        XCTAssertLessThan(high.savedFraction, 1)
    }

    func testReadingTime() {
        let text = Array(repeating: "word", count: 440).joined(separator: " ")
        XCTAssertEqual(ReadingTime.seconds(for: text, languageCode: "en"), 120, accuracy: 0.001)
        XCTAssertGreaterThan(ReadingTime.seconds(for: text, languageCode: "ar"), 120)
        XCTAssertEqual(ReadingTime.wordCount("今日は良い天気です"), 4)
    }

    func testRecordingsUseTheirDuration() {
        let result = SummaryResult(goldenLine: "one two", worthScore: 5, worthReason: "", summary: "three four", keyPoints: [])
        let audio = IngestedDocument(kind: .audio, title: "", text: "short", durationSeconds: 600)
        XCTAssertEqual(ReadingTime.savedSeconds(document: audio, result: result, languageCode: "en"), 600, accuracy: 2)
        let tiny = IngestedDocument(kind: .text, title: "", text: "one")
        XCTAssertEqual(ReadingTime.savedSeconds(document: tiny, result: result, languageCode: "en"), 0)
    }
}
