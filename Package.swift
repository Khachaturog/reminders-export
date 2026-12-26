// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RemindersExport",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "RemindersExport", targets: ["RemindersExport"])],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")],
    targets: [
        .target(name: "ExportCore"),
        .executableTarget(name: "RemindersExport", dependencies: ["ExportCore", .product(name: "Sparkle", package: "Sparkle")], linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]),
        .testTarget(name: "ExportCoreTests", dependencies: ["ExportCore"])
    ]
)
