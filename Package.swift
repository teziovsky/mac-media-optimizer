// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacMediaOptimizer",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MacMediaOptimizer", targets: ["MacMediaOptimizer"]),
    ],
    dependencies: [
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", from: "0.63.3"),
    ],
    targets: [
        .executableTarget(
            name: "MacMediaOptimizer",
            path: "MacMediaOptimizer",
            exclude: [
                "Info.plist",
                "Assets.xcassets",
                "Resources",
                "MacMediaOptimizer.entitlements",
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("ImageIO"),
                .linkedFramework("QuickLookUI"),
                .linkedFramework("PDFKit"),
            ],
            plugins: [
                .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins"),
            ]
        ),
        .testTarget(
            name: "MacMediaOptimizerTests",
            dependencies: ["MacMediaOptimizer"],
            path: "Tests/MacMediaOptimizerTests"
        ),
    ]
)
