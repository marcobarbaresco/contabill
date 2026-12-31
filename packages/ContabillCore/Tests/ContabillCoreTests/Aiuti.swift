import Foundation
import XCTest
@testable import ContabillCore

extension DataCivile: ExpressibleByStringLiteral {
    /// Nelle prove una data si scrive "2026-12-31".
    public init(stringLiteral testo: String) {
        guard let data = DataCivile(iso: testo) else { fatalError("Data non valida: \(testo)") }
        self = data
    }
}

extension Momento {
    init(_ giorno: DataCivile) { self.init(adesso: giorno.istante(fuso: .gmt), oggi: giorno) }
}

extension ModuloAbbonamento {
    static func prova(
        _ nome: String = "Servizio", _ centesimi: Int = 10_00, dal: DataCivile,
        _ frequenza: Frequenza = .mensile, _ altro: (inout ModuloAbbonamento) -> Void = { _ in }
    ) -> ModuloAbbonamento {
        var modulo = ModuloAbbonamento(inizio: dal)
        modulo.nome = nome
        modulo.costo = Costo(Euro(centesimi))
        modulo.frequenza = frequenza
        altro(&modulo)
        return modulo
    }
}

extension Dati {
    /// Gli addebiti non eliminati di un abbonamento, dal più vecchio.
    func addebiti(di abbonamento: UUID) -> [Addebito] {
        addebiti.righe.filter { $0.abbonamento == abbonamento }.sorted { $0.data < $1.data }
    }

    func date(di abbonamento: UUID) -> [DataCivile] { addebiti(di: abbonamento).map(\.data) }
}
