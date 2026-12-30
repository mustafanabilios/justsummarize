import Foundation

/// One line of a version's What's New sheet. Keys are English strings from the catalog.
public struct ReleaseNote: Sendable, Equatable, Identifiable {
    public let symbol: String
    public let titleKey: String
    public let bodyKey: String?
    public var id: String { titleKey }

    public init(symbol: String, titleKey: String, bodyKey: String? = nil) {
        self.symbol = symbol
        self.titleKey = titleKey
        self.bodyKey = bodyKey
    }

    /// The closing line for the small fixes of a release, gathered into one.
    public static let polish = ReleaseNote(symbol: "sparkles", titleKey: "Polishing up the app to the perfect experience",
                                           bodyKey: "Small fixes and refinements all through the app.")
}

/// The What's New sheet shown once after an update.
///
/// Each product round adds its version here: the big changes as their own notes, everything
/// small folded into `ReleaseNote.polish`.
public enum WhatsNew {
    public static let releases: [String: [ReleaseNote]] = [
        "3.2": [
            ReleaseNote(symbol: "text.magnifyingglass", titleKey: "Briefs: name anything",
                        bodyKey: "Type a subject and get it from open sources, with a number on every line that leads to its source. Quick for the grasp, Exam for every side of it."),
            ReleaseNote(symbol: "clock.arrow.trianglehead.counterclockwise.rotate.90", titleKey: "Whole stories",
                        bodyKey: "Name something in the news and read how it began, its turning points and the latest events."),
            ReleaseNote(symbol: "headphones", titleKey: "Today’s news, read to you",
                        bodyKey: "Pick a field or your country and hear its last 24 hours in under five minutes, free. It keeps playing with the screen locked."),
            .polish,
        ],
        "3.1": [
            ReleaseNote(symbol: "rectangle.stack.badge.play.fill", titleKey: "Triage your reading pile",
                        bodyKey: "Paste up to 20 links. Each one is summarized and sorted: worth reading in full, the summary is enough, or safe to skip."),
            ReleaseNote(symbol: "rectangle.stack.fill", titleKey: "Paste a pile on Home",
                        bodyKey: "Two or more links in the Home field and the button turns into Triage."),
            ReleaseNote(symbol: "creditcard.fill", titleKey: "Pay only for what we read",
                        bodyKey: "One credit per link we summarize. A link we can’t read costs nothing."),
            .polish,
        ],
    ]

    /// Notes for an app version: "3.1" and "3.1.2" both read the notes of 3.1.
    public static func notes(for version: String) -> [ReleaseNote] {
        if let exact = releases[version] { return exact }
        let parts = version.split(separator: ".")
        guard parts.count > 2 else { return [] }
        return releases[parts.prefix(2).joined(separator: ".")] ?? []
    }

    public enum Decision: Equatable {
        /// Show the sheet, then record the version.
        case show
        /// Record the version without showing anything.
        case record
        /// Already seen.
        case nothing
    }

    /// A new install starts on the current version and sees nothing: What's New is for people
    /// who used the version before.
    public static func decide(current: String, lastSeen: String?, hasOnboarded: Bool) -> Decision {
        guard lastSeen != current else { return .nothing }
        guard hasOnboarded, !notes(for: current).isEmpty else { return .record }
        return .show
    }
}
