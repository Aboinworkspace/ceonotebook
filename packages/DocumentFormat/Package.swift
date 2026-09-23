// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DocumentFormat",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "DocumentFormat", targets: ["DocumentFormat"])
    ],
    targets: [
        .target(name: "DocumentFormat"),
        .testTarget(name: "DocumentFormatTests", dependencies: ["DocumentFormat"])
    ]
)
