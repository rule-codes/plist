// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "plist",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Plist", targets: ["Plist"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/rule-codes/byte",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/xml", branch: "main"),
        .package(url: "https://github.com/rule-codes/async", branch: "main", traits: ["Clock"]),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
    ],
    targets: [

        .target(
            name: "Plist Core",
            dependencies: []
        ),

        .target(
            name: "Plist XML",
            dependencies: [
                .target(name: "Plist Core"),
                .product(name: "Byte", package: "byte"),
                .product(name: "XML", package: "xml"),
                .product(name: "RFC 4648", package: "ietf-rfc-4648"),
                .product(name: "ISO 8601", package: "iso-8601"),
            ]
        ),

        .target(
            name: "Plist Binary",
            dependencies: [
                .target(name: "Plist Core")
            ]
        ),

        .target(
            name: "Plist",
            dependencies: [
                .target(name: "Plist Core"),
                .target(name: "Plist XML"),
                .target(name: "Plist Binary"),
                .product(name: "Async Stream", package: "async"),
            ]
        ),
        .testTarget(
            name: "Plist Tests",
            dependencies: [
                .target(name: "Plist")
            ]
        ),
        .testTarget(
            name: "Plist XML Tests",
            dependencies: [
                .target(name: "Plist XML"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
            ]
        ),
        .testTarget(
            name: "Plist Binary Tests",
            dependencies: [
                .target(name: "Plist Binary")
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    let ecosystem: [SwiftSetting] = [
        .strictMemorySafety(),
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("InternalImportsByDefault"),
        .enableUpcomingFeature("MemberImportVisibility"),
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        .enableExperimentalFeature("Lifetimes"),
        .enableUpcomingFeature("InferIsolatedConformances"),
    ]

    let package: [SwiftSetting] = []

    target.swiftSettings = (target.swiftSettings ?? []) + ecosystem + package
}
