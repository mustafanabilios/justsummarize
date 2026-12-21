import XCTest
@testable import CoreLogic

final class TriageTests: XCTestCase {
    func testFindsLinksInAMessyPile() {
        let text = """
        Read later:
        1. https://example.com/a, and https://www.example.com/a/ (same)
        - nytimes.com/2026/01/01/tech/story.html.
        (https://youtu.be/dQw4w9WgXcQ) “https://blog.dev/post?id=3”
        not links: Node.js, e.g. this, email me@site.com; but www.site.org is
        """
        let links = Triage.links(in: text).map(\.absoluteString)
        XCTAssertEqual(links, [
            "https://example.com/a",
            "https://nytimes.com/2026/01/01/tech/story.html",
            "https://youtu.be/dQw4w9WgXcQ",
            "https://blog.dev/post?id=3",
            "https://www.site.org",
        ])
    }

    func testCapsAtTwenty() {
        let text = (1...30).map { "https://site.com/\($0)" }.joined(separator: "\n")
        XCTAssertEqual(Triage.links(in: text).count, Triage.maxLinks)
    }

    func testPileNeedsTwoLinks() {
        XCTAssertFalse(Triage.isPile("https://a.com/x"))
        XCTAssertFalse(Triage.isPile("Some long article text without links."))
        XCTAssertTrue(Triage.isPile("https://a.com/x https://b.com/y"))
    }

    func testRankedByScoreThenOrder() {
        let items = [("a", 5), ("b", 9), ("c", -1), ("d", 9), ("e", 2)].map { ($0.0, $0.1 < 0 ? nil : Optional($0.1)) }
        XCTAssertEqual(Triage.ranked(items, score: { $0.1 }).map(\.0), ["b", "d", "a", "e", "c"])
    }

    func testRunnable() {
        XCTAssertEqual(Triage.runnable(count: 12, balance: 5, isUnlimited: false), 5)
        XCTAssertEqual(Triage.runnable(count: 12, balance: 0, isUnlimited: true), 12)
        XCTAssertEqual(Triage.runnable(count: 3, balance: 40, isUnlimited: false), 3)
    }
}
