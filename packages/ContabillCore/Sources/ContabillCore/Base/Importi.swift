import Foundation

/// Un importo in euro, in centesimi interi: sommando non si accumulano errori.
public struct Euro: Hashable, Sendable, AdditiveArithmetic, Comparable {
    public var centesimi: Int

    public init(_ centesimi: Int) { self.centesimi = centesimi }

    public static let zero = Euro(0)
    public static func + (a: Euro, b: Euro) -> Euro { Euro(a.centesimi + b.centesimi) }
    public static func - (a: Euro, b: Euro) -> Euro { Euro(a.centesimi - b.centesimi) }
    public static func < (a: Euro, b: Euro) -> Bool { a.centesimi < b.centesimi }

    public var decimale: Decimal { Decimal(centesimi) / 100 }
}

extension Euro {
    /// Legge un importo scritto a mano, con la virgola o con il punto.
    ///
    /// «13,9» vale 13,90 e «1.299» vale milleduecentonovantanove: un punto seguito
    /// da tre cifre separa le migliaia.
    public init?(scritto testo: String) {
        let pulito = testo.filter { !$0.isWhitespace && $0 != "€" && $0 != "'" }
        guard let ultimo = pulito.lastIndex(where: { $0 == "," || $0 == "." }) else {
            guard let unita = Int(pulito), abs(unita) < 10_000_000 else { return nil }
            self.init(unita * 100)
            return
        }
        let decimali = pulito[pulito.index(after: ultimo)...]
        let migliaia = decimali.count == 3 && pulito[ultimo] == "."
        guard migliaia || decimali.count <= 2, decimali.allSatisfy(\.isASCII), decimali.isEmpty || Int(decimali) != nil else { return nil }
        let interi = (migliaia ? pulito : String(pulito[..<ultimo])).filter { $0 != "," && $0 != "." }
        guard let unita = interi.isEmpty ? 0 : Int(interi), abs(unita) < 10_000_000 else { return nil }
        let centesimi = migliaia || decimali.isEmpty ? 0 : Int(decimali)! * (decimali.count == 1 ? 10 : 1)
        self.init(unita * 100 + (pulito.hasPrefix("-") ? -centesimi : centesimi))
    }
}

extension Euro: Codable {
    public init(from decoder: any Decoder) throws {
        centesimi = try decoder.singleValueContainer().decode(Int.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var contenitore = encoder.singleValueContainer()
        try contenitore.encode(centesimi)
    }
}

extension Sequence where Element == Euro {
    public var somma: Euro { reduce(.zero, +) }
}

/// Il prezzo originale quando il servizio addebita in un'altra valuta.
///
/// Serve solo a ricordarlo: i totali usano sempre l'importo in euro.
public struct ImportoEstero: Hashable, Codable, Sendable {
    /// Centesimi della valuta, anche per quelle che non li usano.
    public var centesimi: Int
    /// Codice ISO, per esempio USD.
    public var valuta: String

    public init(centesimi: Int, valuta: String) {
        self.centesimi = centesimi
        self.valuta = valuta
    }

    public var decimale: Decimal { Decimal(centesimi) / 100 }
}

/// Quanto costa: l'addebito in euro e, se diverso, il prezzo originale.
public struct Costo: Hashable, Codable, Sendable {
    public var euro: Euro
    public var originale: ImportoEstero?

    public init(_ euro: Euro, originale: ImportoEstero? = nil) {
        self.euro = euro
        self.originale = originale
    }
}

extension Decimal {
    /// Arrotonda al centesimo, con il mezzo centesimo per eccesso.
    var arrotondato: Int {
        var valore = self
        var esito = Decimal()
        NSDecimalRound(&esito, &valore, 0, .plain)
        return NSDecimalNumber(decimal: esito).intValue
    }
}
