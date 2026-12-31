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
        static let tourSeen = "settings.tourSeen"
        static let briefConsent = "settings.briefConsent"
        static let briefLanguage = "settings.briefLanguage"
        static let newsField = "settings.newsField"
        static let newsCountry = "settings.newsCountry"
        static let newsReminder = "settings.newsReminder"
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
    /// The three-page tour of Briefs and news has been shown.
    public var hasSeenTour: Bool { didSet { defaults.set(hasSeenTour, forKey: Key.tourSeen) } }
    /// Briefs have their own consent: a subject's name may be read by Google's free service.
    public var hasBriefConsent: Bool { didSet { defaults.set(hasBriefConsent, forKey: Key.briefConsent) } }
    /// The language of briefs and bulletins.
    public var briefLanguage: String { didSet { defaults.set(briefLanguage, forKey: Key.briefLanguage) } }
    public var newsField: NewsField { didSet { defaults.set(newsField.rawValue, forKey: Key.newsField) } }
    /// ISO country code for "My country".
    public var newsCountry: String { didSet { defaults.set(newsCountry, forKey: Key.newsCountry) } }
    /// Minutes after midnight for the daily reminder, or `nil` when it is off.
    public var newsReminderMinutes: Int? { didSet { defaults.set(newsReminderMinutes, forKey: Key.newsReminder) } }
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
        hasSeenTour = defaults.bool(forKey: Key.tourSeen)
        hasBriefConsent = defaults.bool(forKey: Key.briefConsent)
        let device = Bundle.main.preferredLocalizations.first ?? "en"
        briefLanguage = defaults.string(forKey: Key.briefLanguage)
            ?? OutputLanguages.supported.first { $0 == device || $0.split(separator: "-").first == device.split(separator: "-").first } ?? "en"
        newsField = defaults.string(forKey: Key.newsField).flatMap(NewsField.init) ?? .world
        newsCountry = defaults.string(forKey: Key.newsCountry) ?? Locale.current.region?.identifier ?? "US"
        newsReminderMinutes = defaults.object(forKey: Key.newsReminder) as? Int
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
