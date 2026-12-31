import Foundation

// Il passato si salva, il futuro si calcola. Alla scadenza nasce un addebito
// presunto, una volta sola: poi si conferma, si corregge o si elimina.

extension Dati {
    /// Crea gli addebiti delle scadenze arrivate. Restituisce quanti ne ha creati.
    @discardableResult
    public mutating func creaAddebitiMaturati(_ quando: Momento) -> Int {
        abbonamenti.righe.reduce(0) { $0 + creaMancanti(di: $1, quando) }
    }

    private mutating func creaMancanti(di abbonamento: Abbonamento, _ quando: Momento) -> Int {
        let scadenze = abbonamento.scadenze(finoA: quando.oggi)
        let mancanti = scadenze.filter { addebiti.tutte[UUID(da: abbonamento.id, giorno: $0)] == nil }
        guard !mancanti.isEmpty else { return 0 }

        // Se il giorno di addebito è cambiato, un mese già confermato o eliminato
        // non va creato di nuovo: basta che la vecchia scadenza sia vicina.
        let vecchie = addebiti.tutte.values
            .filter { $0.abbonamento == abbonamento.id && ($0.stato == .confermato || $0.eliminato) }
            .compactMap(\.scadenza)
        let periodo = abbonamento.frequenza.giorniCirca
        let listino = listino(di: abbonamento.id)
        var creati = 0

        for scadenza in mancanti where !vecchie.contains(where: { abs($0.giorni(da: scadenza)) * 2 < periodo }) {
            guard let prezzo = listino.valido(il: scadenza) else { continue }
            addebiti.metti(Addebito(
                id: UUID(da: abbonamento.id, giorno: scadenza),
                servizio: abbonamento.servizio, abbonamento: abbonamento.id,
                data: scadenza, costo: prezzo.costo, metodo: abbonamento.metodo,
                stato: .presunto, origine: .ricorrenza, scadenza: scadenza
            ), il: quando.adesso)
            creati += 1
        }
        return creati
    }

    /// Riallinea gli addebiti presunti dopo un cambio di condizioni.
    ///
    /// Quelli confermati o eliminati a mano non si toccano mai.
    mutating func ricostruisciPresunti(di id: UUID, _ quando: Momento) {
        guard let abbonamento = abbonamenti[id] else { return }
        let scadenze = Set(abbonamento.scadenze(finoA: quando.oggi))
        let listino = listino(di: id)

        for addebito in addebiti.righe where addebito.abbonamento == id && addebito.stato == .presunto {
            guard let scadenza = addebito.scadenza else { continue }
            if scadenze.contains(scadenza), let prezzo = listino.valido(il: scadenza) {
                addebiti.cambia(addebito.id, il: quando.adesso) { $0.costo = prezzo.costo }
            } else {
                addebiti.togli(addebito.id)
            }
        }
        _ = creaMancanti(di: abbonamento, quando)
    }

    public mutating func conferma(_ quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali {
            addebiti.cambia(id, il: quando.adesso) { $0.stato = .confermato }
        }
    }

    /// Corregge un addebito. Chi lo corregge l'ha controllato: diventa confermato.
    public mutating func correggi(_ id: UUID, _ quando: Momento, _ modifica: (inout Addebito) -> Void) {
        addebiti.cambia(id, il: quando.adesso) {
            modifica(&$0)
            $0.stato = .confermato
        }
    }

    /// Aggiunge un addebito a mano, o un rimborso se l'importo è negativo.
    @discardableResult
    public mutating func aggiungiAddebito(
        a servizio: UUID, abbonamento: UUID? = nil, data: DataCivile, costo: Costo,
        metodo: UUID? = nil, tag: Set<UUID> = [], nota: String = "", _ quando: Momento
    ) -> UUID {
        let nuovo = Addebito(servizio: servizio, abbonamento: abbonamento, data: data, costo: costo,
                             metodo: metodo, tag: tag, nota: nota)
        addebiti.metti(nuovo, il: quando.adesso)
        return nuovo.id
    }

    /// Un addebito eliminato non viene ricreato alla prossima apertura.
    public mutating func eliminaAddebiti(_ quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali { addebiti.elimina(id, il: quando.adesso) }
    }
}

// MARK: - Prezzi

extension Dati {
    /// I prezzi di un abbonamento, dal più vecchio.
    public func listino(di abbonamento: UUID) -> [Prezzo] {
        prezzi.righe.filter { $0.abbonamento == abbonamento }.sorted { $0.dal < $1.dal }
    }
}

extension Sequence where Element == Prezzo {
    /// Il prezzo in vigore quel giorno, in un elenco dal più vecchio.
    /// Prima del primo prezzo vale comunque il primo.
    public func valido(il giorno: DataCivile) -> Prezzo? {
        var esito: Prezzo?
        for prezzo in self {
            if esito != nil && prezzo.dal > giorno { break }
            esito = prezzo
        }
        return esito
    }
}

extension Frequenza {
    /// La durata del periodo in giorni, approssimata.
    var giorniCirca: Int {
        switch unita {
        case .giorno: ogni
        case .settimana: ogni * 7
        case .mese: ogni * 30
        case .anno: ogni * 365
        }
    }
}
