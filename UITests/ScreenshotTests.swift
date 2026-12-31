import XCTest

/// Captures the six App Store screens with invented demo data, in English and Arabic.
/// Run on a 6.9-inch iPhone simulator, then export with `tools/export_screenshots.sh`.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        // Keep going: one slow query should not cost the rest of the screens.
        continueAfterFailure = true
    }

    @MainActor
    func testEnglishScreenshots() {
        capture(language: "en", locale: "en_US")
    }

    @MainActor
    func testArabicScreenshots() {
        capture(language: "ar", locale: "ar_SA")
    }

    @MainActor
    func testSpanishScreenshots() {
        capture(language: "es", locale: "es_ES")
    }

    @MainActor
    func testFrenchScreenshots() {
        capture(language: "fr", locale: "fr_FR")
    }

    @MainActor
    func testGermanScreenshots() {
        capture(language: "de", locale: "de_DE")
    }

    @MainActor
    func testPortugueseScreenshots() {
        capture(language: "pt-BR", locale: "pt_BR")
    }

    @MainActor
    private func capture(language: String, locale: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-resetState", "-skipSplash", "-noPreview", "-mockEngine", "-inMemoryStore", "-seedDemoData", "-skipOnboarding", "-forcePro", "-demoTriage",
                               "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()

        XCTAssertTrue(app.element("home.recent").waitForExistence(timeout: 30))
        snap(app, "\(language)-2-sources")

        app.element("home.recent").tap()
        // The summary screen settles its entrance first; give the query time and move on regardless.
        _ = app.buttons["summary.ask"].waitForExistence(timeout: 20)
        snap(app, "\(language)-1-golden-line")

        app.swipeUp(velocity: .slow)
        snap(app, "\(language)-3-score")

        app.buttons["summary.ask"].waitAndTap()
        app.buttons.matching(identifier: "ask.suggestion").firstMatch.waitAndTap()
        // The suggestions disappear once the answer is saved.
        XCTAssertTrue(app.buttons.matching(identifier: "ask.suggestion").firstMatch.waitForNonExistence(timeout: 15))
        snap(app, "\(language)-4-ask")

        app.terminate()
        app.launch()
        app.buttons["tab.you"].waitAndTap()
        app.swipeUp(velocity: .slow)
        snap(app, "\(language)-5-privacy")

        app.buttons["tab.history"].waitAndTap()
        snap(app, "\(language)-6-languages")

        app.buttons["tab.home"].waitAndTap()
        app.element("home.triage").waitAndTap()
        XCTAssertTrue(app.element("triage.result").waitForExistence(timeout: 15))
        snap(app, "\(language)-7-triage")

        // Briefs: the page, then one brief in full.
        app.terminate()
        app.launch()
        app.buttons["tab.briefs"].waitAndTap()
        XCTAssertTrue(app.element("news.title").waitForExistence(timeout: 15))
        snap(app, "\(language)-9-briefs")
        let topic = app.element("briefs.topic")
        topic.waitAndTap()
        topic.typeText("Photosynthesis")
        app.buttons["briefs.send"].waitAndTap()
        // The page opens on the first lines; its buttons come with the finished brief.
        XCTAssertTrue(app.element("brief.title").waitForExistence(timeout: 20))
        XCTAssertTrue(app.element("brief.listen").waitForExistence(timeout: 20))
        snap(app, "\(language)-10-brief-quick")
        app.buttons["brief.depth.full"].waitAndTap()
        // Just far enough for the sections to start under the bar.
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        middle.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                     withVelocity: .slow, thenHoldForDuration: 0.3)
        snap(app, "\(language)-11-brief-exam")

        app.element("brief.sources").tapIfThere()
        snap(app, "\(language)-16-sources")

        // A story, from its beginning to its newest event, and the bulletin to read.
        app.terminate()
        app.launch()
        app.buttons["tab.briefs"].waitAndTap()
        app.element("news.read").waitAndTap()
        snap(app, "\(language)-17-transcript")
        app.terminate()
        app.launch()
        app.buttons["tab.briefs"].waitAndTap()
        let story = app.element("briefs.topic")
        story.waitAndTap()
        story.typeText("Moon")
        app.buttons["briefs.send"].waitAndTap()
        XCTAssertTrue(app.element("brief.listen").waitForExistence(timeout: 30))
        app.buttons["brief.depth.full"].waitAndTap()
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        low.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36)),
                  withVelocity: .slow, thenHoldForDuration: 0.3)
        snap(app, "\(language)-15-story")

        // What's New, as someone updating from the last version sees it.
        app.terminate()
        app.launchArguments += ["-showWhatsNew", "-showTour"]
        app.launch()
        XCTAssertTrue(app.buttons["whatsnew.continue"].waitForExistence(timeout: 15))
        snap(app, "\(language)-8-whatsnew")
        app.buttons["whatsnew.continue"].tap()

        // The tour follows, one short scene a page.
        for page in 12...14 {
            let next = app.buttons["tour.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 20))
            _ = app.element("screenshot.settle").waitForExistence(timeout: 7)
            snap(app, "\(language)-\(page)-tour")
            next.tap()
        }
        XCTAssertTrue(app.element("briefs.topic").waitForExistence(timeout: 15), "The tour ends on the Briefs page")
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        // Let the entrance springs settle.
        _ = app.element("screenshot.settle").waitForExistence(timeout: 1.5)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// For a detail that isn't worth failing a whole capture for.
    @MainActor
    func tapIfThere() {
        if waitForExistence(timeout: 5), isHittable { tap() }
    }
}
