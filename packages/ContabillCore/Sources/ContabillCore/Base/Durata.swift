import Foundation

/// Quanto tempo prima: 12 ore, 3 giorni, 2 settimane, 1 mese.
///
/// Un mese non è sempre trenta giorni: per questo l'unità si conserva.
public struct Durata: Hashable, Codable, Sendable {
    public enum Unita: String, Codable, CaseIterable, Sendable {
        case ora, giorno, settimana, mese
    }

    public let quante: Int
    public let unita: Unita

    public init(_ quante: Int, _ unita: Unita) {
        self.quante = max(0, quante)
        self.unita = unita
    }

    public static func ore(_ quante: Int) -> Durata { Durata(quante, .ora) }
    public static func giorni(_ quanti: Int) -> Durata { Durata(quanti, .giorno) }
    public static func settimane(_ quante: Int) -> Durata { Durata(quante, .settimana) }
    public static func mesi(_ quanti: Int) -> Durata { Durata(quanti, .mese) }

    private enum Chiavi: String, CodingKey { case quante, unita }

    /// Le prime copie di sicurezza avevano solo un numero di giorni.
    public init(from decoder: any Decoder) throws {
        if let giorni = try? decoder.singleValueContainer().decode(Int.self) {
            self = giorni == 7 || giorni == 14 ? .settimane(giorni / 7) : .giorni(giorni)
            return
        }
        let campi = try decoder.container(keyedBy: Chiavi.self)
        self.init(try campi.decode(Int.self, forKey: .quante), try campi.decode(Unita.self, forKey: .unita))
    }

    public func encode(to encoder: any Encoder) throws {
        var campi = encoder.container(keyedBy: Chiavi.self)
        try campi.encode(quante, forKey: .quante)
        try campi.encode(unita, forKey: .unita)
    }
}

extension DataCivile {
    /// Il giorno che viene prima di quanto indicato. Le ore contano come giorni interi.
    public func prima(di durata: Durata) -> DataCivile {
        switch durata.unita {
        case .ora: aggiungendo(giorni: -((durata.quante + 23) / 24))
        case .giorno: aggiungendo(giorni: -durata.quante)
        case .settimana: aggiungendo(giorni: -durata.quante * 7)
        case .mese: aggiungendo(mesi: -durata.quante)
        }
    }
}
