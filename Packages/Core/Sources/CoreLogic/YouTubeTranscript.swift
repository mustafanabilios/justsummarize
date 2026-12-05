import Foundation

/// Pure parsing for reading a YouTube video's public captions as text. No video or audio is ever
/// requested. The network calls live in `YouTubeReader` (Core); everything here is testable on Linux.
public enum YouTubeTranscript {
    public struct Track: Sendable, Equatable {
        public var baseURL: String
        public var languageCode: String
        public var isAutomatic: Bool

        public init(baseURL: String, languageCode: String, isAutomatic: Bool) {
            self.baseURL = baseURL
            self.languageCode = languageCode
            self.isAutomatic = isAutomatic
        }
    }

    public struct Page: Sendable, Equatable {
        public var title: String?
        public var durationSeconds: Double?
        public var tracks: [Track]
        public var apiKey: String?
        public var clientVersion: String?
        /// The token for the transcript panel, which works where caption files need a proof-of-origin token.
        public var transcriptParams: String?
        public var isLoginRequired: Bool
    }

    // MARK: Watch page

    public static func page(fromHTML html: String) -> Page {
        let player = extractJSON(html, after: "ytInitialPlayerResponse =") ?? extractJSON(html, after: "ytInitialPlayerResponse\":")
        var page = Page(title: nil, durationSeconds: nil, tracks: [], apiKey: firstMatch(#""INNERTUBE_API_KEY":\s*"([A-Za-z0-9_-]+)""#, in: html),
                        clientVersion: firstMatch(#""INNERTUBE_CLIENT_VERSION":\s*"([0-9.]+)""#, in: html),
                        transcriptParams: firstMatch(#""getTranscriptEndpoint":\s*\{\s*"params":\s*"([^"]+)""#, in: html),
                        isLoginRequired: false)
        if let player { apply(player: player, to: &page) }
        return page
    }

    /// Reads title, length and caption tracks from a player response (watch page or InnerTube).
    public static func apply(player: [String: Any], to page: inout Page) {
        let details = player["videoDetails"] as? [String: Any]
        if let title = details?["title"] as? String, !title.isEmpty { page.title = title }
        if let length = (details?["lengthSeconds"] as? String).flatMap(Double.init) ?? details?["lengthSeconds"] as? Double, length > 0 {
            page.durationSeconds = length
        }
        let status = (player["playabilityStatus"] as? [String: Any])?["status"] as? String
        page.isLoginRequired = status == "LOGIN_REQUIRED"
        let renderer = (player["captions"] as? [String: Any])?["playerCaptionsTracklistRenderer"] as? [String: Any]
        let raw = renderer?["captionTracks"] as? [[String: Any]] ?? []
        let tracks = raw.compactMap { item -> Track? in
            guard let url = item["baseUrl"] as? String, let code = item["languageCode"] as? String else { return nil }
            return Track(baseURL: url, languageCode: code, isAutomatic: (item["kind"] as? String) == "asr")
        }
        if !tracks.isEmpty { page.tracks = tracks }
    }

    /// Prefers human captions in the reader's language, then any human captions, then automatic ones.
    public static func pickTrack(_ tracks: [Track], preferred: String) -> Track? {
        let base = preferred.split(separator: "-").first.map(String.init) ?? preferred
        func matches(_ track: Track) -> Bool { track.languageCode.split(separator: "-").first.map(String.init) == base }
        return tracks.first { matches($0) && !$0.isAutomatic }
            ?? tracks.first { !$0.isAutomatic }
            ?? tracks.first(where: matches)
            ?? tracks.first
    }

    /// A caption track as JSON (`fmt=json3`), forcing the host to youtube.com.
    public static func captionURL(_ track: Track, format: String?) -> URL? {
        guard var components = URLComponents(string: track.baseURL.hasPrefix("/") ? "https://www.youtube.com" + track.baseURL : track.baseURL),
              components.host == "www.youtube.com" || components.host == "youtube.com" else { return nil }
        var items = (components.queryItems ?? []).filter { $0.name != "fmt" }
        if let format { items.append(URLQueryItem(name: "fmt", value: format)) }
        components.queryItems = items
        return components.url
    }

    // MARK: Caption bodies

    public static func text(fromJSON3 data: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let events = root["events"] as? [[String: Any]] else { return "" }
        let pieces = events.map { event in
            ((event["segs"] as? [[String: Any]]) ?? []).compactMap { $0["utf8"] as? String }.joined()
        }
        return tidy(pieces.joined(separator: " "))
    }

    /// Both the classic `<text>` format and the newer `<p>` (srv3) format.
    public static func text(fromXML xml: String) -> String {
        let pattern = #"<(?:text|p)\b[^>]*>(.*?)</(?:text|p)>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return "" }
        let range = NSRange(xml.startIndex..., in: xml)
        let pieces = regex.matches(in: xml, range: range).compactMap { match -> String? in
            guard let inner = Range(match.range(at: 1), in: xml) else { return nil }
            let stripped = String(xml[inner]).replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            // Some tracks escape twice (&amp;#39;).
            return decodeEntities(decodeEntities(stripped))
        }
        return tidy(pieces.joined(separator: " "))
    }

    /// The transcript panel's response. Walks the whole tree, so small layout changes don't break it.
    public static func text(fromTranscriptResponse data: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) else { return "" }
        var pieces: [String] = []
        collect(root, into: &pieces)
        return tidy(pieces.joined(separator: " "))
    }

    private static func collect(_ node: Any, into pieces: inout [String]) {
        if let dictionary = node as? [String: Any] {
            if let segment = dictionary["transcriptSegmentRenderer"] as? [String: Any] {
                let runs = ((segment["snippet"] as? [String: Any])?["runs"] as? [[String: Any]]) ?? []
                let line = runs.compactMap { $0["text"] as? String }.joined()
                if !line.isEmpty { pieces.append(line) }
                return
            }
            if let cue = dictionary["transcriptCueRenderer"] as? [String: Any] {
                let content = cue["cue"] as? [String: Any]
                if let simple = content?["simpleText"] as? String {
                    pieces.append(simple)
                } else if let runs = content?["runs"] as? [[String: Any]] {
                    pieces.append(runs.compactMap { $0["text"] as? String }.joined())
                }
                return
            }
            for key in dictionary.keys.sorted() { collect(dictionary[key]!, into: &pieces) }
        } else if let array = node as? [Any] {
            for item in array { collect(item, into: &pieces) }
        }
    }

    // MARK: Requests

    /// The body for `youtubei/v1/get_transcript`.
    public static func transcriptRequestBody(params: String, clientVersion: String?, language: String) -> Data {
        let body: [String: Any] = [
            "context": ["client": ["clientName": "WEB", "clientVersion": clientVersion ?? "2.20251201.01.00", "hl": language]],
            "params": params,
        ]
        return (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
    }

    /// The body for `youtubei/v1/player` with the Android client, whose caption files need no extra token.
    public static func playerRequestBody(videoID: String, language: String) -> Data {
        let body: [String: Any] = [
            "context": ["client": ["clientName": "ANDROID", "clientVersion": "20.10.38", "hl": language]],
            "videoId": videoID,
        ]
        return (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
    }

    // MARK: Helpers

    /// The JSON object that follows `marker`, matching braces outside strings.
    public static func extractJSON(_ text: String, after marker: String) -> [String: Any]? {
        guard let markerRange = text.range(of: marker),
              let start = text[markerRange.upperBound...].firstIndex(of: "{") else { return nil }
        var depth = 0
        var inString = false
        var escaped = false
        var index = start
        while index < text.endIndex {
            let character = text[index]
            if inString {
                if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { inString = false }
            } else if character == "\"" {
                inString = true
            } else if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth == 0 {
                    let json = String(text[start...index])
                    return (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any]
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    static func decodeEntities(_ text: String) -> String {
        var result = text
        for (entity, value) in [("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " ")] {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        if let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9A-Fa-f]+);") {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed()
            for match in matches {
                guard let whole = Range(match.range, in: result), let hexRange = Range(match.range(at: 1), in: result),
                      let digits = Range(match.range(at: 2), in: result) else { continue }
                let radix = result[hexRange].isEmpty ? 10 : 16
                if let code = UInt32(result[digits], radix: radix), let scalar = Unicode.Scalar(code) {
                    result.replaceSubrange(whole, with: String(Character(scalar)))
                }
            }
        }
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }

    static func tidy(_ text: String) -> String {
        text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
