import Foundation
import PDFKit
import UIKit

public enum PDFReader {
    public static let maximumPages = 300
    private static let maximumOCRPages = 40

    public static func read(fileURL: URL) async throws -> IngestedDocument {
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer { if scoped { fileURL.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else { throw AppError.unsupportedFile }
        return try await read(data: data, name: fileURL.deletingPathExtension().lastPathComponent)
    }

    /// Extracts page by page off the main actor, with cancellation.
    public static func read(data: Data, name: String) async throws -> IngestedDocument {
        let task = Task.detached(priority: .userInitiated) {
            try await extract(data: data, name: name)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private static func extract(data: Data, name: String) async throws -> IngestedDocument {
        guard let pdf = PDFDocument(data: data) else { throw AppError.unsupportedFile }
        if pdf.isLocked { throw AppError.lockedPDF }
        let count = pdf.pageCount
        guard count > 0 else { throw AppError.noTextFound }
        guard count <= maximumPages else { throw AppError.sourceTooLarge }

        var pages: [String] = []
        for index in 0..<count {
            try Task.checkCancellation()
            let text = autoreleasepool { pdf.page(at: index)?.string ?? "" }
            pages.append(text)
        }
        var text = pages.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)

        // A scanned PDF has pages but no text layer.
        if text.count < IngestedDocument.minimumCharacters {
            var recognized: [String] = []
            for index in 0..<min(count, maximumOCRPages) {
                try Task.checkCancellation()
                guard let page = pdf.page(at: index) else { continue }
                let image = page.thumbnail(of: CGSize(width: 1600, height: 2200), for: .mediaBox)
                guard let png = image.pngData() else { continue }
                recognized.append(try await OCRReader.text(in: png))
            }
            text = recognized.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !text.isEmpty else { throw AppError.noTextFound }

        let metadataTitle = (pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)?
            .trimmingCharacters(in: .whitespaces)
        let title = metadataTitle.flatMap { $0.isEmpty ? nil : $0 } ?? name
        return IngestedDocument(kind: .pdf, title: title, text: text, pageCount: count)
    }
}
