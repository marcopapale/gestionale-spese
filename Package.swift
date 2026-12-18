// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GestionaleSpese",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "GestionaleSpese", targets: ["GestionaleSpese"])
    ],
    targets: [
        .executableTarget(
            name: "GestionaleSpese",
            path: "Sources/GestionaleSpese"
        )
    ]
)
