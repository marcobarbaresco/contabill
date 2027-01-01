import Foundation

/// I campi della scheda di un abbonamento, sia nuovo sia da modificare.
public struct ModuloAbbonamento: Hashable, Sendable {
    public var nome = ""
    public var categoria: UUID?
    public var tag: Set<UUID> = []
    public var paginaDisdetta = ""
    public var note = ""

    public var costo: Costo?
    public var frequenza = Frequenza.mensile
    public var inizio: DataCivile
    public var fineProva: DataCivile?

    public var preavviso: Durata?
    public var impegno: Int?
    public var impegnoSiRinnova = true
    public var metodo: UUID?
    public var avviso: Durata? = .giorni(2)

    public init(inizio: DataCivile) { self.inizio = inizio }

    public enum Problema: Hashable, Sendable {
        case nomeMancante, prezzoMancante, provaPrimaDellInizio
    }

    /// Che cosa impedisce di salvare. Vuoto se la scheda è a posto.
    public var problemi: [Problema] {
        var esito: [Problema] = []
        if nome.normalizzata.isEmpty { esito.append(.nomeMancante) }
        if (costo?.euro ?? .zero) <= .zero { esito.append(.prezzoMancante) }
        if let fineProva, fineProva < inizio { esito.append(.provaPrimaDellInizio) }
        return esito
    }

    /// Quanto costa in un anno, a questo prezzo.
    public var costoAnnuo: Euro? { costo?.inUnAnno(frequenza) }
    /// Quanto pesa in media ogni mese.
    public var costoMensile: Euro? { costo?.inUnMese(frequenza) }

    /// Il giorno del primo addebito.
    public var primoAddebito: DataCivile { fineProva ?? inizio }
}

/// Fin dove arriva una modifica a prezzo, frequenza o date.
public enum Portata: Hashable, Sendable {
    /// Era sbagliato: si correggono anche gli addebiti passati non confermati.
    case ancheIlPassato
    /// È cambiato: vale dal prossimo addebito e il passato resta com'è.
    case daOra
}

extension Dati {
    /// Il servizio con quel nome, senza badare a maiuscole e accenti.
    public func servizio(chiamato nome: String) -> Servizio? {
        let cercato = nome.normalizzata
        return servizi.righe.first { $0.nome.normalizzata == cercato }
    }

    /// Salva un nuovo abbonamento e ricostruisce gli addebiti già passati.
    ///
    /// Se il servizio esiste già, diventa un altro periodo dello stesso servizio
    /// e il totale speso continua a sommarsi.
    @discardableResult
    public mutating func aggiungi(_ modulo: ModuloAbbonamento, _ quando: Momento) -> (servizio: UUID, abbonamento: UUID) {
        let servizio: UUID
        if let esistente = self.servizio(chiamato: modulo.nome) {
            // Ciò che la scheda lascia vuoto resta com'era: le note non si perdono.
            servizio = esistente.id
            var completo = modulo
            completo.nome = esistente.nome
            if modulo.note.ripulito.isEmpty { completo.note = esistente.note }
            if modulo.paginaDisdetta.ripulito.isEmpty { completo.paginaDisdetta = esistente.paginaDisdetta ?? "" }
            aggiornaServizio(servizio, con: completo, quando)
        } else {
            servizio = UUID()
            servizi.metti(Servizio(id: servizio, nome: modulo.nome.ripulito), il: quando.adesso)
            aggiornaServizio(servizio, con: modulo, quando)
        }

        let nuovo = Abbonamento(
            servizio: servizio, frequenza: modulo.frequenza, inizio: modulo.inizio, fineProva: modulo.fineProva,
            preavviso: modulo.preavviso, impegno: modulo.impegno, impegnoSiRinnova: modulo.impegnoSiRinnova,
            metodo: modulo.metodo, avviso: modulo.avviso
        )
        abbonamenti.metti(nuovo, il: quando.adesso)
        prezzi.metti(Prezzo(abbonamento: nuovo.id, costo: modulo.costo ?? Costo(.zero), dal: modulo.inizio), il: quando.adesso)
        _ = creaAddebitiMaturati(quando)
        return (servizio, nuovo.id)
    }

    private mutating func aggiornaServizio(_ id: UUID, con modulo: ModuloAbbonamento, _ quando: Momento) {
        servizi.cambia(id, il: quando.adesso) {
            $0.nome = modulo.nome.ripulito
            $0.categoria = modulo.categoria
            $0.tag = modulo.tag
            $0.paginaDisdetta = modulo.paginaDisdetta.ripulito.nilSeVuoto
            $0.note = modulo.note.ripulito
        }
    }

