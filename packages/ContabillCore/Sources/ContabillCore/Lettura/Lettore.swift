import Foundation

/// Ciò che si è capito da una frase o da una ricevuta. Quello che manca resta `nil`:
/// l'app compila il resto con i valori abituali e chi la usa controlla.
public struct SchedaLetta: Hashable, Sendable {
    public var nome: String?
    public var noto: ServizioNoto?
    /// In centesimi.
    public var importo: Int?
    /// Codice ISO. `nil` se la frase non lo dice.
    public var valuta: String?
    public var frequenza: Frequenza?
    public var inizio: DataCivile?
    public var fineProva: DataCivile?
    public var metodo: UUID?

    public init() {}

    /// Quanti campi della scheda si possono compilare.
    public var campi: Int {
        [nome != nil, noto != nil, importo != nil, frequenza != nil, inizio != nil, fineProva != nil, metodo != nil]
            .count { $0 }
    }

    /// Prende da un'altra lettura solo ciò che manca qui.
    public func completata(con altra: SchedaLetta) -> SchedaLetta {
        var esito = self
        if esito.nome == nil {
            esito.nome = altra.nome
            esito.noto = altra.noto
        }
        if esito.importo == nil {
            esito.importo = altra.importo
            esito.valuta = altra.valuta
        }
        esito.frequenza = esito.frequenza ?? altra.frequenza
        esito.inizio = esito.inizio ?? altra.inizio
        esito.fineProva = esito.fineProva ?? altra.fineProva
        esito.metodo = esito.metodo ?? altra.metodo
        return esito
    }

    /// Toglie ciò che non si ritrova nel testo di partenza: un modello
    /// linguistico, se un dato manca, a volte lo inventa.
    public func verificata(su testo: String, oggi: DataCivile) -> SchedaLetta {
        var esito = self
        let testo = testo.normalizzata
        let parole = Set(testo.split { !$0.isLetter && !$0.isNumber }.map(String.init))

        let parti = (nome ?? "").normalizzata.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        if !parti.contains(where: { $0.count > 2 && parole.contains($0) }) {
            esito.nome = nil
            esito.noto = nil
        }
        if let importo, importo > 0 {
            let interi = String(importo / 100), decimali = DataCivile.cifre(importo % 100, 2)
            // I punti delle migliaia non contano: 1.234,50 vale 1234,50.
            let cifre = testo.replacing(/(\d)\.(\d{3})(?!\d)/) { "\($0.1)\($0.2)" }.replacingOccurrences(of: ",", with: ".")
            let scritto = importo % 100 == 0 ? interi : "\(interi).\(decimali)"
            if !cifre.contains(scritto) { esito.importo = nil }
        } else {
            esito.importo = nil
        }
        if esito.importo == nil || valuta?.wholeMatch(of: /[A-Z]{3}/) == nil { esito.valuta = nil }

        let vicine = oggi.aggiungendo(mesi: -40 * 12)...oggi.aggiungendo(mesi: 24)
        let relative: Set = ["oggi", "ieri", "domani", "today", "yesterday", "tomorrow"]
        if let inizio, !vicine.contains(inizio) || (relative.isDisjoint(with: parole) && !parole.contains(where: { Int($0) == inizio.giorno })) {
            esito.inizio = nil
        }
        let diProva = testo.contains(/prova|gratis|gratuit|trial|free/)
        if let fineProva, !diProva || !vicine.contains(fineProva) || fineProva < (esito.inizio ?? vicine.lowerBound) { esito.fineProva = nil }
        return esito
    }
}

/// Legge frasi come «Netflix 13,99 al mese dal 3 marzo» con sole regole, in
/// italiano e in inglese. Funziona su ogni telefono e non invia nulla.
public struct Lettore: Sendable {
    private let oggi: DataCivile
    private let nomi: [String]
    private let metodi: [(id: UUID, nome: String)]

    public init(oggi: DataCivile, nomi: [String] = [], metodi: [MetodoPagamento] = []) {
        self.oggi = oggi
        self.nomi = nomi
        self.metodi = metodi.map { ($0.id, $0.nome.normalizzata) }
    }

    public init(_ libro: Libro) {
        self.init(oggi: libro.oggi, nomi: libro.servizi.map(\.nome), metodi: libro.metodi)
    }

