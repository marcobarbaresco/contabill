// swift-tools-version: 6.0
// La parte di Contabill che non dipende dallo schermo: compila e si prova anche
// su Linux con `swift test`.
//
// ContabillCore      logica: solo Foundation, non conosce né schermo né database
// ContabillArchivio  salvataggio in SQLite: conosce la logica, mai il contrario
import PackageDescription

// Sui sistemi Apple SQLite è già un modulo. Su Linux serve libsqlite3-dev.
#if os(Linux)
let sqlite: [Target] = [.systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])])]
let dipendenzeArchivio: [Target.Dependency] = ["ContabillCore", "CSQLite"]
#else
let sqlite: [Target] = []
let dipendenzeArchivio: [Target.Dependency] = ["ContabillCore"]
#endif

let package = Package(
    name: "ContabillCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ContabillCore", targets: ["ContabillCore"]),
        .library(name: "ContabillArchivio", targets: ["ContabillArchivio"]),
    ],
    targets: sqlite + [
        .target(name: "ContabillCore"),
        .target(name: "ContabillArchivio", dependencies: dipendenzeArchivio),
        .testTarget(name: "ContabillCoreTests", dependencies: ["ContabillCore"]),
        .testTarget(name: "ContabillArchivioTests", dependencies: ["ContabillArchivio"]),
    ]
)
