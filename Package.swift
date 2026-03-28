// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BuddyPulse",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "bp", targets: ["bp"]),
        .executable(name: "BuddyPulseApp", targets: ["BuddyPulseApp"]),
        .library(name: "BPShared", targets: ["BPShared"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.0"),
    ],
    targets: [
        // Libraries (testable)
        .target(name: "BPShared"),
        .target(name: "BPCLICore", dependencies: ["BPShared"]),
        .target(name: "BPAppCore", dependencies: ["BPShared"]),

        // Executables (thin wrappers)
        .executableTarget(
            name: "bp",
            dependencies: [
                "BPShared",
                "BPCLICore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .executableTarget(
            name: "BuddyPulseApp",
            dependencies: ["BPShared", "BPAppCore"],
            exclude: [
                "Resources/AppIcon.icns",
                "Resources/AppIcon.iconset",
                "Resources/Info.plist",
            ],
            resources: [
                .copy("Resources/Sprites"),
            ]
        ),

        // Tests (depend on libraries, NOT executables)
        .testTarget(name: "BPSharedTests", dependencies: ["BPShared"]),
        .testTarget(name: "BPCLITests", dependencies: ["BPCLICore", "BPShared"]),
        .testTarget(name: "BPAppCoreTests", dependencies: ["BPAppCore", "BPShared"]),
    ]
)
