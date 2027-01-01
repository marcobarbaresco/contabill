import Foundation

// MARK: - Categorie, tag e metodi di pagamento

/// I colori tra cui scegliere. Le tinte, in chiaro e scuro, stanno nell'app.
public enum Tinta: String, Codable, CaseIterable, Sendable {
    case magenta, blu, verde, ambra, petrolio, terra, viola, ardesia, prugna, oliva

    /// Una tinta sconosciuta, scritta da una versione più recente, diventa neutra.
    public init(from decoder: any Decoder) throws {
        self = Tinta(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .ardesia
    }
}

/// Che cos'è un servizio. Ogni servizio ne ha una sola, così la somma delle
/// categorie dà sempre il totale.
public struct Categoria: Riga {
    public let id: UUID
    public var nome: String
    public var tinta: Tinta
    public var ordine: Int
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), nome: String, tinta: Tinta, ordine: Int = 0,
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.nome = nome
        self.tinta = tinta
        self.ordine = ordine
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

/// Le categorie di partenza. L'identificativo è fisso: due dispositivi che
/// partono da zero avranno le stesse.
public enum CategoriaIniziale: Int, CaseIterable, Sendable {
    case intrattenimento = 1, software, casa, telefono, salute, trasporti, assicurazioni, altro

    public var id: UUID {
        UUID(uuidString: "C0A7AB11-0000-4000-8000-00000000000\(rawValue)")!
    }

    public var tinta: Tinta {
        switch self {
        case .intrattenimento: .magenta
        case .software: .blu
        case .casa: .verde
        case .telefono: .ambra
        case .salute: .petrolio
        case .trasporti: .terra
        case .assicurazioni: .viola
        case .altro: .ardesia
        }
    }
}

/// Perché o per chi si paga. Un servizio può averne quanti se ne vuole.
public struct Tag: Riga {
    public let id: UUID
    public var nome: String
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), nome: String, aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.nome = nome
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

public struct MetodoPagamento: Riga {
    public enum Tipo: String, Codable, CaseIterable, Sendable {
        case carta, conto, paypal, apple, altro

        /// Il tipo che si capisce dal nome. Senza indizi è una carta, il caso più comune.
        public init(dalNome nome: String) {
            // Parole intere: «sconto» non è un conto.
            let testo = nome.normalizzata
            let parole = Set(testo.split(whereSeparator: { !$0.isLetter }).map(String.init))
            func una(_ indizi: Set<String>) -> Bool { !parole.isDisjoint(with: indizi) }
            self = if testo.contains("paypal") || testo.contains("pay pal") { .paypal }
                else if una(["apple", "itunes"]) || testo.contains("app store") { .apple }
                else if una(["conto", "bonifico", "iban", "rid", "sepa"]) { .conto }
                else if una(["contanti", "buono", "buoni"]) { .altro }
                else { .carta }
        }
    }

    public let id: UUID
    public var nome: String
    public var tipo: Tipo
    /// Ultimo mese di validità della carta.
    public var scadenza: MeseCivile?
    /// La carta o il conto su cui PayPal, Apple e simili prendono i soldi.
    public var addebitaSu: UUID?
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), nome: String, tipo: Tipo = .carta, scadenza: MeseCivile? = nil, addebitaSu: UUID? = nil,
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.nome = nome
        self.tipo = tipo
        self.scadenza = scadenza
        self.addebitaSu = addebitaSu
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }

    /// Chi lascia il tipo di partenza ottiene comunque quello giusto, se il nome lo dice.
    public var tipoRiconosciuto: Tipo { tipo == .carta ? Tipo(dalNome: nome) : tipo }

    /// Vero per carte e conti: i soldi escono da lì. Gli altri possono appoggiarsi
    /// a uno di questi, quindi il collegamento ha sempre un solo livello.
    public var tieneISoldi: Bool {
        switch tipoRiconosciuto {
        case .carta, .conto: true
        case .paypal, .apple, .altro: false
        }
    }
}

// MARK: - Servizio, abbonamento e addebito

/// Chi si paga, per esempio Spotify. Qui si somma il totale speso da sempre.
public struct Servizio: Riga {
    public let id: UUID
    public var nome: String
    public var categoria: UUID?
    @InOrdine public var tag: Set<UUID>
    /// Indirizzo della pagina per disdire.
    public var paginaDisdetta: String?
    public var note: String
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), nome: String, categoria: UUID? = nil, tag: Set<UUID> = [],
                paginaDisdetta: String? = nil, note: String = "",
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.nome = nome
        self.categoria = categoria
        self.tag = tag
        self.paginaDisdetta = paginaDisdetta
        self.note = note
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

/// Un periodo senza addebiti: comprende il giorno `dal`, non il giorno `al`.
public struct Pausa: Hashable, Codable, Sendable {
    public var dal: DataCivile
    /// Il giorno in cui si riprende. `nil` se non è ancora deciso.
    public var al: DataCivile?

    public init(dal: DataCivile, al: DataCivile? = nil) {
        self.dal = dal
        self.al = al
    }

    public func comprende(_ giorno: DataCivile) -> Bool {
        giorno >= dal && (al.map { giorno < $0 } ?? true)
    }
}

