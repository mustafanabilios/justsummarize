import XCTest

/// Walks through the app at a calm pace while the simulator screen is recorded for the App Store
/// preview video. Invented demo data and the test engine only. Run by the screenshots workflow.
final class PreviewRecordingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    @MainActor
    func testPreviewWalkthrough() {
        let language = ProcessInfo.processInfo.environment["PREVIEW_LANGUAGE"] ?? "en"
        let arabic = language == "ar"
        let app = XCUIApplication()
        app.launchArguments = ["-resetState", "-skipSplash", "-mockEngine", "-inMemoryStore", "-seedDemoData", "-skipOnboarding",
                               "-AppleLanguages", "(\(language))", "-AppleLocale", arabic ? "ar_SA" : "en_US"]
        app.launch()
        XCTAssertTrue(app.element("home.recent").waitForExistence(timeout: 30))
        pause(2.5)

        // 1. Paste an article and summarize it.
        let input = app.element("home.input")
        input.tap()
        pause(0.6)
        input.typeText(arabic
            ? "معظمنا لا يعاني من مشكلة في القراءة، بل من مشكلة في الاختيار. فكل يوم يحمل من المقالات والتقارير ما لا يستطيع قارئ متأنٍّ أن ينهيه."
            : "Most of us do not have a reading problem. We have a selection problem. Every day brings more articles, reports and saved links than anyone could finish.")
        pause(1.2)
        app.buttons["home.summarize"].tap()
        XCTAssertTrue(app.element("summary.goldenLine").waitForExistence(timeout: 30))
        pause(4)

        // 2. The score, below the Golden Line.
        app.swipeUp(velocity: .slow)
        pause(3)
        app.swipeDown(velocity: .slow)
        pause(1.5)

        // 3. Ask a question.
        app.buttons["summary.ask"].tap()
        pause(1.5)
        app.buttons.matching(identifier: "ask.suggestion").firstMatch.tap()
        pause(5)
        app.swipeDown(velocity: .fast)
        pause(1.5)

        // 4. Flashcards.
        app.buttons[arabic ? "بطاقات المراجعة" : "Flashcards"].firstMatch.tap()
        pause(3)
        app.tap()
        pause(2.5)
        app.swipeDown(velocity: .fast)
        pause(1.5)

        // 5. The library and its search.
        if app.buttons["job.close"].exists { app.buttons["job.close"].tap() }
        pause(1.5)
        app.buttons["tab.history"].tap()
        pause(2.5)
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 5) {
            search.tap()
            pause(0.5)
            search.typeText(arabic ? "النوم" : "sleep")
            pause(3)
        }
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
