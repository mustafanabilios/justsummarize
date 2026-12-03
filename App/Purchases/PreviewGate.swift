import StoreKit

/// Preview access must never reach customers. This lives apart from the purchases code
/// because StoreKit and RevenueCat share some type names.
enum PreviewGate {
    /// `true` for an install that came from the App Store. Reading it never asks the user
    /// to sign in.
    static func isStoreInstall() async -> Bool {
        guard let result = try? await AppTransaction.shared else { return false }
        return result.unsafePayloadValue.environment == .production
    }
}
