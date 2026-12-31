import Foundation

/// L'intervallo di date degli elenchi.
public enum Periodo: Hashable, Sendable {
    case questoMese
    /// Il mese in corso e i precedenti: 3 vuol dire questo e i due prima.
    case ultimi(Int)
    case anno(Int)
    case sempre
    /// Da domani in avanti, per il numero di mesi indicato.
    case prossimi(Int)
    case date(DataCivile, DataCivile)

    /// Il mese in corso è sempre intero, quindi comprende gli addebiti previsti.
    public func giorni(oggi: DataCivile, primo: DataCivile?) -> ClosedRange<DataCivile> {
        let mese = MeseCivile(oggi)
        switch self {
        case .questoMese:
            return mese.giorni
        case .ultimi(let quanti):
            return mese.aggiungendo(1 - max(1, quanti)).primo...mese.ultimo
        case .anno(let anno):
            return DataCivile(anno: anno, mese: 1, giornoMassimo: 1)...DataCivile(anno: anno, mese: 12, giornoMassimo: 31)
        case .sempre:
            return min(primo ?? mese.primo, mese.primo)...mese.ultimo
        case .prossimi(let mesi):
            return oggi.aggiungendo(giorni: 1)...oggi.aggiungendo(mesi: max(1, mesi))
        case .date(let a, let b):
            return min(a, b)...max(a, b)
        }
    }

    /// Nel futuro si legge dal più vicino, nel passato dal più recente.
    var inAvanti: Bool {
        if case .prossimi = self { true } else { false }
    }
}

/// Che cosa mostrare. Dentro un criterio basta un valore, tra criteri diversi
/// devono valere tutti.
public struct Filtro: Hashable, Sendable {
    public var periodo: Periodo
    public var categorie: Set<UUID> = []
    public var tag: Set<UUID> = []
    public var metodi: Set<UUID> = []
    public var servizi: Set<UUID> = []
    public var stati: Set<Voce.Stato> = []

    public init(_ periodo: Periodo = .ultimi(3)) { self.periodo = periodo }

    /// Se qualche criterio, oltre al periodo, sta nascondendo delle voci.
    public var restringe: Bool {
        !(categorie.isEmpty && tag.isEmpty && metodi.isEmpty && servizi.isEmpty && stati.isEmpty)
    }

    func accetta(_ voce: Voce, categoria: UUID?) -> Bool {
        (categorie.isEmpty || categoria.map(categorie.contains) == true)
            && (tag.isEmpty || !tag.isDisjoint(with: voce.tag))
            && (metodi.isEmpty || voce.metodo.map(metodi.contains) == true)
            && (servizi.isEmpty || servizi.contains(voce.servizio))
            && (stati.isEmpty || stati.contains(voce.stato))
    }

    /// Per l'elenco degli abbonamenti, dove il periodo e lo stato non contano.
    func accetta(_ abbonamento: Abbonamento, di servizio: Servizio) -> Bool {
        (categorie.isEmpty || servizio.categoria.map(categorie.contains) == true)
            && (tag.isEmpty || !tag.isDisjoint(with: servizio.tag))
            && (metodi.isEmpty || abbonamento.metodo.map(metodi.contains) == true)
            && (servizi.isEmpty || servizi.contains(servizio.id))
    }
}

public struct MeseAddebiti: Identifiable, Hashable, Sendable {
    public let mese: MeseCivile
    public let totale: Totale
    public let voci: [Voce]
    public var id: MeseCivile { mese }
}

public struct ElencoAddebiti: Hashable, Sendable {
    public let giorni: ClosedRange<DataCivile>
    public let totale: Totale
    public let mesi: [MeseAddebiti]
}

extension Libro {
    /// Gli addebiti che rispettano il filtro, divisi per mese. Il totale segue il filtro.
    public func elenco(_ filtro: Filtro) -> ElencoAddebiti {
        let giorni = filtro.periodo.giorni(oggi: oggi, primo: avvenuti.first?.data)
        let voci = voci(in: giorni).filter { filtro.accetta($0, categoria: dati.servizi[$0.servizio]?.categoria) }
        let avanti = filtro.periodo.inAvanti

        let mesi = Dictionary(grouping: voci) { MeseCivile($0.data) }
            .map { MeseAddebiti(mese: $0, totale: Totale($1), voci: avanti ? $1 : $1.reversed()) }
            .sorted { avanti ? $0.mese < $1.mese : $0.mese > $1.mese }
        return ElencoAddebiti(giorni: giorni, totale: Totale(voci), mesi: mesi)
    }

    /// Gli anni in cui c'è almeno un addebito, dal più recente, con quello in corso.
    public var anni: [Int] {
        let primo = min(avvenuti.first?.data.anno ?? oggi.anno, oggi.anno)
        return (primo...oggi.anno).reversed()
    }
}
