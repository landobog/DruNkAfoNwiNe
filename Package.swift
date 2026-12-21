// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DruNkAfoNwiNe",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DruNkAfoNwiNeCore",
            targets: ["DruNkAfoNwiNeCore"]
        ),
        .executable(
            name: "DruNkAfoNwiNe",
            targets: ["DruNkAfoNwiNeApp"]
        )
    ],
    dependencies: [
        // Progressive glassmorphism blurs (Metal-backed on macOS 14+).
        // We depend on the public `Glur` product only (not `GlurBackdrop`, which uses private APIs).
        .package(url: "https://github.com/joogps/Glur.git", from: "1.1.0"),
        // Native macOS auto-updater framework.
        .package(url: "https://github.com/sparkle-project/Sparkle.git", from: "2.6.0")
    ],
    targets: [
        .target(
            name: "DruNkAfoNwiNeCore",
            dependencies: [],
            path: "Sources/DruNkAfoNwiNeCore"
        ),
        .executableTarget(
            name: "DruNkAfoNwiNeApp",
            dependencies: [
                "DruNkAfoNwiNeCore",
                .product(name: "Glur", package: "Glur"),
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/DruNkAfoNwiNeApp",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "DruNkAfoNwiNeCoreTests",
            dependencies: ["DruNkAfoNwiNeCore"],
            path: "Tests/DruNkAfoNwiNeCoreTests"
        )
    ]
)
