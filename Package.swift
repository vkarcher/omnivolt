// swift-tools-version: 6.2
import PackageDescription

// The readers alone, for OmniVolt itself and for the other apps that show batteries.
let package = Package(
    name: "OmniVolt",
    platforms: [.macOS(.v26)],
    products: [.library(name: "BatterySources", targets: ["BatterySources"])],
    targets: [
        .target(name: "BatterySources", path: "BatterySources", swiftSettings: [
            .defaultIsolation(MainActor.self),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
        ]),
    ]
)
