/// Versione e numero di build, letti dall'Info.plist dell'app.
public struct VersioneApp: Equatable, Sendable {
    public let versione: String
    public let build: String

    public init(info: [String: Any]) {
        versione = info["CFBundleShortVersionString"] as? String ?? "?"
        build = info["CFBundleVersion"] as? String ?? "?"
    }

    public var etichetta: String {
        "Versione \(versione) (\(build))"
    }
}
