// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
  name: "BillingSDK",
  platforms: [
    .iOS(.v15),
    .macOS(.v12),
  ],
  products: [
    .library(
      name: "BillingSDK",
      targets: ["BillingSDK"])
  ],
  dependencies: [
  ],
  targets: [
    .target(
      name: "BillingSDK",
      dependencies: []),
    .testTarget(
      name: "BillingSDKTests",
      dependencies: ["BillingSDK"]),
  ]
)
