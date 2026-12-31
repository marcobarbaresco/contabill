import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

/// Un errore di SQLite, con il messaggio originale.
public struct ErroreArchivio: Error, CustomStringConvertible {
    public let codice: Int32
    public let messaggio: String
    public var description: String { "SQLite \(codice): \(messaggio)" }
}

/// Un valore da scrivere in una colonna.
enum Valore {
    case testo(String), intero(Int), reale(Double), nullo

    init(_ testo: String?) { self = testo.map(Valore.testo) ?? .nullo }
    init(_ numero: Int?) { self = numero.map(Valore.intero) ?? .nullo }
    init(_ vero: Bool) { self = .intero(vero ? 1 : 0) }
}

/// Il minimo indispensabile per usare SQLite senza librerie esterne.
final class Database {
    private let db: OpaquePointer
    /// Istruzioni già preparate: si riusano, perché scrivere molte righe sia veloce.
    private var pronte: [String: OpaquePointer] = [:]

    init(percorso: String) throws {
        var aperto: OpaquePointer?
        let esito = sqlite3_open_v2(percorso, &aperto, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        guard esito == SQLITE_OK, let aperto else {
            let messaggio = aperto.map { String(cString: sqlite3_errmsg($0)) } ?? "apertura non riuscita"
            sqlite3_close_v2(aperto)
            throw ErroreArchivio(codice: esito, messaggio: messaggio)
        }
        db = aperto
        sqlite3_busy_timeout(db, 3_000)
    }

    deinit {
        for istruzione in pronte.values { sqlite3_finalize(istruzione) }
        sqlite3_close_v2(db)
    }

    /// Esegue una o più istruzioni senza parametri.
    func esegui(_ sql: String) throws {
        try controlla(sqlite3_exec(db, sql, nil, nil, nil))
    }

    func esegui(_ sql: String, _ valori: [Valore]) throws {
        try interroga(sql, valori) { _ in }
    }

    func interroga(_ sql: String, _ valori: [Valore] = [], _ riga: (Lettura) throws -> Void) throws {
        let istruzione = try prepara(sql)
        defer {
            sqlite3_reset(istruzione)
            sqlite3_clear_bindings(istruzione)
        }
        for (indice, valore) in valori.enumerated() {
            let posto = Int32(indice + 1)
            switch valore {
            case .testo(let testo): try controlla(sqlite3_bind_text(istruzione, posto, testo, -1, Self.copiaIlTesto))
            case .intero(let numero): try controlla(sqlite3_bind_int64(istruzione, posto, Int64(numero)))
            case .reale(let numero): try controlla(sqlite3_bind_double(istruzione, posto, numero))
            case .nullo: try controlla(sqlite3_bind_null(istruzione, posto))
            }
        }
        while true {
            let esito = sqlite3_step(istruzione)
            if esito == SQLITE_DONE { return }
            guard esito == SQLITE_ROW else { throw errore(esito) }
            try riga(Lettura(istruzione: istruzione))
        }
    }

    /// Tutto o niente: se qualcosa va storto, l'archivio resta com'era.
    func transazione(_ operazioni: () throws -> Void) throws {
        try esegui("BEGIN IMMEDIATE")
        do {
            try operazioni()
            try esegui("COMMIT")
        } catch {
            try? esegui("ROLLBACK")
            throw error
        }
    }

    var versione: Int {
        get throws {
            var valore = 0
            try interroga("PRAGMA user_version") { valore = $0.intero(0) ?? 0 }
            return valore
        }
    }

    // SQLITE_TRANSIENT: SQLite si fa una copia del testo.
    private static let copiaIlTesto = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func prepara(_ sql: String) throws -> OpaquePointer {
        if let pronta = pronte[sql] { return pronta }
        var istruzione: OpaquePointer?
        try controlla(sqlite3_prepare_v2(db, sql, -1, &istruzione, nil))
        guard let istruzione else { throw errore(SQLITE_ERROR) }
        pronte[sql] = istruzione
        return istruzione
    }

    private func controlla(_ esito: Int32) throws {
        if esito != SQLITE_OK { throw errore(esito) }
    }

    private func errore(_ codice: Int32) -> ErroreArchivio {
        ErroreArchivio(codice: codice, messaggio: String(cString: sqlite3_errmsg(db)))
    }
}

/// La riga corrente di una ricerca. Le colonne si leggono per posizione.
struct Lettura {
    let istruzione: OpaquePointer

    func testo(_ colonna: Int32) -> String? {
        sqlite3_column_text(istruzione, colonna).map { String(cString: $0) }
    }

    func intero(_ colonna: Int32) -> Int? {
        sqlite3_column_type(istruzione, colonna) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(istruzione, colonna))
    }

    func reale(_ colonna: Int32) -> Double { sqlite3_column_double(istruzione, colonna) }
}
