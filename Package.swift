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
        .library(name: "Plist", targets: ["Plist"]),
        .library(name: "Plist Foundation Integration", targets: ["Plist Foundation Integration"]),
        .library(name: "Plist Test Support", targets: ["Plist Test Support"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/xml", branch: "main"),
        .package(url: "https://github.com/rule-codes/index", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601-1", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-codes/stream", branch: "main"),
    ],
    targets: [
        .target(
            name: "Plist",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "XML", package: "xml"),
                .product(name: "Stream", package: "stream"),
                .product(name: "Index", package: "index"),
                .product(name: "IETF RFC 4648", package: "ietf-rfc-4648"),
                .product(name: "ISO 8601-1", package: "iso-8601-1"),
            ]
        ),
        .target(name: "Plist Foundation Integration", dependencies: [.target(name: "Plist")]),
        .testTarget(
            name: "Plist Foundation Integration Tests",
            dependencies: [
                .target(name: "Plist"),
                .target(name: "Plist Foundation Integration"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
        .target(
            name: "Plist Test Support",
            dependencies: [.target(name: "Plist")],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Plist Tests",
            dependencies: [
                .target(name: "Plist"),
                .target(name: "Plist Test Support"),
                .product(name: "Byte", package: "byte"),
                .product(name: "XML", package: "xml"),
                .product(name: "Random", package: "random"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .product(name: "Stream", package: "stream"),
                .product(name: "Stream Test Support", package: "stream"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
