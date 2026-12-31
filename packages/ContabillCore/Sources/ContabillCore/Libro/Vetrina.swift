import Foundation

/// Ciò che il widget mostra, già pronto.
///
/// Il widget non apre l'archivio: a ogni modifica l'app scrive questo riassunto, che
/// arriva abbastanza avanti da restare giusto anche se l'app resta chiusa per un mese.
public struct Vetrina: Codable, Hashable, Sendable {
    public struct Voce: Codable, Hashable, Identifiable, Sendable {
        public let servizio: UUID
        public let nome: String
        public let tinta: Tinta
        public let data: DataCivile
        public let euro: Euro
        /// L'ultimo giorno per disdire, se conta davvero: prove gratuite, annuali, contratti con preavviso.
        public let entro: DataCivile?

        public var id: String { "\(servizio)-\(data.iso)" }
    }

    /// Gli addebiti dal primo giorno di questo mese alla fine del secondo mese dopo.
    public let voci: [Voce]

    public init(_ libro: Libro) {
        let mese = MeseCivile(libro.oggi)
        voci = libro.voci(in: mese.primo...mese.aggiungendo(2).ultimo).map { voce in
            let termine = libro.dati.abbonamenti[voce.abbonamento].flatMap { abbonamento in
                let conta = abbonamento.termineImportante || abbonamento.stato(oggi: libro.oggi) == .inProva(fino: voce.data)
                return conta ? abbonamento.termineDisdetta(oggi: libro.oggi) : nil
            }
            return Voce(servizio: voce.servizio, nome: libro.dati.servizi[voce.servizio]?.nome ?? "",
                        tinta: libro.categoria(di: voce.servizio)?.tinta ?? .ardesia, data: voce.data, euro: voce.euro,
                        entro: termine?.rinnovo == voce.data ? termine?.entro : nil)
        }
    }

    private init(voci: [Voce]) { self.voci = voci }

    /// Dati inventati per la galleria dei widget, quando non ci sono ancora quelli veri.
    public static func esempio(oggi: DataCivile) -> Vetrina {
        let servizi: [(String, Tinta, Int, Int)] = [("Musica", .magenta, -9, 11_99), ("Palestra", .petrolio, 1, 39_00), ("Fibra", .ambra, 3, 27_90),
                                                    ("Film e serie", .magenta, 7, 13_99), ("Nuvola", .blu, 12, 2_99)]
        return Vetrina(voci: servizi.map { nome, tinta, giorni, centesimi in
            Voce(servizio: UUID(), nome: nome, tinta: tinta, data: oggi.aggiungendo(giorni: giorni), euro: Euro(centesimi), entro: nil)
        })
    }

    /// La spesa del mese e quanto deve ancora arrivare.
    public func spesa(oggi: DataCivile) -> (totale: Euro, previsto: Euro) {
        let mese = voci.filter { MeseCivile(oggi).giorni.contains($0.data) }
        return (mese.map(\.euro).somma, mese.filter { $0.data > oggi }.map(\.euro).somma)
    }

    /// I prossimi rinnovi, uno per servizio.
    public func prossimi(_ quanti: Int, oggi: DataCivile) -> [Voce] {
        var visti: Set<UUID> = []
        return Array(voci.filter { $0.data > oggi && $0.euro > .zero && visti.insert($0.servizio).inserted }.prefix(quanti))
    }
}
