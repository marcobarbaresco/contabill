#if DEBUG
import Foundation

extension Dati {
    /// Un archivio inventato, per le prove e per le immagini delle schermate.
    ///
    /// Il giorno di riferimento è il 27 dicembre 2026: i numeri sono quelli
    /// delle schermate approvate, quindi servono anche a controllare i totali.
    public static func esempio(nome: (CategoriaIniziale) -> String = { "\($0)".capitalized }) -> (dati: Dati, quando: Momento) {
        func g(_ testo: String) -> DataCivile { DataCivile(iso: testo)! }
        func quando(_ testo: String) -> Momento { Momento(adesso: g(testo).istante(fuso: .gmt), oggi: g(testo)) }

        let inizio = quando("2024-01-01"), oggi = quando("2026-12-27")
        var dati = Dati.iniziali(il: inizio.adesso, nome: nome)

        let carta = MetodoPagamento(nome: "Carta", scadenza: MeseCivile(anno: 2029, mese: 5))
        let conto = MetodoPagamento(nome: "Conto corrente", tipo: .conto)
        let paypal = MetodoPagamento(nome: "PayPal", tipo: .paypal, addebitaSu: carta.id)
        dati.metodi.metti(carta, il: inizio.adesso)
        dati.metodi.metti(conto, il: inizio.adesso)
        dati.metodi.metti(paypal, il: inizio.adesso)
        let famiglia = dati.tag(chiamato: "famiglia", inizio)!
        let streaming = dati.tag(chiamato: "streaming", inizio)!
        let lavoro = dati.tag(chiamato: "lavoro", inizio)!

        @discardableResult
        func nuovo(_ nome: String, _ centesimi: Int, dal: String, _ categoria: CategoriaIniziale,
                   _ frequenza: Frequenza = .mensile, metodo: UUID? = nil, tag: Set<UUID> = [],
                   prova: String? = nil, pagina: String = "") -> UUID {
            var modulo = ModuloAbbonamento(inizio: g(dal))
            modulo.nome = nome
            modulo.costo = Costo(Euro(centesimi))
            modulo.frequenza = frequenza
            modulo.categoria = categoria.id
            modulo.metodo = metodo ?? carta.id
            modulo.tag = tag
            modulo.fineProva = prova.map(g)
            modulo.paginaDisdetta = pagina
            return dati.aggiungi(modulo, oggi).abbonamento
        }

        let netflix = nuovo("Netflix", 12_99, dal: "2024-03-03", .intrattenimento, tag: [famiglia, streaming],
                            pagina: "https://www.netflix.com/cancelplan")
        dati.cambiaPrezzo(di: netflix, a: Costo(Euro(13_99)), dal: g("2025-10-03"), oggi)
        nuovo("Spotify", 11_99, dal: "2025-01-12", .intrattenimento, metodo: paypal.id, tag: [streaming])
        let disney = nuovo("Disney+", 10_99, dal: "2026-06-15", .intrattenimento, tag: [streaming])
        dati.disdici(disney, attivoFino: g("2027-01-15"), oggi)
        nuovo("Audible", 9_99, dal: "2026-12-05", .intrattenimento, prova: "2027-01-05")
        nuovo("iCloud+", 2_99, dal: "2025-01-18", .software)
        nuovo("Canva", 21_96, dal: "2026-04-22", .software, tag: [lavoro])
        nuovo("Amazon Prime", 49_90, dal: "2025-01-09", .software, .annuale)
        let palestra = nuovo("Palestra", 39_00, dal: "2025-09-01", .salute, metodo: conto.id)
        dati.mettiInPausa(palestra, dal: g("2026-07-01"), al: g("2026-09-01"), oggi)
        nuovo("Telefono", 9_99, dal: "2025-01-28", .telefono)
        nuovo("Fibra di casa", 27_90, dal: "2025-01-30", .telefono, metodo: conto.id)
        nuovo("Assicurazione auto", 236_00, dal: "2025-03-14", .assicurazioni, .annuale, metodo: conto.id)

        // Tutto confermato, tranne i due addebiti più recenti di Canva e iCloud+.
        let daLasciare = Set(["2026-12-18", "2026-12-22"].map(g))
        dati.conferma(dati.addebiti.righe.filter { !daLasciare.contains($0.data) }.map(\.id), oggi)
        return (dati, oggi)
    }
}
#endif
