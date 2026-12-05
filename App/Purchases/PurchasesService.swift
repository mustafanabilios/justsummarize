import Core
import Foundation
import Observation
import RevenueCat

/// Credits and the packs that refill them. The balance itself lives in `CreditLedger`;
/// this service talks to the store and keeps an observable copy for the views.
@MainActor
@Observable
final class PurchasesService {
    enum Outcome: Equatable {
        case added(Int)
        case cancelled
        /// Waiting for approval, for example Ask to Buy. The credits arrive by themselves.
        case pending
    }

    private(set) var balance: Int
    /// The balance right after the last top-up, which meters measure against.
    private(set) var lastFill: Int
    /// A version 2 subscriber: summaries never use credits.
    private(set) var isUnlimited: Bool
    private(set) var products: [CreditPack: StoreProduct] = [:]
    private(set) var isLoading = false

    @ObservationIgnored private let ledger = SharedContainer.credits
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init() {
        let state = ledger.state
        balance = state.balance
        lastFill = state.lastFill
        isUnlimited = ledger.isUnlimited || LaunchArguments.has("-forcePro")
        observer = NotificationCenter.default.addObserver(forName: CreditLedger.didChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
    }

    /// Reads the ledger again; the Share Extension may have spent a credit meanwhile.
    func reload() {
        let state = ledger.state
        balance = state.balance
        lastFill = max(state.lastFill, state.balance)
        isUnlimited = ledger.isUnlimited || LaunchArguments.has("-forcePro")
    }

    /// The store's localized price.
    func price(of pack: CreditPack) -> String? {
        products[pack]?.localizedPriceString
    }

    /// The price of one summary in a pack, for comparing packs.
    func pricePerCredit(of pack: CreditPack) -> String? {
        if let product = products[pack], let formatter = product.priceFormatter?.copy() as? NumberFormatter {
            formatter.maximumFractionDigits = 3
            return formatter.string(from: (product.price / Decimal(pack.credits)) as NSDecimalNumber)
        }
        return nil
    }

    var hasPrices: Bool { CreditPack.allCases.allSatisfy { price(of: $0) != nil } }

    func start() async {
        guard let key = AppConfig.revenueCatAPIKey else { return }
        if !Purchases.isConfigured {
            Purchases.configure(with: Configuration.Builder(withAPIKey: key).build())
        }
        AppSettings.shared.appUserID = Purchases.shared.appUserID
        if updates == nil {
            updates = Task { [weak self] in
                for await info in Purchases.shared.customerInfoStream {
                    self?.apply(info)
                }
            }
        }
        await loadProducts()
    }

    func loadProducts() async {
        guard Purchases.isConfigured, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let found = await Purchases.shared.products(CreditPack.allCases.map(\.productID))
        var map: [CreditPack: StoreProduct] = [:]
        for product in found {
            if let pack = CreditPack(productID: product.productIdentifier) { map[pack] = product }
        }
        products = map
    }

    func buy(_ pack: CreditPack) async throws -> Outcome {
        guard let product = products[pack] else { throw AppError.storeUnavailable }
        do {
            let result = try await Purchases.shared.purchase(product: product)
            if result.userCancelled { return .cancelled }
            if let transaction = result.transaction {
                ledger.grant(pack, transactionID: transaction.transactionIdentifier)
            }
            apply(result.customerInfo)
            return .added(pack.credits)
        } catch let error as ErrorCode where error == .paymentPendingError {
            return .pending
        }
    }

    /// Brings back a version 2 subscription. Credits are consumable and are not restored;
    /// they stay in the Keychain instead.
    func restore() async throws -> Bool {
        guard Purchases.isConfigured else { return false }
        apply(try await Purchases.shared.restorePurchases())
        return isUnlimited
    }

    func apply(_ info: CustomerInfo) {
        ledger.isUnlimited = info.entitlements[AppConfig.entitlementID]?.isActive == true
        // Purchases that finished while the app wasn't watching, such as an approved Ask to Buy.
        ledger.reconcile(info.nonSubscriptions.map {
            CreditPurchase(productID: $0.productIdentifier, transactionID: $0.storeTransactionIdentifier, date: $0.purchaseDate)
        })
        reload()
    }
}
