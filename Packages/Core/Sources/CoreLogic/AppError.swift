import Foundation

public enum OnDeviceBlocker: String, Sendable, Equatable, Codable {
    case deviceNotEligible, appleIntelligenceOff, modelNotReady, languageNotSupported, userPrefersCloud, captionsNeedServer

    /// English source string; also the String Catalog key.
    public var messageKey: String {
        switch self {
        case .deviceNotEligible: "This iPhone does not support Apple Intelligence."
        case .appleIntelligenceOff: "Apple Intelligence is turned off. You can turn it on in Settings."
        case .modelNotReady: "The on-device model is still downloading."
        case .languageNotSupported: "The on-device model does not support this language yet."
        case .userPrefersCloud: "You chose cloud processing."
        case .captionsNeedServer: "For YouTube, the video link is sent to our server, which reads the public captions."
        }
    }
}

public enum AppError: Error, Sendable, Equatable {
    case invalidInput
    case sourceTooShort
    case offline
    case network
    case pageUnreadable
    case noCaptions
    case youtubeUnavailable
    case unsupportedFile
    case lockedPDF
    case noTextFound
    case microphoneDenied
    case speechDenied
    case transcriptionUnavailable
    case engineUnavailable(OnDeviceBlocker)
    case consentRequired
    case guardrail
    case unsupportedLanguage
    case sourceTooLarge
    case rateLimited
    case serverUnavailable
    case cloudNotConfigured
    case limitReached
    case storeUnavailable
    case generationFailed
    /// The text names nothing to look up.
    case noSubject
    /// No open source covers the subject.
    case noSources
    case noNews
    case briefsUnavailable

    /// English source string; also the String Catalog key.
    public var messageKey: String {
        switch self {
        case .invalidInput: "That doesn’t look like something we can summarize."
        case .sourceTooShort: "There isn’t enough text here to summarize."
        case .offline: "You appear to be offline."
        case .network: "The connection failed. Please try again."
        case .pageUnreadable: "We couldn’t read the article on this page. Try pasting its text."
        case .noCaptions: "This video has no captions, so it can’t be summarized."
        case .youtubeUnavailable: "YouTube summaries are temporarily unavailable."
        case .unsupportedFile: "This file type isn’t supported."
        case .lockedPDF: "This PDF is password protected."
        case .noTextFound: "No readable text was found."
        case .microphoneDenied: "Microphone access is off. Allow it in Settings to record."
        case .speechDenied: "Speech recognition is off. Allow it in Settings to transcribe."
        case .transcriptionUnavailable: "Transcription isn’t available for this language on this iPhone."
        case .engineUnavailable(let blocker): blocker.messageKey
        case .consentRequired: "Open JustSummarize and allow cloud processing first."
        case .guardrail: "The on-device model declined this content."
        case .unsupportedLanguage: "The on-device model does not support this language yet."
        case .sourceTooLarge: "This source is too large to summarize."
        case .rateLimited: "You’ve reached today’s cloud limit. Try again tomorrow."
        case .serverUnavailable: "The summary service is unavailable right now."
        case .cloudNotConfigured: "Cloud processing isn’t configured in this build."
        case .limitReached: "You’re out of credits. Open JustSummarize to add more."
        case .storeUnavailable: "The App Store couldn’t be reached. Check your connection and try again."
        case .generationFailed: "Something went wrong while summarizing."
        case .noSubject: "Type the name of a topic or an event."
        case .noSources: "We couldn’t find open sources about this. Try another name for it."
        case .noNews: "There’s no news for this subject today."
        case .briefsUnavailable: "Briefs are temporarily unavailable."
        }
    }

    /// Errors where switching to the cloud engine is a sensible offer.
    public var offersCloudFallback: Bool {
        switch self {
        case .guardrail, .unsupportedLanguage: true
        default: false
        }
    }
}

public enum GenerationFailureKind: Sendable, Equatable {
    case contextExceeded, guardrail, unsupportedLanguage, rateLimited, assetsUnavailable, other

    /// Foundation Models renamed its error types between iOS 26 and 27, so we classify by
    /// the case name in the error's description, which is stable across both.
    public static func classify(_ description: String) -> GenerationFailureKind {
        let d = description.lowercased()
        if d.contains("exceededcontextwindowsize") || d.contains("contextsizeexceeded")
            || d.contains("contextwindowexceeded") || d.contains("context window size") { return .contextExceeded }
        if d.contains("guardrail") || d.contains("refusal") { return .guardrail }
        if d.contains("unsupportedlanguage") { return .unsupportedLanguage }
        if d.contains("ratelimited") || d.contains("concurrentrequests") { return .rateLimited }
        if d.contains("assetsunavailable") { return .assetsUnavailable }
        return .other
    }

    public var appError: AppError {
        switch self {
        case .contextExceeded: .sourceTooLarge
        case .guardrail: .guardrail
        case .unsupportedLanguage: .unsupportedLanguage
        case .assetsUnavailable: .engineUnavailable(.modelNotReady)
        case .rateLimited, .other: .generationFailed
        }
    }
}