    // MARK: Frase

    public func leggi(_ frase: String) -> SchedaLetta {
        var scheda = SchedaLetta()
        var testo = Testo(frase)
        guard !testo.vuoto else { return scheda }

        // L'ordine conta: ogni regola toglie dal testo ciò che riconosce, così il
        // 365 di Microsoft 365 o il 3 di «3 marzo» non sembrano un prezzo.
        if let (nome, noto) = riconosci(&testo) {
            scheda.nome = nome
            scheda.noto = noto
        }
        scheda.metodo = leggiMetodo(&testo)
        if let prova = leggiProva(&testo) { scheda.fineProva = prova }
        scheda.frequenza = leggiFrequenza(&testo)
        scheda.inizio = leggiInizio(&testo)
        if let (importo, valuta) = leggiImporto(&testo) {
            scheda.importo = importo
            scheda.valuta = valuta
        }
        if scheda.nome == nil { scheda.nome = nomeLibero(testo) }
        // «prova fino al 5 gennaio» senza altre date: è cominciata oggi.
        if scheda.fineProva != nil, scheda.inizio == nil { scheda.inizio = min(oggi, scheda.fineProva!) }
        return scheda
    }

    // MARK: Ricevuta

    /// Legge il testo riconosciuto in una foto. Qui l'importo giusto è vicino alla
    /// parola totale, e la data è quella del documento.
    public func leggiRicevuta(_ righe: [String]) -> SchedaLetta {
        var scheda = SchedaLetta()
        var tutto = Testo(righe.joined(separator: "\n"))
        if let (nome, noto) = riconosci(&tutto) {
            scheda.nome = nome
            scheda.noto = noto
        }
        scheda.metodo = leggiMetodo(&tutto)
        scheda.frequenza = leggiFrequenza(&tutto)
        for riga in righe {
            var testo = Testo(riga)
            if let data = leggiData(&testo, passata: true), data <= oggi, data.giorni(da: oggi) > -3 * 365 {
                scheda.inizio = data
                break
            }
        }
        if let (importo, valuta) = totale(righe) {
            scheda.importo = importo
            scheda.valuta = valuta
        }
        return scheda
    }

    private func totale(_ righe: [String]) -> (Int, String?)? {
        let parole = /\b(totale|total|importo|amount|addebit\w*|charged|pagat\w*|paid|prezzo|price)\b/
        func importi(_ riga: String) -> [(Int, String?)] {
            var testo = Testo(riga), esito: [(Int, String?)] = []
            _ = leggiData(&testo, passata: true)
            while let importo = leggiImporto(&testo, conDecimali: true) { esito.append(importo) }
            return esito
        }
        var candidati: [(Int, String?)] = []
        for (numero, riga) in righe.enumerated() where riga.normalizzata.contains(parole) {
            candidati += importi(riga)
            // A volte la cifra è nella riga sotto.
            if candidati.isEmpty, numero + 1 < righe.count { candidati += importi(righe[numero + 1]) }
        }
        if candidati.isEmpty { candidati = righe.flatMap(importi) }
        // Il totale è la cifra più alta: le altre sono imposte e parziali.
        return candidati.max { $0.0 < $1.0 }
    }

    // MARK: Servizio

    private func riconosci(_ testo: inout Testo) -> (String, ServizioNoto?)? {
        var migliore: (nome: String, noto: ServizioNoto?, dove: Range<String.Index>, lungo: Int)?
        func prova(_ alias: String, _ nome: String, _ noto: ServizioNoto?) {
            guard alias.count > (migliore?.lungo ?? 0), let dove = testo.parola(alias) else { return }
            migliore = (nome, noto, dove, alias.count)
        }
        // Prima i nomi già usati: se l'utente ha scritto «Netflix casa», vale quello.
        for nome in nomi { prova(nome.normalizzata, nome, ServiziNoti.chiamato(nome)) }
        for noto in ServiziNoti.tutti { for alias in noto.alias { prova(alias, noto.nome, noto) } }
        guard let migliore else { return nil }
        testo.togli(migliore.dove)
        return (migliore.nome, migliore.noto)
    }

