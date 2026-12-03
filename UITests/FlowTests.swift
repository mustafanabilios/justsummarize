import XCTest

/// The first-run path: onboarding, live demo, welcome gift, pasted text, summary.
final class FlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testFirstRunReachesASummary() {
        let app = XCUIApplication()
        app.launchArguments = ["-resetState", "-skipSplash", "-mockEngine", "-inMemoryStore", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        app.buttons["onboarding.try"].waitAndTap()
        // The demo summary appears without any sign-up.
        XCTAssertTrue(app.element("summary.goldenLine").waitForExistence(timeout: 30))
        app.buttons["onboarding.continue"].waitAndTap()
        app.buttons["onboarding.personalize.continue"].waitAndTap()
        app.buttons["onboarding.load.continue"].waitAndTap()
        app.buttons["onboarding.savings.continue"].waitAndTap()
        app.buttons["signin.skip"].waitAndTap()
        app.buttons["welcome.start"].waitAndTap()

        let input = app.element("home.input")
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("Regular sleep helps students remember what they study. Short naps can restore attention in the afternoon. Morning light keeps the body clock steady across the week.")
        app.buttons["home.summarize"].waitAndTap()

        XCTAssertTrue(app.element("summary.goldenLine").waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["summary.ask"].waitForExistence(timeout: 30))
        app.buttons["job.close"].waitAndTap()
        XCTAssertTrue(app.element("home.recent").waitForExistence(timeout: 10))
        // One summary, one credit of the ten.
        XCTAssertTrue(app.buttons["home.credits"].label.contains("9"))
    }

    @MainActor
    func testAPreviewBuildCanTryBuyingAPack() {
        let app = XCUIApplication()
        app.launchArguments = ["-resetState", "-skipSplash", "-skipOnboarding", "-mockEngine", "-inMemoryStore",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        app.buttons["home.credits"].waitAndTap()
        app.buttons["store.pack.50"].waitAndTap()
        app.buttons["store.buy"].waitAndTap()
        // The store closes by itself once the credits are in.
        XCTAssertTrue(app.buttons["store.buy"].waitForNonExistence(timeout: 15))
        XCTAssertTrue(app.buttons["home.credits"].label.contains("60"))
    }
}

extension XCUIApplication {
    /// Finds an element by identifier whatever accessibility type SwiftUI gave it.
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}

extension XCUIElement {
    @MainActor
    func waitAndTap(timeout: TimeInterval = 30, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForExistence(timeout: timeout), "Missing element: \(self)", file: file, line: line)
        tap()
    }
}
