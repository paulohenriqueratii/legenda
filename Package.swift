// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Legenda",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "LegendaCore"),
        .testTarget(name: "LegendaCoreTests", dependencies: ["LegendaCore"]),
    ]
)
