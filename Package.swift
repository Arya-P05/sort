// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PhotoSortCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "PhotoSortCore", targets: ["PhotoSortCore"])
    ],
    targets: [
        .target(
            name: "PhotoSortCore",
            path: "Sources/PhotoSortCore"
        ),
        .testTarget(
            name: "PhotoSortCoreTests",
            dependencies: ["PhotoSortCore"],
            path: "Tests/PhotoSortCoreTests"
        )
    ]
)
