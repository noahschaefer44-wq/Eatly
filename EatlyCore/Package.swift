// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "EatlyCore", platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "EatlyCore", targets: ["EatlyCore"])],
    targets: [.target(name: "EatlyCore", resources: [.process("Daten")], swiftSettings: [.swiftLanguageMode(.v5)]),
              .testTarget(name: "EatlyCoreTests", dependencies: ["EatlyCore"], swiftSettings: [.swiftLanguageMode(.v5)])])
