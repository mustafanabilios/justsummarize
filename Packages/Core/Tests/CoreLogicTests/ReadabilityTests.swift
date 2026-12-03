import Foundation
import XCTest
@testable import CoreLogic

final class ReadabilityTests: XCTestCase {
    private func fixture(_ name: String) throws -> String {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "html", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    func testNewsArticleKeepsBodyAndDropsChrome() throws {
        let article = Readability.extract(html: try fixture("news"))
        XCTAssertEqual(article.title, "City opens new library & study hall")
        XCTAssertTrue(article.text.contains("240 seats"))
        XCTAssertTrue(article.text.contains("$12 million"))
        for junk in ["Sports", "Share this", "ten cats", "First!", "Copyright footer", "not text", "color:red"] {
            XCTAssertFalse(article.text.contains(junk), junk)
        }
    }

    func testBlogWithoutSemanticTagsFindsDensestBlock() throws {
        let article = Readability.extract(html: try fixture("blog"))
        XCTAssertEqual(article.title, "Sleep and memory — a blog")
        XCTAssertTrue(article.text.hasPrefix("Sleep is when"))
        XCTAssertTrue(article.text.contains("Caffeine"))
        XCTAssertFalse(article.text.contains("list of links"))
        XCTAssertFalse(article.text.contains("About this site"))
    }

    func testArabicPage() throws {
        let article = Readability.extract(html: try fixture("arabic"))
        XCTAssertEqual(article.title, "مكتبة جديدة")
        XCTAssertTrue(article.text.contains("صندوق التعليم"))
        XCTAssertTrue(article.text.contains("• التسجيل مجاني للسكان."))
        XCTAssertFalse(article.text.contains("الرياضة"))
        XCTAssertFalse(article.text.contains("جميع الحقوق"))
    }

    func testMalformedInputNeverCrashes() {
        for html in ["", "<", "<p", "<<<>>>", "</div></div>", "<a href='x>unterminated", String(repeating: "<div>", count: 5000),
                     "&#999999999; &unknown; &", "<!-- never closed", "<script>"] {
            _ = Readability.extract(html: html)
        }
    }
}
