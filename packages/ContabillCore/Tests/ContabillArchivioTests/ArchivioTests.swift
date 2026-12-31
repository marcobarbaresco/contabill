import XCTest
@testable import ContabillArchivio
@testable import ContabillCore

final class ArchivioTests: XCTestCase {
    private var cartella: URL!

    override func setUpWithError() throws {
        cartella = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: cartella)
    }

    private func percorso(_ nome: String = "contabill.sqlite") -> String { cartella.appendingPathComponent(nome).path }

    func testNuovoEVuoto() throws {
        XCTAssertEqual(try Archivio(percorso: percorso()).leggi(), Dati())
    }

    func testRichiudendoERiaprendoSiRitrovaTutto() throws {
        let (dati, _) = Dati.esempio()
        try Archivio(percorso: percorso()).scrivi(da: Dati(), a: dati)
        let riletti = try Archivio(percorso: percorso()).leggi()
        XCTAssertEqual(riletti, dati)
        XCTAssertEqual(Libro(riletti, oggi: DataCivile(iso: "2026-12-27")!).anno(2026).totale.tutto, Euro(1_752_79))
    }

    /// Ogni operazione dell'app, salvata per differenze, ridà gli stessi dati.
    func testOgniOperazioneSiSalvaPerDifferenze() throws {
        let archivio = try Archivio(percorso: percorso())
        var (dati, quando) = Dati.esempio()
        var salvati = Dati()

        func salva(_ operazione: String) throws {
            try archivio.scrivi(da: salvati, a: dati)
            salvati = dati
            XCTAssertEqual(try archivio.leggi(), dati, operazione)
        }
        func abbonamento(_ nome: String) -> UUID {
            let servizio = dati.servizio(chiamato: nome)!.id
            return dati.abbonamenti.righe.first { $0.servizio == servizio }!.id
        }
        try salva("esempio")

        quando = Momento(adesso: quando.adesso.addingTimeInterval(7 * 86_400), oggi: DataCivile(iso: "2027-01-03")!)
        dati.creaAddebitiMaturati(quando)
        try salva("addebiti maturati")
        dati.conferma(dati.addebiti.righe.map(\.id), quando)
        try salva("conferma")
        dati.eliminaAddebiti(dati.addebiti.righe.prefix(3).map(\.id), quando)
        try salva("eliminazione di addebiti")
        dati.mettiInPausa(abbonamento("Netflix"), dal: quando.oggi, al: nil, quando)
        try salva("pausa")
        dati.riprendi(abbonamento("Netflix"), dal: quando.oggi.aggiungendo(giorni: 40), quando)
        try salva("ripresa")
        dati.cambiaPrezzo(di: abbonamento("Spotify"), a: Costo(Euro(12_99), originale: ImportoEstero(centesimi: 14_00, valuta: "USD")), dal: quando.oggi, quando)
        try salva("prezzo in valuta estera")

        var modulo = dati.modulo(di: abbonamento("iCloud+"), oggi: quando.oggi)!
        modulo.inizio = DataCivile(iso: "2026-12-20")!
        dati.modifica(abbonamento("iCloud+"), con: modulo, .ancheIlPassato, quando)
        try salva("spostamento del giorno")
        modulo.frequenza = .annuale
        dati.modifica(abbonamento("iCloud+"), con: modulo, .daOra, quando)
        try salva("nuovo periodo")

        let tag = dati.tag(chiamato: "regali", quando)!
        dati.aggiungi(tag: tag, agliAddebiti: dati.addebiti.righe.suffix(2).map(\.id), quando)
        try salva("tag sugli addebiti")
        dati.elimina(tag: tag, quando)
        try salva("eliminazione del tag")
        dati.eliminaServizio(dati.servizio(chiamato: "Canva")!.id, quando)
        try salva("eliminazione del servizio")
    }

    func testUnErroreNonLasciaNullaAMeta() throws {
        let archivio = try Archivio(percorso: percorso())
        let (dati, _) = Dati.esempio()
        try archivio.scrivi(da: Dati(), a: dati)

        var rotti = dati
        rotti.categorie.metti(Categoria(nome: "Nuova", tinta: .blu), il: Date())
        rotti.prezzi.metti(Prezzo(abbonamento: UUID(), costo: Costo(Euro(1)), dal: DataCivile(iso: "2026-01-01")!), il: Date())
        XCTAssertThrowsError(try archivio.scrivi(da: dati, a: rotti))
        XCTAssertEqual(try archivio.leggi(), dati, "Nemmeno la categoria valida deve restare")
        // E dopo l'errore si può continuare a scrivere.
        var nuovi = dati
        nuovi.categorie.metti(Categoria(nome: "Nuova", tinta: .blu, aggiornato: Date(timeIntervalSince1970: 0)), il: Date(timeIntervalSince1970: 0))
        try archivio.scrivi(da: dati, a: nuovi)
        XCTAssertEqual(try archivio.leggi(), nuovi)
    }

    func testRipristinoSuUnAppVuota() throws {
        let (dati, _) = Dati.esempio()
        let file = try CopiaDiSicurezza(dati, creata: Date()).file()
        let nuovo = try Archivio(percorso: percorso("altro.sqlite"))
        try nuovo.scrivi(da: Dati(), a: try CopiaDiSicurezza(file: file).dati)
        XCTAssertEqual(try nuovo.leggi(), dati)
    }

    func testRipristinoSopraAltriDati() throws {
        let (vecchi, quando) = Dati.esempio()
        let archivio = try Archivio(percorso: percorso())
        try archivio.scrivi(da: Dati(), a: vecchi)

        // Un altro archivio, con righe sue: di quello vecchio non deve restare nulla.
        var nuovi = Dati.iniziali(il: quando.adesso) { "\($0)" }
        let tag = nuovi.tag(chiamato: "altro", quando)!
        var modulo = ModuloAbbonamento(inizio: quando.oggi.aggiungendo(mesi: -3))
        modulo.nome = "Unico"
        modulo.costo = Costo(Euro(5_00))
        modulo.tag = [tag]
        nuovi.aggiungi(modulo, quando)

        try archivio.scrivi(da: archivio.leggi(), a: CopiaDiSicurezza(file: CopiaDiSicurezza(nuovi, creata: quando.adesso).file()).dati)
        XCTAssertEqual(try archivio.leggi(), nuovi)
    }

    func testCopiaDelFile() throws {
        let archivio = try Archivio(percorso: percorso())
        let (dati, _) = Dati.esempio()
        try archivio.scrivi(da: Dati(), a: dati)
        try archivio.copia(in: percorso("copia.sqlite"))
        XCTAssertEqual(try Archivio(percorso: percorso("copia.sqlite")).leggi(), dati)
    }

    func testUnArchivioPiuRecenteNonSiTocca() throws {
        _ = try Archivio(percorso: percorso())
        let db = try Database(percorso: percorso())
        try db.esegui("PRAGMA user_version = 99")
        XCTAssertThrowsError(try Archivio(percorso: percorso()))
        XCTAssertEqual(try db.versione, 99)
    }

    func testNomiConApostrofiEFaccine() throws {
        let archivio = try Archivio(percorso: percorso())
        var dati = Dati()
        dati.tag.metti(Tag(nome: "l'\"ultimo\"; DROP TABLE tag; 🎬 è"), il: Date(timeIntervalSince1970: 1))
        try archivio.scrivi(da: Dati(), a: dati)
        XCTAssertEqual(try archivio.leggi(), dati)
    }
}
