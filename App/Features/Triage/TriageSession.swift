import Core
import Observation
import SwiftData
import SwiftUI

/// Runs a pile of links through the normal summary pipeline, two at a time, and keeps the results
/// for the ranked list. Every link is an ordinary saved summary: credits are charged per success,
/// exactly as for one link, and a link that fails costs nothing.
@MainActor
@Observable
final class TriageSession {
    struct Outcome: Equatable {
        let summaryID: UUID
        let title: String
        let goldenLine: String
        let score: Int
        /// Reading (or running) time of the whole source.
        let sourceMinutes: Double
    }

    enum State: Equatable {
        case waiting, working
        case done(Outcome)
        case failed(AppError)
        /// Not started because the balance ran out.
        case needsCredits
        /// Waiting for the person to allow the cloud (or stay on this iPhone).
        case needsConsent(OnDeviceBlocker)
    }

    struct Item: Identifiable, Equatable {
        let id = UUID()
        let url: URL
        var state: State = .waiting

        var outcome: Outcome? { if case .done(let value) = state { value } else { nil } }
        var host: String {
            var host = url.host ?? url.absoluteString
            if host.hasPrefix("www.") { host.removeFirst(4) }
            return host
        }
    }

    private(set) var items: [Item]
    private(set) var isRunning = false
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var queue: [Int] = []
    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var context: ModelContext?

    /// Triage favours speed: a Quick TL;DR is enough to judge a source, and opening one lets the
    /// person switch to any other mode (the first changes of a summary are free).
    static let options = SummaryOptions(mode: .tldr, length: .short)
    private static let parallel = 2

    init(links: [URL]) {
        items = links.map { Item(url: $0) }
    }

    /// A session that already has its answers (screenshots).
    init(items: [Item]) {
        self.items = items
    }

    /// Links that have an answer, good or bad.
    var finished: Int { items.filter { $0.state != .waiting && $0.state != .working }.count }
    var total: Int { items.count }
    var isComplete: Bool { !isRunning && !items.contains { $0.state == .waiting || $0.state == .working } }
    var ranked: [Item] { Triage.ranked(items.filter { $0.outcome != nil }, score: { $0.outcome?.score }) }
    var failed: [Item] { items.filter { if case .failed = $0.state { true } else { false } } }
    var needingCredits: [Item] { items.filter { $0.state == .needsCredits } }
    var consentBlocker: OnDeviceBlocker? {
        for item in items { if case .needsConsent(let blocker) = item.state { return blocker } }
        return nil
    }
    var pending: [Item] { items.filter { $0.state == .waiting || $0.state == .working } }

    /// Reading time the pile says you can leave: the whole sources marked Skim or Skip.
    var minutesSpared: Double {
        ranked.filter { WorthVerdict(score: $0.outcome?.score ?? 0) != .read }.reduce(0) { $0 + ($1.outcome?.sourceMinutes ?? 0) }
    }

    func items(for verdict: WorthVerdict) -> [Item] {
        ranked.filter { WorthVerdict(score: $0.outcome?.score ?? 0) == verdict }
    }

    /// Queues every open link the balance covers and runs the queue. Safe to call while running:
    /// new links join the queue that is already draining.
    func start(model: AppModel, context: ModelContext) {
        self.model = model
        self.context = context
        let working = items.filter { $0.state == .working }.count
        let open = items.indices.filter { index in
            (items[index].state == .waiting || items[index].state == .needsCredits) && !queue.contains(index)
        }
        // Links past the balance wait for credits instead of failing one by one. Links already
        // queued or running hold a credit of their own.
        let allowed = Triage.runnable(count: open.count, balance: model.balance - working - queue.count,
                                      isUnlimited: model.isUnlimited)
        for (n, index) in open.enumerated() {
            items[index].state = n < allowed ? .waiting : .needsCredits
            if n < allowed { queue.append(index) }
        }
        guard !isRunning, !queue.isEmpty else { return }
        isRunning = true
        task = Task { [weak self] in
            // Re-checked after each pass, with no suspension before isRunning is cleared,
            // so a link queued as the last worker finishes is never left behind.
            while let self, !self.queue.isEmpty, !Task.isCancelled { await self.drain() }
            self?.isRunning = false
            self?.model?.refreshUsage()
        }
    }

    func retry(_ id: UUID, model: AppModel, context: ModelContext) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = .waiting
        start(model: model, context: context)
    }

    /// The person allowed the cloud: run every link that was waiting for it.
    func allowCloud(model: AppModel, context: ModelContext) {
        model.settings.hasCloudConsent = true
        for index in items.indices { if case .needsConsent = items[index].state { items[index].state = .waiting } }
        start(model: model, context: context)
    }

    /// The person chose to stay on this iPhone: links that need the server can't be read.
    func stayOnDevice() {
        for index in items.indices {
            guard case .needsConsent(let blocker) = items[index].state else { continue }
            items[index].state = .failed(blocker == .captionsNeedServer ? .consentRequired : .engineUnavailable(blocker))
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        queue.removeAll()
        isRunning = false
        for index in items.indices where items[index].state == .working { items[index].state = .waiting }
    }

    private func drain() async {
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<Self.parallel { group.addTask { await self.work() } }
        }
    }

    /// One of the parallel workers: takes the next link until the queue is empty.
    private func work() async {
        while !Task.isCancelled, !queue.isEmpty {
            await process(queue.removeFirst())
        }
    }

    private func process(_ index: Int) async {
        guard items.indices.contains(index), !Task.isCancelled, let model, let context else { return }
        items[index].state = .working
        let job = SummaryJob(input: .raw(items[index].url.absoluteString), options: Self.options, context: context,
                             settings: model.settings, credits: model.credits)
        await job.run()
        guard items.indices.contains(index) else { return }
        switch job.phase {
        case .done:
            if let summary = job.summary {
                let seconds = job.document.map { $0.durationSeconds ?? ReadingTime.seconds(for: $0.text, languageCode: job.language) } ?? 0
                items[index].state = .done(Outcome(summaryID: summary.id, title: summary.title,
                                                   goldenLine: summary.goldenLine, score: summary.worthScore,
                                                   sourceMinutes: seconds / 60))
            } else {
                items[index].state = .failed(.generationFailed)
            }
        case .failed(let error):
            items[index].state = .failed(error)
        case .paywall:
            items[index].state = .needsCredits
        case .needsConsent(let blocker):
            items[index].state = .needsConsent(blocker)
        case .idle, .reading, .summarizing:
            items[index].state = .waiting
        }
    }
}
