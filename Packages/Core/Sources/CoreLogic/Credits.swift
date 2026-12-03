import Foundation

/// Why the credit store is being shown.
public enum PaywallReason: String, Sendable, Equatable, Identifiable {
    case outOfCredits, topUp
    public var id: String { rawValue }
}

public enum CreditRules {
    /// The developer's welcome gift. One credit is one summary.
    public static let welcomeGift = 10
    /// Changes of style or length of one summary that cost nothing.
    public static let freeRedos = 3
    /// Questions that come with every summary. One more credit buys as many again.
    public static let questionsPerCredit = 20
    /// At or below this balance the Home page mentions topping up.
    public static let lowBalance = 2
}

/// The consumable packs sold in the app.
public enum CreditPack: Int, CaseIterable, Sendable, Identifiable {
    case fifty = 50, hundred = 100, twoHundred = 200

    public static let popular: CreditPack = .hundred

    public var id: Int { rawValue }
    public var credits: Int { rawValue }
    public var productID: String { "com.vibecode.gistaudio.ancrms.credits\(rawValue)" }

    /// The planned US price, shown only by preview builds before the store answers.
    public var plannedPriceUSD: Decimal {
        switch self {
        case .fifty: Decimal(499) / 100
        case .hundred: Decimal(899) / 100
        case .twoHundred: Decimal(1699) / 100
        }
    }

    public init?(productID: String) {
        guard let pack = CreditPack.allCases.first(where: { $0.productID == productID }) else { return nil }
        self = pack
    }

    /// How many weeks the pack lasts at a given pace, or `nil` when the pace is unknown.
    public func weeks(atItemsPerWeek items: Int) -> Int? {
        guard items > 0 else { return nil }
        return max(1, Int((Double(credits) / Double(items)).rounded()))
    }
}

/// What the ledger remembers. It is small enough to live in the Keychain, so the balance
/// survives deleting the app and the welcome gift is given once.
public struct CreditState: Codable, Sendable, Equatable {
    public var balance: Int
    /// The balance right after the last top-up, which the meters measure against.
    public var lastFill: Int
    public var createdAt: Date
    /// Store transactions already turned into credits.
    public var granted: [String]
    /// Rises with every change, so the newer of two copies can be told apart.
    public var revision: Int

    public init(balance: Int, lastFill: Int, createdAt: Date, granted: [String] = [], revision: Int = 1) {
        self.balance = balance
        self.lastFill = lastFill
        self.createdAt = createdAt
        self.granted = granted
        self.revision = revision
    }
}

public protocol CreditStorage: Sendable {
    func read() -> CreditState?
    func write(_ state: CreditState)
}

public struct DefaultsCreditStorage: CreditStorage, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults, key: String) {
        self.defaults = defaults
        self.key = key
    }

    public func read() -> CreditState? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(CreditState.self, from: $0) }
    }

    public func write(_ state: CreditState) {
        defaults.set(try? JSONEncoder().encode(state), forKey: key)
    }
}

/// Keeps the ledger in two places and trusts whichever was changed last. If the durable
/// copy can't be reached for a moment, an older state never overwrites it.
public struct MirroredCreditStorage: CreditStorage {
    private let durable: any CreditStorage
    private let mirror: any CreditStorage

    public init(durable: any CreditStorage, mirror: any CreditStorage) {
        self.durable = durable
        self.mirror = mirror
    }

    public func read() -> CreditState? {
        switch (durable.read(), mirror.read()) {
        case (nil, nil): nil
        case (let kept?, nil): kept
        case (nil, let copy?): copy
        case (let kept?, let copy?): copy.revision > kept.revision ? copy : kept
        }
    }

    public func write(_ state: CreditState) {
        if (durable.read()?.revision ?? 0) < state.revision { durable.write(state) }
        mirror.write(state)
    }
}

/// A completed consumable purchase, as the store reports it.
public struct CreditPurchase: Sendable, Equatable {
    public let productID: String
    public let transactionID: String
    public let date: Date

    public init(productID: String, transactionID: String, date: Date) {
        self.productID = productID
        self.transactionID = transactionID
        self.date = date
    }
}

/// The balance and the rules for spending it. Shared by the app, the Share Extension and
/// intents. A credit is only ever taken for a summary that finished.
public final class CreditLedger: @unchecked Sendable {
    public static let didChange = Notification.Name("credits.didChange")

    private enum Key {
        static let unlimited = "entitlement.isPro"
        static let redos = "credits.redos"
        static let asked = "credits.asked"
        static let extraQuestions = "credits.extraQuestions"
    }

