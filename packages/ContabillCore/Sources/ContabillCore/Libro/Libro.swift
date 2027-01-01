import Foundation

/// Un addebito come si vede negli elenchi: già avvenuto o ancora previsto.
public struct Voce: Identifiable, Hashable, Sendable {
    public enum Stato: Hashable, Sendable, CaseIterable {
        case previsto, daConfermare, confermato
    }

    /// Lo stesso identificativo prima e dopo la scadenza.
    public let id: UUID
    public let servizio: UUID
    public let abbonamento: UUID?
    public let data: DataCivile
    public let costo: Costo
    public let metodo: UUID?
    public let stato: Stato
    /// Tag del servizio e dell'addebito insieme.
    public let tag: Set<UUID>
    public let nota: String

    public var euro: Euro { costo.euro }
}

/// Un totale, con le sue parti. Dice sempre quanto è ancora da confermare.
public struct Totale: Hashable, Sendable {
    public private(set) var confermato = Euro.zero
    public private(set) var daConfermare = Euro.zero
    public private(set) var previsto = Euro.zero
    /// Quanti addebiti sono già avvenuti.
    public private(set) var avvenuti = 0

    public var addebitato: Euro { confermato + daConfermare }
    public var tutto: Euro { addebitato + previsto }

    public init(_ voci: some Sequence<Voce> = EmptyCollection<Voce>()) {
        for voce in voci {
            switch voce.stato {
            case .previsto: previsto += voce.euro
            case .daConfermare: daConfermare += voce.euro
            case .confermato: confermato += voce.euro
            }
            if voce.stato != .previsto { avvenuti += 1 }
        }
    }
}

/// Le risposte dell'app: totali, elenchi e scadenze, calcolati dall'archivio.
///
/// È una fotografia: quando i dati o il giorno cambiano, se ne crea un'altra.
public struct Libro: Sendable {
    public let dati: Dati
    public let oggi: DataCivile

    /// Per servizio, dal più vecchio.
    private let abbonamentiPerServizio: [UUID: [Abbonamento]]
    /// Per abbonamento, dal più vecchio.
    private let listini: [UUID: [Prezzo]]
    /// Addebiti già avvenuti, dal più vecchio.
    let avvenuti: [Voce]

    public init(_ dati: Dati, oggi: DataCivile) {
        self.dati = dati
        self.oggi = oggi
        abbonamentiPerServizio = Dictionary(grouping: dati.abbonamenti.righe, by: \.servizio)
            .mapValues { $0.sorted { ($0.inizio, $0.id.uuidString) < ($1.inizio, $1.id.uuidString) } }
        listini = Dictionary(grouping: dati.prezzi.righe, by: \.abbonamento)
            .mapValues { $0.sorted { $0.dal < $1.dal } }
        avvenuti = dati.addebiti.righe
            .compactMap { addebito in
                guard let servizio = dati.servizi[addebito.servizio] else { return nil }
                return Voce(
                    id: addebito.id, servizio: addebito.servizio, abbonamento: addebito.abbonamento,
                    data: addebito.data, costo: addebito.costo, metodo: addebito.metodo,
                    stato: addebito.stato == .confermato ? .confermato : .daConfermare,
                    tag: servizio.tag.union(addebito.tag), nota: addebito.nota
                )
            }
            .sorted { ($0.data, $0.id.uuidString) < ($1.data, $1.id.uuidString) }
    }

    // MARK: Ricerche di base

    public func abbonamenti(di servizio: UUID) -> [Abbonamento] { abbonamentiPerServizio[servizio] ?? [] }

    /// Dal più vecchio.
    public func listino(di abbonamento: UUID) -> [Prezzo] { listini[abbonamento] ?? [] }

    public func costo(di abbonamento: Abbonamento, il giorno: DataCivile) -> Costo? {
        listino(di: abbonamento.id).valido(il: giorno)?.costo
    }

