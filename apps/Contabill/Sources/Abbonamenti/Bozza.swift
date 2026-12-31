import ContabillCore
import Foundation

/// Ciò che si sta scrivendo nella scheda. I prezzi restano testo finché non si salva.
nonisolated struct Bozza: Equatable {
    var modulo: ModuloAbbonamento
    /// Nella valuta scelta.
    var prezzo = ""
    var valuta = "EUR"
    /// Quanto viene addebitato in euro, se la valuta è un'altra.
    var inEuro = ""

    init(oggi: DataCivile) {
        modulo = ModuloAbbonamento(inizio: oggi)
        modulo.categoria = CategoriaIniziale.altro.id
    }

    init(_ modulo: ModuloAbbonamento) {
        self.modulo = modulo
        guard let costo = modulo.costo else { return }
        if let originale = costo.originale {
            prezzo = Self.scritto(originale.centesimi)
            valuta = originale.valuta
            inEuro = Self.scritto(costo.euro.centesimi)
        } else {
            prezzo = Self.scritto(costo.euro.centesimi)
        }
    }

    /// Senza simbolo e senza punti delle migliaia, pronto da modificare.
    static func scritto(_ centesimi: Int) -> String {
        Euro(centesimi).decimale.formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }

    static func costo(prezzo: String, valuta: String, inEuro: String) -> Costo? {
        guard let cifra = Euro(scritto: prezzo) else { return nil }
        if valuta == "EUR" { return Costo(cifra) }
        guard let euro = Euro(scritto: inEuro) else { return nil }
        return Costo(euro, originale: ImportoEstero(centesimi: cifra.centesimi, valuta: valuta))
    }

    /// Il modulo con il costo letto dai campi.
    var completa: ModuloAbbonamento {
        var esito = modulo
        esito.costo = Self.costo(prezzo: prezzo, valuta: valuta, inEuro: inEuro)
        return esito
    }

    /// Le valute proposte. Tutte le altre sono rare negli abbonamenti.
    static let valute = ["EUR", "USD", "GBP", "CHF"]
}
