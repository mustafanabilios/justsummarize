import XCTest
@testable import CoreLogic

final class EngineRouterTests: XCTestCase {
    func testAvailableAndSupportedStaysOnDevice() {
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .available)), .onDevice)
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .available, preference: .onDeviceOnly)), .onDevice)
    }

    func testCloudOnlyPreference() {
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .available, preference: .cloudOnly)), .needsConsent(.userPrefersCloud))
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .available, preference: .cloudOnly, hasCloudConsent: true)), .cloud)
    }

    func testArabicAlwaysUsesCloud() {
        let input = RoutingContext(status: .available, sourceLanguage: "ar", outputLanguage: "en", hasCloudConsent: true)
        XCTAssertEqual(EngineRouter.decide(input), .cloud)
        let output = RoutingContext(status: .available, sourceLanguage: "en", outputLanguage: "ar")
        XCTAssertEqual(EngineRouter.decide(output), .needsConsent(.languageNotSupported))
    }

    func testUnsupportedLanguage() {
        let context = RoutingContext(status: .available, supportsOutputLanguage: false, preference: .onDeviceOnly)
        XCTAssertEqual(EngineRouter.decide(context), .unavailable(.languageNotSupported))
    }

    func testDeviceStates() {
        let cases: [(OnDeviceStatus, OnDeviceBlocker)] = [
            (.deviceNotEligible, .deviceNotEligible), (.appleIntelligenceNotEnabled, .appleIntelligenceOff), (.modelNotReady, .modelNotReady),
        ]
        for (status, blocker) in cases {
            XCTAssertEqual(EngineRouter.decide(RoutingContext(status: status)), .needsConsent(blocker))
            XCTAssertEqual(EngineRouter.decide(RoutingContext(status: status, hasCloudConsent: true)), .cloud)
            XCTAssertEqual(EngineRouter.decide(RoutingContext(status: status, preference: .onDeviceOnly, hasCloudConsent: true)), .unavailable(blocker))
        }
    }

    func testUnconfiguredCloud() {
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .deviceNotEligible, isCloudConfigured: false)), .unavailable(.deviceNotEligible))
        XCTAssertEqual(EngineRouter.decide(RoutingContext(status: .available, preference: .cloudOnly, isCloudConfigured: false)), .onDevice)
    }
}
