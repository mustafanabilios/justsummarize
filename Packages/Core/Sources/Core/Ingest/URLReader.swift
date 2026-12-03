import Foundation

public enum URLReader {
    private static let maximumBytes = 8_000_000

    public static func read(_ url: URL) async throws -> IngestedDocument {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
                         forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/pdf;q=0.9,text/plain;q=0.8", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw CancellationError()
            case .notConnectedToInternet, .dataNotAllowed: throw AppError.offline
            default: throw AppError.network
            }
        }
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            throw AppError.pageUnreadable
        }

        let mime = response.mimeType?.lowercased() ?? ""
        if mime == "application/pdf" || data.starts(with: Data("%PDF".utf8)) {
            var document = try await PDFReader.read(data: data, name: url.deletingPathExtension().lastPathComponent)
            document.url = url
            return document
        }
        guard data.count <= maximumBytes else { throw AppError.sourceTooLarge }
        let html = decode(data, encodingName: response.textEncodingName)
        if mime == "text/plain" {
            return IngestedDocument(kind: .article, title: IngestedDocument.derivedTitle(from: html), text: html, url: url)
        }
        guard mime.isEmpty || mime.contains("html") || mime.contains("xml") else { throw AppError.unsupportedFile }
        let article = Readability.extract(html: html)
        guard article.text.count >= IngestedDocument.minimumCharacters else { throw AppError.pageUnreadable }
        return IngestedDocument(kind: .article, title: article.title.isEmpty ? (url.host ?? "") : article.title,
                                text: article.text, url: url)
    }

    private static func decode(_ data: Data, encodingName: String?) -> String {
        if let encodingName {
            let cfEncoding = CFStringConvertIANACharSetNameToEncoding(encodingName as CFString)
            if cfEncoding != kCFStringEncodingInvalidId {
                let encoding = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
                if let string = String(data: data, encoding: encoding) { return string }
            }
        }
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        // Older Arabic sites often use windows-1256 without declaring it in the headers.
        let head = String(decoding: data.prefix(2048), as: UTF8.self).lowercased()
        if head.contains("windows-1256") {
            let arabic = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.windowsArabic.rawValue))
            if let string = String(data: data, encoding: String.Encoding(rawValue: arabic)) { return string }
        }
        return String(decoding: data, as: UTF8.self)
    }
}
