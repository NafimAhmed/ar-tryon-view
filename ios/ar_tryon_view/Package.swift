// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ar_tryon_view",
    platforms: [.iOS("13.0")],
    products: [.library(name: "ar-tryon-view", targets: ["ar_tryon_view"])],
    dependencies: [.package(name: "FlutterFramework", path: "../FlutterFramework")],
    targets: [
        .target(
            name: "ar_tryon_view",
            dependencies: [.product(name: "FlutterFramework", package: "FlutterFramework")],
            resources: [.process("PrivacyInfo.xcprivacy")]
        )
    ]
)