    /// Il testo prima di ciò che è stato riconosciuto, senza verbi e preposizioni.
    private func nomeLibero(_ testo: Testo) -> String? {
        var parole = testo.inizioLibero.split(whereSeparator: \.isWhitespace).map(String.init)
        let introduzioni: Set = ["aggiungi", "aggiungere", "add", "nuovo", "nuova", "new", "abbonamento", "subscription", "pago", "ho", "un", "il", "la", "lo", "l'", "a", "al", "alla", "di", "per"]
        let code: Set = ["a", "da", "dal", "di", "per", "con", "costa", "costs", "at", "from", "for", "euro", "in", "e", "-", "–", ":", ",", "ogni", "every", "l'", "al", "è"]
        while let prima = parole.first, introduzioni.contains(prima.normalizzata), parole.count > 1 { parole.removeFirst() }
        while let ultima = parole.last, code.contains(ultima.normalizzata) { parole.removeLast() }
        let nome = parole.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–."))
        guard nome.contains(where: \.isLetter), nome.count <= 60 else { return nil }
        return nome.prefix(1).uppercased() + nome.dropFirst()
    }

    private func leggiMetodo(_ testo: inout Testo) -> UUID? {
        for metodo in metodi.sorted(by: { $0.nome.count > $1.nome.count }) where !metodo.nome.isEmpty {
            for parola in ["con la ", "con il ", "con ", "su ", "tramite ", "with "] {
                if let dove = testo.parola(parola + metodo.nome) {
                    testo.togli(dove)
                    return metodo.id
                }
            }
        }
        return nil
    }

    // MARK: Frequenza

    private static let numeri: [String: Int] = [
        "un": 1, "una": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "otto": 8, "dodici": 12,
        "one": 1, "two": 2, "three": 3, "four": 4, "six": 6, "twelve": 12,
    ]

    private static func unita(_ parola: some StringProtocol) -> Frequenza.Unita {
        switch parola.prefix(2) {
        case "gi", "da": .giorno
        case "se", "we": .settimana
        case "me", "mo": .mese
        default: .anno
        }
    }

    private func leggiFrequenza(_ testo: inout Testo) -> Frequenza? {
        if let trovato = testo.piano.firstMatch(of: /\b(?:ogni|every)\s+(\d{1,3}|due|tre|quattro|cinque|sei|otto|dodici|two|three|four|six|twelve)\s+(giorni|settimane|mesi|anni|days|weeks|months|years)\b/) {
            let quanti = Int(trovato.1) ?? Self.numeri[String(trovato.1)] ?? 1
            testo.togli(trovato.range)
            return Frequenza(ogni: quanti, Self.unita(trovato.2))
        }
        let nomi: [(Regex<Substring>, Frequenza)] = [
            (/\b(?:bimestral\w*|every other month)\b/, .bimestrale),
            (/\b(?:trimestral\w*|quarterly|per quarter|al trimestre|a trimestre)\b/, .trimestrale),
            (/\bquadrimestral\w*\b/, Frequenza(ogni: 4, .mese)),
            (/\b(?:semestral\w*|al semestre|a semestre)\b/, .semestrale),
            (/\bbiennal\w*\b/, Frequenza(ogni: 2, .anno)),
            (/\b(?:quindicinal\w*|biweekly|every other week)\b/, Frequenza(ogni: 2, .settimana)),
            (/(?:\b(?:mensil\w*|monthly|al mese|a mese|ogni mese|per mese|per month|a month|every month)\b|\/\s?(?:mese|mo|month)\b)/, .mensile),
            (/(?:\b(?:annual\w*|annuo|annui|yearly|all'anno|l'anno|ogni anno|per anno|per year|a year|every year)\b|\/\s?(?:anno|yr|year)\b)/, .annuale),
            (/(?:\b(?:settimanal\w*|weekly|a settimana|alla settimana|ogni settimana|per week|a week|every week)\b|\/\s?(?:settimana|week)\b)/, .settimanale),
            (/\b(?:giornalier\w*|daily|al giorno|ogni giorno|per day|a day|every day)\b/, Frequenza(ogni: 1, .giorno)),
        ]
        for (regola, frequenza) in nomi {
            if let trovato = testo.piano.firstMatch(of: regola) {
                testo.togli(trovato.range)
                return frequenza
            }
        }
        return nil
    }

