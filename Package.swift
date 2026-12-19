// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "ginger-compiler",
    products: [
        .executable(
            name: "gingerc",
            targets: ["ginger_compiler"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "ginger_compiler",
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "ginger_compiler_tests",
            dependencies: ["ginger_compiler"],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
    ]
)
