import Core
import CryptoKit
import Foundation
import SwiftData

/// Brings history over from the React Native app that shipped under the same bundle ID.
@MainActor
enum LegacyMigration {
    static func runIfNeeded(settings: AppSettings, context: ModelContext) async {
        guard !settings.legacyMigrationDone else { return }
        let items = await Task.detached(priority: .utility) { readLegacyHistory() }.value
        for item in items.prefix(500) {
            let document = IngestedDocument(kind: item.sourceURL == nil ? .text : .article, title: item.title,
                                            text: item.summary, url: item.sourceURL)
            let golden = item.goldenLine.isEmpty ? IngestedDocument.derivedTitle(from: item.summary, limit: 140) : item.goldenLine
            let result = SummaryResult(goldenLine: golden, worthScore: item.worthScore ?? -1, worthReason: "",
                                       summary: item.summary, keyPoints: item.keyPoints)
            let language = LanguageDetector.dominant(item.summary) ?? "en"
            SummaryStore.insert(document: document, result: result, options: SummaryOptions(), languageCode: language,
                                engine: .cloud, createdAt: item.createdAt ?? Date(), in: context)
        }
        settings.legacyMigrationDone = true
    }

    private nonisolated static func readLegacyHistory() -> [LegacySummary] {
        let files = FileManager.default
        var roots: [URL] = []
        if let support = files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            roots.append(support)
            if let bundle = Bundle.main.bundleIdentifier { roots.append(support.appending(path: bundle)) }
        }
        roots += files.urls(for: .documentDirectory, in: .userDomainMask)

        var results: [LegacySummary] = []
        for root in roots {
            for folder in ["RCTAsyncLocalStorage_V1", "RCTAsyncLocalStorage"] {
                let directory = root.appending(path: folder)
                guard let manifest = try? Data(contentsOf: directory.appending(path: "manifest.json")) else { continue }
                results += LegacyImporter.parse(manifest: manifest) { key in
                    // Large values live in files named after the MD5 of their key.
                    let name = Insecure.MD5.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
                    return try? Data(contentsOf: directory.appending(path: name))
                }
            }
        }
        return results
    }
}
