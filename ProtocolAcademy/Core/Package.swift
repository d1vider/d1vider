// swift-tools-version: 6.0
import PackageDescription

// The domain layer of Protocol Academy.
//
// Deliberately free of SwiftUI, UIKit, and StoreKit so it builds and tests on any
// platform with a Swift toolchain — including Linux CI. Everything that needs Apple
// frameworks lives in App/, which compiles these same sources into the iOS target.
let package = Package(
    name: "ProtocolAcademyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ProtocolAcademyCore", targets: ["ProtocolAcademyCore"]),
    ],
    targets: [
        .target(
            name: "ProtocolAcademyCore",
            path: "Sources/ProtocolAcademyCore",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ProtocolAcademyCoreTests",
            dependencies: ["ProtocolAcademyCore"],
            path: "Tests/ProtocolAcademyCoreTests"
        ),
    ]
)
