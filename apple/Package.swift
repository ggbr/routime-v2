// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RoutimeKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "RoutimeKit", targets: ["RoutimeKit"])],
    targets: [
        .target(name: "RoutimeKit", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "RoutimeKitTests", dependencies: ["RoutimeKit"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
