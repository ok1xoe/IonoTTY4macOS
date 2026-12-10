// swift-tools-version: 6.0
// IonoTTY for Apple platforms. The decoders are the C sources in core/ and third_party/drtty, shared with the
// Windows build (CMakeLists.txt); the Swift code lives in apple/.
import PackageDescription

let package = Package(
    name: "IonoTTY",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "IonoTTYKit", targets: ["IonoTTYKit"]),
        .executable(name: "IonoTTY", targets: ["IonoTTYApp"]),
    ],
    targets: [
        .target(
            name: "CIonoTTY",
            path: ".",
            sources: [
                "core",
                "third_party/drtty/drtty_front.c", "third_party/drtty/drtty_kernel.c",
                "third_party/drtty/drtty_merge.c", "third_party/drtty/drtty_enc_generic.c",
                "third_party/drtty/drtty_enc_sse.c", "third_party/drtty/glue.c",
                "apple/CShim/enc_no_avx2.c",
            ],
            publicHeadersPath: "apple/CShim/include",
            cSettings: [
                .headerSearchPath("core"),
                .headerSearchPath("third_party/drtty/compat"),
                .headerSearchPath("third_party/drtty"),
                // As in CMakeLists.txt: the encoder's a·b + c must round the same everywhere. Optimised even in
                // debug builds, decoder C cannot keep up otherwise.
                .unsafeFlags(["-ffp-contract=off", "-O2"]),
            ]
        ),
        .target(name: "IonoTTYKit", dependencies: ["CIonoTTY"], path: "apple/Sources/IonoTTYKit"),
        .executableTarget(name: "IonoTTYApp", dependencies: ["IonoTTYKit"], path: "apple/Sources/IonoTTYApp"),
        .testTarget(name: "IonoTTYKitTests", dependencies: ["IonoTTYKit"], path: "apple/Tests/IonoTTYKitTests"),
    ]
)
