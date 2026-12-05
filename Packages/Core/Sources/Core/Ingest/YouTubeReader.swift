import Foundation

/// Text only: reads a video's public captions. No video or audio is ever fetched.
///
/// The captions are read from this iPhone first, because YouTube often refuses server
/// addresses. If that fails, the Worker tries (and can use a licensed transcript service).
public enum YouTubeReader {
    private static let flagKey = "remote.youtubeEnabled"

    /// The remote kill switch. Uses the last known value when the server can't be reached.
    public static func isEnabled() async -> Bool {
        let defaults = SharedContainer.defaults
        guard let base = AppConfig.cloudBaseURL else { return true }
        if let config: CloudConfig = try? await CloudClient(baseURL: base).get("v1/config") {
            defaults.set(config.youtubeEnabled, forKey: flagKey)
            return config.youtubeEnabled
        }
        return defaults.object(forKey: flagKey) as? Bool ?? true
    }

    public static func read(videoID: String, url: URL, identity: CloudIdentity) async throws -> IngestedDocument {
        guard await isEnabled() else { throw AppError.youtubeUnavailable }
        let language = Locale.current.language.languageCode?.identifier ?? "en"
        var deviceError: AppError?
        do {
            let found = try await OnDevice.read(videoID: videoID, language: language)
            return IngestedDocument(kind: .youtube, title: found.title, text: found.text, url: url, durationSeconds: found.duration)
        } catch let error as AppError {
            deviceError = error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            deviceError = .youtubeUnavailable
        }
        // A video with no captions has none for the server either.
        if deviceError == .noCaptions || deviceError == .offline { throw deviceError! }
        guard let base = AppConfig.cloudBaseURL else { throw deviceError ?? .youtubeUnavailable }

        var query = [URLQueryItem(name: "id", value: videoID), URLQueryItem(name: "installId", value: identity.installId),
                     URLQueryItem(name: "lang", value: language)]
        if let appUserID = identity.appUserId {
            query.append(URLQueryItem(name: "appUserId", value: appUserID))
        }
        let captions: CloudCaptionsResponse = try await CloudClient(baseURL: base).get("v1/youtube-captions", query: query)
        guard !captions.text.isEmpty else { throw AppError.noCaptions }
        return IngestedDocument(kind: .youtube, title: captions.title, text: captions.text, url: url,
                                durationSeconds: captions.durationSeconds)
    }

    // MARK: From this iPhone

    private enum OnDevice {
        struct Found {
            var title: String
            var text: String
            var duration: Double?
        }

        static let session: URLSession = {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.httpAdditionalHeaders = [
                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
                "Accept-Language": "en-US,en;q=0.9",
            ]
            // Skips the cookie consent page shown in Europe.
            // An ephemeral session has its own in-memory cookie store.
            for (name, value) in [("CONSENT", "YES+cb.20210328-17-p0.en+FX+999"), ("SOCS", "CAI")] {
                if let cookie = HTTPCookie(properties: [.domain: ".youtube.com", .path: "/", .name: name, .value: value, .secure: "TRUE"]) {
                    configuration.httpCookieStorage?.setCookie(cookie)
                }
            }
            return URLSession(configuration: configuration)
        }()

        static func read(videoID: String, language: String) async throws -> Found {
            let watch = URL(string: "https://www.youtube.com/watch?v=\(videoID)&hl=en")!
            let html: String
            do {
                let (data, response) = try await session.data(from: watch)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw AppError.youtubeUnavailable }
                html = String(decoding: data, as: UTF8.self)
            } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
                throw AppError.offline
            }
            var page = YouTubeTranscript.page(fromHTML: html)
            let title = page.title ?? "YouTube"

            // 1. The transcript panel, the same text YouTube shows under "Show transcript".
            if let params = page.transcriptParams,
               let text = try? await transcriptPanel(params: params, page: page, language: language), !text.isEmpty {
                return Found(title: title, text: text, duration: page.durationSeconds)
            }
            // 2. The caption file listed on the watch page.
            if let track = YouTubeTranscript.pickTrack(page.tracks, preferred: language),
               let text = await captionFile(track), !text.isEmpty {
                return Found(title: title, text: text, duration: page.durationSeconds)
            }
            // 3. The caption files as the Android app sees them.
            if let player = try? await androidPlayer(videoID: videoID, apiKey: page.apiKey, language: language) {
                YouTubeTranscript.apply(player: player, to: &page)
                if let track = YouTubeTranscript.pickTrack(page.tracks, preferred: language),
                   let text = await captionFile(track), !text.isEmpty {
                    return Found(title: page.title ?? title, text: text, duration: page.durationSeconds)
                }
            }
            if page.isLoginRequired { throw AppError.youtubeUnavailable }
            throw page.tracks.isEmpty && page.transcriptParams == nil ? AppError.noCaptions : AppError.youtubeUnavailable
        }

        private static func transcriptPanel(params: String, page: YouTubeTranscript.Page, language: String) async throws -> String {
            var components = URLComponents(string: "https://www.youtube.com/youtubei/v1/get_transcript")!
            components.queryItems = [URLQueryItem(name: "prettyPrint", value: "false")]
                + (page.apiKey.map { [URLQueryItem(name: "key", value: $0)] } ?? [])
            var request = URLRequest(url: components.url!)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = YouTubeTranscript.transcriptRequestBody(params: params.removingPercentEncoding ?? params,
                                                                       clientVersion: page.clientVersion, language: language)
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return "" }
            return YouTubeTranscript.text(fromTranscriptResponse: data)
        }

        private static func captionFile(_ track: YouTubeTranscript.Track) async -> String? {
            if let url = YouTubeTranscript.captionURL(track, format: "json3"),
               let result = try? await session.data(from: url), !result.0.isEmpty {
                let text = YouTubeTranscript.text(fromJSON3: result.0)
                if !text.isEmpty { return text }
            }
            if let url = YouTubeTranscript.captionURL(track, format: nil),
               let result = try? await session.data(from: url), !result.0.isEmpty {
                return YouTubeTranscript.text(fromXML: String(decoding: result.0, as: UTF8.self))
            }
            return nil
        }

        private static func androidPlayer(videoID: String, apiKey: String?, language: String) async throws -> [String: Any]? {
            var components = URLComponents(string: "https://www.youtube.com/youtubei/v1/player")!
            components.queryItems = [URLQueryItem(name: "prettyPrint", value: "false")]
                + (apiKey.map { [URLQueryItem(name: "key", value: $0)] } ?? [])
            var request = URLRequest(url: components.url!)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip", forHTTPHeaderField: "User-Agent")
            request.httpBody = YouTubeTranscript.playerRequestBody(videoID: videoID, language: language)
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        }
    }
}
