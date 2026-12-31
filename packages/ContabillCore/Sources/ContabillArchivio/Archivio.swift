import ContabillCore
import Foundation

/// L'archivio sul telefono, in SQLite: l'unica fonte dei dati.
///
/// All'apertura si legge tutto in memoria, poi si scrivono solo le righe
/// cambiate, in un'unica transazione.
public final class Archivio {
    private let db: Database

    /// Apre l'archivio, creandolo o portandolo alla versione attuale.
    ///
    /// `prima` viene chiamata quando un archivio esistente sta per cambiare
    /// versione: è il momento di metterne da parte una copia.
    public init(percorso: String, primaDiAggiornare: (Archivio) throws -> Void = { _ in }) throws {
        db = try Database(percorso: percorso)
        try db.esegui("PRAGMA journal_mode = WAL; PRAGMA synchronous = FULL; PRAGMA foreign_keys = ON;")

        let versione = try db.versione
        guard versione <= Schema.versioni.count else {
            throw ErroreArchivio(codice: 0, messaggio: "archivio creato da una versione più recente dell'app (\(versione))")
        }
        if versione > 0, versione < Schema.versioni.count { try primaDiAggiornare(self) }
        for numero in versione..<Schema.versioni.count {
            try db.transazione {
                try db.esegui(Schema.versioni[numero])
                try db.esegui("PRAGMA user_version = \(numero + 1)")
            }
        }
    }

    // MARK: Lettura

    public func leggi() throws -> Dati {
        var tagServizi: [UUID: Set<UUID>] = [:], tagAddebiti: [UUID: Set<UUID>] = [:], pause: [UUID: [Pausa]] = [:]
        try db.interroga("SELECT servizio_id, tag_id FROM servizio_tag") {
            tagServizi[try $0.idObbligatorio(0), default: []].insert(try $0.idObbligatorio(1))
        }
        try db.interroga("SELECT addebito_id, tag_id FROM addebito_tag") {
            tagAddebiti[try $0.idObbligatorio(0), default: []].insert(try $0.idObbligatorio(1))
        }
        try db.interroga("SELECT abbonamento_id, dal, al FROM pausa ORDER BY dal") {
            pause[try $0.idObbligatorio(0), default: []].append(Pausa(dal: try $0.giornoObbligatorio(1), al: $0.giorno(2)))
        }

        var dati = Dati()
        dati.categorie = try tabella()
        dati.tag = try tabella()
        dati.metodi = try tabella()
        dati.servizi = try tabella { $0.tag = tagServizi[$0.id] ?? [] }
        dati.abbonamenti = try tabella { $0.pause = pause[$0.id] ?? [] }
        dati.prezzi = try tabella()
        dati.addebiti = try tabella { $0.tag = tagAddebiti[$0.id] ?? [] }
        return dati
    }

    private func tabella<R: RigaSQL>(_ completa: (inout R) -> Void = { _ in }) throws -> Tabella<R> {
        let proprie = Int32(R.colonne.count)
        var righe: [R] = []
        try db.interroga("SELECT \(R.colonne.joined(separator: ", ")), id, aggiornato, eliminato FROM \(R.tabella)") {
            var riga = try R(id: $0.idObbligatorio(proprie), $0, aggiornato: Date(timeIntervalSince1970: $0.reale(proprie + 1)),
                             eliminato: $0.intero(proprie + 2) == 1)
            completa(&riga)
            righe.append(riga)
        }
        return Tabella(righe)
    }

    // MARK: Scrittura

    /// Salva le differenze tra due momenti. Se non ce ne sono, non scrive nulla.
    public func scrivi(da prima: Dati, a dopo: Dati) throws {
        guard prima != dopo else { return }
        try db.transazione {
            // I riferimenti si controllano alla fine: così l'ordine non conta.
            try db.esegui("PRAGMA defer_foreign_keys = ON")
            try salva(prima.categorie, dopo.categorie)
            try salva(prima.tag, dopo.tag)
            try salva(prima.metodi, dopo.metodi)
            try salva(prima.servizi, dopo.servizi) { try salvaTag($0.tag, "servizio", $0.id) }
            try salva(prima.abbonamenti, dopo.abbonamenti, poi: salvaPause)
            try salva(prima.prezzi, dopo.prezzi)
            try salva(prima.addebiti, dopo.addebiti) { try salvaTag($0.tag, "addebito", $0.id) }
        }
    }

    private func salva<R: RigaSQL>(_ prima: Tabella<R>, _ dopo: Tabella<R>, poi: (R) throws -> Void = { _ in }) throws {
        // Prima si tolgono le righe: una nuova può riusare la stessa scadenza.
        for id in prima.tutte.keys where dopo.tutte[id] == nil {
            try db.esegui("DELETE FROM \(R.tabella) WHERE id = ?", [.testo(id.uuidString)])
        }
        let colonne = ["id", "aggiornato", "eliminato"] + R.colonne
        let sql = """
            INSERT INTO \(R.tabella) (\(colonne.joined(separator: ", ")))
            VALUES (\(colonne.map { _ in "?" }.joined(separator: ", ")))
            ON CONFLICT(id) DO UPDATE SET \(colonne.dropFirst().map { "\($0) = excluded.\($0)" }.joined(separator: ", "))
            """
        for (id, riga) in dopo.tutte where prima.tutte[id] != riga {
            let comuni: [Valore] = [.testo(id.uuidString), .reale(riga.aggiornato.timeIntervalSince1970), Valore(riga.eliminato)]
            try db.esegui(sql, comuni + riga.valori)
            try poi(riga)
        }
    }

    private func salvaTag(_ tag: Set<UUID>, _ proprietario: String, _ id: UUID) throws {
        try db.esegui("DELETE FROM \(proprietario)_tag WHERE \(proprietario)_id = ?", [.testo(id.uuidString)])
        for tag in tag {
            try db.esegui("INSERT INTO \(proprietario)_tag VALUES (?, ?)", [.testo(id.uuidString), .testo(tag.uuidString)])
        }
    }

    private func salvaPause(_ abbonamento: Abbonamento) throws {
        try db.esegui("DELETE FROM pausa WHERE abbonamento_id = ?", [.testo(abbonamento.id.uuidString)])
        for pausa in abbonamento.pause {
            try db.esegui("INSERT INTO pausa VALUES (?, ?, ?)", [.testo(abbonamento.id.uuidString), .testo(pausa.dal.iso), Valore(pausa.al?.iso)])
        }
    }

    // MARK: Copia

    /// Scrive una copia completa e indipendente dell'archivio. Il file non deve esistere.
    public func copia(in percorso: String) throws {
        try db.esegui("VACUUM INTO ?", [.testo(percorso)])
    }
}