    private let storage: any CreditStorage
    private let defaults: UserDefaults
    private let now: @Sendable () -> Date
    private let lock = NSRecursiveLock()

    public init(storage: any CreditStorage, defaults: UserDefaults, now: @escaping @Sendable () -> Date = { Date() }) {
        self.storage = storage
        self.defaults = defaults
        self.now = now
    }

    /// Subscribers from earlier versions keep unlimited use. Written by the app.
    public var isUnlimited: Bool {
        get { defaults.bool(forKey: Key.unlimited) }
        set { defaults.set(newValue, forKey: Key.unlimited) }
    }

    /// The current ledger. The first read creates it with the welcome gift.
    public var state: CreditState {
        lock.withLock {
            if let state = storage.read() { return state }
            let fresh = CreditState(balance: CreditRules.welcomeGift, lastFill: CreditRules.welcomeGift, createdAt: now())
            storage.write(fresh)
            return fresh
        }
    }

    public var balance: Int { state.balance }

    private func update(_ change: (inout CreditState) -> Void) {
        lock.withLock {
            var next = state
            change(&next)
            next.revision += 1
            storage.write(next)
        }
        announce()
    }

    private func announce() {
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    private func count(_ key: String, _ id: UUID) -> Int {
        (defaults.dictionary(forKey: key)?[id.uuidString] as? Int) ?? 0
    }

    private func bump(_ key: String, _ id: UUID, by amount: Int) {
        var map = defaults.dictionary(forKey: key) ?? [:]
        map[id.uuidString] = count(key, id) + amount
        defaults.set(map, forKey: key)
    }

    // MARK: Summaries

    public func redosLeft(for id: UUID) -> Int {
        max(0, CreditRules.freeRedos - count(Key.redos, id))
    }

    /// - Parameter id: the saved summary being rewritten, or `nil` for a new one.
    public func canSummarize(redoing id: UUID? = nil) -> Bool {
        if isUnlimited { return true }
        if let id, redosLeft(for: id) > 0 { return true }
        return balance > 0
    }

    /// Call after a summary finished. Returns `true` if it cost a credit.
    @discardableResult
    public func recordSummary(redoing id: UUID? = nil) -> Bool {
        if isUnlimited { return false }
        if let id, redosLeft(for: id) > 0 {
            bump(Key.redos, id, by: 1)
            announce()
            return false
        }
        update { $0.balance = max(0, $0.balance - 1) }
        return true
    }

    // MARK: Questions

    public func questionsLeft(for id: UUID) -> Int {
        max(0, CreditRules.questionsPerCredit + count(Key.extraQuestions, id) - count(Key.asked, id))
    }

    public func canAsk(_ id: UUID) -> Bool {
        isUnlimited || questionsLeft(for: id) > 0
    }

    public func recordQuestion(_ id: UUID) {
        guard !isUnlimited else { return }
        bump(Key.asked, id, by: 1)
        announce()
    }

    /// Spends one credit on more questions about one summary.
    @discardableResult
    public func buyQuestions(for id: UUID) -> Bool {
        let bought = lock.withLock {
            guard balance > 0 else { return false }
            bump(Key.extraQuestions, id, by: CreditRules.questionsPerCredit)
            return true
        }
        if bought { update { $0.balance = max(0, $0.balance - 1) } }
        return bought
    }

    // MARK: Purchases

    /// Adds a pack once per store transaction. Returns `false` if it was already added.
    @discardableResult
    public func grant(_ pack: CreditPack, transactionID: String) -> Bool {
        lock.withLock {
            guard !state.granted.contains(transactionID) else { return false }
            update {
                $0.balance += pack.credits
                $0.lastFill = $0.balance
                $0.granted.append(transactionID)
            }
            return true
        }
    }

    /// Catches up on purchases that finished while the app wasn't watching, such as an
    /// approval that arrived later. Purchases older than this ledger are left alone, so
    /// credits already spent elsewhere don't come back. Returns the credits added.
    @discardableResult
    public func reconcile(_ purchases: [CreditPurchase]) -> Int {
        // A week of slack for a device clock that runs ahead.
        let horizon = state.createdAt.addingTimeInterval(-7 * 24 * 3600)
        var added = 0
        for purchase in purchases where purchase.date >= horizon {
            guard let pack = CreditPack(productID: purchase.productID) else { continue }
            if grant(pack, transactionID: purchase.transactionID) { added += pack.credits }
        }
        return added
    }

    /// For preview builds only: jump to any balance to see how the app behaves.
    public func setBalance(_ value: Int) {
        update {
            $0.balance = max(0, value)
            $0.lastFill = max($0.balance, CreditRules.welcomeGift)
        }
    }
}
