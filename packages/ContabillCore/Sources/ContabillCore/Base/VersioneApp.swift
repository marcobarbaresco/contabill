/// Versione e numero di build, letti dall'Info.plist dell'app.
public struct VersioneApp: Equatable, Sendable {
    public let versione: String
    public let build: String

    public init(info: [String: Any]) {
        versione = info["CFBundleShortVersionString"] as? String ?? "?"
        build = info["CFBundleVersion"] as? String ?? "?"
    }

    /// Per esempio 0.2.0 (12).
    public var etichetta: String { "\(versione) (\(build))" }
}
