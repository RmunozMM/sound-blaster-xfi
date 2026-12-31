// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "XFiSonido",
    platforms: [.macOS("14.4")],
    targets: [
        .target(name: "XFiDSP"),
        .target(name: "CPerilla", linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]),
        .executableTarget(name: "XFiSonido", dependencies: ["XFiDSP", "CPerilla"]),
        .testTarget(name: "XFiDSPTests", dependencies: ["XFiDSP"]),
    ],
    swiftLanguageModes: [.v5]
)
