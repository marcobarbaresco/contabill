import Foundation

/// Una riga dell'archivio.
///
/// L'identificativo nasce sul telefono e l'eliminazione è reversibile: sono le
/// due cose che serviranno per tenere allineati più dispositivi.
public protocol Riga: Identifiable, Hashable, Codable, Sendable where ID == UUID {
    var id: UUID { get }
    var aggiornato: Date { get set }
    var eliminato: Bool { get set }
}

/// Le righe di un tipo. In lettura restituisce solo quelle non eliminate.
public struct Tabella<R: Riga>: Hashable, Sendable {
    /// Tutte le righe, comprese quelle eliminate.
    public private(set) var tutte: [UUID: R]

    public init() { tutte = [:] }

    public init(_ righe: some Sequence<R>) {
        tutte = Dictionary(righe.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    }

    public subscript(id: UUID?) -> R? {
        guard let id, let riga = tutte[id], !riga.eliminato else { return nil }
        return riga
    }

    public var righe: [R] { tutte.values.filter { !$0.eliminato } }
    public var quante: Int { tutte.values.count { !$0.eliminato } }
    public var vuota: Bool { !tutte.values.contains { !$0.eliminato } }

    /// Aggiunge la riga o sostituisce quella con lo stesso identificativo.
    public mutating func metti(_ riga: R, il adesso: Date) {
        var nuova = riga
        nuova.aggiornato = adesso
        tutte[riga.id] = nuova
    }

    /// Cambia una riga, se esiste e non è eliminata.
    @discardableResult
    public mutating func cambia(_ id: UUID, il adesso: Date, _ modifica: (inout R) -> Void) -> Bool {
        guard var riga = self[id] else { return false }
        let prima = riga
        modifica(&riga)
        if riga != prima { metti(riga, il: adesso) }
        return true
    }

    /// Segna la riga come eliminata. Resta nell'archivio.
    public mutating func elimina(_ id: UUID, il adesso: Date) {
        cambia(id, il: adesso) { $0.eliminato = true }
    }

    /// Sostituisce la riga lasciando la data di modifica che ha.
    mutating func sostituisci(_ riga: R) {
        tutte[riga.id] = riga
    }

    /// Toglie davvero la riga: solo per i dati che l'app sa ricalcolare.
    mutating func togli(_ id: UUID) {
        tutte[id] = nil
    }
}

extension Tabella: Codable {
    public init(from decoder: any Decoder) throws {
        self.init(try [R](from: decoder))
    }

    /// In ordine di identificativo: a parità di dati, il file è identico.
    public func encode(to encoder: any Encoder) throws {
        try tutte.values.sorted { $0.id.uuidString < $1.id.uuidString }.encode(to: encoder)
    }
}

/// Un insieme che nei file si scrive sempre nello stesso ordine.
@propertyWrapper
public struct InOrdine: Hashable, Codable, Sendable {
    public var wrappedValue: Set<UUID>

    public init(wrappedValue: Set<UUID>) { self.wrappedValue = wrappedValue }

    public init(from decoder: any Decoder) throws {
        wrappedValue = try Set(decoder.singleValueContainer().decode([UUID].self))
    }

    public func encode(to encoder: any Encoder) throws {
        var contenitore = encoder.singleValueContainer()
        try contenitore.encode(wrappedValue.sorted { $0.uuidString < $1.uuidString })
    }
}

extension UUID {
    /// Un identificativo ricavato da un altro e da un giorno.
    ///
    /// A parità di dati è sempre lo stesso, quindi l'addebito di una scadenza
    /// nasce una volta sola, anche se due dispositivi lo creano da soli.
    init(da base: UUID, giorno: DataCivile) {
        var byte = withUnsafeBytes(of: base.uuid) { Array($0) }
        withUnsafeBytes(of: Int64(giorno.giorniDal1970).littleEndian) { byte.append(contentsOf: $0) }

        func impronta(_ seme: UInt64) -> UInt64 {
            byte.reduce(seme) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
        }
        var esito = [UInt8]()
        for seme: UInt64 in [0xCBF2_9CE4_8422_2325, 0x9E37_79B9_7F4A_7C15] {
            withUnsafeBytes(of: impronta(seme).bigEndian) { esito.append(contentsOf: $0) }
        }
        esito[6] = esito[6] & 0x0F | 0x80  // versione 8, riservata agli usi propri
        esito[8] = esito[8] & 0x3F | 0x80
        self.init(uuid: esito.withUnsafeBytes { $0.loadUnaligned(as: uuid_t.self) })
    }
}
