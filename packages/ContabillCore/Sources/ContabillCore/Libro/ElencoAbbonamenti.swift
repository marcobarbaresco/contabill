import Foundation

/// Un abbonamento con tutto ciò che serve per mostrarlo in un elenco.
public struct VoceAbbonamento: Identifiable, Hashable, Sendable {
    public let abbonamento: Abbonamento
    public let servizio: Servizio
    public let stato: StatoAbbonamento
    public let costo: Costo?
    /// Il prossimo addebito, se ce ne sarà uno.
    public let prossimo: DataCivile?
    /// Il termine per disdire, solo se è importante e vicino.
    public let termineVicino: TermineDisdetta?

    public var id: UUID { abbonamento.id }

    /// Quanto costa in un anno, al prezzo di oggi.
    public var costoAnnuo: Euro? { costo?.inUnAnno(abbonamento.frequenza) }
    /// Quanto pesa in media ogni mese.
    public var costoMensile: Euro? { costo?.inUnMese(abbonamento.frequenza) }

    /// La data che decide la posizione nell'elenco.
    var riferimento: DataCivile {
        switch stato {
        case .inProva(let fino), .disdetto(let fino): fino
        case .terminato(let il): il
        case .attivo, .inPausa: prossimo ?? abbonamento.inizio
        }
    }
}

public struct ElencoAbbonamenti: Hashable, Sendable {
    public let entro7Giorni: [VoceAbbonamento]
    public let piuAvanti: [VoceAbbonamento]
    public let inPausa: [VoceAbbonamento]
    public let terminati: [VoceAbbonamento]
    public let costoMensile: Euro
    public let costoAnnuo: Euro
    public let attivi: Int

    public var vuoto: Bool {
        entro7Giorni.isEmpty && piuAvanti.isEmpty && inPausa.isEmpty && terminati.isEmpty
    }
}

extension Libro {
    func voce(_ abbonamento: Abbonamento) -> VoceAbbonamento? {
        guard let servizio = dati.servizi[abbonamento.servizio] else { return nil }
        var vicino: TermineDisdetta?
        if abbonamento.termineImportante, let termine = abbonamento.termineDisdetta(oggi: oggi),
           termine.entro <= oggi.aggiungendo(giorni: 30) {
            vicino = termine
        }
        return VoceAbbonamento(
            abbonamento: abbonamento, servizio: servizio, stato: abbonamento.stato(oggi: oggi),
            costo: costoAttuale(di: abbonamento), prossimo: abbonamento.prossimaScadenza(dopo: oggi),
            termineVicino: vicino
        )
    }

    /// Gli abbonamenti ordinati per scadenza. Il filtro ignora periodo e stato.
    public func abbonamenti(_ filtro: Filtro = Filtro()) -> ElencoAbbonamenti {
        let scelti = dati.abbonamenti.righe.filter { abbonamento in
            dati.servizi[abbonamento.servizio].map { filtro.accetta(abbonamento, di: $0) } ?? false
        }
        let voci = scelti.compactMap(voce)
            .sorted { ($0.riferimento, $0.servizio.nome.normalizzata) < ($1.riferimento, $1.servizio.nome.normalizzata) }

        var aperti: [VoceAbbonamento] = [], inPausa: [VoceAbbonamento] = [], chiusi: [VoceAbbonamento] = []
        for voce in voci {
            switch voce.stato {
            case .attivo, .inProva, .disdetto: aperti.append(voce)
            case .inPausa: inPausa.append(voce)
            case .terminato: chiusi.append(voce)
            }
        }
        // Un periodo finito si mostra solo se il servizio non ne ha uno in corso.
        let inCorso = Set((aperti + inPausa).map(\.servizio.id))
        var visti = Set<UUID>()
        let terminati = chiusi.reversed().filter { !inCorso.contains($0.servizio.id) && visti.insert($0.servizio.id).inserted }

        let limite = oggi.aggiungendo(giorni: 7)
        return ElencoAbbonamenti(
            entro7Giorni: aperti.filter { $0.riferimento <= limite },
            piuAvanti: aperti.filter { $0.riferimento > limite },
            inPausa: inPausa, terminati: Array(terminati),
            costoMensile: costoMensile(di: scelti), costoAnnuo: costoAnnuo(di: scelti),
            attivi: aperti.count { $0.stato == .attivo }
        )
    }

