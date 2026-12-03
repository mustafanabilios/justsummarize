import Core
import Foundation
import SwiftData

/// Invented content for UI tests and screenshots. No personal data.
@MainActor
enum DemoData {
    /// Adds whichever samples are missing, spread over several days.
    static func seed(in context: ModelContext) {
        let existing = Set(((try? context.fetch(FetchDescriptor<Summary>())) ?? []).map(\.title))
        let arabic = Locale.current.language.languageCode?.identifier == "ar"
        let code = arabic ? "ar" : "en"
        let samples: [(SourceKind, String, Int)] = arabic
            ? [(.pdf, "دليل النوم الصحي للطلاب", 8), (.youtube, "محاضرة: كيف نتعلم", 6), (.article, SampleContent.article(languageCode: "ar").title, 7)]
            : [(.pdf, "A student guide to healthy sleep", 8), (.youtube, "Lecture: how we learn", 6), (.article, SampleContent.article(languageCode: "en").title, 7)]
        let hoursAgo: [Double] = [9 * 24, 26, 1]
        for (index, sample) in samples.enumerated() where !existing.contains(sample.1) {
            var result = SampleContent.result(languageCode: code)
            result.worthScore = sample.2
            let document = IngestedDocument(kind: sample.0, title: sample.1, text: SampleContent.article(languageCode: code).text)
            let summary = SummaryStore.insert(document: document, result: result, options: SummaryOptions(), languageCode: code,
                                              engine: .onDevice, createdAt: Date().addingTimeInterval(-hoursAgo[index] * 3600),
                                              in: context)
            SummaryStore.setTags(Array(result.keyTerms.prefix(1)), on: summary, in: context)
        }
    }
}
