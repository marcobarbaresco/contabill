import Foundation

// MARK: - Calendario

public struct EventoCalendario: Identifiable, Hashable, Sendable {
    public enum Tipo: Hashable, Sendable {
        case addebito(Voce.Stato)
        case fineProva
        /// Ultimo giorno per disdire, con il rinnovo che si evita.
        case termine(rinnovo: DataCivile)
        /// Dopo la disdetta: ultimo giorno di utilizzo.
        case fineAccesso
    }

    public let giorno: DataCivile
    public let servizio: UUID
    public let abbonamento: UUID?
    public let tipo: Tipo
    public let costo: Costo?

    public var id: String { "\(giorno)-\(abbonamento ?? servizio)-\(tipo)" }
}

extension Libro {
    /// Che cosa succede in un mese, giorno per giorno.
    public func calendario(_ mese: MeseCivile) -> [DataCivile: [EventoCalendario]] {
        let giorni = mese.giorni
        var eventi = voci(in: giorni).map {
            EventoCalendario(giorno: $0.data, servizio: $0.servizio, abbonamento: $0.abbonamento,
                             tipo: .addebito($0.stato), costo: $0.costo)
        }
        for abbonamento in dati.abbonamenti.righe where dati.servizi[abbonamento.servizio] != nil {
            func aggiungi(_ giorno: DataCivile, _ tipo: EventoCalendario.Tipo, _ costo: Costo?) {
                guard giorni.contains(giorno) else { return }
                eventi.append(EventoCalendario(giorno: giorno, servizio: abbonamento.servizio,
                                               abbonamento: abbonamento.id, tipo: tipo, costo: costo))
            }
            if let fineProva = abbonamento.fineProva, fineProva > oggi, abbonamento.attivoFino == nil {
                aggiungi(fineProva, .fineProva, costo(di: abbonamento, il: fineProva))
            }
            if let attivoFino = abbonamento.attivoFino, attivoFino >= oggi {
                aggiungi(attivoFino, .fineAccesso, nil)
            }
            for termine in termini(di: abbonamento, finoA: giorni.upperBound) {
                aggiungi(termine.entro, .termine(rinnovo: termine.rinnovo), costo(di: abbonamento, il: termine.rinnovo))
            }
        }
        return Dictionary(grouping: eventi, by: \.giorno)
    }

    /// I termini importanti da oggi in poi, in ordine.
    func termini(di abbonamento: Abbonamento, finoA limite: DataCivile) -> [TermineDisdetta] {
        guard abbonamento.termineImportante else { return [] }
        var esito: [TermineDisdetta] = []
        var giorno = oggi
        while let termine = abbonamento.termineDisdetta(oggi: giorno), termine.entro <= limite, esito.count < 200 {
            esito.append(termine)
            giorno = termine.entro.aggiungendo(giorni: 1)
        }
        return esito
    }
}

// MARK: - Avvisi

/// Una notifica da programmare. Il testo lo scrive l'app, nella lingua del telefono.
public struct Avviso: Identifiable, Hashable, Sendable {
    public enum Tipo: String, Hashable, Sendable {
        case rinnovo, termine, fineProva
    }

    public let tipo: Tipo
    public let servizio: UUID
    public let abbonamento: UUID
    /// Il giorno in cui avvisare.
    public let giorno: DataCivile
    /// L'ora precisa, in minuti dalla mezzanotte, se l'anticipo è in ore. Altrimenti
    /// vale quella scelta nelle impostazioni.
    public let minuti: Int?
    /// Il giorno del rinnovo, del termine o della fine della prova.
    public let data: DataCivile
    /// Il rinnovo che si evita disdicendo in tempo.
    public let rinnovo: DataCivile
    public let costo: Costo

    public var id: String { "\(tipo.rawValue)-\(abbonamento.uuidString)-\(data.iso)" }
}

