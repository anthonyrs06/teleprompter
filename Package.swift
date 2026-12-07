// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Teleprompt",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "TelepromptCore", targets: ["TelepromptCore"]),
        .executable(name: "Teleprompt", targets: ["TelepromptApp"])
    ],
    targets: [
        .target(
            name: "TelepromptCore",
            path: "Sources/TelepromptCore"
        ),
        .executableTarget(
            name: "TelepromptApp",
            dependencies: ["TelepromptCore"],
            path: "Sources/TelepromptApp",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "TelepromptCoreTests",
            dependencies: ["TelepromptCore"],
            path: "Tests/TelepromptCoreTests"
        )
    ]
)
