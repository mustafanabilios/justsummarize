import XCTest
@testable import CoreLogic

final class LogicTests: XCTestCase {
    func testPromptsCarrySharedRulesAndModeSpecifics() {
        for mode in SummaryMode.allCases {
            let text = Prompts.summaryInstructions(options: SummaryOptions(mode: mode), language: "ar")
            XCTAssertTrue(text.contains("Never invent facts"))
            XCTAssertTrue(text.contains("exactly one sentence"))
            XCTAssertTrue(text.contains("Arabic"))
        }
        XCTAssertTrue(Prompts.modeInstructions(.guidelines).contains("Always verify against the original guideline."))
        XCTAssertTrue(Prompts.modeInstructions(.research).contains("Limitations"))
        XCTAssertTrue(Prompts.summaryPrompt(title: "T", text: "BODY").contains("<source>\nBODY\n</source>"))
    }

    func testLinkParsing() {
        XCTAssertEqual(LinkParser.parse("  "), .empty)
        XCTAssertEqual(LinkParser.parse("example.com/a"), .web(URL(string: "https://example.com/a")!))
        XCTAssertEqual(LinkParser.parse("Read this https://example.com/x"), .web(URL(string: "https://example.com/x")!))
        XCTAssertEqual(LinkParser.parse("just some words."), .text("just some words."))
        XCTAssertEqual(LinkParser.parse("name@example.com"), .text("name@example.com"))
        for link in ["https://youtu.be/dQw4w9WgXcQ", "https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3", "https://m.youtube.com/shorts/dQw4w9WgXcQ", "youtube.com/live/dQw4w9WgXcQ"] {
            guard case .youtube(let id, _) = LinkParser.parse(link) else { XCTFail(link); continue }
            XCTAssertEqual(id, "dQw4w9WgXcQ")
        }
        XCTAssertNil(LinkParser.youtubeID(from: URL(string: "https://www.youtube.com/watch?v=short")!))
    }

    func testResultSanitizingAndDecoding() throws {
        let json = #"{"goldenLine":" G ","worthScore":14.6,"summary":"S","keyPoints":["- a","a","  ","b"]}"#
        let result = try JSONDecoder().decode(SummaryResult.self, from: Data(json.utf8)).sanitized()
        XCTAssertEqual(result.goldenLine, "G")
        XCTAssertEqual(result.worthScore, 10)
        XCTAssertEqual(result.keyPoints, ["a", "b"])
        XCTAssertEqual(WorthVerdict(score: 3), .skip)
        XCTAssertEqual(WorthVerdict(score: 6), .skim)
        XCTAssertEqual(WorthVerdict(score: 7), .read)
    }

    func testRetrievalAndQuotes() {
        let source = (0..<60).map { "Paragraph \($0) talks about gardening and the weather." }.joined(separator: "\n")
            + "\nThe maximum dose is 40 mg per day for adults."
        let passages = PassageRetriever.passages(from: source, question: "What is the maximum dose?", tokenBudget: 400)
        XCTAssertTrue(passages.contains { $0.contains("40 mg") })
        XCTAssertLessThanOrEqual(passages.reduce(0) { $0 + TokenEstimator.estimate($1) }, 400)
        XCTAssertEqual(QuoteVerifier.verified(["“maximum dose is 40 mg”", "maximum dose is 400 mg"], in: source), ["maximum dose is 40 mg"])
        XCTAssertEqual(TextNormalizer.normalize("إِلَى المَدْرَسَةِ"), "الي المدرسه")
    }

    func testErrorClassification() {
        XCTAssertEqual(GenerationFailureKind.classify("exceededContextWindowSize(Context(...))"), .contextExceeded)
        XCTAssertEqual(GenerationFailureKind.classify("guardrailViolation"), .guardrail)
        XCTAssertEqual(GenerationFailureKind.classify("unsupportedLanguageOrLocale"), .unsupportedLanguage)
        XCTAssertEqual(CloudErrorMapper.map(status: 429, code: nil), .rateLimited)
        XCTAssertEqual(CloudErrorMapper.map(status: 404, code: "no_captions"), .noCaptions)
    }

    func testCloudParts() throws {
        XCTAssertEqual(try CloudLimits.parts(of: "small").count, 1)
        let long = Array(repeating: "A sentence that fills up a very long document nicely.", count: 6000).joined(separator: "\n")
        let parts = try CloudLimits.parts(of: long)
        XCTAssertGreaterThan(parts.count, 1)
        for part in parts { XCTAssertLessThanOrEqual(part.count, CloudLimits.maximumCharacters) }
        let arabic = Array(repeating: "هذه جملة طويلة تملأ وثيقة طويلة جدًا بشكل جيد.", count: 6000).joined(separator: "\n")
        for part in try CloudLimits.parts(of: arabic) { XCTAssertLessThanOrEqual(part.count, CloudLimits.maximumCharacters) }
    }

    func testMarkdownExport() {
        let markdown = SummaryExporter.markdown(title: "T", result: SampleContent.result(languageCode: "en"), sourceURL: URL(string: "https://example.com"))
        XCTAssertTrue(markdown.hasPrefix("# T"))
        XCTAssertTrue(markdown.contains("- Decide what you need"))
        XCTAssertTrue(markdown.contains("Source: https://example.com"))
    }

    func testSampleArticlesAreSubstantial() {
        for code in ["en", "ar"] {
            let article = SampleContent.article(languageCode: code)
            XCTAssertGreaterThan(article.text.split(whereSeparator: \.isWhitespace).count, 300, code)
        }
    }

    func testLegacyImport() {
        let history = #"{"state":{"history":[{"id":"1","title":"Old one","summary":"A summary saved by the previous version.","worthyScore":82,"url":"https://example.com","createdAt":1767225600000}]},"version":0}"#
        let manifest: [String: Any] = ["history-store": history, "theme": "dark", "big": NSNull()]
        let data = try! JSONSerialization.data(withJSONObject: manifest)
        let external = #"[{"summary":{"summary":"Nested result text that is long enough.","goldenLine":"Gold","keyPoints":["x"]},"date":"2026-02-01T10:00:00Z"}]"#
        let items = LegacyImporter.parse(manifest: data) { $0 == "big" ? Data(external.utf8) : nil }
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.first { $0.title == "Old one" }?.worthScore, 8)
        XCTAssertEqual(items.first { $0.goldenLine == "Gold" }?.keyPoints, ["x"])
        XCTAssertTrue(LegacyImporter.parse(manifest: Data("garbage".utf8)).isEmpty)
    }
}