    /// I prossimi rinnovi, più quelli con un termine per disdire ormai vicino.
    public func prossimiRinnovi(_ quanti: Int = 4) -> [VoceAbbonamento] {
        let voci = dati.abbonamenti.righe.compactMap(voce)
            .compactMap { voce in voce.prossimo.map { (data: $0, voce: voce) } }
            .sorted { ($0.data, $0.voce.servizio.nome.normalizzata) < ($1.data, $1.voce.servizio.nome.normalizzata) }
        let limite = oggi.aggiungendo(giorni: 14)
        return voci.enumerated()
            .filter { numero, voce in numero < quanti || voce.voce.termineVicino.map { $0.entro <= limite } == true }
            .map(\.element.voce)
    }
}

// MARK: - Scheda di un servizio

public struct PuntoPrezzo: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let abbonamento: UUID
    public let dal: DataCivile
    public let costo: Costo
    public let frequenza: Frequenza
    /// Rispetto al prezzo precedente, in decimi di punto: 77 è +7,7%.
    /// `nil` per il primo prezzo o se è cambiata la frequenza.
    public let variazione: Int?
}

public struct SchedaServizio: Sendable {
    public let servizio: Servizio
    public let categoria: Categoria?
    public let tag: [Tag]
    /// L'abbonamento in corso o, se sono tutti finiti, l'ultimo.
    public let principale: VoceAbbonamento?
    /// Gli altri periodi, dal più recente.
    public let altri: [VoceAbbonamento]
    public let dal: DataCivile?
    /// Solo addebiti già avvenuti.
    public let speso: Totale
    /// Per anno, dal più recente.
    public let anni: [(anno: Int, totale: Euro)]
    public let termine: TermineDisdetta?
    public let prezzi: [PuntoPrezzo]
    /// Dal più recente.
    public let addebiti: [Voce]
}

extension Libro {
    public func scheda(_ id: UUID) -> SchedaServizio? {
        guard let servizio = dati.servizi[id] else { return nil }
        let periodi = abbonamenti(di: id)
        let voci = periodi.compactMap(voce)
        let principale = voci
            .filter { if case .terminato = $0.stato { false } else { true } }
            .min { a, b in
                let chiusoA = a.abbonamento.attivoFino != nil, chiusoB = b.abbonamento.attivoFino != nil
                return chiusoA == chiusoB ? a.riferimento < b.riferimento : !chiusoA
            } ?? voci.max { $0.riferimento < $1.riferimento }

        let addebiti = avvenuti.filter { $0.servizio == id }
        let anni = Dictionary(grouping: addebiti, by: \.data.anno)
            .map { (anno: $0, totale: $1.map(\.euro).somma) }
            .sorted { $0.anno > $1.anno }

        return SchedaServizio(
            servizio: servizio, categoria: dati.categorie[servizio.categoria],
            tag: tag.filter { servizio.tag.contains($0.id) },
            principale: principale, altri: voci.filter { $0.id != principale?.id }.reversed(),
            dal: periodi.map(\.inizio).min(), speso: Totale(addebiti), anni: anni,
            termine: principale?.abbonamento.termineDisdetta(oggi: oggi),
            prezzi: storicoPrezzi(periodi), addebiti: addebiti.reversed()
        )
    }

    private func storicoPrezzi(_ periodi: [Abbonamento]) -> [PuntoPrezzo] {
        var esito: [PuntoPrezzo] = []
        for periodo in periodi {
            for prezzo in listino(di: periodo.id) {
                var variazione: Int?
                if let ultimo = esito.last, ultimo.frequenza == periodo.frequenza, ultimo.costo.euro > .zero {
                    let prima = Decimal(ultimo.costo.euro.centesimi), dopo = Decimal(prezzo.costo.euro.centesimi)
                    variazione = ((dopo - prima) * 1_000 / prima).arrotondato
                    // Chi riprende allo stesso prezzo non ha avuto variazioni.
                    if variazione == 0 { continue }
                }
                esito.append(PuntoPrezzo(id: prezzo.id, abbonamento: periodo.id, dal: prezzo.dal, costo: prezzo.costo,
                                         frequenza: periodo.frequenza, variazione: variazione))
            }
        }
        return esito
    }
}
