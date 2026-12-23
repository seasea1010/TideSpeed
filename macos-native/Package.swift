// swift-tools-version: 5.9
import PackageDescription

// Tidespeed macOS native (SwiftUI) app.
//
// The download engine stays the Go core: the build workflow compiles
// bind/desktop into Frameworks/libgopeed.dylib first, then `swift build`
// links against it. The rpath lets the shipped .app find the dylib in
// Contents/Frameworks without any install_name rewriting.
let package = Package(
    name: "Tidespeed",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .target(
            name: "Clibgopeed",
            path: "Sources/Clibgopeed"
        ),
        .executableTarget(
            name: "Tidespeed",
            dependencies: ["Clibgopeed"],
            path: "Sources/Tidespeed",
            linkerSettings: [
                .unsafeFlags([
                    "-L", "Frameworks",
                    "-lgopeed",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "@executable_path/../Frameworks",
                ])
            ]
        ),
    ]
)
