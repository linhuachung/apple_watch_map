// swift-tools-version:5.9
import PackageDescription

// Gói chỉ dùng để chạy unit test cho phần logic thuần (không giao diện) bằng `swift test` trên máy macOS.
// App watchOS vẫn build bằng VietNavWatch.xcodeproj.
let package = Package(
    name: "VietNavCore",
    platforms: [.macOS(.v14), .watchOS(.v10)],
    products: [.library(name: "VietNavCore", targets: ["VietNavCore"])],
    targets: [
        .target(
            name: "VietNavCore",
            path: "VietNavWatch",
            exclude: [
                "Assets.xcassets", "Resources", "Views", "VietNavApp.swift",
                "Core/Settings.swift", "Core/Theme.swift",
                "Engine/LocationService.swift", "Engine/NavigationEngine.swift",
                "Engine/VoiceGuide.swift", "Engine/WarningEngine.swift",
                "Engine/AppServices.swift",
                "Providers/PlaceSearch.swift", "Providers/RoutingProvider.swift",
            ],
            sources: [
                "Core/Geo.swift", "Core/Models.swift", "Core/TimeRules.swift", "Core/RuleStore.swift",
                "Core/PhoneLink.swift",
                "Engine/RouteComparer.swift",
                "Providers/OverpassClient.swift", "Providers/RestrictionProcessor.swift",
            ]
        ),
        .testTarget(
            name: "VietNavCoreTests",
            dependencies: ["VietNavCore"],
            path: "Tests/VietNavCoreTests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)
