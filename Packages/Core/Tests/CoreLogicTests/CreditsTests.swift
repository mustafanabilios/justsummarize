import XCTest
@testable import CoreLogic

private final class MemoryStorage: CreditStorage, @unchecked Sendable {
    var stored: CreditState?
    var isReachable = true
    func read() -> CreditState? { isReachable ? stored : nil }
    func write(_ state: CreditState) { if isReachable { stored = state } }
}

final class CreditsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_796_000_000)

    private func makeDefaults() -> UserDefaults {
        let name = "credit-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func makeLedger(_ storage: any CreditStorage = MemoryStorage(), defaults: UserDefaults? = nil) -> CreditLedger {
        let start = start
        return CreditLedger(storage: storage, defaults: defaults ?? makeDefaults(), now: { start })
    }

    func testTheGiftIsTenAndGivenOnce() {
        let storage = MemoryStorage()
        XCTAssertEqual(makeLedger(storage).balance, 10)
        makeLedger(storage).recordSummary()
        // A reinstall loses the preferences but keeps the ledger.
        XCTAssertEqual(makeLedger(storage).balance, 9)
    }

    func testTenSummariesThenNone() {
        let ledger = makeLedger()
        for _ in 0..<10 {
            XCTAssertTrue(ledger.canSummarize())
            XCTAssertTrue(ledger.recordSummary())
        }
        XCTAssertEqual(ledger.balance, 0)
        XCTAssertFalse(ledger.canSummarize())
        ledger.recordSummary()
        XCTAssertEqual(ledger.balance, 0)
    }

    func testThreeRedosAreFreeThenCostACredit() {
        let ledger = makeLedger()
        let id = UUID()
        for _ in 0..<3 { XCTAssertFalse(ledger.recordSummary(redoing: id)) }
        XCTAssertEqual(ledger.balance, 10)
        XCTAssertEqual(ledger.redosLeft(for: id), 0)
        XCTAssertTrue(ledger.recordSummary(redoing: id))
        XCTAssertEqual(ledger.balance, 9)
        XCTAssertEqual(ledger.redosLeft(for: UUID()), 3)
    }

    func testFreeRedosWorkWithAnEmptyBalance() {
        let ledger = makeLedger()
        ledger.setBalance(0)
        XCTAssertFalse(ledger.canSummarize())
        XCTAssertTrue(ledger.canSummarize(redoing: UUID()))
    }

    func testQuestionsComeWithASummaryAndOneCreditBuysMore() {
        let ledger = makeLedger()
        let id = UUID()
        for _ in 0..<20 { ledger.recordQuestion(id) }
        XCTAssertFalse(ledger.canAsk(id))
        XCTAssertTrue(ledger.canAsk(UUID()))
        XCTAssertTrue(ledger.buyQuestions(for: id))
        XCTAssertEqual(ledger.questionsLeft(for: id), 20)
        XCTAssertEqual(ledger.balance, 9)
        ledger.setBalance(0)
        XCTAssertFalse(ledger.buyQuestions(for: id))
        XCTAssertEqual(ledger.questionsLeft(for: id), 20)
    }

    func testUnlimitedSpendsNothing() {
        let ledger = makeLedger()
        ledger.setBalance(0)
        ledger.isUnlimited = true
        XCTAssertTrue(ledger.canSummarize())
        XCTAssertFalse(ledger.recordSummary())
        XCTAssertTrue(ledger.canAsk(UUID()))
        XCTAssertEqual(ledger.balance, 0)
    }

    func testAPurchaseIsAddedOnce() {
        let ledger = makeLedger()
        XCTAssertTrue(ledger.grant(.hundred, transactionID: "t1"))
        XCTAssertFalse(ledger.grant(.hundred, transactionID: "t1"))
        XCTAssertEqual(ledger.balance, 110)
        XCTAssertEqual(ledger.state.lastFill, 110)
    }

    func testReconcileAddsOnlyNewKnownPurchases() {
        let ledger = makeLedger()
        ledger.grant(.fifty, transactionID: "seen")
        let added = ledger.reconcile([
            CreditPurchase(productID: CreditPack.fifty.productID, transactionID: "seen", date: start),
            CreditPurchase(productID: CreditPack.twoHundred.productID, transactionID: "later", date: start.addingTimeInterval(60)),
            CreditPurchase(productID: CreditPack.hundred.productID, transactionID: "ancient",
                           date: start.addingTimeInterval(-30 * 24 * 3600)),
            CreditPurchase(productID: "yearly_subscription", transactionID: "sub", date: start),
        ])
        XCTAssertEqual(added, 200)
        XCTAssertEqual(ledger.balance, 260)
    }

    func testMirrorTrustsTheNewerCopy() {
        let durable = MemoryStorage()
        let mirror = MemoryStorage()
        let ledger = makeLedger(MirroredCreditStorage(durable: durable, mirror: mirror))
        ledger.recordSummary()
        XCTAssertEqual(durable.stored?.balance, 9)
        // A write that never reached the durable copy still counts.
        durable.isReachable = false
        ledger.recordSummary()
        durable.isReachable = true
        XCTAssertEqual(ledger.balance, 8)
    }

    func testAnUnreachableLedgerIsNotReplacedByAFreshGift() {
        let durable = MemoryStorage()
        durable.stored = CreditState(balance: 3, lastFill: 100, createdAt: start, revision: 40)
        durable.isReachable = false
        let ledger = makeLedger(MirroredCreditStorage(durable: durable, mirror: MemoryStorage()))
        _ = ledger.balance
        durable.isReachable = true
        XCTAssertEqual(ledger.balance, 3)
    }

    func testStateSurvivesTheDefaultsRoundTrip() {
        let defaults = makeDefaults()
        let storage = DefaultsCreditStorage(defaults: defaults, key: "credits.state")
        let ledger = makeLedger(storage, defaults: defaults)
        ledger.grant(.fifty, transactionID: "a")
        XCTAssertEqual(storage.read()?.balance, 60)
        XCTAssertEqual(storage.read()?.granted, ["a"])
    }

    func testPacks() {
        XCTAssertEqual(CreditPack.allCases.map(\.credits), [50, 100, 200])
        XCTAssertEqual(CreditPack.popular, .hundred)
        XCTAssertEqual(CreditPack(productID: "com.vibecode.gistaudio.ancrms.credits200"), .twoHundred)
        XCTAssertEqual(CreditPack.hundred.plannedPriceUSD, Decimal(string: "8.99"))
        XCTAssertEqual(CreditPack.hundred.weeks(atItemsPerWeek: 10), 10)
        XCTAssertEqual(CreditPack.fifty.weeks(atItemsPerWeek: 40), 1)
        XCTAssertNil(CreditPack.fifty.weeks(atItemsPerWeek: 0))
    }

    func testReviewPrompt() {
        XCTAssertTrue(ReviewPromptPolicy.shouldAsk(successfulSummaries: 3, hasSharedOrCopied: true, sessionCount: 2, alreadyAsked: false))
        XCTAssertFalse(ReviewPromptPolicy.shouldAsk(successfulSummaries: 3, hasSharedOrCopied: true, sessionCount: 1, alreadyAsked: false))
        XCTAssertFalse(ReviewPromptPolicy.shouldAsk(successfulSummaries: 9, hasSharedOrCopied: false, sessionCount: 5, alreadyAsked: false))
    }
}
