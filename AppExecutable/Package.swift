// swift-tools-version: 6.4
import PackageDescription

// 仅用于 Linux 上的可执行链接：把 App 入口放进一个最小可执行目标，
// 复用 SwiftPM 的模块路径与链接参数，避免手工拼 1500 个编译单元。
let package = Package(
    name: "EhPandaApp",
    platforms: [.iOS(.v26)],
    products: [.executable(name: "EhPanda", targets: ["EhPandaMain"])],
    dependencies: [.package(path: "../AppPackage")],
    targets: [
        .executableTarget(
            name: "EhPandaMain",
            dependencies: [.product(name: "AppFeature", package: "AppPackage")],
            path: "Sources/EhPandaMain"
        )
    ]
)