    // MARK: Date

    private static let mesi = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    private static func mese(_ parola: some StringProtocol) -> Int? {
        let inizio = String(parola.prefix(3))
        return (mesi.firstIndex(of: inizio) ?? months.firstIndex(of: inizio)).map { $0 + 1 }
    }

    /// La prossima o l'ultima volta che cade quel giorno.
    ///
    /// Senza anno, «dal 2 gennaio» detto a fine dicembre è tra pochi giorni, mentre
    /// «dal 3 marzo» è quello passato: si guarda avanti solo di sei settimane.
    private func senzaAnno(_ giorno: Int, _ mese: Int, passata: Bool) -> DataCivile? {
        let possibili = [oggi.anno - 1, oggi.anno, oggi.anno + 1].compactMap { DataCivile(anno: $0, mese: mese, giorno: giorno) }
        let limite = passata ? oggi : oggi.aggiungendo(giorni: 45)
        return possibili.last { $0 <= limite }
    }

    private static func anno(_ testo: some StringProtocol) -> Int? {
        let cifre = String(testo.filter(\.isNumber))
        guard let numero = Int(cifre) else { return nil }
        return cifre.count == 2 ? 2_000 + numero : numero
    }

    /// Una data completa in qualunque punto del testo.
    private func leggiData(_ testo: inout Testo, passata: Bool = false) -> DataCivile? {
        let piano = testo.piano
        // 2027-01-31
        if let t = piano.firstMatch(of: /\b(\d{4})-(\d{2})-(\d{2})\b/), let data = DataCivile(iso: String(t.0)) {
            testo.togli(t.range)
            return data
        }
        // 31/12/2026, 31-12-26, 31.12.2026
        if let t = piano.firstMatch(of: /\b(\d{1,2})[\/.\-](\d{1,2})[\/.\-](\d{4}|\d{2})\b/),
           let anno = Self.anno(t.3), let data = DataCivile(anno: anno, mese: Int(t.2)!, giorno: Int(t.1)!) {
            testo.togli(t.range)
            return data
        }
        // 3 marzo, 3 mar 2026, 1° marzo
        if let t = piano.firstMatch(of: /\b(\d{1,2})[°º]?\s+(?:di\s+)?([a-z]{3,9})\.?(?:\s+(?:del\s+)?(\d{4}))?\b/), let mese = Self.mese(t.2) {
            let giorno = Int(t.1)!
            let data = t.3.flatMap(Self.anno).map { DataCivile(anno: $0, mese: mese, giorno: giorno) } ?? senzaAnno(giorno, mese, passata: passata)
            if let data {
                testo.togli(t.range)
                return data
            }
        }
        // March 3, 2026
        if let t = piano.firstMatch(of: /\b([a-z]{3,9})\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b/), let mese = Self.mese(t.1) {
            let giorno = Int(t.2)!
            let data = t.3.flatMap(Self.anno).map { DataCivile(anno: $0, mese: mese, giorno: giorno) } ?? senzaAnno(giorno, mese, passata: passata)
            if let data {
                testo.togli(t.range)
                return data
            }
        }
        // 31/12: senza anno serve la barra, perché 13.12 può essere un prezzo.
        if let t = piano.firstMatch(of: /\b(\d{1,2})\/(\d{1,2})\b/), let data = senzaAnno(Int(t.1)!, Int(t.2)!, passata: passata) {
            testo.togli(t.range)
            return data
        }
        return nil
    }

    private func leggiInizio(_ testo: inout Testo) -> DataCivile? {
        for (regola, giorni) in [(/\b(?:da |from )?(?:oggi|today)\b/, 0), (/\b(?:da |from )?(?:domani|tomorrow)\b/, 1), (/\b(?:da |from )?(?:ieri|yesterday)\b/, -1)] {
            if let trovato = testo.piano.firstMatch(of: regola) {
                testo.togli(trovato.range)
                return oggi.aggiungendo(giorni: giorni)
            }
        }
        let preposizione = /(?:\b(?:a partire dal|a partire da|a partire dall'|dal|dall'|da|del|dell'|il|l'|from|since|starting|on)\s*)$/
        let prima = testo
        if let data = leggiData(&testo) {
            // Via anche la preposizione rimasta davanti alla data.
            testo.togliPrima(di: prima, preposizione)
            return data
        }
        // «da marzo», «da marzo 2024», «since march 2024»: vale il primo del mese.
        if let t = testo.piano.firstMatch(of: /\b(?:da|dal|from|since)\s+([a-z]{3,9})(?:\s+(\d{4}))?\b/), let mese = Self.mese(t.1),
           Self.nomeDiMese(t.1) {
            let data = t.2.flatMap(Self.anno).map { DataCivile(anno: $0, mese: mese, giorno: 1) } ?? senzaAnno(1, mese, passata: false)
            testo.togli(t.range)
            return data
        }
        return nil
    }

