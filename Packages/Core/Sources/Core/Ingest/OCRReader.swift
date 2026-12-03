import Foundation
import Vision

public enum OCRReader {
    public static func text(in imageData: Data) async throws -> String {
        // Document recognition keeps reading order and paragraphs; plain text recognition covers more scripts.
        if let documents = try? await RecognizeDocumentsRequest().perform(on: imageData),
           let transcript = documents.first?.document.text.transcript,
           !transcript.isEmpty {
            return transcript
        }
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        let observations = try await request.perform(on: imageData)
        return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    public static func read(images: [Data]) async throws -> IngestedDocument {
        var pages: [String] = []
        for image in images {
            try Task.checkCancellation()
            pages.append(try await text(in: image))
        }
        let text = pages.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AppError.noTextFound }
        return IngestedDocument(kind: .scan, title: IngestedDocument.derivedTitle(from: text), text: text,
                                pageCount: images.count)
    }
}
