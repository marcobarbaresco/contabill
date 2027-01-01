import Foundation

/// La copia completa dell'archivio, in un file JSON leggibile.
///
/// Serve per il ripristino e per passare dall'app di prova a quella definitiva.
public struct CopiaDiSicurezza: Codable, Hashable, Sendable {
    /// La 2 conserva l'unità di avvisi e preavvisi. Le copie della 1 si leggono ancora.
    public static let versioneAttuale = 2

    public let app: String
    public let versione: Int
    public let creata: Date
    public let dati: Dati

    public init(_ dati: Dati, creata: Date) {
        app = "contabill"
        versione = Self.versioneAttuale
        self.creata = creata
        self.dati = dati
    }

    public enum Errore: Error, Hashable, Sendable {
        /// Il file non è una copia di Contabill, o è rovinato.
        case nonRiconosciuta
        /// La copia viene da una versione più recente dell'app.
        case troppoRecente
    }

    public func file() throws -> Data {
        let scrittore = JSONEncoder()
        scrittore.dateEncodingStrategy = .secondsSince1970
        scrittore.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return try scrittore.encode(self)
    }

    public init(file: Data) throws {
        struct Intestazione: Decodable { let app: String, versione: Int }
        let lettore = JSONDecoder()
        lettore.dateDecodingStrategy = .secondsSince1970
        guard let intestazione = try? lettore.decode(Intestazione.self, from: file), intestazione.app == "contabill" else {
            throw Errore.nonRiconosciuta
        }
        guard intestazione.versione <= Self.versioneAttuale else { throw Errore.troppoRecente }
        guard var copia = try? lettore.decode(CopiaDiSicurezza.self, from: file) else { throw Errore.nonRiconosciuta }
        copia = CopiaDiSicurezza(copia.dati.senzaOrfani, creata: copia.creata)
        self = copia
    }
}

extension Dati {
    /// Senza le righe che rimandano a qualcosa che non c'è: un file modificato a
    /// mano non deve impedire di recuperare tutto il resto.
    public var senzaOrfani: Dati {
        var esito = self
        for var riga in metodi.tutte.values {
            if let altro = riga.addebitaSu, altro == riga.id || metodi.tutte[altro] == nil { riga.addebitaSu = nil }
            esito.metodi.sostituisci(riga)
        }
        for var riga in servizi.tutte.values {
            if let categoria = riga.categoria, categorie.tutte[categoria] == nil { riga.categoria = nil }
            riga.tag = riga.tag.filter { tag.tutte[$0] != nil }
            esito.servizi.sostituisci(riga)
        }
        for var riga in abbonamenti.tutte.values {
            guard servizi.tutte[riga.servizio] != nil else { esito.abbonamenti.togli(riga.id); continue }
            if let metodo = riga.metodo, metodi.tutte[metodo] == nil { riga.metodo = nil }
            // Le copie della versione 1 scrivevano zero per nessun preavviso.
            if riga.preavviso?.quante == 0 { riga.preavviso = nil }
            esito.abbonamenti.sostituisci(riga)
        }
        for riga in prezzi.tutte.values where esito.abbonamenti.tutte[riga.abbonamento] == nil { esito.prezzi.togli(riga.id) }
        for var riga in addebiti.tutte.values {
            let abbonamentoOk = riga.abbonamento.map { esito.abbonamenti.tutte[$0] != nil } ?? true
            guard servizi.tutte[riga.servizio] != nil, abbonamentoOk else { esito.addebiti.togli(riga.id); continue }
            if let metodo = riga.metodo, metodi.tutte[metodo] == nil { riga.metodo = nil }
            riga.tag = riga.tag.filter { tag.tutte[$0] != nil }
            esito.addebiti.sostituisci(riga)
        }
        return esito
    }
}
