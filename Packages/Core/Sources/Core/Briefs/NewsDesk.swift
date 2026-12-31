import CoreLogic
import Foundation
import Observation
import UserNotifications

/// Today's bulletin and its voice.
@MainActor
@Observable
public final class NewsDesk {
    public enum Phase: Equatable {
        case idle, loading
        case ready(NewsEdition)
        case failed(AppError)
    }

    public private(set) var phase: Phase = .idle
    /// The recording is on its way.
    public private(set) var isPreparing = false
    public let player = ReadingPlayer()

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var preparing: Task<Void, Never>?

    public init(settings: AppSettings = .shared) {
        self.settings = settings
    }

    public var edition: NewsEdition? {
        if case .ready(let edition) = phase { return edition }
        return nil
    }

    private var language: String { NewsEdition.language(for: settings.briefLanguage) }

    private var wantedKey: String {
        [NewsEdition.day(), settings.newsField.rawValue, language, settings.newsField == .country ? settings.newsCountry : ""].joined(separator: "_")
    }

    /// Loads the bulletin for today and the chosen field, unless it is already here.
    public func refresh(force: Bool = false) {
        guard settings.hasBriefConsent || MockEngine.isTestRun else { return }
        let wanted = wantedKey
        if !force, wanted == key {
            switch phase {
            case .ready, .loading: return
            case .idle, .failed: break
            }
        }
        // Someone listening past three in the morning keeps the bulletin they are hearing.
        if !force, player.state != .idle, key.dropFirst(10) == wanted.dropFirst(10) { return }
        key = wanted
        loading?.cancel()
        preparing?.cancel()
        isPreparing = false
        if let edition, player.isCurrent(edition.id) { player.stop() }
        if let saved = NewsCache.edition(wanted) {
            phase = .ready(saved)
            return
        }
        phase = .loading
        let field = settings.newsField, language = language, country = settings.newsCountry
        loading = Task {
            do {
                let edition: NewsEdition
                if MockEngine.isTestRun {
                    edition = BriefSamples.edition(language: language, field: field)
                } else {
                    edition = try await BriefService(settings: settings).edition(field: field, language: language, country: country)
                    NewsCache.save(edition, key: wanted)
                }
                guard !Task.isCancelled else { return }
                phase = .ready(edition)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error as? AppError ?? .serverUnavailable)
            }
        }
    }

    public func toggle() {
        guard let edition else { return }
        if player.isCurrent(edition.id) {
            player.toggle()
        } else if !isPreparing {
            play(edition)
        }
    }

    /// Starts at once in the iPhone's voice instead of waiting for the recording.
    public func useDeviceVoice() {
        guard let edition else { return }
        preparing?.cancel()
        isPreparing = false
        Task { await player.play(Self.reading(edition), recording: nil) }
    }

    public func open(story: Int) {
        guard let edition else { return }
        if player.isCurrent(edition.id) { player.go(toStory: story) }
    }

    private static func reading(_ edition: NewsEdition) -> Reading {
        Reading(id: edition.id, title: edition.title, language: edition.language, timeline: NewsTimeline(edition))
    }

    private func play(_ edition: NewsEdition) {
        guard edition.studio, !MockEngine.isTestRun else {
            useDeviceVoice()
            return
        }
        let key = key, parts = edition.recordingParts
        let field = edition.field, language = edition.language, country = settings.newsCountry
        guard let service = try? BriefService(settings: settings) else {
            useDeviceVoice()
            return
        }
        /// From the iPhone if it was heard before, otherwise from the server. A miss is tried once more.
        @Sendable func fetch(_ part: Int) async -> URL? {
            if let file = NewsCache.recording(key, part: part) { return file }
            for attempt in 0..<2 {
                if attempt > 0 { try? await Task.sleep(for: .seconds(2)) }
                guard !Task.isCancelled else { return nil }
                if let data = try? await service.recording(field: field, language: language, country: country, part: part) {
                    return NewsCache.save(recording: data, key: key, part: part)
                }
            }
            return nil
        }
        // Both parts are asked for at once: the short opening comes first, and the rest while it plays.
        let rest = parts.count > 1 ? Task { await fetch(2) } : nil
        isPreparing = true
        preparing = Task {
            let opening = await fetch(1)
            guard !Task.isCancelled else {
                rest?.cancel()
                return
            }
            isPreparing = false
            // Without the recording the bulletin is still read, in the iPhone's voice.
            let recording = opening.map { Recording(parts: parts, opening: $0, rest: rest) }
            if recording == nil { rest?.cancel() }
            await player.play(Self.reading(edition), recording: recording)
        }
    }
}

/// Bulletins and recordings of the current day only.
enum NewsCache {
    private static var folder: URL {
        let base = URL.cachesDirectory.appending(path: "News", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    static func edition(_ key: String) -> NewsEdition? {
        (try? Data(contentsOf: folder.appending(path: "\(key).json"))).flatMap { try? JSONDecoder().decode(NewsEdition.self, from: $0) }
    }

    static func save(_ edition: NewsEdition, key: String) {
        clear(keeping: String(key.prefix(10)))
        try? JSONEncoder().encode(edition).write(to: folder.appending(path: "\(key).json"), options: .atomic)
    }

    static func recording(_ key: String, part: Int) -> URL? {
        let file = folder.appending(path: "\(key)-\(part).mp3")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    static func save(recording: Data, key: String, part: Int) -> URL? {
        guard recording.count > 4000 else { return nil }
        let file = folder.appending(path: "\(key)-\(part).mp3")
        do {
            try recording.write(to: file, options: .atomic)
            return file
        } catch {
            return nil
        }
    }

    private static func clear(keeping day: String) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where !file.lastPathComponent.hasPrefix(day) { try? FileManager.default.removeItem(at: file) }
    }
}

/// The daily reminder: one repeating local notification, with nothing running in between.
public enum NewsReminder {
    public static let id = "news.daily"

    /// - Returns: `false` when notifications are not allowed.
    public static func schedule(minutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.title = localized("Your news briefing")
        content.body = localized("The last 24 hours, in under five minutes.")
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    public static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
