import Foundation
import FoundationModels

@Generable
struct GeneratedTags {
    @Guide(description: "One to three short topic tags", .maximumCount(3))
    var tags: [String]
}

public enum AutoTagger {
    /// Tags on device only. Falls back to the summary's key terms when the model is unavailable.
    public static func tags(for result: SummaryResult) async -> [String] {
        let model = SystemLanguageModel(useCase: .contentTagging)
        if model.isAvailable {
            let session = LanguageModelSession(model: model, instructions: Prompts.tagInstructions)
            let text = String((result.goldenLine + "\n" + result.summary).prefix(1500))
            if let response = try? await session.respond(to: text, generating: GeneratedTags.self),
               !response.content.tags.isEmpty {
                return response.content.tags
            }
        }
        return Array(result.keyTerms.filter { $0.count <= 24 }.prefix(2))
    }
}
