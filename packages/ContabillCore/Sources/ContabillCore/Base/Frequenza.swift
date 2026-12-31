import Foundation

/// Ogni quanto si paga. Non dice quanto dura l'impegno, che è un'altra cosa.
public struct Frequenza: Hashable, Codable, Sendable {
    public enum Unita: String, Codable, CaseIterable, Sendable {
        case giorno, settimana, mese, anno
    }

    public let ogni: Int
    public let unita: Unita

    public init(ogni: Int, _ unita: Unita) {
        self.ogni = max(1, ogni)
        self.unita = unita
    }

    public static let settimanale = Frequenza(ogni: 1, .settimana)
    public static let mensile = Frequenza(ogni: 1, .mese)
    public static let bimestrale = Frequenza(ogni: 2, .mese)
    public static let trimestrale = Frequenza(ogni: 3, .mese)
    public static let semestrale = Frequenza(ogni: 6, .mese)
    public static let annuale = Frequenza(ogni: 1, .anno)

    /// Quante volte si paga in un anno, in media.
    public var volteAllAnno: Decimal {
        let quante = Decimal(ogni)
        switch unita {
        case .giorno: return Decimal(string: "365.2425")! / quante
        case .settimana: return Decimal(string: "52.1775")! / quante
        case .mese: return 12 / quante
        case .anno: return 1 / quante
        }
    }

    /// Vero se tra un addebito e l'altro passano almeno sei mesi.
    public var lunga: Bool {
        switch unita {
        case .giorno: ogni >= 180
        case .settimana: ogni >= 26
        case .mese: ogni >= 6
        case .anno: true
        }
    }

    /// La data numero `n`, contando da `inizio` che è la numero zero.
    ///
    /// Si calcola sempre dalla data di partenza e non dalla precedente: così un
    /// rinnovo del 31 cade a fine mese in quelli corti e poi torna al 31.
    public func data(numero n: Int, da inizio: DataCivile) -> DataCivile {
        switch unita {
        case .giorno: inizio.aggiungendo(giorni: n * ogni)
        case .settimana: inizio.aggiungendo(giorni: n * ogni * 7)
        case .mese: inizio.aggiungendo(mesi: n * ogni)
        case .anno: inizio.aggiungendo(mesi: n * ogni * 12)
        }
    }

    /// Le date comprese nell'intervallo. Prima di `inizio` non ce ne sono.
    public func date(da inizio: DataCivile, in intervallo: ClosedRange<DataCivile>) -> [DataCivile] {
        var n = primoNumero(da: inizio, non: intervallo.lowerBound)
        var esito: [DataCivile] = []
        while true {
            let data = data(numero: n, da: inizio)
            if data > intervallo.upperBound { return esito }
            esito.append(data)
            n += 1
        }
    }

    /// La prima data uguale o successiva a `giorno`.
    public func prima(da inizio: DataCivile, non giorno: DataCivile) -> DataCivile {
        data(numero: primoNumero(da: inizio, non: giorno), da: inizio)
    }

    /// Il numero della prima data che non viene prima di `giorno`.
    private func primoNumero(da inizio: DataCivile, non giorno: DataCivile) -> Int {
        guard giorno > inizio else { return 0 }
        // Una stima per difetto, poi si avanza di poco.
        let stima = switch unita {
        case .giorno: giorno.giorni(da: inizio) / ogni
        case .settimana: giorno.giorni(da: inizio) / (ogni * 7)
        case .mese: MeseCivile(giorno).mesi(da: MeseCivile(inizio)) / ogni
        case .anno: MeseCivile(giorno).mesi(da: MeseCivile(inizio)) / (ogni * 12)
        }
        var n = max(0, stima - 1)
        while data(numero: n, da: inizio) < giorno { n += 1 }
        return n
    }
}
