// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "TrainCore", products: [.library(name: "TrainCore", targets: ["TrainCore"])], targets: [.target(name: "TrainCore"), .testTarget(name: "TrainCoreTests", dependencies: ["TrainCore"])])
