import AppIntents
import Core
import Foundation
import SwiftData

struct IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    let key: String

    var localizedStringResource: LocalizedStringResource {
        LocalizedStringResource(String.LocalizationValue(key))
    }
}

@MainActor
private enum IntentRunner {
    static func summarize(_ input: JobInput) async throws -> String {
        let job = SummaryJob(input: input, options: AppSettings.shared.defaultOptions,
                             context: Persistence.shared.mainContext)
        await job.run()
        switch job.phase {
        case .done:
            guard let result = job.summary?.result else { throw IntentFailure(key: AppError.generationFailed.messageKey) }
            return result.goldenLine + "\n\n" + result.keyPoints.map { "• " + $0 }.joined(separator: "\n")
        case .needsConsent:
            throw IntentFailure(key: AppError.consentRequired.messageKey)
        case .paywall:
            throw IntentFailure(key: AppError.limitReached.messageKey)
        case .failed(let error):
            throw IntentFailure(key: error.messageKey)
        case .idle, .reading, .summarizing:
            throw IntentFailure(key: AppError.generationFailed.messageKey)
        }
    }
}

struct SummarizeTextIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Text"
    static let description = IntentDescription("Summarizes text and saves it to your library.")

    @Parameter(title: "Text", inputOptions: String.IntentInputOptions(multiline: true))
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let output = try await IntentRunner.summarize(.raw(text))
        return .result(value: output, dialog: "\(output)")
    }
}

struct SummarizeURLIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Link"
    static let description = IntentDescription("Summarizes a web page and saves it to your library.")

    @Parameter(title: "Link")
    var url: URL

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let output = try await IntentRunner.summarize(.raw(url.absoluteString))
        return .result(value: output, dialog: "\(output)")
    }
}

struct OpenLastSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Last Summary"
    static let description = IntentDescription("Opens your most recent summary.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        DeepLinkCenter.shared.openLastSummary = true
        return .result()
    }
}

struct JustSummarizeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SummarizeTextIntent(),
                    phrases: ["Summarize with \(.applicationName)", "Summarize text with \(.applicationName)"],
                    shortTitle: "Summarize Text", systemImageName: "text.quote")
        AppShortcut(intent: SummarizeURLIntent(),
                    phrases: ["Summarize a link with \(.applicationName)"],
                    shortTitle: "Summarize Link", systemImageName: "link")
        AppShortcut(intent: OpenLastSummaryIntent(),
                    phrases: ["Open my last summary in \(.applicationName)"],
                    shortTitle: "Open Last Summary", systemImageName: "clock.arrow.circlepath")
    }
}
