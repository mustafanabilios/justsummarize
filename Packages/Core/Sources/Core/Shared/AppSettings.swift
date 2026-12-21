import Foundation
import Observation

/// User preferences, stored in the App Group so the extension and intents see them.
@MainActor
@Observable
public final class AppSettings {
    public static let shared = AppSettings()

    private enum Key {
        static let mode = "settings.mode"
        static let length = "settings.length"
        static let language = "settings.language"
        static let spoken = "settings.spokenLanguage"
        static let preference = "settings.engine"
        static let consent = "settings.cloudConsent"
        static let consentDate = "settings.cloudConsentDate"
        static let onboarded = "settings.onboarded"
        static let interests = "settings.interests"
        static let sessions = "stats.sessions"
        static let successes = "stats.successes"
        static let shared = "stats.shared"
        static let reviewAsked = "stats.reviewAsked"
        static let itemsPerWeek = "stats.itemsPerWeek"
        static let migrated = "migration.legacyDone"
        static let estimate = "stats.estimatedSavedMinutes"
        static let savedSeconds = "stats.savedSeconds"
        static let installID = "identity.installID"
        static let appUserID = "identity.appUserID"
        static let whatsNewSeen = "settings.whatsNewSeen"
    }

    @ObservationIgnored private let defaults: UserDefaults

    public var defaultMode: SummaryMode { didSet { defaults.set(defaultMode.rawValue, forKey: Key.mode) } }
    public var defaultLength: SummaryLength { didSet { defaults.set(defaultLength.rawValue, forKey: Key.length) } }
    public var outputLanguage: String { didSet { defaults.set(outputLanguage, forKey: Key.language) } }
    public var spokenLanguage: String { didSet { defaults.set(spokenLanguage, forKey: Key.spoken) } }
    public var enginePreference: EnginePreference { didSet { defaults.set(enginePreference.rawValue, forKey: Key.preference) } }
    public var hasCloudConsent: Bool {
        didSet {
            defaults.set(hasCloudConsent, forKey: Key.consent)
            defaults.set(Date(), forKey: Key.consentDate)
        }
    }
    public var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Key.onboarded) } }
    public var interests: [String] { didSet { defaults.set(interests, forKey: Key.interests) } }
    public var sessionCount: Int { didSet { defaults.set(sessionCount, forKey: Key.sessions) } }
    public var successCount: Int { didSet { defaults.set(successCount, forKey: Key.successes) } }
    public var hasSharedOrCopied: Bool { didSet { defaults.set(hasSharedOrCopied, forKey: Key.shared) } }
    public var reviewAsked: Bool { didSet { defaults.set(reviewAsked, forKey: Key.reviewAsked) } }
    /// The pace given in onboarding, used to say how long a pack lasts.
    public var itemsPerWeek: Int { didSet { defaults.set(itemsPerWeek, forKey: Key.itemsPerWeek) } }
    public var legacyMigrationDone: Bool { didSet { defaults.set(legacyMigrationDone, forKey: Key.migrated) } }
    /// The onboarding estimate.
    public var estimatedSavedMinutesPerWeek: Double { didSet { defaults.set(estimatedSavedMinutesPerWeek, forKey: Key.estimate) } }
    /// Reading time actually saved by finished summaries.
    public var savedSeconds: Double { didSet { defaults.set(savedSeconds, forKey: Key.savedSeconds) } }
    public var appUserID: String? { didSet { defaults.set(appUserID, forKey: Key.appUserID) } }
    /// The last version whose What's New sheet was shown (or skipped on a new install).
    public var whatsNewSeenVersion: String? { didSet { defaults.set(whatsNewSeenVersion, forKey: Key.whatsNewSeen) } }
    @ObservationIgnored public let installID: String

    public init(defaults: UserDefaults = SharedContainer.defaults) {
        self.defaults = defaults
        defaultMode = defaults.string(forKey: Key.mode).flatMap(SummaryMode.init) ?? .keyPoints
        defaultLength = defaults.string(forKey: Key.length).flatMap(SummaryLength.init) ?? .medium
        outputLanguage = defaults.string(forKey: Key.language) ?? OutputLanguages.auto
        spokenLanguage = defaults.string(forKey: Key.spoken) ?? (Locale.current.language.languageCode?.identifier ?? "en")
        enginePreference = defaults.string(forKey: Key.preference).flatMap(EnginePreference.init) ?? .auto
        hasCloudConsent = defaults.bool(forKey: Key.consent)
        hasOnboarded = defaults.bool(forKey: Key.onboarded)
        interests = defaults.stringArray(forKey: Key.interests) ?? []
        sessionCount = defaults.integer(forKey: Key.sessions)
        successCount = defaults.integer(forKey: Key.successes)
        hasSharedOrCopied = defaults.bool(forKey: Key.shared)
        reviewAsked = defaults.bool(forKey: Key.reviewAsked)
        itemsPerWeek = defaults.integer(forKey: Key.itemsPerWeek)
        legacyMigrationDone = defaults.bool(forKey: Key.migrated)
        appUserID = defaults.string(forKey: Key.appUserID)
        whatsNewSeenVersion = defaults.string(forKey: Key.whatsNewSeen)
        estimatedSavedMinutesPerWeek = defaults.double(forKey: Key.estimate)
        savedSeconds = defaults.double(forKey: Key.savedSeconds)
        if let existing = defaults.string(forKey: Key.installID) {
            installID = existing
        } else {
            let created = UUID().uuidString
            defaults.set(created, forKey: Key.installID)
            installID = created
        }
    }

    public var defaultOptions: SummaryOptions {
        SummaryOptions(mode: defaultMode, length: defaultLength, language: outputLanguage)
    }

    public var identity: CloudIdentity { CloudIdentity(installId: installID, appUserId: appUserID) }

    public var shouldAskForReview: Bool {
        ReviewPromptPolicy.shouldAsk(successfulSummaries: successCount, hasSharedOrCopied: hasSharedOrCopied,
                                     sessionCount: sessionCount, alreadyAsked: reviewAsked)
    }
}
