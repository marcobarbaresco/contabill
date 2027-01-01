import ContabillCore
import Foundation

// Date, importi e frequenze nella lingua del telefono.

extension Euro {
    /// Per esempio 13,99 €.
    var testo: String { decimale.formatted(.currency(code: "EUR")).conMigliaia }
}

extension ImportoEstero {
    var testo: String { decimale.formatted(.currency(code: valuta)).conMigliaia }
}

extension String {
    /// In italiano il sistema separa le migliaia solo da diecimila in su: qui
    /// 1752,79 € diventa 1.752,79 €.
    fileprivate var conMigliaia: String {
        guard Locale.current.language.languageCode == .italian, let cifre = firstRange(of: /\d{4}/) else { return self }
        var esito = self
        esito.insert(contentsOf: Locale.current.groupingSeparator ?? ".", at: index(after: cifre.lowerBound))
        return esito
    }
}

extension Int {
    /// Decimi di punto percentuale: 77 diventa +7,7%.
    var variazione: String {
        (Double(self) / 1_000).formatted(.percent.precision(.fractionLength(0...1)).sign(strategy: .always()))
    }
}

extension DataCivile {
    private func scritta(_ stile: Date.FormatStyle) -> String { istante().formatted(stile) }

    private static var inItaliano: Bool { Locale.current.language.languageCode == .italian }

    /// 3 gennaio
    var giornoMese: String { scritta(.dateTime.day().month(.wide)) }
    /// 3 gen
    var giornoCorto: String { scritta(.dateTime.day().month(.abbreviated)) }
    /// 3 gennaio 2027
    var completa: String { scritta(.dateTime.day().month(.wide).year()) }
    /// marzo 2024
    var meseAnno: String { scritta(.dateTime.month(.wide).year()) }

    /// 3 gennaio, con l'anno solo se è lontano da oggi.
    func breve(oggi: DataCivile) -> String {
        abs(giorni(da: oggi)) > 300 ? completa : giornoMese
    }

    /// Oggi, Domani, Mercoledì 30 dicembre, 12 gennaio.
    func relativa(oggi: DataCivile) -> String {
        switch giorni(da: oggi) {
        case -1: String(localized: "Ieri")
        case 0: String(localized: "Oggi")
        case 1: String(localized: "Domani")
        case 2...7: scritta(.dateTime.weekday(.wide).day().month(.wide)).conIniziale
        default: breve(oggi: oggi)
        }
    }

    /// 3 gennaio, o Mar 2024 se è lontano da oggi: per gli spazi stretti.
    func corta(oggi: DataCivile) -> String {
        abs(giorni(da: oggi)) > 300 ? scritta(.dateTime.month(.abbreviated).year()).conIniziale : giornoMese
    }

    /// 3 gennaio, tra 7 giorni. Vicino a oggi basta la parola.
    func conAttesa(oggi: DataCivile) -> String {
        let attesa = giorni(da: oggi)
        return attesa > 1 ? "\(breve(oggi: oggi)), " + String(localized: "tra \(attesa) giorni") : relativa(oggi: oggi)
    }

    /// Per «entro il 5 gennaio», «entro l'8 gennaio». In inglese non c'è articolo.
    var conArticolo: String { Self.inItaliano ? articolo + giornoMese : giornoMese }

    /// Come `conArticolo`, senza il mese: «il 31», «l'8». In inglese resta intera.
    var soloGiorno: String { Self.inItaliano ? "\(articolo)\(giorno)" : giornoMese }

    /// Per «fino al 5 gennaio», «fino all'8 gennaio».
    var conAl: String {
        guard Self.inItaliano else { return giornoMese }
        return (vuoleApostrofo ? "all’" : "al ") + giornoMese
    }

    /// «fino al 15» se è vicino, «fino al 15 marzo» se no.
    func conAl(oggi: DataCivile) -> String {
        guard Self.inItaliano, (0..<28).contains(giorni(da: oggi)) else { return conAl }
        return (vuoleApostrofo ? "all’" : "al ") + "\(giorno)"
    }