extension Libro {
    /// Gli avvisi dei prossimi mesi, dal più vicino.
    ///
    /// iOS ne tiene in coda al massimo 64: si programmano i primi e si rinnovano
    /// a ogni apertura.
    public func avvisi(massimo: Int = 60, mesi: Int = 12) -> [Avviso] {
        let limite = oggi.aggiungendo(mesi: mesi)
        var esito: [Avviso] = []

        for abbonamento in dati.abbonamenti.righe {
            guard let anticipo = abbonamento.avviso, dati.servizi[abbonamento.servizio] != nil else { continue }

            func aggiungi(_ tipo: Avviso.Tipo, data: DataCivile, rinnovo: DataCivile) {
                // Un rinnovo avviene quando comincia il suo giorno, un termine scade
                // quando il suo finisce: è da lì che si contano le ore.
                let inOre = anticipo.unita == .ora
                let giorno = (inOre && tipo != .rinnovo ? data.aggiungendo(giorni: 1) : data).prima(di: anticipo)
                let minuti = inOre ? (24 - anticipo.quante % 24) % 24 * 60 : nil
                guard giorno >= oggi, let costo = costo(di: abbonamento, il: rinnovo) else { return }
                esito.append(Avviso(tipo: tipo, servizio: abbonamento.servizio, abbonamento: abbonamento.id,
                                    giorno: giorno, minuti: minuti, data: data, rinnovo: rinnovo, costo: costo))
            }

            // Di prove e disdette si avvisa contando dall'ultimo giorno utile.
            var fineProva: DataCivile?
            if case .inProva(let fino) = abbonamento.stato(oggi: oggi), let termine = abbonamento.termineDisdetta(oggi: oggi) {
                fineProva = fino
                aggiungi(.fineProva, data: termine.entro, rinnovo: fino)
            }
            let termini = termini(di: abbonamento, finoA: limite).filter { $0.rinnovo != fineProva }
            for termine in termini { aggiungi(.termine, data: termine.entro, rinnovo: termine.rinnovo) }

            for rinnovo in previsti(in: oggi...limite, di: abbonamento) where rinnovo.data != fineProva {
                // Un termine che cade il giorno prima avvisa già anche del rinnovo.
                let giaAvvisato = termini.contains { $0.rinnovo == rinnovo.data && rinnovo.data.giorni(da: $0.entro) <= 3 }
                if !giaAvvisato { aggiungi(.rinnovo, data: rinnovo.data, rinnovo: rinnovo.data) }
            }
        }
        return Array(esito.sorted { ($0.giorno, $0.minuti ?? 0, $0.id) < ($1.giorno, $1.minuti ?? 0, $1.id) }.prefix(massimo))
    }
}

extension Dati {
    /// Il primo avviso che arriverebbe salvando la scheda così com'è.
    public func primoAvviso(con modulo: ModuloAbbonamento, modificando id: UUID? = nil, _ quando: Momento) -> Avviso? {
        var prova = self
        let abbonamento: UUID
        if let id {
            abbonamento = id
            prova.modifica(id, con: modulo, .ancheIlPassato, quando)
        } else {
            abbonamento = prova.aggiungi(modulo, quando).abbonamento
        }
        return Libro(prova, oggi: quando.oggi).avvisi(massimo: .max).first { $0.abbonamento == abbonamento }
    }
}

// MARK: - Ricerca

public struct EsitoRicerca: Hashable, Sendable {
    public var servizi: [Servizio] = []
    public var tag: [Tag] = []
    /// Dal più recente.
    public var addebiti: [Voce] = []

    public var vuoto: Bool { servizi.isEmpty && tag.isEmpty && addebiti.isEmpty }
}

extension Libro {
    /// Cerca tra servizi, tag e addebiti. Per gli addebiti vale anche l'importo.
    public func cerca(_ testo: String, massimoAddebiti: Int = 50) -> EsitoRicerca {
        let cercato = testo.normalizzata
        guard !cercato.isEmpty else { return EsitoRicerca() }

        let categorieTrovate = Set(categorie.filter { $0.nome.normalizzata.contains(cercato) }.map(\.id))
        let tagTrovati = tag.filter { $0.nome.normalizzata.contains(cercato) }
        let idTag = Set(tagTrovati.map(\.id))
        let trovati = servizi.filter { servizio in
            servizio.nome.normalizzata.contains(cercato)
                || servizio.categoria.map(categorieTrovate.contains) == true
                || !idTag.isDisjoint(with: servizio.tag)
        }
        let perNome = Set(servizi.filter { $0.nome.normalizzata.contains(cercato) }.map(\.id))
        let importo = cercato.contains(where: \.isNumber) ? cercato.replacingOccurrences(of: ".", with: ",") : nil

        let addebiti = avvenuti.reversed().filter { voce in
            perNome.contains(voce.servizio)
                || !idTag.isDisjoint(with: voce.tag)
                || voce.nota.normalizzata.contains(cercato)
                || importo.map { voce.euro.conVirgola.hasPrefix($0) } == true
        }
        return EsitoRicerca(servizi: trovati, tag: tagTrovati, addebiti: Array(addebiti.prefix(massimoAddebiti)))
    }
}

extension Euro {
    /// Per esempio 13,99. Non dipende dalla lingua del telefono.
    var conVirgola: String {
        let assoluto = abs(centesimi)
        return (centesimi < 0 ? "-" : "") + "\(assoluto / 100),\(DataCivile.cifre(assoluto % 100, 2))"
    }
}
