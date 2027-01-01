import ContabillCore
import Foundation

/// Come una riga si scrive nella sua tabella e si rilegge.
protocol RigaSQL: Riga {
    static var tabella: String { get }
    /// Le colonne proprie. `id`, `aggiornato` ed `eliminato` ci sono sempre.
    static var colonne: [String] { get }
    var valori: [Valore] { get }
    /// Le colonne arrivano nell'ordine di `colonne`.
    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws
}

extension Lettura {
    private func malformata(_ colonna: Int32) -> ErroreArchivio {
        ErroreArchivio(codice: 0, messaggio: "valore non valido nella colonna \(colonna): \(testo(colonna) ?? "vuoto")")
    }

    func stringa(_ colonna: Int32) -> String { testo(colonna) ?? "" }

    func id(_ colonna: Int32) -> UUID? { testo(colonna).flatMap(UUID.init(uuidString:)) }

    func idObbligatorio(_ colonna: Int32) throws -> UUID {
        guard let id = id(colonna) else { throw malformata(colonna) }
        return id
    }

    func giorno(_ colonna: Int32) -> DataCivile? { testo(colonna).flatMap(DataCivile.init(iso:)) }

    func giornoObbligatorio(_ colonna: Int32) throws -> DataCivile {
        guard let giorno = giorno(colonna) else { throw malformata(colonna) }
        return giorno
    }

    func scelta<T: RawRepresentable<String>>(_ colonna: Int32) throws -> T {
        guard let valore = testo(colonna).flatMap(T.init(rawValue:)) else { throw malformata(colonna) }
        return valore
    }

    /// Tre colonne di seguito: centesimi, prezzo originale e valuta.
    func costo(da colonna: Int32) -> Costo {
        var originale: ImportoEstero?
        if let centesimi = intero(colonna + 1), let valuta = testo(colonna + 2) {
            originale = ImportoEstero(centesimi: centesimi, valuta: valuta)
        }
        return Costo(Euro(intero(colonna) ?? 0), originale: originale)
    }
}

extension Costo {
    var valori: [Valore] { [.intero(euro.centesimi), Valore(originale?.centesimi), Valore(originale?.valuta)] }
}

extension Categoria: RigaSQL {
    static let tabella = "categoria"
    static let colonne = ["nome", "tinta", "ordine"]
    var valori: [Valore] { [.testo(nome), .testo(tinta.rawValue), .intero(ordine)] }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, nome: riga.stringa(0), tinta: Tinta(rawValue: riga.stringa(1)) ?? .ardesia, ordine: riga.intero(2) ?? 0,
                  aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension Tag: RigaSQL {
    static let tabella = "tag"
    static let colonne = ["nome"]
    var valori: [Valore] { [.testo(nome)] }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, nome: riga.stringa(0), aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension MetodoPagamento: RigaSQL {
    static let tabella = "metodo_pagamento"
    static let colonne = ["nome", "tipo", "scadenza", "addebita_su"]
    var valori: [Valore] { [.testo(nome), .testo(tipo.rawValue), Valore(scadenza?.iso), Valore(addebitaSu?.uuidString)] }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, nome: riga.stringa(0), tipo: Tipo(rawValue: riga.stringa(1)) ?? .altro,
                  scadenza: riga.testo(2).flatMap(MeseCivile.init(iso:)), addebitaSu: riga.id(3),
                  aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension Servizio: RigaSQL {
    static let tabella = "servizio"
    static let colonne = ["nome", "categoria_id", "pagina_disdetta", "note"]
    var valori: [Valore] { [.testo(nome), Valore(categoria?.uuidString), Valore(paginaDisdetta), .testo(note)] }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, nome: riga.stringa(0), categoria: riga.id(1), paginaDisdetta: riga.testo(2), note: riga.stringa(3),
                  aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension Abbonamento: RigaSQL {
    static let tabella = "abbonamento"
    static let colonne = ["servizio_id", "ogni", "unita", "inizio", "fine_prova", "preavviso", "impegno", "impegno_si_rinnova",
                          "metodo_id", "avviso", "disdetto_il", "attivo_fino", "preavviso_unita", "avviso_unita"]
    var valori: [Valore] {
        [.testo(servizio.uuidString), .intero(frequenza.ogni), .testo(frequenza.unita.rawValue), .testo(inizio.iso), Valore(fineProva?.iso),
         .intero(preavviso?.quante ?? 0), Valore(impegno), Valore(impegnoSiRinnova), Valore(metodo?.uuidString), Valore(avviso?.quante),
         Valore(disdettoIl?.iso), Valore(attivoFino?.iso), unita(preavviso), unita(avviso)]
    }

    private func unita(_ durata: Durata?) -> Valore { .testo((durata?.unita ?? .giorno).rawValue) }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        let preavviso = Durata(riga.intero(5) ?? 0, try riga.scelta(12))
        let unitaAvviso: Durata.Unita = try riga.scelta(13)
        self.init(id: id, servizio: try riga.idObbligatorio(0), frequenza: Frequenza(ogni: riga.intero(1) ?? 1, try riga.scelta(2)),
                  inizio: try riga.giornoObbligatorio(3), fineProva: riga.giorno(4), preavviso: preavviso.quante > 0 ? preavviso : nil,
                  impegno: riga.intero(6), impegnoSiRinnova: riga.intero(7) == 1, metodo: riga.id(8), avviso: riga.intero(9).map { Durata($0, unitaAvviso) },
                  disdettoIl: riga.giorno(10), attivoFino: riga.giorno(11), aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension Prezzo: RigaSQL {
    static let tabella = "prezzo"
    static let colonne = ["abbonamento_id", "centesimi", "originale", "valuta", "dal"]
    var valori: [Valore] { [.testo(abbonamento.uuidString)] + costo.valori + [.testo(dal.iso)] }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, abbonamento: try riga.idObbligatorio(0), costo: riga.costo(da: 1), dal: try riga.giornoObbligatorio(4),
                  aggiornato: aggiornato, eliminato: eliminato)
    }
}

extension Addebito: RigaSQL {
    static let tabella = "addebito"
    static let colonne = ["servizio_id", "abbonamento_id", "data", "centesimi", "originale", "valuta", "metodo_id", "stato", "origine",
                          "scadenza", "nota"]
    var valori: [Valore] {
        [.testo(servizio.uuidString), Valore(abbonamento?.uuidString), .testo(data.iso)] + costo.valori
            + [Valore(metodo?.uuidString), .testo(stato.rawValue), .testo(origine.rawValue), Valore(scadenza?.iso), .testo(nota)]
    }

    init(id: UUID, _ riga: Lettura, aggiornato: Date, eliminato: Bool) throws {
        self.init(id: id, servizio: try riga.idObbligatorio(0), abbonamento: riga.id(1), data: try riga.giornoObbligatorio(2),
                  costo: riga.costo(da: 3), metodo: riga.id(6), stato: try riga.scelta(7), origine: try riga.scelta(8),
                  scadenza: riga.giorno(9), nota: riga.stringa(10), aggiornato: aggiornato, eliminato: eliminato)
    }
}
