import XCTest
@testable import CoreLogic

final class BriefsTests: XCTestCase {
    private let labels = Brief.Labels(quick: "In short", timeline: "How it unfolded", latest: "Latest", traps: "Traps", sources: "Sources")
    private let brief = Brief(
        kind: .topic, title: "Tides", takeaway: "The Moon pulls the sea.",
        quick: [BriefLine(text: "Two a day", sources: [1])],
        sections: [BriefSection(title: "Causes", points: [BriefLine(text: "The Moon", sources: [1, 2])])],
        traps: [BriefLine(text: "Not the wind", sources: [2])],
        questions: [BriefQuestion(question: "Why two?", answer: "Two bulges.", sources: [1])],
        sources: [BriefSource(title: "Tide", url: "https://w", publisher: "Wikipedia"), BriefSource(title: "R", url: "https://r", publisher: "J 2020")])

    func testDecodesTheServersBrief() throws {
        let json = #"{"brief":{"kind":"story","isHealth":false,"title":"T","takeaway":"K","quick":[],"sections":[],"traps":[],"questions":[],"timeline":[{"date":"May 2014","text":"It began","sources":[1]}],"latest":[{"text":"Now","sources":[1],"date":"2026-12-29"}],"sources":[{"title":"A","url":"https://a","publisher":"P"}],"engine":"Cloudflare"}}"#
        let value = try JSONDecoder().decode(CloudBriefResponse.self, from: Data(json.utf8)).brief
        XCTAssertEqual(value.kind, .story)
        XCTAssertEqual(value.timeline.first?.date, "May 2014")
        XCTAssertEqual(value.latest.first?.date, "2026-12-29")
    }

    func testBecomesASummaryWithoutAScore() {
        let result = brief.summary(labels: labels)
        XCTAssertEqual(result.goldenLine, "The Moon pulls the sea.")
        XCTAssertEqual(result.worthScore, -1)
        XCTAssertNil(PartialSummary(result).worthScore)
        XCTAssertEqual(result.keyPoints, ["Two a day"])
        XCTAssertTrue(result.summary.hasPrefix("Causes\n• The Moon"))
        XCTAssertFalse(result.summary.contains("https://"))
        XCTAssertFalse(result.summary.contains("In short"))
    }

    func testPlainTextNamesItsSources() {
        let text = brief.plainText(labels: labels)
        XCTAssertTrue(text.contains("Why two?\nTwo bulges."))
        XCTAssertTrue(text.contains("• Wikipedia: Tide https://w"))
        XCTAssertTrue(brief.usesWikipedia)
    }

    func testSubjects() {
        XCTAssertEqual(BriefTopic.subject(from: "  acute \n gastroenteritis "), "acute gastroenteritis")
        XCTAssertEqual(BriefTopic.subject(from: "AI"), "AI")
        XCTAssertNil(BriefTopic.subject(from: "x"))
        XCTAssertNil(BriefTopic.subject(from: "2026"))
        XCTAssertNil(BriefTopic.subject(from: "https://a.com/x"))
        XCTAssertNil(BriefTopic.subject(from: String(repeating: "long ", count: 60)))
    }

    private let edition = NewsEdition(id: "n", field: .world, language: "en", title: "T", intro: "Intro here.",
                                      stories: [NewsStory(title: "A", text: String(repeating: "a", count: 100), sources: []),
                                                NewsStory(title: "B", text: String(repeating: "b", count: 300), sources: [])],
                                      close: "Bye.", studio: true)

    func testTimelineFindsTheStoryBeingRead() {
        let timeline = NewsTimeline(edition)
        XCTAssertEqual(timeline.segments.count, 4)
        XCTAssertEqual(timeline.segments.last?.end ?? 0, 1, accuracy: 0.0001)
        XCTAssertNil(timeline.story(at: 0))
        XCTAssertEqual(timeline.story(at: timeline.start(ofStory: 0)), 0)
        XCTAssertEqual(timeline.story(at: timeline.start(ofStory: 1)), 1)
        XCTAssertEqual(timeline.story(at: 0.9), 1)
        XCTAssertNil(timeline.story(at: 1))
    }

    func testRecordingParts() {
        var news = edition
        XCTAssertEqual(news.recordingParts, [0..<4])
        news.opening = 1
        XCTAssertEqual(news.recordingParts, [0..<2, 2..<4])
        news.intro = ""
        XCTAssertEqual(news.recordingParts, [0..<1, 1..<3])
        news.opening = 2
        XCTAssertEqual(news.recordingParts, [0..<3], "all the stories are in the opening")
    }

    func testDecodesTheEventsOfALiveBrief() throws {
        let decoder = JSONDecoder()
        let reading = try decoder.decode(BriefEvent.self, from: Data(#"{"reading":[{"title":"Tide","publisher":"Wikipedia"}]}"#.utf8))
        XCTAssertEqual(reading.reading?.first?.publisher, "Wikipedia")
        XCTAssertNil(reading.brief)
        XCTAssertEqual(try decoder.decode(BriefEvent.self, from: Data(#"{"error":"no_sources"}"#.utf8)).error, "no_sources")
    }

    func testBarsAreStableAndInRange() {
        let bars = NewsTimeline.bars(for: edition, count: 40)
        XCTAssertEqual(bars.count, 40)
        XCTAssertEqual(bars, NewsTimeline.bars(for: edition, count: 40))
        XCTAssertTrue(bars.allSatisfy { (0.25...1).contains($0) })
    }

    func testEditionDayStartsAtThree() {
        XCTAssertEqual(NewsEdition.day(Date(timeIntervalSince1970: 1_798_596_000)), "2026-12-29") // 02:00 UTC on the 30th
        XCTAssertEqual(NewsEdition.day(Date(timeIntervalSince1970: 1_798_600_200)), "2026-12-30") // 03:10
    }

    func testStoriesAreReadAsAStory() {
        var story = brief
        XCTAssertEqual(story.spoken, ["The Moon pulls the sea.", "Two a day"])
        story.kind = .story
        story.timeline = [BriefLine(text: "It began", sources: [1], date: "2014")]
        story.latest = [BriefLine(text: "Talks resume", sources: [1])]
        XCTAssertEqual(story.spoken, ["The Moon pulls the sea.", "2014: It began", "Talks resume"])
        XCTAssertEqual(NewsTimeline(texts: story.spoken).segments.count, 3)
    }

    func testNewsLanguage() {
        XCTAssertEqual(NewsEdition.language(for: "pt-PT"), "pt-BR")
        XCTAssertEqual(NewsEdition.language(for: "ar"), "ar")
        XCTAssertEqual(NewsEdition.language(for: "ja"), "en")
    }
}
