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
                "Engine/LocationService.swift", "Engine/VoiceGuide.swift",
                "Engine/AppServices.swift",
                "Providers/PlaceSearch.swift", "Providers/RoutingProvider.swift",
            ],
            sources: [
                "Core/Geo.swift", "Core/Models.swift", "Core/TimeRules.swift", "Core/RuleStore.swift",
                "Core/PhoneLink.swift", "Core/EngineInterfaces.swift", "Core/DiagnosticLog.swift",
                // Hai engine chạy trong `swift test` nhờ các giao diện trong EngineInterfaces.swift
                // (giọng nói, cài đặt, nguồn dữ liệu, luật); VoiceGuide và AppSettings thật vẫn nằm ngoài gói.
                "Engine/NavigationEngine.swift", "Engine/WarningEngine.swift",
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
