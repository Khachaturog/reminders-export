// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RemindersExport",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "RemindersExport", targets: ["RemindersExport"])],
    targets: [
        .target(name: "ExportCore"),
        .executableTarget(name: "RemindersExport", dependencies: ["ExportCore"]),
        .testTarget(name: "ExportCoreTests", dependencies: ["ExportCore"])
    ]
)