/// Le condizioni di un servizio in un certo periodo. Chi si abbona di nuovo dopo
/// mesi avrà due abbonamenti sullo stesso servizio.
public struct Abbonamento: Riga {
    public let id: UUID
    public var servizio: UUID
    public var frequenza: Frequenza
    public var inizio: DataCivile
    /// Quando finisce la prova gratuita: è anche il giorno del primo addebito.
    public var fineProva: DataCivile?
    /// Quanto prima del rinnovo il contratto chiede di disdire, se lo chiede.
    public var preavviso: Durata?
    /// Durata minima in mesi, se c'è. Non coincide con la frequenza.
    public var impegno: Int?
    /// Se alla fine dell'impegno ne comincia un altro uguale.
    public var impegnoSiRinnova: Bool
    public var metodo: UUID?
    /// Quanto prima arrivano gli avvisi. `nil` per non riceverne.
    public var avviso: Durata?
    public var pause: [Pausa]
    public var disdettoIl: DataCivile?
    /// Dopo la disdetta: fin quando si può usare. Da quel giorno non si paga più.
    public var attivoFino: DataCivile?
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), servizio: UUID, frequenza: Frequenza, inizio: DataCivile,
                fineProva: DataCivile? = nil, preavviso: Durata? = nil, impegno: Int? = nil,
                impegnoSiRinnova: Bool = true, metodo: UUID? = nil, avviso: Durata? = nil,
                pause: [Pausa] = [], disdettoIl: DataCivile? = nil, attivoFino: DataCivile? = nil,
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.servizio = servizio
        self.frequenza = frequenza
        self.inizio = inizio
        self.fineProva = fineProva
        self.preavviso = preavviso
        self.impegno = impegno
        self.impegnoSiRinnova = impegnoSiRinnova
        self.metodo = metodo
        self.avviso = avviso
        self.pause = pause
        self.disdettoIl = disdettoIl
        self.attivoFino = attivoFino
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

/// Quanto costa un abbonamento da un certo giorno in poi.
public struct Prezzo: Riga {
    public let id: UUID
    public var abbonamento: UUID
    public var costo: Costo
    public var dal: DataCivile
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), abbonamento: UUID, costo: Costo, dal: DataCivile,
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.abbonamento = abbonamento
        self.costo = costo
        self.dal = dal
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

/// Un singolo pagamento già avvenuto. Quelli futuri si calcolano, non si salvano.
public struct Addebito: Riga {
    public enum Stato: String, Codable, Sendable {
        /// Creato dall'app alla scadenza: probabile, ma da confermare.
        case presunto
        case confermato
    }

    public enum Origine: String, Codable, Sendable {
        case ricorrenza, manuale
    }

    public let id: UUID
    public var servizio: UUID
    public var abbonamento: UUID?
    public var data: DataCivile
    /// Negativo se è un rimborso.
    public var costo: Costo
    public var metodo: UUID?
    public var stato: Stato
    public var origine: Origine
    /// La scadenza che l'ha generato. Non cambia se poi si corregge la data.
    public var scadenza: DataCivile?
    /// Tag di questo addebito, oltre a quelli del servizio.
    @InOrdine public var tag: Set<UUID>
    public var nota: String
    public var aggiornato: Date
    public var eliminato: Bool

    public init(id: UUID = UUID(), servizio: UUID, abbonamento: UUID? = nil, data: DataCivile, costo: Costo,
                metodo: UUID? = nil, stato: Stato = .confermato, origine: Origine = .manuale,
                scadenza: DataCivile? = nil, tag: Set<UUID> = [], nota: String = "",
                aggiornato: Date = .distantPast, eliminato: Bool = false) {
        self.id = id
        self.servizio = servizio
        self.abbonamento = abbonamento
        self.data = data
        self.costo = costo
        self.metodo = metodo
        self.stato = stato
        self.origine = origine
        self.scadenza = scadenza
        self.tag = tag
        self.nota = nota
        self.aggiornato = aggiornato
        self.eliminato = eliminato
    }
}

// MARK: - Tutto l'archivio

/// Il contenuto dell'archivio: una tabella per ogni tipo di riga.
public struct Dati: Hashable, Codable, Sendable {
    public var categorie = Tabella<Categoria>()
    public var tag = Tabella<Tag>()
    public var metodi = Tabella<MetodoPagamento>()
    public var servizi = Tabella<Servizio>()
    public var abbonamenti = Tabella<Abbonamento>()
    public var prezzi = Tabella<Prezzo>()
    public var addebiti = Tabella<Addebito>()

    public init() {}

    /// Vero se non è stato inserito nulla. Le categorie iniziali non contano.
    public var senzaServizi: Bool { servizi.vuota }
}

/// Quando avviene un'operazione. Passarlo da fuori rende i calcoli ripetibili.
public struct Momento: Hashable, Sendable {
    public var adesso: Date
    public var oggi: DataCivile

    public init(adesso: Date, oggi: DataCivile) {
        self.adesso = adesso
        self.oggi = oggi
    }

    public init(_ adesso: Date = Date(), fuso: TimeZone = .current) {
        self.init(adesso: adesso, oggi: DataCivile(adesso, fuso: fuso))
    }
}
