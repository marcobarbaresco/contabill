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
