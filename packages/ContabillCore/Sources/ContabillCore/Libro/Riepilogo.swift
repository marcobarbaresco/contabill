import Foundation

public struct GiornoMese: Identifiable, Hashable, Sendable {
    public let giorno: Int
    public let voci: [Voce]
    public var id: Int { giorno }
    public var totale: Euro { voci.map(\.euro).somma }
}

public struct RiepilogoMese: Hashable, Sendable {
    public let mese: MeseCivile
    public let totale: Totale
    /// Solo i giorni con almeno un addebito.
    public let giorni: [GiornoMese]
}

public struct TotaleMese: Identifiable, Hashable, Sendable {
    public let mese: MeseCivile
    public let totale: Totale
    public var id: MeseCivile { mese }
}

public struct RiepilogoAnno: Hashable, Sendable {
    public let anno: Int
    public let totale: Totale
    /// Dodici, da gennaio a dicembre.
    public let mesi: [TotaleMese]
    /// L'addebito che spiega il mese più caro, se uno solo pesa molto.
    public let picco: Voce?
}

/// Qualcosa che chiede attenzione adesso.
public enum Controllo: Identifiable, Hashable, Sendable {
    /// Una prova sta per finire e poi si paga.
    case prova(servizio: UUID, fino: DataCivile, poi: Costo?, frequenza: Frequenza)
    /// Il termine per disdire è vicino.
    case termine(servizio: UUID, TermineDisdetta, costo: Costo?)
    /// Addebiti presunti da confermare.
    case conferme(quante: Int, servizi: [UUID], totale: Euro)
    /// Una carta scade e ci sono abbonamenti da spostare.
    case carta(metodo: UUID, scade: MeseCivile, abbonamenti: Int)

    public var id: String {
        switch self {
        case .prova(let servizio, _, _, _): "prova-\(servizio)"
        case .termine(let servizio, _, _): "termine-\(servizio)"
        case .conferme: "conferme"
        case .carta(let metodo, _, _): "carta-\(metodo)"
        }
    }
}

extension Libro {
    public func mese(_ mese: MeseCivile) -> RiepilogoMese {
        let voci = voci(in: mese.giorni)
        let giorni = Dictionary(grouping: voci, by: \.data.giorno)
            .map { GiornoMese(giorno: $0, voci: $1) }
            .sorted { $0.giorno < $1.giorno }
        return RiepilogoMese(mese: mese, totale: Totale(voci), giorni: giorni)
    }

    public func anno(_ anno: Int) -> RiepilogoAnno {
        let voci = voci(in: Periodo.anno(anno).giorni(oggi: oggi, primo: nil))
        let perMese = Dictionary(grouping: voci, by: \.data.mese)
        let mesi = (1...12).compactMap { numero in
            MeseCivile(anno: anno, mese: numero).map { TotaleMese(mese: $0, totale: Totale(perMese[numero] ?? [])) }
        }
        return RiepilogoAnno(anno: anno, totale: Totale(voci), mesi: mesi, picco: picco(mesi, perMese))
    }

    private func picco(_ mesi: [TotaleMese], _ perMese: [Int: [Voce]]) -> Voce? {
        let conSpese = mesi.filter { $0.totale.tutto > .zero }
        guard conSpese.count >= 3, let massimo = conSpese.max(by: { $0.totale.tutto < $1.totale.tutto }),
              let voce = perMese[massimo.mese.mese]?.max(by: { $0.euro < $1.euro })
        else { return nil }
        let altri = conSpese.filter { $0.id != massimo.id }.map(\.totale.tutto).somma.centesimi
        let mediaAltri = altri / (conSpese.count - 1)
        let caro = massimo.totale.tutto.centesimi
        return caro * 2 >= mediaAltri * 3 && voce.euro.centesimi * 3 >= caro ? voce : nil
    }

    /// Le cose da controllare, dalla più urgente.
    public func daControllare(entro giorni: Int = 14) -> [Controllo] {
        let limite = oggi.aggiungendo(giorni: giorni)
        var esito: [(quando: DataCivile, Controllo)] = []

        for abbonamento in dati.abbonamenti.righe where dati.servizi[abbonamento.servizio] != nil {
            let costo = costoAttuale(di: abbonamento)
            if case .inProva(let fino) = abbonamento.stato(oggi: oggi) {
                if fino <= limite {
                    esito.append((fino, .prova(servizio: abbonamento.servizio, fino: fino, poi: costo, frequenza: abbonamento.frequenza)))
                }
            } else if abbonamento.termineImportante, let termine = abbonamento.termineDisdetta(oggi: oggi),
                      termine.entro <= limite, termine.rinnovo > limite {
                // Se anche il rinnovo è vicino, si vede già tra i prossimi.
                esito.append((termine.entro, .termine(servizio: abbonamento.servizio, termine, costo: costo)))
            }
        }
        var controlli = esito.sorted { ($0.quando, $0.1.id) < ($1.quando, $1.1.id) }.map(\.1)

        let conferme = daConfermare
        if !conferme.isEmpty {
            var servizi: [UUID] = []
            for voce in conferme where !servizi.contains(voce.servizio) { servizi.append(voce.servizio) }
            controlli.append(.conferme(quante: conferme.count, servizi: servizi, totale: conferme.map(\.euro).somma))
        }

        for metodo in metodi {
            guard let scade = metodo.scadenza, scade.ultimo <= oggi.aggiungendo(giorni: 45) else { continue }
            let quanti = abbonamentiAddebitati(su: metodo.id).count
            if quanti > 0 { controlli.append(.carta(metodo: metodo.id, scade: scade, abbonamenti: quanti)) }
        }
        return controlli
    }

    /// I metodi, come PayPal, che prendono i soldi da quella carta o da quel conto.
    public func metodiCollegati(a metodo: UUID) -> [MetodoPagamento] {
        metodi.filter { $0.addebitaSu == metodo && $0.id != metodo }
    }

    /// Gli abbonamenti che finiscono su quel metodo, direttamente o tramite uno collegato.
    public func abbonamentiAddebitati(su metodo: UUID) -> [VoceAbbonamento] {
        abbonamentiAperti(con: metodo) + metodiCollegati(a: metodo).flatMap { abbonamentiAperti(con: $0.id) }
    }

    /// Gli abbonamenti che si pagano, o si pagheranno, con quel metodo, senza quelli
    /// che ci arrivano tramite un altro.
    public func abbonamentiAperti(con metodo: UUID) -> [VoceAbbonamento] {
        dati.abbonamenti.righe
            .filter { $0.metodo == metodo && $0.attivoFino == nil }
            .compactMap(voce)
            .sorted { $0.servizio.nome.normalizzata < $1.servizio.nome.normalizzata }
    }
}