    private var articolo: String { vuoleApostrofo ? "l’" : "il " }
    private var vuoleApostrofo: Bool { giorno == 8 || giorno == 11 }
}

extension MeseCivile {
    /// Dicembre, o Dicembre 2025 se non è l'anno in corso.
    func nome(oggi: DataCivile) -> String {
        let stile: Date.FormatStyle = anno == oggi.anno ? .dateTime.month(.wide) : .dateTime.month(.wide).year()
        return primo.istante().formatted(stile).conIniziale
    }

    var nomeCompleto: String { primo.meseAnno.conIniziale }
    /// G, F, M…
    var iniziale: String { primo.istante().formatted(.dateTime.month(.narrow)).uppercased() }
}

extension String {
    var conIniziale: String { prefix(1).localizedUppercase + dropFirst() }
}

extension Frequenza {
    /// Ogni mese, Ogni 3 mesi.
    var nome: String {
        switch (unita, ogni) {
        case (.giorno, 1): String(localized: "Ogni giorno")
        case (.settimana, 1): String(localized: "Ogni settimana")
        case (.mese, 1): String(localized: "Ogni mese")
        case (.anno, 1): String(localized: "Ogni anno")
        case (.giorno, _): String(localized: "Ogni \(ogni) giorni")
        case (.settimana, _): String(localized: "Ogni \(ogni) settimane")
        case (.mese, _): String(localized: "Ogni \(ogni) mesi")
        case (.anno, _): String(localized: "Ogni \(ogni) anni")
        }
    }

    /// Dopo un prezzo: al mese, all'anno, ogni 3 mesi.
    var dopoIlPrezzo: String {
        switch (unita, ogni) {
        case (.giorno, 1): String(localized: "al giorno")
        case (.settimana, 1): String(localized: "a settimana")
        case (.mese, 1): String(localized: "al mese")
        case (.anno, 1): String(localized: "all’anno")
        default: nome.prefix(1).lowercased() + nome.dropFirst()
        }
    }
}

extension CategoriaIniziale {
    var nome: String {
        switch self {
        case .intrattenimento: String(localized: "Intrattenimento")
        case .software: String(localized: "Software e IA")
        case .casa: String(localized: "Casa e utenze")
        case .telefono: String(localized: "Telefono e internet")
        case .salute: String(localized: "Salute e sport")
        case .trasporti: String(localized: "Trasporti")
        case .assicurazioni: String(localized: "Assicurazioni")
        case .altro: String(localized: "Altro")
        }
    }
}

extension MetodoPagamento.Tipo {
    var nome: String {
        switch self {
        case .carta: String(localized: "Carta")
        case .conto: String(localized: "Conto corrente")
        case .paypal: "PayPal"
        case .apple: String(localized: "Account Apple")
        case .altro: String(localized: "Altro")
        }
    }
}

/// «Netflix», «Netflix e Spotify», «Netflix, Spotify e altri 3».
func elencoBreve(_ nomi: [String], massimo: Int = 2) -> String {
    guard nomi.count > massimo + 1 else { return nomi.formatted(.list(type: .and)) }
    return String(localized: "\(nomi.prefix(massimo).joined(separator: ", ")) e altri \(nomi.count - massimo)")
}

extension Durata {
    /// 12 ore, 3 giorni, 2 settimane, 1 mese.
    var testo: String {
        switch unita {
        case .ora: String(localized: "\(quante) ore")
        case .giorno: String(localized: "\(quante) giorni")
        case .settimana: String(localized: "\(quante) settimane")
        case .mese: String(localized: "\(quante) mesi")
        }
    }
}

/// Quanto prima arriva un avviso.
func anticipoScritto(_ durata: Durata?) -> String {
    guard let durata else { return String(localized: "Mai") }
    guard durata.quante > 0 else { return String(localized: "Il giorno stesso") }
    return String(localized: "\(durata.testo) prima")
}

/// La durata di un impegno: in anni quando sono interi.
func impegnoScritto(_ mesi: Int?) -> String {
    guard let mesi else { return String(localized: "Nessuno") }
    return mesi % 12 == 0 ? String(localized: "\(mesi / 12) anni") : Durata.mesi(mesi).testo
}
