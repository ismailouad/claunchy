// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Launchy",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Launchy", targets: ["Launchy"])
    ],
    targets: [
        .executableTarget(
            name: "Launchy",
            path: "Sources/Launchy",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "LaunchyTests",
            dependencies: ["Launchy"],
            path: "Tests/LaunchyTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
