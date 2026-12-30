import Foundation
import SwiftData

public enum Persistence {
    public static var schema: Schema { Schema([Summary.self, SourceDocument.self, Flashcard.self, ChatMessage.self, Tag.self]) }

    /// One container per process, stored in the App Group so the extension and intents can write.
    public static let shared: ModelContainer = {
        do {
            return try makeContainer(inMemory: CommandLine.arguments.contains("-inMemoryStore"))
        } catch {
            // A broken store must not brick the app: run in memory and keep the file for recovery.
            do { return try makeContainer(inMemory: true) } catch { fatalError("SwiftData schema is invalid: \(error)") }
        }
    }()

    public static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        // Never CloudKit: with an iCloud container in the entitlements SwiftData would otherwise try to sync through
        // it by itself, and this schema (unique ids, non-optional fields) can't. Sync is one file in iCloud Drive.
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else if SharedContainer.url != nil {
            configuration = ModelConfiguration(schema: schema, groupContainer: .identifier(AppConfig.appGroup), cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

@MainActor
public enum SummaryStore {
    @discardableResult
    public static func insert(document: IngestedDocument, result: SummaryResult, options: SummaryOptions,
                              languageCode: String, engine: EngineKind, createdAt: Date = Date(),
                              in context: ModelContext) -> Summary {
        let title = document.title.isEmpty ? IngestedDocument.derivedTitle(from: document.text) : document.title
        let summary = Summary(createdAt: createdAt, title: title, kind: document.kind, sourceURL: document.url,
                              options: options, languageCode: languageCode, engine: engine, result: result)
        context.insert(summary)
        let source = SourceDocument(text: document.text, pageCount: document.pageCount, durationSeconds: document.durationSeconds)
        context.insert(source)
        summary.source = source
        try? context.save()
        return summary
    }

    public static func setTags(_ names: [String], on summary: Summary, in context: ModelContext) {
        var tags: [Tag] = []
        for raw in names.prefix(3) {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
            guard !name.isEmpty, name.count <= 30, !tags.contains(where: { $0.name == name }) else { continue }
            let descriptor = FetchDescriptor<Tag>(predicate: #Predicate { $0.name == name })
            if let existing = try? context.fetch(descriptor).first {
                tags.append(existing)
            } else {
                let tag = Tag(name: name)
                context.insert(tag)
                tags.append(tag)
            }
        }
        summary.tags = tags
        summary.rebuildSearchText()
        try? context.save()
    }

    public static func latest(in context: ModelContext) -> Summary? {
        var descriptor = FetchDescriptor<Summary>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    public static func find(_ id: UUID, in context: ModelContext) -> Summary? {
        var descriptor = FetchDescriptor<Summary>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    public static func delete(_ summary: Summary, in context: ModelContext) {
        BriefArchive.remove(summary.id)
        context.delete(summary)
        try? context.save()
    }
}
