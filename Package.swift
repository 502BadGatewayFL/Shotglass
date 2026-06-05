// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Shotglass",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Shotglass", targets: ["Shotglass"])
    ],
    targets: [
        .executableTarget(
            name: "Shotglass",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
