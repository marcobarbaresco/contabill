import ContabillCore
import Foundation

/// Il file che l'app lascia al widget, nella cartella comune ai due.
nonisolated enum VetrinaCondivisa {
    /// `nil` se manca l'App Group, come nel simulatore senza firma.
    private static var file: URL? {
        guard let gruppo = Bundle.main.object(forInfoDictionaryKey: "GruppoCondiviso") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gruppo)?.appending(path: "vetrina.json")
    }

    static func leggi() -> Vetrina? {
        file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Vetrina.self, from: $0) }
    }

    /// Con `nil` il widget resta senza dati: succede quando il blocco è attivo.
    static func scrivi(_ vetrina: Vetrina?) {
        guard let file else { return }
        if let vetrina { try? JSONEncoder().encode(vetrina).write(to: file, options: .atomic) } else { try? FileManager.default.removeItem(at: file) }
    }
}
