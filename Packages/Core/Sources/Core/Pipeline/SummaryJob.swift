import Foundation
import Observation
import SwiftData

public enum JobInput: Sendable {
    /// Pasted text or a link; the parser decides.
    case raw(String)
    case pdf(data: Data, name: String)
    case pdfFile(URL)
    case images([Data])
    case audio(URL, language: String)
    case document(IngestedDocument)

    public var expectedKind: SourceKind {
        switch self {
        case .raw(let value):
            switch LinkParser.parse(value) {
            case .web: .article
            case .youtube: .youtube
            default: .text
            }
        case .pdf, .pdfFile: .pdf
        case .images: .scan
        case .audio: .audio
        case .document(let document): document.kind
        }
    }
}

public enum Ingestor {
    public static func read(_ input: JobInput, identity: CloudIdentity) async throws -> IngestedDocument {
        switch input {
        case .raw(let value):
            switch LinkParser.parse(value) {
            case .empty:
                throw AppError.invalidInput
            case .text(let text):
                return IngestedDocument(kind: .text, title: IngestedDocument.derivedTitle(from: text), text: text)
            case .web(let url):
                return try await URLReader.read(url)
            case .youtube(let id, let url):
                return try await YouTubeReader.read(videoID: id, url: url, identity: identity)
            }
        case .pdf(let data, let name):
            return try await PDFReader.read(data: data, name: name)
        case .pdfFile(let url):
            return try await PDFReader.read(fileURL: url)
        case .images(let images):
            return try await OCRReader.read(images: images)
        case .audio(let url, let language):
            return try await AudioTranscriber.read(fileURL: url, languageCode: language)
        case .document(let document):
            return document
        }
    }
}

/// One summary from input to saved result. Used by the app, the Share Extension and intents.
@MainActor
@Observable
public final class SummaryJob: Identifiable {
    public enum Phase: Equatable {
        case idle, reading, summarizing, done
        case needsConsent(OnDeviceBlocker)
        case paywall(PaywallReason)
        case failed(AppError)
    }

    public nonisolated let id = UUID()
    public private(set) var phase: Phase = .idle
    public private(set) var partial = PartialSummary()
    public private(set) var progress: Double = 0
    public private(set) var engineKind: EngineKind?
    public private(set) var document: IngestedDocument?
    public private(set) var language = "en"
    public private(set) var summary: Summary?
    public var options: SummaryOptions
    public let expectedKind: SourceKind

    @ObservationIgnored private let input: JobInput
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let credits: CreditLedger
    /// The saved summary being rewritten, whose first changes are free.
    @ObservationIgnored private let redoID: UUID?
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var forcedEngine: EngineKind?
    @ObservationIgnored private let prebaked: SummaryResult?
    @ObservationIgnored private let isDemo: Bool

    /// - Parameters:
    ///   - existing: re-summarize this record in place (mode switching).
    ///   - prebaked: bundled result used by the onboarding demo when the device model is unavailable.
    ///   - isDemo: the onboarding demo never costs a credit.
    public init(input: JobInput, options: SummaryOptions, context: ModelContext, settings: AppSettings = .shared,
                credits: CreditLedger = SharedContainer.credits, existing: Summary? = nil,
                prebaked: SummaryResult? = nil, isDemo: Bool = false) {
        self.input = input
        self.options = options
        self.context = context
        self.settings = settings
        self.credits = credits
        redoID = existing?.id
        self.prebaked = prebaked
        self.isDemo = isDemo
        summary = existing
        expectedKind = input.expectedKind
        if let existing {
            document = IngestedDocument(kind: existing.kind, title: existing.title, text: existing.source?.text ?? existing.summaryText,
                                        url: existing.sourceURL, pageCount: existing.source?.pageCount,
                                        durationSeconds: existing.source?.durationSeconds)
        }
    }

    public var isRunning: Bool { phase == .reading || phase == .summarizing }

    public func start() {
        task?.cancel()
        task = Task { await run() }
    }

    public func cancel() {
        task?.cancel()
        task = nil
        if isRunning { phase = .idle }
    }

    public func allowCloudAndRetry() {
        settings.hasCloudConsent = true
        start()
    }

    /// YouTube captions are read by the server, so consent comes before any reading.
    private var needsServerToRead: Bool {
        guard document == nil, case .raw(let value) = input, case .youtube = LinkParser.parse(value) else { return false }
        return true
    }

