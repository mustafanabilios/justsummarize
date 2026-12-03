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

    /// A Gemini key built into the app, for testing. It is ignored unless this is a preview build, so an
    /// installation from the App Store never uses it. Leave it empty in release builds.
    public static var geminiDirectKey: String? {
        guard isPreviewBuild else { return nil }
        return value("GEMINI_API_KEY")
    }

    public static var geminiModel: String { value("GEMINI_MODEL") ?? "gemini-3.5-flash-lite" }

    private static let previewBlockedKey = "preview.blocked"

    /// Whether the build was made with `PREVIEW_ACCESS = YES`.
    public static var isPreviewConfigured: Bool {
        value("PREVIEW_ACCESS") == "YES" && !CommandLine.arguments.contains("-noPreview")
    }

    /// A build that may be tried without buying. The app blocks it when it finds it was
    /// installed from the App Store.
    public static var isPreviewBuild: Bool {
        isPreviewConfigured && !SharedContainer.defaults.bool(forKey: previewBlockedKey)
    }

    public static func blockPreview(_ isBlocked: Bool) {
        SharedContainer.defaults.set(isBlocked, forKey: previewBlockedKey)
    }
    public static var supportEmail: String? { value("SUPPORT_EMAIL") }
    public static var privacyURL: URL? { value("PRIVACY_POLICY_URL").flatMap { URL(string: $0) } }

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
