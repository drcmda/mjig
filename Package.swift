// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "mjig",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "mjig",
            path: "Sources/mjig"
        )
    ]
)
