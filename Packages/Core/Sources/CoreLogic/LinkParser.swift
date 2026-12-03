import Foundation

public enum ParsedInput: Sendable, Equatable {
    case empty
    case text(String)
    case web(URL)
    case youtube(id: String, url: URL)
}

public enum LinkParser {
    public static func parse(_ raw: String) -> ParsedInput {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        if let url = singleURL(trimmed) { return classify(url) }
        // Apps often share "Look at this https://…". A short text with one link means the link.
        if trimmed.count < 280 {
            let links = trimmed.split(whereSeparator: \.isWhitespace).compactMap { token -> URL? in
                token.lowercased().hasPrefix("http") ? singleURL(String(token)) : nil
            }
            if links.count == 1, let url = links.first { return classify(url) }
        }
        return .text(trimmed)
    }

    private static func classify(_ url: URL) -> ParsedInput {
        if let id = youtubeID(from: url) { return .youtube(id: id, url: url) }
        return .web(url)
    }

    static func singleURL(_ string: String) -> URL? {
        guard !string.contains(where: \.isWhitespace) else { return nil }
        let lower = string.lowercased()
        let candidate: String
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            candidate = string
        } else {
            guard !string.contains("@"), !string.contains("://") else { return nil }
            let host = string.split(separator: "/", maxSplits: 1).first.map(String.init) ?? ""
            let labels = host.split(separator: ".", omittingEmptySubsequences: false)
            guard labels.count >= 2, labels.allSatisfy({ !$0.isEmpty }),
                  let tld = labels.last, tld.count >= 2, tld.allSatisfy({ $0.isASCII && $0.isLetter }),
                  host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") })
            else { return nil }
            candidate = "https://" + string
        }
        let url = URL(string: candidate)
            ?? candidate.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap { URL(string: $0) }
        guard let url, let host = url.host, host.contains(".") else { return nil }
        return url
    }

    public static func youtubeID(from url: URL) -> String? {
        guard var host = url.host?.lowercased() else { return nil }
        for prefix in ["www.", "m.", "music."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
        }
        let parts = url.path.split(separator: "/").map(String.init)
        var candidate: String?
        if host == "youtu.be" {
            candidate = parts.first
        } else if host == "youtube.com" || host == "youtube-nocookie.com" {
            if parts.first == "watch" {
                candidate = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first { $0.name == "v" }?.value
            } else if parts.count >= 2, ["shorts", "live", "embed", "v"].contains(parts[0]) {
                candidate = parts[1]
            }
        }
        guard let id = candidate, id.count == 11,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
        else { return nil }
        return id
    }
}
