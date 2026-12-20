// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "BackpackHook",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/tomasf/Cadova.git", from: "1.0.0"),
    ],
    targets: [
        // The hook model. Cadova needs C++ interop on every target that imports it.
        .target(
            name: "Hook",
            dependencies: ["Cadova"],
            swiftSettings: [.interoperabilityMode(.Cxx)]
        ),
        // Web customizer: `swift package generate-customizer --product Customizer` builds this to
        // WebAssembly, so the model runs in the browser with no server.
        .executableTarget(
            name: "Customizer",
            dependencies: ["Hook", "Cadova"],
            swiftSettings: [.interoperabilityMode(.Cxx)]
        ),
        .testTarget(
            name: "HookTests",
            dependencies: ["Hook", "Cadova"],
            swiftSettings: [.interoperabilityMode(.Cxx)]
        ),
    ]
)