    /// Il costo del prossimo addebito o, se non ce ne sono più, l'ultimo.
    public func costoAttuale(di abbonamento: Abbonamento) -> Costo? {
        costo(di: abbonamento, il: abbonamento.prossimaScadenza(dopo: oggi) ?? oggi)
    }

    /// Anche se è stato eliminato: lo storico deve restare leggibile.
    public func nomeMetodo(_ id: UUID?) -> String? { id.flatMap { dati.metodi.tutte[$0]?.nome } }

    public func categoria(di servizio: UUID) -> Categoria? { dati.categorie[dati.servizi[servizio]?.categoria] }

    /// In ordine di come le ha disposte chi usa l'app.
    public var categorie: [Categoria] {
        dati.categorie.righe.sorted { ($0.ordine, $0.nome) < ($1.ordine, $1.nome) }
    }

    public var tag: [Tag] { dati.tag.righe.sorted { $0.nome.normalizzata < $1.nome.normalizzata } }
    public var metodi: [MetodoPagamento] { dati.metodi.righe.sorted { $0.nome.normalizzata < $1.nome.normalizzata } }
    public var servizi: [Servizio] { dati.servizi.righe.sorted { $0.nome.normalizzata < $1.nome.normalizzata } }

    // MARK: Voci

    /// Gli addebiti che devono ancora arrivare, calcolati dalle ricorrenze.
    func previsti(in intervallo: ClosedRange<DataCivile>, di abbonamento: Abbonamento) -> [Voce] {
        let domani = oggi.aggiungendo(giorni: 1)
        let inizio = max(intervallo.lowerBound, domani)
        guard inizio <= intervallo.upperBound, let servizio = dati.servizi[abbonamento.servizio] else { return [] }
        return abbonamento.scadenze(in: inizio...intervallo.upperBound).compactMap { data in
            guard let costo = costo(di: abbonamento, il: data) else { return nil }
            return Voce(
                id: UUID(da: abbonamento.id, giorno: data), servizio: abbonamento.servizio, abbonamento: abbonamento.id,
                data: data, costo: costo, metodo: abbonamento.metodo, stato: .previsto, tag: servizio.tag, nota: ""
            )
        }
    }

    /// Tutte le voci dell'intervallo, dalla più vecchia.
    public func voci(in intervallo: ClosedRange<DataCivile>) -> [Voce] {
        let passate = avvenuti.filter { intervallo.contains($0.data) }
        let future = dati.abbonamenti.righe.flatMap { previsti(in: intervallo, di: $0) }
        return (passate + future).sorted { ($0.data, $0.id.uuidString) < ($1.data, $1.id.uuidString) }
    }

    /// Gli addebiti presunti, dal più vecchio.
    public var daConfermare: [Voce] { avvenuti.filter { $0.stato == .daConfermare } }

    /// Quanto si prevede di spendere nei prossimi mesi, da domani.
    public func previsione(mesi: Int = 12) -> Totale {
        Totale(voci(in: Periodo.prossimi(mesi).giorni(oggi: oggi, primo: nil)))
    }

    /// La spesa media mensile degli abbonamenti attivi: un annuale conta per un
    /// dodicesimo. Prove, pause e disdette restano fuori.
    public func costoMensile(di quali: some Sequence<Abbonamento>) -> Euro { Euro((inUnAnno(quali) / 12).arrotondato) }

    /// La stessa spesa su dodici mesi, ai prezzi di oggi.
    public func costoAnnuo(di quali: some Sequence<Abbonamento>) -> Euro { Euro(inUnAnno(quali).arrotondato) }

    private func inUnAnno(_ quali: some Sequence<Abbonamento>) -> Decimal {
        quali.reduce(Decimal(0)) { somma, abbonamento in
            guard abbonamento.stato(oggi: oggi) == .attivo, let costo = costoAttuale(di: abbonamento) else { return somma }
            return somma + Decimal(costo.euro.centesimi) * abbonamento.frequenza.volteAllAnno
        }
    }
}
