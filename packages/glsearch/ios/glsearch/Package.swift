// swift-tools-version:5.9
import PackageDescription
import Foundation
let native: Package.Dependency = ProcessInfo.processInfo.environment["GLMAP_SDK_DIR"].map {
    .package(name: "GLMapSwift", path: "\($0)/ios")
} ?? .package(url: "https://github.com/GLMap/GLMapSwift.git", exact: "2.3.1")
let package = Package(name: "glsearch", platforms: [.iOS("16.4")],
    products: [.library(name: "glsearch", targets: ["glsearch"])],
    dependencies: [.package(name: "FlutterFramework", path: "../FlutterFramework"), native],
    targets: [
        .target(name: "glsearch", dependencies: ["GLSearchFlutterNative", .product(name: "FlutterFramework", package: "FlutterFramework")], publicHeadersPath: "include"),
        .target(name: "GLSearchFlutterNative", dependencies: [.product(name: "GLSearch", package: "GLMapSwift")])
    ])
