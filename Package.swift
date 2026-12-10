// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MenuTimer",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "MenuTimer", targets: ["MenuTimer"])],
    targets: [.executableTarget(name: "MenuTimer")]
)