    /// La scheda già compilata con i dati attuali.
    public func modulo(di id: UUID, oggi: DataCivile) -> ModuloAbbonamento? {
        guard let abbonamento = abbonamenti[id], let servizio = servizi[abbonamento.servizio] else { return nil }
        var modulo = ModuloAbbonamento(inizio: abbonamento.inizio)
        modulo.nome = servizio.nome
        modulo.categoria = servizio.categoria
        modulo.tag = servizio.tag
        modulo.paginaDisdetta = servizio.paginaDisdetta ?? ""
        modulo.note = servizio.note
        modulo.costo = prezzoAttuale(di: abbonamento, oggi: oggi)?.costo
        modulo.frequenza = abbonamento.frequenza
        modulo.fineProva = abbonamento.fineProva
        modulo.preavviso = abbonamento.preavviso
        modulo.impegno = abbonamento.impegno
        modulo.impegnoSiRinnova = abbonamento.impegnoSiRinnova
        modulo.metodo = abbonamento.metodo
        modulo.avviso = abbonamento.avviso
        return modulo
    }

    /// Il prezzo del prossimo addebito o, se non ce ne sono più, dell'ultimo.
    public func prezzoAttuale(di abbonamento: Abbonamento, oggi: DataCivile) -> Prezzo? {
        listino(di: abbonamento.id).valido(il: abbonamento.prossimaScadenza(dopo: oggi) ?? oggi)
    }

    /// Se la modifica tocca prezzo o date e ci sono addebiti passati, bisogna
    /// chiedere fin dove arriva.
    public func serveLaPortata(per id: UUID, _ modulo: ModuloAbbonamento, oggi: DataCivile) -> Bool {
        guard let abbonamento = abbonamenti[id], addebiti.righe.contains(where: { $0.abbonamento == id }) else { return false }
        return abbonamento.calendarioDiverso(da: modulo) || prezzoAttuale(di: abbonamento, oggi: oggi)?.costo != modulo.costo
    }

    /// Salva le modifiche. Restituisce l'abbonamento a cui valgono: cambia se le
    /// nuove condizioni aprono un altro periodo.
    @discardableResult
    public mutating func modifica(_ id: UUID, con modulo: ModuloAbbonamento, _ portata: Portata, _ quando: Momento) -> UUID {
        guard let prima = abbonamenti[id] else { return id }
        aggiornaServizio(prima.servizio, con: modulo, quando)

        if portata == .daOra, prima.calendarioDiverso(da: modulo) {
            return apriNuovoPeriodo(dopo: prima, con: modulo, quando)
        }

        let prezzo = prezzoAttuale(di: prima, oggi: quando.oggi)
        let prossima = prima.prossimaScadenza(dopo: quando.oggi) ?? quando.oggi
        abbonamenti.cambia(id, il: quando.adesso) {
            $0.frequenza = modulo.frequenza
            $0.inizio = modulo.inizio
            $0.fineProva = modulo.fineProva
            $0.preavviso = modulo.preavviso
            $0.impegno = modulo.impegno
            $0.impegnoSiRinnova = modulo.impegnoSiRinnova
            $0.metodo = modulo.metodo
            $0.avviso = modulo.avviso
        }
        if let costo = modulo.costo, costo != prezzo?.costo {
            if portata == .daOra {
                cambiaPrezzo(di: id, a: costo, dal: prossima, quando)
            } else if let prezzo {
                prezzi.cambia(prezzo.id, il: quando.adesso) { $0.costo = costo }
            }
        }
        // Il primo prezzo comincia con l'abbonamento.
        if let primo = listino(di: id).first, primo.dal != modulo.inizio, primo.dal == prima.inizio {
            prezzi.cambia(primo.id, il: quando.adesso) { $0.dal = modulo.inizio }
        }
        ricostruisciPresunti(di: id, quando)
        return id
    }

    private mutating func apriNuovoPeriodo(dopo prima: Abbonamento, con modulo: ModuloAbbonamento, _ quando: Momento) -> UUID {
        let rinnovo = prima.prossimaScadenza(dopo: quando.oggi) ?? quando.oggi
        let sceltaNuova = modulo.inizio != prima.inizio && modulo.inizio > quando.oggi
        var nuovo = modulo
        nuovo.inizio = sceltaNuova ? modulo.inizio : rinnovo
        nuovo.fineProva = nil
        abbonamenti.cambia(prima.id, il: quando.adesso) {
            $0.disdettoIl = quando.oggi
            $0.attivoFino = min(rinnovo, nuovo.inizio)
        }
        ricostruisciPresunti(di: prima.id, quando)
        return aggiungi(nuovo, quando).abbonamento
    }

    // MARK: Prezzo

