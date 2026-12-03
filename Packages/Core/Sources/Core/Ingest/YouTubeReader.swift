import Foundation

/// Text only: reads a video's public captions through the Worker. No media is ever fetched.
public enum YouTubeReader {
    private static let flagKey = "remote.youtubeEnabled"

    /// The remote kill switch. Uses the last known value when the server can't be reached.
    public static func isEnabled() async -> Bool {
        let defaults = SharedContainer.defaults
        guard let base = AppConfig.cloudBaseURL else { return false }
        if let config: CloudConfig = try? await CloudClient(baseURL: base).get("v1/config") {
            defaults.set(config.youtubeEnabled, forKey: flagKey)
            return config.youtubeEnabled
        }
        return defaults.object(forKey: flagKey) as? Bool ?? true
    }

    public static func read(videoID: String, url: URL, identity: CloudIdentity) async throws -> IngestedDocument {
        guard let base = AppConfig.cloudBaseURL else { throw AppError.cloudNotConfigured }
        guard await isEnabled() else { throw AppError.youtubeUnavailable }
        var query = [URLQueryItem(name: "id", value: videoID), URLQueryItem(name: "installId", value: identity.installId)]
        if let appUserID = identity.appUserId {
            query.append(URLQueryItem(name: "appUserId", value: appUserID))
        }
        if let language = Locale.current.language.languageCode?.identifier {
            query.append(URLQueryItem(name: "lang", value: language))
        }
        let captions: CloudCaptionsResponse = try await CloudClient(baseURL: base).get("v1/youtube-captions", query: query)
        guard !captions.text.isEmpty else { throw AppError.noCaptions }
        return IngestedDocument(kind: .youtube, title: captions.title, text: captions.text, url: url,
                                durationSeconds: captions.durationSeconds)
    }
}
