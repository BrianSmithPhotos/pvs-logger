// swift-tools-version: 5.10
import PackageDescription

// A package of its own, not part of the app: a generator run by hand when
// the icon changes. The tile comes from IconForge, so this app reads as one
// of the family; only the mark is drawn here.
let package = Package(
    name: "IconGen",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/BrianSmithPhotos/IconForge.git", branch: "main")
    ],
    targets: [
        .executableTarget(name: "IconGen", dependencies: ["IconForge"])
    ]
)
