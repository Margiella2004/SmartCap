// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AchooDesignSystem",
    platforms: [.iOS(.v18)],
    products: [.library(name: "AchooDesignSystem", targets: ["AchooDesignSystem"])],
    targets: [.target(name: "AchooDesignSystem", resources: [.process("Resources")])]
)
