import Foundation

/// Un giorno del calendario, senza ora né fuso orario.
///
/// Un rinnovo del 3 marzo resta il 3 marzo anche se si viaggia.
public struct DataCivile: Hashable, Sendable {
    public let anno: Int
    public let mese: Int
    public let giorno: Int

    /// `nil` se il giorno non esiste, per esempio il 30 febbraio.
    public init?(anno: Int, mese: Int, giorno: Int) {
        guard (1...9999).contains(anno), (1...12).contains(mese),
              giorno >= 1, giorno <= Self.giorniNelMese(mese, anno: anno)
        else { return nil }
        self.init(valida: anno, mese, giorno)
    }

    private init(valida anno: Int, _ mese: Int, _ giorno: Int) {
        self.anno = anno
        self.mese = mese
        self.giorno = giorno
    }

    /// Come `init?`, ma se il mese è più corto usa il suo ultimo giorno.
    public init(anno: Int, mese: Int, giornoMassimo giorno: Int) {
        self.init(valida: anno, mese, min(giorno, Self.giorniNelMese(mese, anno: anno)))
    }

    // Conversione da e verso i giorni trascorsi dal 1970: algoritmo di Howard
    // Hinnant per il calendario gregoriano, solo aritmetica intera.
    public init(giorniDal1970 giorni: Int) {
        let z = giorni + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let giornoEra = z - era * 146_097
        let annoEra = (giornoEra - giornoEra / 1_460 + giornoEra / 36_524 - giornoEra / 146_096) / 365
        let giornoAnno = giornoEra - (365 * annoEra + annoEra / 4 - annoEra / 100)
        let m = (5 * giornoAnno + 2) / 153
        let giorno = giornoAnno - (153 * m + 2) / 5 + 1
        let mese = m < 10 ? m + 3 : m - 9
        self.init(valida: annoEra + era * 400 + (mese <= 2 ? 1 : 0), mese, giorno)
    }

    public var giorniDal1970: Int {
        let a = mese <= 2 ? anno - 1 : anno
        let era = (a >= 0 ? a : a - 399) / 400
        let annoEra = a - era * 400
        let giornoAnno = (153 * (mese > 2 ? mese - 3 : mese + 9) + 2) / 5 + giorno - 1
        let giornoEra = annoEra * 365 + annoEra / 4 - annoEra / 100 + giornoAnno
        return era * 146_097 + giornoEra - 719_468
    }

    public static func bisestile(_ anno: Int) -> Bool {
        (anno % 4 == 0 && anno % 100 != 0) || anno % 400 == 0
    }

