import Foundation

/// Una tabella da esportare, con celle tipizzate: importi e date restano numeri
/// e in Excel si possono sommare e ordinare.
public struct Foglio: Hashable, Sendable {
    public enum Cella: Hashable, Sendable {
        case testo(String), data(DataCivile), importo(Decimal), vuota
    }

    public var nome: String
    public var intestazioni: [String]
    public var righe: [[Cella]]
}

/// Le parole che finiscono nei file, nella lingua del telefono.
public struct ParoleFogli: Sendable {
    public enum Voce: Hashable, Sendable, CaseIterable {
        // Nomi dei fogli
        case addebiti, abbonamenti
        // Colonne
        case data, servizio, categoria, tag, importo, prezzoOriginale, valuta, metodo, stato, nota
        case prezzo, frequenza, dal, prossimoRinnovo, disdiciEntro, spesoFinora
        // Stati di un addebito
        case previsto, daConfermare, confermato
        // Stati di un abbonamento
        case inProva, attivo, inPausa, disdetto, terminato
    }

    let parola: @Sendable (Voce) -> String
    let frequenza: @Sendable (Frequenza) -> String

    public init(parola: @escaping @Sendable (Voce) -> String, frequenza: @escaping @Sendable (Frequenza) -> String) {
        self.parola = parola
        self.frequenza = frequenza
    }
}

extension Libro {
    /// Gli addebiti del filtro, dal più recente.
    public func foglioAddebiti(_ filtro: Filtro, _ parole: ParoleFogli) -> Foglio {
        let p = parole.parola
        let righe: [[Foglio.Cella]] = elenco(filtro).mesi.flatMap(\.voci).map { voce in
            [
                .data(voce.data), .testo(dati.servizi[voce.servizio]?.nome ?? ""), .testo(categoria(di: voce.servizio)?.nome ?? ""),
                .testo(nomiTag(voce.tag)), .importo(voce.euro.decimale),
                voce.costo.originale.map { .importo($0.decimale) } ?? .vuota, .testo(voce.costo.originale?.valuta ?? ""),
                .testo(nomeMetodo(voce.metodo) ?? ""), .testo(p(voce.stato.parola)), .testo(voce.nota),
            ]
        }
        let colonne: [ParoleFogli.Voce] = [.data, .servizio, .categoria, .tag, .importo, .prezzoOriginale, .valuta, .metodo, .stato, .nota]
        return Foglio(nome: p(.addebiti), intestazioni: colonne.map(p), righe: righe)
    }

    /// Tutti gli abbonamenti, anche quelli finiti, in ordine di nome.
    public func foglioAbbonamenti(_ parole: ParoleFogli) -> Foglio {
        let p = parole.parola
        let voci = servizi.flatMap { abbonamenti(di: $0.id).compactMap(voce) }
        let righe: [[Foglio.Cella]] = voci.map { voce in
            let speso = avvenuti.filter { $0.abbonamento == voce.id }.map(\.euro).somma
            return [
                .testo(voce.servizio.nome), .testo(categoria(di: voce.servizio.id)?.nome ?? ""), .testo(nomiTag(voce.servizio.tag)),
                voce.costo.map { .importo($0.euro.decimale) } ?? .vuota, .testo(parole.frequenza(voce.abbonamento.frequenza)),
                .data(voce.abbonamento.inizio), .testo(p(voce.stato.parola)), voce.prossimo.map { .data($0) } ?? .vuota,
                voce.abbonamento.termineDisdetta(oggi: oggi).map { .data($0.entro) } ?? .vuota,
                .testo(nomeMetodo(voce.abbonamento.metodo) ?? ""), .importo(speso.decimale), .testo(voce.servizio.note),
            ]
        }
        let colonne: [ParoleFogli.Voce] = [.servizio, .categoria, .tag, .prezzo, .frequenza, .dal, .stato, .prossimoRinnovo, .disdiciEntro,
                                           .metodo, .spesoFinora, .nota]
        return Foglio(nome: p(.abbonamenti), intestazioni: colonne.map(p), righe: righe)
    }

    private func nomiTag(_ quali: Set<UUID>) -> String {
        tag.filter { quali.contains($0.id) }.map(\.nome).joined(separator: ", ")
    }
}

extension Voce.Stato {
    var parola: ParoleFogli.Voce {
        switch self {
        case .previsto: .previsto
        case .daConfermare: .daConfermare
        case .confermato: .confermato
        }
    }
}

extension StatoAbbonamento {
    var parola: ParoleFogli.Voce {
        switch self {
        case .inProva: .inProva
        case .attivo: .attivo
        case .inPausa: .inPausa
        case .disdetto: .disdetto
        case .terminato: .terminato
        }
    }
}

// MARK: - CSV

extension Foglio {
    /// Un CSV che Excel apre con un doppio tocco.
    ///
    /// Dove i decimali hanno la virgola, come in Italia, Excel si aspetta il punto
    /// e virgola tra le colonne. Il segno iniziale serve per le lettere accentate.
    public func csv(virgola: Bool = true) -> Data {
        let separatore = virgola ? ";" : ","

        func protetto(_ testo: String) -> String {
            guard testo.contains(where: { $0 == "\"" || $0.isNewline || String($0) == separatore }) else { return testo }
            return "\"" + testo.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        func scritta(_ cella: Cella) -> String {
            switch cella {
            case .testo(let testo): protetto(testo)
            case .data(let data): virgola ? "\(DataCivile.cifre(data.giorno, 2))/\(DataCivile.cifre(data.mese, 2))/\(data.anno)" : data.iso
            case .importo(let importo): importo.dueDecimali.replacingOccurrences(of: ".", with: virgola ? "," : ".")
            case .vuota: ""
            }
        }
        let linee = [intestazioni.map(protetto)] + righe.map { $0.map(scritta) }
        return Data(("\u{FEFF}" + linee.map { $0.joined(separator: separatore) + "\r\n" }.joined()).utf8)
    }
}

extension Decimal {
    /// Sempre due cifre dopo il punto.
    var dueDecimali: String {
        let centesimi = (self * 100).arrotondato
        return (centesimi < 0 ? "-" : "") + "\(abs(centesimi) / 100).\(DataCivile.cifre(abs(centesimi) % 100, 2))"
    }
}
