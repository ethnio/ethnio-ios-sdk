// swift-tools-version: 5.9
import PackageDescription

// The Ethnio SDK for iOS. To add it to your app, select File, then Add Package Dependencies in Xcode,
// and paste https://github.com/ethnio/ethnio-ios-sdk. The README shows you how to use it.
let package = Package(
    name: "EthnioSDK",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "EthnioSDK", targets: ["EthnioSDK"]),
    ],
    targets: [
        .binaryTarget(
            name: "EthnioSDK",
            url: "https://github.com/ethnio/ethnio-ios-sdk/releases/download/1.1.0/EthnioSDK.xcframework.zip",
            checksum: "c74403b4434a92db71a1ee7eefd9016a3177ff818c44ed22b2232042a387bfff"
        ),
    ]
)
