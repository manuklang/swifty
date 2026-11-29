// swift-tools-version:5.9
import PackageDescription

// SwiftyCore enthält die gesamte plattformunabhängige Logik (Kategorien,
// Zuordnung, Ordner-Scan, XML-Export) und lässt sich daher auch ohne Xcode
// (z. B. unter Linux) bauen und testen. Die SwiftUI-App liegt unter App/.
let package = Package(
    name: "SwiftyCore",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "SwiftyCore", targets: ["SwiftyCore"])
    ],
    targets: [
        .target(name: "SwiftyCore"),
        .testTarget(name: "SwiftyCoreTests", dependencies: ["SwiftyCore"])
    ]
)