    /// Per non scambiare «da settimane» o «da marchi» per un mese.
    private static func nomeDiMese(_ parola: some StringProtocol) -> Bool {
        let interi: Set = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre",
                           "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]
        return interi.contains(String(parola)) || mesi.contains(String(parola)) || months.contains(String(parola))
    }

    // MARK: Prova gratuita

    private func leggiProva(_ testo: inout Testo) -> DataCivile? {
        // «prova di 30 giorni», «7 giorni gratis», «30-day free trial»
        let durate: [Regex<(Substring, Substring, Substring)>] = [
            /\b(?:in )?prova(?: gratuita| gratis)? (?:di|per) (\d{1,3}) (giorni|settimane|mesi|mese)\b/,
            /\b(\d{1,3}) (giorni|settimane|mesi|mese)(?: di prova(?: gratuita| gratis)?| gratis| gratuiti| gratuite)\b/,
            /\b(\d{1,3})[ \-](days?|weeks?|months?)(?: free)?(?: trial| free)\b/,
        ]
        for regola in durate {
            guard let t = testo.piano.firstMatch(of: regola), let quanti = Int(t.1) else { continue }
            testo.togli(t.range)
            return Frequenza(ogni: quanti, Self.unita(t.2)).data(numero: 1, da: oggi)
        }
        // «in prova fino al 5 gennaio», «free trial until January 5»
        guard let t = testo.piano.firstMatch(of: /\b(?:in )?(?:prova(?: gratuita| gratis)?|(?:free )?trial)(?: (?:fino )?(?:al |all'|a )| (?:until|till|ends|ending) (?:on )?)/) else { return nil }
        var resto = testo.dopo(t.range)
        guard let data = leggiData(&resto) else { return nil }
        testo.togli(t.range)
        _ = leggiData(&testo)
        return data
    }

    // MARK: Importo

    private static func valuta(_ testo: Substring?) -> String? {
        switch testo?.trimmingCharacters(in: .whitespaces) {
        case "€", "euro", "eur": "EUR"
        case "$", "usd", "dollari", "dollars", "dollaro", "us$": "USD"
        case "£", "gbp", "sterline", "pounds": "GBP"
        case "chf", "franchi": "CHF"
        default: nil
        }
    }

    private func leggiImporto(_ testo: inout Testo, conDecimali: Bool = false) -> (Int, String?)? {
        // «12 euro e 50»
        if let t = testo.piano.firstMatch(of: /\b(\d{1,6}) euro e (\d{2})\b/), let unita = Int(t.1), let decimali = Int(t.2) {
            testo.togli(t.range)
            return (unita * 100 + decimali, "EUR")
        }
        // Con un simbolo di valuta è di sicuro un importo, poi contano i decimali.
        // Gruppi: 1 simbolo davanti, 2 parte intera, 3 decimali, 4 simbolo dopo.
        let regole: [Regex<AnyRegexOutput>] = [
            Regex(/(€|us\$|\$|£|\beur|\busd|\bgbp|\bchf)\s*(\d{1,3}(?:[. ]\d{3})+|\d{1,6})(?:[.,](\d{1,2}))?(?![\d])(\s*(?:€|euro|eur)\b)?/),
            Regex(/()\b(\d{1,3}(?:[. ]\d{3})+|\d{1,6})(?:[.,](\d{1,2}))?(?![\d.,]*\d)\s*(€|euro\b|eur\b|\$|usd\b|dollari\b|dollars\b|£|gbp\b|sterline\b|pounds\b|chf\b|franchi\b)/),
            Regex(/()\b(\d{1,3}(?:[. ]\d{3})+|\d{1,6})[.,](\d{2})(?!\d)()/),
            Regex(/()\b(\d{1,3}(?:[. ]\d{3})+|\d{1,6})(?:[.,](\d))?(?![\d%])()/),
        ]
        for (numero, regola) in regole.enumerated() where !(conDecimali && numero == 3) {
            guard let t = testo.piano.firstMatch(of: regola) else { continue }
            let gruppi = t.output.map(\.substring)
            if conDecimali, gruppi[3] == nil { continue }
            guard let unita = Int((gruppi[2] ?? "").filter(\.isNumber)) else { continue }
            var decimali = gruppi[3].flatMap { Int($0) } ?? 0
            if gruppi[3]?.count == 1 { decimali *= 10 }
            let importo = unita * 100 + decimali
            guard importo > 0 else { continue }
            let valuta = Self.valuta(gruppi[1]) ?? Self.valuta(gruppi[4])
            testo.togli(t.range)
            return (importo, valuta)
        }
        return nil
    }
}

// MARK: - Testo da consumare

/// Il testo da leggere: ogni pezzo riconosciuto diventa spazi, senza spostare il resto.
private struct Testo {
    private(set) var piano: String
    private let originale: String

    init(_ testo: String) {
        // Un carattere per uno, così le posizioni coincidono con l'originale.
        let caratteri = testo.map { c -> Character in
            switch c {
            case "’", "‘", "`": "'"
            case "\u{00A0}", "\u{202F}", "\t": " "
            default: c
            }
        }
        originale = String(caratteri)
        piano = String(caratteri.map { c -> Character in
            let semplice = String(c).folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "it_IT"))
            return semplice.count == 1 ? semplice.first! : c
        })
    }

    var vuoto: Bool { !piano.contains { !$0.isWhitespace } }

    /// La posizione di una parola o di un nome, non in mezzo ad altre lettere.
    func parola(_ cercata: String) -> Range<String.Index>? {
        guard !cercata.isEmpty else { return nil }
        var da = piano.startIndex
        while let dove = piano.range(of: cercata, range: da..<piano.endIndex) {
            let primaOk = dove.lowerBound == piano.startIndex || !Self.lettera(piano[piano.index(before: dove.lowerBound)])
            let dopoOk = dove.upperBound == piano.endIndex || !Self.lettera(piano[dove.upperBound])
            if primaOk && dopoOk { return dove }
            da = piano.index(after: dove.lowerBound)
        }
        return nil
    }

    private static func lettera(_ c: Character) -> Bool { c.isLetter || c.isNumber }

    mutating func togli(_ dove: Range<String.Index>) {
        let quanti = piano[dove].count
        piano.replaceSubrange(dove, with: String(repeating: "\u{0}", count: quanti))
    }

    func dopo(_ dove: Range<String.Index>) -> Testo { Testo(String(piano[dove.upperBound...])) }

    /// Toglie una preposizione rimasta appena prima di ciò che è stato appena tolto.
    mutating func togliPrima(di precedente: Testo, _ regola: Regex<Substring>) {
        let vecchio = Array(precedente.piano), nuovo = Array(piano)
        guard let primo = zip(vecchio, nuovo).enumerated().first(where: { $0.element.0 != $0.element.1 })?.offset else { return }
        let davanti = String(nuovo[..<primo])
        guard let trovato = davanti.firstMatch(of: regola) else { return }
        let inizio = davanti.distance(from: davanti.startIndex, to: trovato.range.lowerBound)
        togli(piano.index(piano.startIndex, offsetBy: inizio)..<piano.index(piano.startIndex, offsetBy: primo))
    }

    /// Il testo originale fino al primo pezzo riconosciuto, saltando gli spazi iniziali.
    var inizioLibero: String {
        let segni = Array(piano), lettere = Array(originale)
        guard segni.count == lettere.count else { return piano }
        // Se la frase comincia con un pezzo riconosciuto, il nome viene dopo.
        var da = 0
        while da < segni.count, segni[da] == "\u{0}" || segni[da].isWhitespace || segni[da].isPunctuation { da += 1 }
        var a = da
        while a < segni.count, segni[a] != "\u{0}" { a += 1 }
        return String(lettere[da..<a])
    }
}
