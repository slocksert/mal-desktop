// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MALKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [.library(name: "MALKit", targets: ["MALKit"])],
    targets: [
        .target(name: "MALKit", resources: [.process("Resources")]),
        .testTarget(name: "MALKitTests", dependencies: ["MALKit"], resources: [.process("Fixtures")]),
    ]
)
