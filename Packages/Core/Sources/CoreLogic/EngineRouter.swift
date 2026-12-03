import Foundation

public enum OnDeviceStatus: Sendable, Equatable {
    case available, deviceNotEligible, appleIntelligenceNotEnabled, modelNotReady
}

public struct RoutingContext: Sendable, Equatable {
    public var status: OnDeviceStatus
    public var supportsSourceLanguage: Bool
    public var supportsOutputLanguage: Bool
    public var sourceLanguage: String?
    public var outputLanguage: String
    public var preference: EnginePreference
    public var hasCloudConsent: Bool
    public var isCloudConfigured: Bool

    public init(status: OnDeviceStatus, supportsSourceLanguage: Bool = true, supportsOutputLanguage: Bool = true,
                sourceLanguage: String? = "en", outputLanguage: String = "en", preference: EnginePreference = .auto,
                hasCloudConsent: Bool = false, isCloudConfigured: Bool = true) {
        self.status = status
        self.supportsSourceLanguage = supportsSourceLanguage
        self.supportsOutputLanguage = supportsOutputLanguage
        self.sourceLanguage = sourceLanguage
        self.outputLanguage = outputLanguage
        self.preference = preference
        self.hasCloudConsent = hasCloudConsent
        self.isCloudConfigured = isCloudConfigured
    }
}

public enum RoutingDecision: Sendable, Equatable {
    case onDevice
    case cloud
    case needsConsent(OnDeviceBlocker)
    case unavailable(OnDeviceBlocker)
}

public enum EngineRouter {
    /// Why the on-device model can't serve this request, or `nil` if it can.
    public static func onDeviceBlocker(_ c: RoutingContext) -> OnDeviceBlocker? {
        switch c.status {
        case .deviceNotEligible: return .deviceNotEligible
        case .appleIntelligenceNotEnabled: return .appleIntelligenceOff
        case .modelNotReady: return .modelNotReady
        case .available: break
        }
        // Arabic is routed to the cloud until Apple's on-device model supports it.
        if OutputLanguages.isArabic(c.sourceLanguage) || OutputLanguages.isArabic(c.outputLanguage) {
            return .languageNotSupported
        }
        if !c.supportsSourceLanguage || !c.supportsOutputLanguage { return .languageNotSupported }
        return nil
    }

    public static func decide(_ c: RoutingContext) -> RoutingDecision {
        let blocker = onDeviceBlocker(c)
        if blocker == nil, c.preference != .cloudOnly { return .onDevice }
        let reason = blocker ?? .userPrefersCloud
        if c.preference == .onDeviceOnly { return .unavailable(reason) }
        guard c.isCloudConfigured else { return blocker == nil ? .onDevice : .unavailable(reason) }
        return c.hasCloudConsent ? .cloud : .needsConsent(reason)
    }
}
