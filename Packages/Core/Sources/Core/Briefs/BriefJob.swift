import CoreLogic
import Foundation
import Observation
import SwiftData
import SwiftUI

/// One brief from a subject to a saved page. It belongs to the app, not to a screen, so people can
/// listen to the news or read something else while it is written.
@MainActor
@Observable
public final class BriefJob: Identifiable {
    public enum Phase: Equatable {
        case writing
        case done(UUID)
        case failed(AppError)
    }

    public nonisolated let id = UUID()
    public let topic: String
    public let kind: BriefKind
    public let language: String
    public private(set) var phase: Phase = .writing
    /// The sources being read, once found.
    public private(set) var reading: [BriefEvent.Reading] = []
    /// The brief so far: every line in it is already checked, and lines are only ever added.
    public private(set) var draft: Brief?

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let credits: CreditLedger
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private var task: Task<Void, Never>?

    public init(topic: String, kind: BriefKind, language: String, context: ModelContext,
                settings: AppSettings = .shared, credits: CreditLedger = SharedContainer.credits) {
        self.topic = topic
        self.kind = kind
        self.language = language
        self.context = context
        self.settings = settings
        self.credits = credits
    }

    public func start() {
        task?.cancel()
        phase = .writing
        reading = []
        draft = nil
        task = Task { await run() }
    }

    public func cancel() {
        task?.cancel()
        task = nil
    }

    private func run() async {
        do {
            let brief: Brief
            if MockEngine.isTestRun {
                brief = topic.localizedCaseInsensitiveContains("moon") ? BriefSamples.story(language: language) : BriefSamples.brief(language: language)
                try await Task.sleep(for: .milliseconds(500))
                show(BriefEvent(reading: brief.sources.map { .init(title: $0.title, publisher: $0.publisher) }))
                try await Task.sleep(for: .milliseconds(500))
                // As it comes from the server: the beginning first.
                var beginning = brief
                beginning.sections = []
                beginning.traps = []
                beginning.questions = []
                show(BriefEvent(brief: beginning))
                try await Task.sleep(for: .milliseconds(1500))
            } else {
                brief = try await BriefService(settings: settings).brief(topic: topic, kind: kind, language: language) { [weak self] in self?.show($0) }
            }
            try Task.checkCancellation()
            // Under the job's own id, so a page that is open on the draft simply becomes the finished one.
            Self.save(brief, id: id, language: language, in: context)
            // Charged only now that the brief is on the iPhone.
            credits.recordSummary()
            settings.successCount += 1
            phase = .done(id)
        } catch is CancellationError {
            return
        } catch let error as AppError {
            phase = .failed(error)
        } catch {
            phase = .failed(.generationFailed)
        }
    }

    private func show(_ event: BriefEvent) {
        guard phase == .writing, task != nil else { return }
        if let reading = event.reading { withAnimation(Motion.gentle) { self.reading = reading } }
        if let brief = event.brief { withAnimation(Motion.gentle) { draft = brief } }
    }

    /// Saved as an ordinary summary, so History, search, Ask and Flashcards treat it like the rest.
    @discardableResult
    public static func save(_ brief: Brief, id: UUID? = nil, language: String, in context: ModelContext) -> UUID {
        let labels = Brief.Labels.current
        let document = IngestedDocument(kind: .topic, title: brief.title, text: brief.plainText(labels: labels, includesSources: false))
        let summary = SummaryStore.insert(document: document, result: brief.summary(labels: labels),
                                          options: SummaryOptions(mode: .study, length: .detailed, language: language),
                                          languageCode: language, engine: .cloud, in: context)
        if let id {
            summary.id = id
            try? context.save()
        }
        BriefArchive.save(brief, for: summary.id)
        return summary.id
    }
}
