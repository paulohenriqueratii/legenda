// swift-tools-version: 6.2
import PackageDescription

var targets: [Target] = [
    .target(name: "LegendaCore"),
    .testTarget(name: "LegendaCoreTests", dependencies: ["LegendaCore"]),
]

// The app uses Apple frameworks that do not exist on Linux, where the core is also tested.
#if os(macOS)
targets += [
    .executableTarget(name: "Legenda", dependencies: ["LegendaCore"]),
    .testTarget(name: "LegendaTests", dependencies: ["Legenda"]),
]
#endif

let package = Package(
    name: "Legenda",
    platforms: [.macOS(.v26)],
    targets: targets
)
