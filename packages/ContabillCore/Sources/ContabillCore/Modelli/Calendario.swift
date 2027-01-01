import Foundation

/// In che momento della sua vita è un abbonamento.
public enum StatoAbbonamento: Hashable, Sendable {
    case inProva(fino: DataCivile)
    case attivo
    case inPausa(fino: DataCivile?)
    /// Disdetto, ma utilizzabile fino al giorno indicato.
    case disdetto(fino: DataCivile)
    case terminato(il: DataCivile)
}

/// L'ultimo giorno utile per disdire e il rinnovo che così si evita.
public struct TermineDisdetta: Hashable, Sendable {
    public let entro: DataCivile
    public let rinnovo: DataCivile
}

extension Abbonamento {
    /// Con una prova gratuita si comincia a pagare il giorno in cui finisce.
    public var primoAddebito: DataCivile { fineProva ?? inizio }

    /// Il termine per disdire va messo in evidenza: chi lo perde resta legato a lungo.
    public var termineImportante: Bool {
        frequenza.lunga || preavviso != nil || impegno != nil
    }

    public func stato(oggi: DataCivile) -> StatoAbbonamento {
        if let attivoFino {
            return oggi <= attivoFino ? .disdetto(fino: attivoFino) : .terminato(il: attivoFino)
        }
        if let pausa = pause.first(where: { $0.comprende(oggi) }) { return .inPausa(fino: pausa.al) }
        if let fineProva, oggi < fineProva { return .inProva(fino: fineProva) }
        return .attivo
    }

    /// Se una scadenza che cade in quel giorno si paga davvero.
    func siPaga(il giorno: DataCivile) -> Bool {
        if let attivoFino, giorno >= attivoFino { return false }
        return !pause.contains { $0.comprende(giorno) }
    }

    /// Le scadenze nell'intervallo, tolte quelle in pausa o dopo la disdetta.
    public func scadenze(in intervallo: ClosedRange<DataCivile>) -> [DataCivile] {
        frequenza.date(da: primoAddebito, in: intervallo).filter(siPaga)
    }

    /// Tutte le scadenze già passate, oggi compreso.
    func scadenze(finoA oggi: DataCivile) -> [DataCivile] {
        primoAddebito <= oggi ? scadenze(in: primoAddebito...oggi) : []
    }

    /// Il primo addebito che deve ancora arrivare. `nil` se non ce ne saranno.
    public func prossimaScadenza(dopo giorno: DataCivile) -> DataCivile? {
        var data = frequenza.prima(da: primoAddebito, non: giorno.aggiungendo(giorni: 1))
        while true {
            if let attivoFino, data >= attivoFino { return nil }
            guard let pausa = pause.first(where: { $0.comprende(data) }) else { return data }
            guard let ripresa = pausa.al else { return nil }
            data = frequenza.prima(da: primoAddebito, non: ripresa)
        }
    }

    /// L'ultimo giorno per disdire. Senza preavviso è quello prima dell'addebito.
    private func ultimoGiorno(prima rinnovo: DataCivile) -> DataCivile {
        min(rinnovo.prima(di: preavviso ?? .giorni(1)), rinnovo.aggiungendo(giorni: -1))
    }

    /// Entro quando disdire per non pagare ancora.
    ///
    /// Se il termine del prossimo rinnovo è già passato, vale quello successivo.
    /// Con un impegno conta la sua scadenza, non il rinnovo del mese.
    public func termineDisdetta(oggi: DataCivile) -> TermineDisdetta? {
        guard attivoFino == nil else { return nil }

        if let fineProva, oggi < fineProva {
            let entro = ultimoGiorno(prima: fineProva)
            if entro >= oggi { return TermineDisdetta(entro: entro, rinnovo: fineProva) }
        }

        if let impegno, impegno > 0 {
            var numero = 1
            while true {
                let fine = primoAddebito.aggiungendo(mesi: impegno * numero)
                let entro = ultimoGiorno(prima: fine)
                if entro >= oggi {
                    return TermineDisdetta(entro: entro, rinnovo: frequenza.prima(da: primoAddebito, non: fine))
                }
                guard impegnoSiRinnova else { break }
                numero += 1
            }
        }

        var giorno = oggi
        while let rinnovo = prossimaScadenza(dopo: giorno) {
            let entro = ultimoGiorno(prima: rinnovo)
            if entro >= oggi { return TermineDisdetta(entro: entro, rinnovo: rinnovo) }
            giorno = rinnovo
        }
        return nil
    }
}

extension String {
    /// Per confrontare i nomi: senza maiuscole, accenti e spazi superflui.
    public var normalizzata: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "it_IT"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
