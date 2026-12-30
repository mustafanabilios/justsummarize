import CoreLogic
import Foundation
import SwiftData

/// Moves summaries between the SwiftData library and the plain snapshot that is synced.
@MainActor
enum SyncMapper {
    static func summaries(in context: ModelContext) -> [SyncSummary] {
        let all = (try? context.fetch(FetchDescriptor<Summary>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return all.map(dto)
    }

    private static func dto(_ summary: Summary) -> SyncSummary {
        SyncSummary(
            id: summary.id, createdAt: SyncCodec.stamp(summary.createdAt), title: summary.title, kind: summary.sourceKindRaw,
            sourceURL: summary.sourceURLString, mode: summary.modeRaw, length: summary.lengthRaw, language: summary.languageCode,
            engine: summary.engineRaw, goldenLine: summary.goldenLine, worthScore: summary.worthScore,
            worthReason: summary.worthReason, summary: summary.summaryText, keyPoints: summary.keyPoints,
            keyTerms: summary.keyTerms, isFavorite: summary.isFavorite, tags: summary.tags.map(\.name).sorted(),
            sourceText: summary.source?.text, pageCount: summary.source?.pageCount,
            durationSeconds: summary.source?.durationSeconds,
            flashcards: summary.flashcards.sorted { $0.order < $1.order }
                .map { SyncFlashcard(id: $0.id, question: $0.question, answer: $0.answer, order: $0.order) },
            messages: summary.messages.sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
                .map { SyncMessage(id: $0.id, createdAt: SyncCodec.stamp($0.createdAt), isUser: $0.isUser, text: $0.text, quotes: $0.quotes) })
    }

    /// Writes the changes from other devices into the library.
    static func apply(upserts: [SyncSummary], deletes: [UUID], in context: ModelContext) {
        for id in deletes {
            BriefArchive.remove(id)
            if let existing = SummaryStore.find(id, in: context) { context.delete(existing) }
        }
        for item in upserts {
            let summary: Summary
            if let existing = SummaryStore.find(item.id, in: context) {
                summary = existing
            } else {
                summary = Summary(id: item.id, createdAt: item.createdAt, title: item.title,
                                  kind: SourceKind(rawValue: item.kind) ?? .text, sourceURL: nil, options: SummaryOptions(),
                                  languageCode: item.language, engine: EngineKind(rawValue: item.engine) ?? .cloud,
                                  result: SummaryResult(goldenLine: "", worthScore: 0, worthReason: "", summary: "", keyPoints: [], keyTerms: []))
                context.insert(summary)
            }
            summary.createdAt = item.createdAt
            summary.title = item.title
            summary.sourceKindRaw = item.kind
            summary.sourceURLString = item.sourceURL
            summary.modeRaw = item.mode
            summary.lengthRaw = item.length
            summary.languageCode = item.language
            summary.engineRaw = item.engine
            summary.goldenLine = item.goldenLine
            summary.worthScore = item.worthScore
            summary.worthReason = item.worthReason
            summary.summaryText = item.summary
            summary.keyPoints = item.keyPoints
            summary.keyTerms = item.keyTerms
            summary.isFavorite = item.isFavorite

            if let text = item.sourceText {
                if let source = summary.source {
                    source.text = text
                    source.pageCount = item.pageCount
                    source.durationSeconds = item.durationSeconds
                } else {
                    let source = SourceDocument(text: text, pageCount: item.pageCount, durationSeconds: item.durationSeconds)
                    context.insert(source)
                    summary.source = source
                }
            } else if let source = summary.source {
                summary.source = nil
                context.delete(source)
            }

            for card in summary.flashcards { context.delete(card) }
            summary.flashcards = item.flashcards.map { card in
                let new = Flashcard(question: card.question, answer: card.answer, order: card.order)
                new.id = card.id
                context.insert(new)
                return new
            }
            for message in summary.messages { context.delete(message) }
            summary.messages = item.messages.map { message in
                let new = ChatMessage(isUser: message.isUser, text: message.text, quotes: message.quotes)
                new.id = message.id
                new.createdAt = message.createdAt
                context.insert(new)
                return new
            }

            summary.tags = []
            SummaryStore.setTags(item.tags, on: summary, in: context)
        }
        try? context.save()
    }
}
