// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Quoka",
    platforms: [.macOS(.v13)],
    targets: [
        // Lógica pura, sem AppKit/SwiftUI/PDFKit: base do futuro port para Windows e Linux.
        .target(name: "QuokaCore"),
        .executableTarget(name: "Quoka", dependencies: ["QuokaCore"]),
        .testTarget(name: "QuokaCoreTests", dependencies: ["QuokaCore"]),
    ]
)
