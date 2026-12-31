import Foundation

/// Values injected at build time from `Config.xcconfig` through Info.plist.
public enum AppConfig {
    public static let appGroup = "group.com.vibecode.gistaudio.ancrms"
    public static let appStoreID = "6758664118"
    /// Subscribers from version 2 keep unlimited use under this entitlement.
    public static let entitlementID = "pro"
    public static let urlScheme = "justsummarize"
    /// The iCloud Drive container that holds the synced library (a plain file, not CloudKit).
    public static let iCloudContainer = "iCloud.com.vibecode.gistaudio.ancrms"

    public static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    static func value(_ key: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains("$("), !value.contains("REPLACE_ME") else { return nil }
        return value
    }

    public static var cloudBaseURL: URL? {
        guard let value = value("CLOUD_BASE_URL"), let url = URL(string: value), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    public static var revenueCatAPIKey: String? { value("REVENUECAT_API_KEY") }

    public static var supportEmail: String? { value("SUPPORT_EMAIL") }
    /// The developer's site, which holds the privacy and support pages of every app of his.
    /// Its text for this app must say the same as privacy-policy.md and support.md.
    public static var privacyURL: URL? { page("privacy") }
    public static var supportURL: URL? { page("support") }

    private static func page(_ name: String) -> URL? {
        let isArabic = Bundle.main.preferredLocalizations.first?.hasPrefix("ar") == true
        return URL(string: "https://mnapp.pages.dev/\(isArabic ? "ar/" : "")justsummarize/\(name)")
    }

    public static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.0"
    }
}

public enum SharedContainer {
    /// Falls back to standard defaults in unsigned builds, where the App Group is unavailable.
    public static var defaults: UserDefaults {
        UserDefaults(suiteName: AppConfig.appGroup) ?? .standard
    }

    public static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroup)
    }

}
