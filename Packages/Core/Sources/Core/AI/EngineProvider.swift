import Foundation
import NaturalLanguage

public enum LanguageDetector {
    public static func dominant(_ text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(4000)))
        return recognizer.dominantLanguage?.rawValue
    }
}

@MainActor
public enum EngineProvider {
    public struct Route {
        public var decision: RoutingDecision
        public var language: String
    }

    public static func route(sample: String, options: SummaryOptions, settings: AppSettings) -> Route {
        let source = LanguageDetector.dominant(sample)
        let output = OutputLanguages.resolve(options.language, sourceLanguage: source)
        if MockEngine.isRequested { return Route(decision: .onDevice, language: output) }
        let context = RoutingContext(
            status: DeviceModel.status,
            supportsSourceLanguage: source.map { DeviceModel.supports(languageCode: $0) } ?? true,
            supportsOutputLanguage: DeviceModel.supports(languageCode: output),
            sourceLanguage: source,
            outputLanguage: output,
            preference: settings.enginePreference,
            hasCloudConsent: settings.hasCloudConsent,
            isCloudConfigured: AppConfig.cloudBaseURL != nil || AppConfig.geminiDirectKey != nil)
        return Route(decision: EngineRouter.decide(context), language: output)
    }

    public static func engine(_ kind: EngineKind, settings: AppSettings) throws -> any SummarizationEngine {
        if MockEngine.isRequested { return MockEngine() }
        switch kind {
        case .onDevice:
            return OnDeviceEngine()
        case .cloud:
            if let key = AppConfig.geminiDirectKey { return GeminiDirectEngine(apiKey: key, model: AppConfig.geminiModel) }
            guard let url = AppConfig.cloudBaseURL else { throw AppError.cloudNotConfigured }
            return CloudEngine(baseURL: url, identity: settings.identity)
        }
    }

    /// Engine for follow-up work (Ask, Flashcards) on an existing summary.
    public static func followUpEngine(sample: String, language: String, settings: AppSettings) throws -> any SummarizationEngine {
        let route = route(sample: sample, options: SummaryOptions(language: language), settings: settings)
        switch route.decision {
        case .onDevice: return try engine(.onDevice, settings: settings)
        case .cloud: return try engine(.cloud, settings: settings)
        case .needsConsent: throw AppError.consentRequired
        case .unavailable(let blocker): throw AppError.engineUnavailable(blocker)
        }
    }
}
