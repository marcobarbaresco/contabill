import ContabillCore
import FoundationModels

/// Il modello di Apple Intelligence, sul telefono. Riempie solo i campi che le
/// regole non hanno trovato, e ciò che non si ritrova nel testo viene scartato.
enum LetturaIntelligente {
    static var disponibile: Bool {
        let modello = SystemLanguageModel.default
        return modello.isAvailable && modello.supportsLocale()
    }

    @concurrent static func leggi(_ testo: String, oggi: DataCivile) async -> SchedaLetta? {
        let sessione = LanguageModelSession(instructions: """
            Ricavi i dati di un abbonamento da una frase o dal testo di una ricevuta, in italiano o in inglese.
            Usa solo ciò che c'è scritto. Se un dato manca lascialo vuoto, non indovinare.
            Oggi è il \(oggi.iso). Scrivi le date come AAAA-MM-GG.
            """)
        // Un testo lungo non entra nel modello: le ricevute dicono tutto all'inizio.
        guard let letto = try? await sessione.respond(to: String(testo.prefix(4_000)), generating: Abbonamento.self).content else { return nil }
        return letto.scheda.verificata(su: testo, oggi: oggi)
    }

    @Generable
    nonisolated struct Abbonamento {
        @Guide(description: "Il nome del servizio o di chi incassa, senza altre parole")
        var servizio: String?
        @Guide(description: "Quanto si paga a ogni addebito, per esempio 13.99")
        var prezzo: Double?
        @Guide(description: "Il codice della valuta, per esempio EUR o USD")
        var valuta: String?
        @Guide(description: "Ogni quanto si paga")
        var periodo: Periodo?
        @Guide(description: "Ogni quanti periodi si paga, quasi sempre 1")
        var ogni: Int?
        @Guide(description: "La data di inizio o dell'addebito")
        var inizio: String?
        @Guide(description: "L'ultimo giorno della prova gratuita, se c'è")
        var fineProva: String?

        @Generable
        nonisolated enum Periodo {
            case giorno, settimana, mese, anno
        }

        var scheda: SchedaLetta {
            var esito = SchedaLetta()
            esito.nome = servizio
            esito.noto = servizio.flatMap(ServiziNoti.chiamato)
            esito.importo = prezzo.map { Int(($0 * 100).rounded()) }
            esito.valuta = valuta?.uppercased()
            esito.frequenza = periodo.map { periodo in
                let unita: Frequenza.Unita = switch periodo {
                case .giorno: .giorno
                case .settimana: .settimana
                case .mese: .mese
                case .anno: .anno
                }
                return Frequenza(ogni: min(max(ogni ?? 1, 1), 60), unita)
            }
            esito.inizio = inizio.flatMap(DataCivile.init(iso:))
            esito.fineProva = fineProva.flatMap(DataCivile.init(iso:))
            return esito
        }
    }
}