    public func stayOnDevice() {
        if needsServerToRead, !settings.hasCloudConsent {
            phase = .failed(.consentRequired)
            return
        }
        settings.enginePreference = .onDeviceOnly
        start()
    }

    public func retryInCloud() {
        forcedEngine = .cloud
        start()
    }

    public func run() async {
        partial = PartialSummary()
        progress = 0
        do {
            try await perform()
        } catch is CancellationError {
            phase = .idle
        } catch let error as AppError {
            phase = .failed(error)
        } catch {
            phase = .failed(Task.isCancelled ? .network : .generationFailed)
        }
    }

    private func perform() async throws {
        // The balance is checked before any work starts and charged only when the
        // summary is saved, so one that fails costs nothing.
        if !isDemo, !credits.canSummarize(redoing: redoID) {
            phase = .paywall(.outOfCredits)
            return
        }
        if needsServerToRead, !settings.hasCloudConsent, !MockEngine.isTestRun {
            phase = .needsConsent(.captionsNeedServer)
            return
        }
        phase = .reading
        let document: IngestedDocument
        if let cached = self.document {
            document = cached
        } else {
            document = try await Ingestor.read(input, identity: settings.identity)
            self.document = document
        }
        try Task.checkCancellation()
        guard !document.isTooShort else { throw AppError.sourceTooShort }

        let route = EngineProvider.route(sample: document.text, options: options, settings: settings)
        language = route.language
        let kind: EngineKind
        if let forcedEngine {
            guard settings.hasCloudConsent else {
                self.forcedEngine = nil
                phase = .needsConsent(.userPrefersCloud)
                return
            }
            kind = forcedEngine
        } else if isDemo {
            kind = .onDevice
        } else {
            switch route.decision {
            case .onDevice: kind = .onDevice
            case .cloud: kind = .cloud
            case .needsConsent(let blocker):
                phase = .needsConsent(blocker)
                return
            case .unavailable(let blocker):
                throw AppError.engineUnavailable(blocker)
            }
        }

        phase = .summarizing
        engineKind = kind
        let result: SummaryResult
        if isDemo, let prebaked, MockEngine.isPreviewSample || (!MockEngine.isTestRun && route.decision != .onDevice) {
            result = try await replay(prebaked)
        } else {
            let engine = try EngineProvider.engine(kind, settings: settings)
            let request = SummarizeRequest(document: document, options: options, language: language)
            var final: SummaryResult?
            do {
                for try await event in engine.summarize(request) {
                    switch event {
                    case .progress(let value): progress = value
                    case .partial(let value): partial = value
                    case .final(let value): final = value
                    }
                }
            } catch {
                guard isDemo, let prebaked, !(error is CancellationError) else { throw error }
                final = try await replay(prebaked)
            }
            try Task.checkCancellation()
            guard let final else { throw AppError.generationFailed }
            result = final
        }
        finish(result, document: document, kind: kind)
    }

    /// Reveals a ready-made result field by field, the same way a live stream arrives.
    private func replay(_ result: SummaryResult) async throws -> SummaryResult {
        partial.goldenLine = result.goldenLine
        try await Task.sleep(for: .milliseconds(450))
        partial.worthScore = result.worthScore
        partial.worthReason = result.worthReason
        try await Task.sleep(for: .milliseconds(350))
        partial.summary = result.summary
        for point in result.keyPoints {
            try await Task.sleep(for: .milliseconds(220))
            partial.keyPoints.append(point)
        }
        partial.keyTerms = result.keyTerms
        return result
    }

    private func finish(_ result: SummaryResult, document: IngestedDocument, kind: EngineKind) {
        partial = PartialSummary(result)
        progress = 1
        if isDemo {
            phase = .done
            return
        }
        let saved: Summary
        if let existing = summary {
            existing.apply(result, options: options, languageCode: language, engine: kind)
            try? context.save()
            saved = existing
        } else {
            saved = SummaryStore.insert(document: document, result: result, options: options,
                                        languageCode: language, engine: kind, in: context)
            summary = saved
            settings.savedSeconds += ReadingTime.savedSeconds(document: document, result: result, languageCode: language)
        }
        credits.recordSummary(redoing: redoID)
        settings.successCount += 1
        phase = .done
        let context = context
        Task {
            let tags = await AutoTagger.tags(for: result)
            guard saved.modelContext != nil else { return }
            SummaryStore.setTags(tags, on: saved, in: context)
        }
    }
}
