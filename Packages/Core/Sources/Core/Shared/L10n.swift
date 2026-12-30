import Foundation

/// Looks up a runtime key in the main bundle's String Catalog.
public func localized(_ key: String) -> String {
    String(localized: String.LocalizationValue(key))
}

extension AppError {
    public var message: String { localized(messageKey) }
}

extension SummaryMode {
    public var titleKey: String {
        switch self {
        case .tldr: "Quick TL;DR"
        case .keyPoints: "Key Points"
        case .study: "Study Notes"
        case .research: "Research Paper"
        case .guidelines: "Guidelines"
        case .meeting: "Meeting & Lecture"
        }
    }

    public var symbol: String {
        switch self {
        case .tldr: "bolt.fill"
        case .keyPoints: "list.bullet"
        case .study: "graduationcap.fill"
        case .research: "flask.fill"
        case .guidelines: "cross.case.fill"
        case .meeting: "person.2.fill"
        }
    }
}

extension SummaryLength {
    public var titleKey: String {
        switch self {
        case .short: "Short"
        case .medium: "Medium"
        case .detailed: "Detailed"
        }
    }
}

extension SourceKind {
    public var titleKey: String {
        switch self {
        case .article: "Article"
        case .pdf: "PDF"
        case .text: "Text"
        case .scan: "Scan"
        case .youtube: "YouTube"
        case .audio: "Audio"
        case .topic: "Brief"
        }
    }

    public var symbol: String {
        switch self {
        case .article: "link"
        case .pdf: "doc.richtext.fill"
        case .text: "text.alignleft"
        case .scan: "doc.viewfinder.fill"
        case .youtube: "play.rectangle.fill"
        case .audio: "waveform"
        case .topic: "text.magnifyingglass"
        }
    }
}

extension WorthVerdict {
    public var titleKey: String {
        switch self {
        case .skip: "Skip"
        case .skim: "Skim"
        case .read: "Read"
        }
    }

    public var symbol: String {
        switch self {
        case .skip: "forward.fill"
        case .skim: "eye.fill"
        case .read: "book.fill"
        }
    }
}

/// Localized spans of time, such as "1 hr, 35 min".
public enum TimeText {
    public static func long(minutes: Double) -> String {
        Duration.seconds((minutes.rounded()) * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    public static func short(seconds: Double) -> String {
        Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
    }
}

public enum LanguageNames {
    /// The language's own name, e.g. "العربية" or "Français".
    public static func native(_ code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }
}
