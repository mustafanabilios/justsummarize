import Foundation

/// The onboarding estimate. Its assumptions are shown to the user next to the number,
/// so the app never promises time it cannot explain.
public struct TimeSavings: Sendable, Equatable {
    public static let itemRange = 2...40
    public static let minuteRange = 5...60
    /// Time to read one summary.
    public static let summaryMinutes = 1.0
    /// Share of items that still deserve a full read (3 in 10).
    public static let fullReadShare = 0.3
    private static let weeksPerMonth = 52.0 / 12.0

    public let itemsPerWeek: Int
    public let minutesPerItem: Int

    public init(itemsPerWeek: Int, minutesPerItem: Int) {
        self.itemsPerWeek = min(max(itemsPerWeek, Self.itemRange.lowerBound), Self.itemRange.upperBound)
        self.minutesPerItem = min(max(minutesPerItem, Self.minuteRange.lowerBound), Self.minuteRange.upperBound)
    }

    public var currentMinutesPerWeek: Double { Double(itemsPerWeek * minutesPerItem) }

    public var minutesPerWeekWithSummaries: Double {
        Double(itemsPerWeek) * (Self.summaryMinutes + Self.fullReadShare * Double(minutesPerItem))
    }

    public var savedMinutesPerWeek: Double { max(0, currentMinutesPerWeek - minutesPerWeekWithSummaries) }
    public var savedFraction: Double { savedMinutesPerWeek / currentMinutesPerWeek }
    public var savedMinutesPerMonth: Double { savedMinutesPerWeek * Self.weeksPerMonth }

    /// Two-hour films that fit in a month of saved time.
    public var filmsPerMonth: Int { Int(savedMinutesPerMonth / 120) }
    /// Fifty-minute study sessions that fit in a month of saved time.
    public var studySessionsPerMonth: Int { Int(savedMinutesPerMonth / 50) }
    /// Eight-hour working days that fit in a year of saved time.
    public var workdaysPerYear: Int { Int(savedMinutesPerWeek * 52 / 480) }
}

public enum ReadingTime {
    public static func wordsPerMinute(languageCode: String?) -> Double {
        OutputLanguages.isArabic(languageCode) ? 180 : 220
    }

    public static func wordCount(_ text: String) -> Int {
        // Chinese and Japanese are written without spaces: count about two characters a word.
        func isUnspaced(_ character: Character) -> Bool {
            guard let value = character.unicodeScalars.first?.value else { return false }
            return (0x3040...0x30FF).contains(value) || (0x4E00...0x9FFF).contains(value)
        }
        let spaced = text.split { $0.isWhitespace || isUnspaced($0) }.count
        return spaced + text.count(where: isUnspaced) / 2
    }

    public static func seconds(for text: String, languageCode: String?) -> Double {
        Double(wordCount(text)) / wordsPerMinute(languageCode: languageCode) * 60
    }

    /// Time saved by reading the summary instead of the whole source. Recordings and
    /// videos count their running time.
    public static func savedSeconds(document: IngestedDocument, result: SummaryResult, languageCode: String?) -> Double {
        let original = document.durationSeconds ?? seconds(for: document.text, languageCode: languageCode)
        let summary = ([result.goldenLine, result.summary] + result.keyPoints).joined(separator: " ")
        return max(0, original - seconds(for: summary, languageCode: languageCode))
    }
}
