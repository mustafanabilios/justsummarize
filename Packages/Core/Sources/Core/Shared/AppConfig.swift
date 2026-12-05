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
    /// The privacy policy. The Worker serves it at /privacy, so it exists wherever the service does.
    public static var privacyURL: URL? {
        value("PRIVACY_POLICY_URL").flatMap { URL(string: $0) } ?? cloudBaseURL?.appending(path: "privacy")
    }

    /// The support page, also served by the Worker.
    public static var supportURL: URL? {
        value("SUPPORT_URL").flatMap { URL(string: $0) } ?? cloudBaseURL?.appending(path: "support")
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
