// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "CoreLogic", targets: ["CoreLogic"]),
    ],
    targets: [
        // Pure Foundation: no Apple-only frameworks, so it is easy to test.
        .target(name: "CoreLogic"),
        // Apple frameworks: SwiftData, Foundation Models, Speech, Vision, SwiftUI.
        .target(name: "Core", dependencies: ["CoreLogic"]),
        .testTarget(name: "CoreLogicTests", dependencies: ["CoreLogic"], resources: [.copy("Fixtures")]),
    ]
)
