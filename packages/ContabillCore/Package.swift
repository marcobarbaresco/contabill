// swift-tools-version: 6.0
// Logica di Contabill. Solo Foundation, niente SwiftUI o UIKit: deve
// compilare e passare i test anche su Linux con `swift test`.
import PackageDescription

let package = Package(
    name: "ContabillCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ContabillCore", targets: ["ContabillCore"])
    ],
    targets: [
        .target(name: "ContabillCore"),
        .testTarget(name: "ContabillCoreTests", dependencies: ["ContabillCore"])
    ]
)
