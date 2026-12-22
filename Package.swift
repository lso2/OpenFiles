// swift-tools-version: 6.2
// Package.swift
// Swift Package Manager manifest for the OpenFiles app: the OpenFiles library and the executable that starts it.
// Exists to define the package scripts/bundle.sh builds the app from, and the library product Tests/Package.swift
// tests from outside the app folder.
// Defines: package
// Notes: docs/notes/app/Package.swift.md
import PackageDescription

let package = Package(
    name: "OpenFiles",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "OpenFiles", targets: ["OpenFilesApp"]),
        .library(name: "OpenFilesLibrary", targets: ["OpenFiles"]),
    ],
    targets: [
        .target(
            name: "OpenFiles",
            path: "Sources/OpenFiles",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .executableTarget(
            name: "OpenFilesApp",
            dependencies: ["OpenFiles"],
            path: "Sources/OpenFilesApp",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