    /// Registra un nuovo prezzo da un certo giorno. Il precedente resta nello storico.
    public mutating func cambiaPrezzo(di id: UUID, a costo: Costo, dal: DataCivile, _ quando: Momento) {
        if let stesso = listino(di: id).first(where: { $0.dal == dal }) {
            prezzi.cambia(stesso.id, il: quando.adesso) { $0.costo = costo }
        } else {
            prezzi.metti(Prezzo(abbonamento: id, costo: costo, dal: dal), il: quando.adesso)
        }
        ricostruisciPresunti(di: id, quando)
    }

    /// Toglie una variazione dallo storico. L'ultimo prezzo rimasto non si elimina.
    public mutating func eliminaPrezzo(_ id: UUID, _ quando: Momento) {
        guard let prezzo = prezzi[id], listino(di: prezzo.abbonamento).count > 1 else { return }
        prezzi.elimina(id, il: quando.adesso)
        ricostruisciPresunti(di: prezzo.abbonamento, quando)
    }

    // MARK: Disdetta e pausa

    /// Il giorno fino a cui si può usare il servizio, disdicendolo oggi.
    public func fineSeDisdici(_ id: UUID, oggi: DataCivile) -> DataCivile {
        guard let abbonamento = abbonamenti[id] else { return oggi }
        return abbonamento.termineDisdetta(oggi: oggi)?.rinnovo ?? abbonamento.prossimaScadenza(dopo: oggi) ?? oggi
    }

    public mutating func disdici(_ id: UUID, attivoFino: DataCivile, _ quando: Momento) {
        abbonamenti.cambia(id, il: quando.adesso) {
            $0.disdettoIl = quando.oggi
            $0.attivoFino = attivoFino
        }
        ricostruisciPresunti(di: id, quando)
    }

    /// Annulla una disdetta non ancora arrivata alla fine.
    public mutating func annullaDisdetta(_ id: UUID, _ quando: Momento) {
        abbonamenti.cambia(id, il: quando.adesso) {
            $0.disdettoIl = nil
            $0.attivoFino = nil
        }
        ricostruisciPresunti(di: id, quando)
    }

    public mutating func mettiInPausa(_ id: UUID, dal: DataCivile, al: DataCivile?, _ quando: Momento) {
        abbonamenti.cambia(id, il: quando.adesso) { abbonamento in
            abbonamento.pause.removeAll { $0.dal >= dal || $0.comprende(dal) }
            abbonamento.pause.append(Pausa(dal: dal, al: al))
        }
        ricostruisciPresunti(di: id, quando)
    }

    /// Riprende da un certo giorno, chiudendo la pausa in corso o in programma.
    public mutating func riprendi(_ id: UUID, dal giorno: DataCivile, _ quando: Momento) {
        abbonamenti.cambia(id, il: quando.adesso) { abbonamento in
            abbonamento.pause = abbonamento.pause.compactMap { pausa in
                if pausa.dal >= giorno { return nil }
                return pausa.comprende(giorno) ? Pausa(dal: pausa.dal, al: giorno) : pausa
            }
        }
        ricostruisciPresunti(di: id, quando)
    }

    // MARK: Eliminazione

    /// Elimina un abbonamento con i suoi prezzi e i suoi addebiti.
    public mutating func eliminaAbbonamento(_ id: UUID, _ quando: Momento) {
        for prezzo in listino(di: id) { prezzi.elimina(prezzo.id, il: quando.adesso) }
        eliminaAddebiti(addebiti.righe.filter { $0.abbonamento == id }.map(\.id), quando)
        abbonamenti.elimina(id, il: quando.adesso)
    }

    /// Elimina un servizio e tutto il suo storico.
    public mutating func eliminaServizio(_ id: UUID, _ quando: Momento) {
        for abbonamento in abbonamenti.righe where abbonamento.servizio == id {
            eliminaAbbonamento(abbonamento.id, quando)
        }
        eliminaAddebiti(addebiti.righe.filter { $0.servizio == id }.map(\.id), quando)
        servizi.elimina(id, il: quando.adesso)
    }
}

extension Costo {
    func inUnAnno(_ frequenza: Frequenza) -> Euro { Euro((Decimal(euro.centesimi) * frequenza.volteAllAnno).arrotondato) }
    func inUnMese(_ frequenza: Frequenza) -> Euro { Euro((Decimal(euro.centesimi) * frequenza.volteAllAnno / 12).arrotondato) }
}

extension Abbonamento {
    func calendarioDiverso(da modulo: ModuloAbbonamento) -> Bool {
        frequenza != modulo.frequenza || inizio != modulo.inizio || fineProva != modulo.fineProva
    }
}

extension String {
    var ripulito: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilSeVuoto: String? { isEmpty ? nil : self }
}
