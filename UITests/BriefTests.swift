import XCTest

/// A brief must open every time it is finished, not only the first.
final class BriefTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testBriefOpensPortuguese() { openRepeatedly(language: "pt-BR", locale: "pt_BR") }

    @MainActor
    func testBriefOpensSpanish() { openRepeatedly(language: "es", locale: "es_ES") }

    @MainActor
    private func openRepeatedly(language: String, locale: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-resetState", "-skipSplash", "-noPreview", "-mockEngine", "-inMemoryStore", "-seedDemoData",
                               "-skipOnboarding", "-forcePro", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        app.buttons["tab.briefs"].waitAndTap()
        for round in 1...5 {
            let topic = app.element("briefs.topic")
            topic.waitAndTap()
            topic.typeText("Photosynthesis")
            app.buttons["briefs.send"].waitAndTap()
            continueAfterFailure = true
            guard app.element("brief.title").waitForExistence(timeout: 45) else {
                XCTFail("Brief \(round) did not open")
                // Leaves the frozen app running long enough to be sampled.
                Thread.sleep(forTimeInterval: 150)
                return
            }
            continueAfterFailure = false
            app.navigationBars.buttons.firstMatch.waitAndTap()
        }
    }
}