    public static func giorniNelMese(_ mese: Int, anno: Int) -> Int {
        switch mese {
        case 2: bisestile(anno) ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    public func aggiungendo(giorni: Int) -> DataCivile {
        DataCivile(giorniDal1970: giorniDal1970 + giorni)
    }

    /// Stesso giorno del mese, o l'ultimo se quel mese è più corto.
    public func aggiungendo(mesi: Int) -> DataCivile {
        let m = MeseCivile(self).aggiungendo(mesi)
        return DataCivile(anno: m.anno, mese: m.mese, giornoMassimo: giorno)
    }

    /// Giorni da `altra` a questa data: positivo se questa viene dopo.
    public func giorni(da altra: DataCivile) -> Int {
        giorniDal1970 - altra.giorniDal1970
    }

    /// 1 è lunedì, 7 è domenica.
    public var giornoSettimana: Int {
        ((giorniDal1970 + 3) % 7 + 7) % 7 + 1
    }
}

extension DataCivile: Comparable {
    public static func < (a: DataCivile, b: DataCivile) -> Bool {
        (a.anno, a.mese, a.giorno) < (b.anno, b.mese, b.giorno)
    }
}

// MARK: - Testo, nel formato 2027-01-31

extension DataCivile: Codable, CustomStringConvertible {
    public init?(iso testo: String) {
        let parti = testo.split(separator: "-", omittingEmptySubsequences: false)
        guard parti.count == 3, parti[0].count == 4, parti[1].count == 2, parti[2].count == 2,
              let anno = Int(parti[0]), let mese = Int(parti[1]), let giorno = Int(parti[2])
        else { return nil }
        self.init(anno: anno, mese: mese, giorno: giorno)
    }

    public var iso: String {
        "\(Self.cifre(anno, 4))-\(Self.cifre(mese, 2))-\(Self.cifre(giorno, 2))"
    }

    public var description: String { iso }

    static func cifre(_ numero: Int, _ quante: Int) -> String {
        let testo = String(numero)
        return String(repeating: "0", count: max(0, quante - testo.count)) + testo
    }

    public init(from decoder: any Decoder) throws {
        let contenitore = try decoder.singleValueContainer()
        let testo = try contenitore.decode(String.self)
        guard let data = DataCivile(iso: testo) else {
            throw DecodingError.dataCorruptedError(in: contenitore, debugDescription: "Data non valida: \(testo)")
        }
        self = data
    }

    public func encode(to encoder: any Encoder) throws {
        var contenitore = encoder.singleValueContainer()
        try contenitore.encode(iso)
    }
}

// MARK: - Ponte con le date del sistema

extension DataCivile {
    /// Il giorno di `istante` nel fuso indicato, sempre nel calendario gregoriano.
    public init(_ istante: Date, fuso: TimeZone = .current) {
        let c = Self.calendario(fuso).dateComponents([.year, .month, .day], from: istante)
        self.init(valida: c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// Un istante di questo giorno. A mezzogiorno il cambio dell'ora non sposta la data.
    public func istante(ora: Int = 12, minuto: Int = 0, fuso: TimeZone = .current) -> Date {
        let parti = DateComponents(year: anno, month: mese, day: giorno, hour: ora, minute: minuto)
        return Self.calendario(fuso).date(from: parti) ?? Date(timeIntervalSince1970: Double(giorniDal1970) * 86_400)
    }

    static func calendario(_ fuso: TimeZone) -> Calendar {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = fuso
        return calendario
    }
}

/// Un mese di un certo anno.
public struct MeseCivile: Hashable, Sendable {
    public let anno: Int
    public let mese: Int

    public init?(anno: Int, mese: Int) {
        guard (1...9999).contains(anno), (1...12).contains(mese) else { return nil }
        self.anno = anno
        self.mese = mese
    }

    public init(_ data: DataCivile) {
        anno = data.anno
        mese = data.mese
    }

    private init(indice: Int) {
        anno = indice >= 0 ? indice / 12 : (indice - 11) / 12
        mese = (indice % 12 + 12) % 12 + 1
    }

    private var indice: Int { anno * 12 + mese - 1 }

    public func aggiungendo(_ mesi: Int) -> MeseCivile { MeseCivile(indice: indice + mesi) }

    /// Mesi da `altro` a questo.
    public func mesi(da altro: MeseCivile) -> Int { indice - altro.indice }

    public var primo: DataCivile { DataCivile(anno: anno, mese: mese, giornoMassimo: 1) }
    public var ultimo: DataCivile { DataCivile(anno: anno, mese: mese, giornoMassimo: 31) }
    public var giorni: ClosedRange<DataCivile> { primo...ultimo }
    public var quantiGiorni: Int { ultimo.giorno }
}

extension MeseCivile: Comparable, Codable, CustomStringConvertible {
    public static func < (a: MeseCivile, b: MeseCivile) -> Bool { a.indice < b.indice }

    public init?(iso testo: String) {
        let parti = testo.split(separator: "-")
        guard parti.count == 2, let anno = Int(parti[0]), let mese = Int(parti[1]) else { return nil }
        self.init(anno: anno, mese: mese)
    }

    public var iso: String { "\(DataCivile.cifre(anno, 4))-\(DataCivile.cifre(mese, 2))" }
    public var description: String { iso }

    public init(from decoder: any Decoder) throws {
        let contenitore = try decoder.singleValueContainer()
        let testo = try contenitore.decode(String.self)
        guard let mese = MeseCivile(iso: testo) else {
            throw DecodingError.dataCorruptedError(in: contenitore, debugDescription: "Mese non valido: \(testo)")
        }
        self = mese
    }

    public func encode(to encoder: any Encoder) throws {
        var contenitore = encoder.singleValueContainer()
        try contenitore.encode(iso)
    }
}
