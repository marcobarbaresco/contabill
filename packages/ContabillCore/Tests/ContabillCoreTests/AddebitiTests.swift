import XCTest
@testable import ContabillCore

final class AddebitiTests: XCTestCase {
    func testGliAddebitiPassatiNasconoPresunti() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), Momento("2026-12-31")).abbonamento
        XCTAssertEqual(dati.date(di: id), ["2026-10-15", "2026-11-15", "2026-12-15"])
        XCTAssertTrue(dati.addebiti(di: id).allSatisfy { $0.stato == .presunto && $0.costo.euro == Euro(10_00) })
    }

    func testRiaprireDieciVolteNonCreaDoppioni() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), Momento("2026-12-31")).abbonamento
        let prima = dati
        for _ in 0..<10 { XCTAssertEqual(dati.creaAddebitiMaturati(Momento("2026-12-31")), 0) }
        XCTAssertEqual(dati, prima)
        XCTAssertEqual(dati.creaAddebitiMaturati(Momento("2027-02-20")), 2)
        XCTAssertEqual(dati.date(di: id).count, 5)
    }

    func testDueDispositiviCreanoLoStessoAddebito() {
        var uno = Dati()
        let id = uno.aggiungi(.prova(dal: "2026-12-01"), Momento("2026-12-31")).abbonamento
        var due = uno
        uno.creaAddebitiMaturati(Momento("2027-01-01"))
        due.creaAddebitiMaturati(Momento("2027-01-05"))
        XCTAssertEqual(uno.addebiti(di: id).map(\.id), due.addebiti(di: id).map(\.id))
    }

    func testUnAddebitoEliminatoNonTorna() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), Momento("2026-12-31")).abbonamento
        dati.eliminaAddebiti([dati.addebiti(di: id)[1].id], Momento("2026-12-31"))
        dati.creaAddebitiMaturati(Momento("2027-01-20"))
        XCTAssertEqual(dati.date(di: id), ["2026-10-15", "2026-12-15", "2027-01-15"])
    }

    func testChiCorreggeConferma() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-12-15"), Momento("2026-12-31")).abbonamento
        dati.correggi(dati.addebiti(di: id)[0].id, Momento("2026-12-31")) {
            $0.data = "2026-12-17"
            $0.costo = Costo(Euro(11_50))
        }
        dati.creaAddebitiMaturati(Momento("2026-12-31"))
        XCTAssertEqual(dati.date(di: id), ["2026-12-17"])
        XCTAssertEqual(dati.addebiti(di: id)[0].stato, .confermato)
        XCTAssertEqual(Libro(dati, oggi: "2026-12-31").mese(MeseCivile(anno: 2026, mese: 12)!).totale.confermato, Euro(11_50))
    }

    func testRimborso() {
        var dati = Dati()
        let (servizio, _) = dati.aggiungi(.prova(dal: "2026-12-15"), Momento("2026-12-31"))
        dati.aggiungiAddebito(a: servizio, data: "2026-12-20", costo: Costo(Euro(-4_00)), Momento("2026-12-31"))
        let scheda = Libro(dati, oggi: "2026-12-31").scheda(servizio)!
        XCTAssertEqual(scheda.speso.addebitato, Euro(6_00))
        XCTAssertEqual(scheda.speso.avvenuti, 2)
    }

    func testValutaEsteraContaLEuro() {
        var dati = Dati()
        let modulo = ModuloAbbonamento.prova(dal: "2026-12-15") {
            $0.costo = Costo(Euro(18_40), originale: ImportoEstero(centesimi: 20_00, valuta: "USD"))
        }
        let (servizio, _) = dati.aggiungi(modulo, Momento("2026-12-31"))
        let scheda = Libro(dati, oggi: "2026-12-31").scheda(servizio)!
        XCTAssertEqual(scheda.speso.tutto, Euro(18_40))
        XCTAssertEqual(scheda.addebiti[0].costo.originale?.valuta, "USD")
    }

    // MARK: Prezzo

    func testCambioPrezzoDaOra() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), oggi).abbonamento
        var modulo = dati.modulo(di: id, oggi: oggi.oggi)!
        modulo.costo = Costo(Euro(12_00))
        XCTAssertTrue(dati.serveLaPortata(per: id, modulo, oggi: oggi.oggi))
        XCTAssertEqual(dati.modifica(id, con: modulo, .daOra, oggi), id)
        dati.creaAddebitiMaturati(Momento("2027-01-31"))
        XCTAssertEqual(dati.addebiti(di: id).map(\.costo.euro.centesimi), [10_00, 10_00, 10_00, 12_00])
        XCTAssertEqual(dati.listino(di: id).map(\.dal), ["2026-10-15", "2027-01-15"])
    }

    func testPrezzoSbagliatoSiCorreggeAncheNelPassato() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), oggi).abbonamento
        dati.conferma([dati.addebiti(di: id)[0].id], oggi)
        var modulo = dati.modulo(di: id, oggi: oggi.oggi)!
        modulo.costo = Costo(Euro(12_00))
        dati.modifica(id, con: modulo, .ancheIlPassato, oggi)
        // Il primo era già confermato: non si tocca.
        XCTAssertEqual(dati.addebiti(di: id).map(\.costo.euro.centesimi), [10_00, 12_00, 12_00])
        XCTAssertEqual(dati.listino(di: id).count, 1)
    }

    func testStoricoPrezziConVariazione() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let (servizio, id) = dati.aggiungi(.prova("Netflix", 12_99, dal: "2024-03-03"), oggi)
        dati.cambiaPrezzo(di: id, a: Costo(Euro(13_99)), dal: "2025-10-03", oggi)
        XCTAssertEqual(Libro(dati, oggi: oggi.oggi).scheda(servizio)!.prezzi.map(\.variazione), [nil, 77])
        XCTAssertEqual(dati.addebiti(di: id).filter { $0.costo.euro == Euro(12_99) }.count, 19)
        dati.eliminaPrezzo(dati.listino(di: id)[1].id, oggi)
        XCTAssertTrue(dati.addebiti(di: id).allSatisfy { $0.costo.euro == Euro(12_99) })
        dati.eliminaPrezzo(dati.listino(di: id)[0].id, oggi)
        XCTAssertEqual(dati.listino(di: id).count, 1, "L'ultimo prezzo non si può togliere")
    }

    // MARK: Date

    func testSpostareIlGiornoNonRaddoppiaIMesiConfermati() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let id = dati.aggiungi(.prova(dal: "2026-09-03"), oggi).abbonamento
        dati.conferma(dati.addebiti(di: id).prefix(2).map(\.id), oggi)
        var modulo = dati.modulo(di: id, oggi: oggi.oggi)!
        modulo.inizio = "2026-09-08"
        dati.modifica(id, con: modulo, .ancheIlPassato, oggi)
        XCTAssertEqual(dati.date(di: id), ["2026-09-03", "2026-10-03", "2026-11-08", "2026-12-08"])
        XCTAssertEqual(dati.listino(di: id).map(\.dal), ["2026-09-08"])
    }

    func testAnticipareLInizioAggiungeIMesiMancanti() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let id = dati.aggiungi(.prova(dal: "2026-11-03"), oggi).abbonamento
        var modulo = dati.modulo(di: id, oggi: oggi.oggi)!
        modulo.inizio = "2026-09-03"
        dati.modifica(id, con: modulo, .ancheIlPassato, oggi)
        XCTAssertEqual(dati.date(di: id), ["2026-09-03", "2026-10-03", "2026-11-03", "2026-12-03"])
    }

    func testDaMensileAdAnnualeSiApreUnNuovoPeriodo() {
        var dati = Dati()
        let oggi = Momento("2026-12-31")
        let (servizio, id) = dati.aggiungi(.prova("Servizio", 10_00, dal: "2026-10-15"), oggi)
        var modulo = dati.modulo(di: id, oggi: oggi.oggi)!
        modulo.frequenza = .annuale
        modulo.costo = Costo(Euro(100_00))
        let nuovo = dati.modifica(id, con: modulo, .daOra, oggi)
        XCTAssertNotEqual(nuovo, id)
        dati.creaAddebitiMaturati(Momento("2027-06-30"))
        XCTAssertEqual(dati.date(di: id), ["2026-10-15", "2026-11-15", "2026-12-15"])
        XCTAssertEqual(dati.date(di: nuovo), ["2027-01-15"])
        let scheda = Libro(dati, oggi: "2027-06-30").scheda(servizio)!
        XCTAssertEqual(scheda.speso.tutto, Euro(130_00))
        XCTAssertEqual(scheda.principale?.id, nuovo)
        XCTAssertEqual(scheda.altri.map(\.id), [id])
    }

    func testModificareSoloIlNomeNonChiedeLaPortata() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-10-15"), Momento("2026-12-31")).abbonamento
        var modulo = dati.modulo(di: id, oggi: "2026-12-31")!
        modulo.nome = "Altro nome"
        XCTAssertFalse(dati.serveLaPortata(per: id, modulo, oggi: "2026-12-31"))
    }

    // MARK: Prova, pausa, disdetta

    func testConLaProvaSiPagaDallaFine() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-12-05") { $0.fineProva = "2027-01-05" }, Momento("2026-12-31")).abbonamento
        XCTAssertEqual(dati.date(di: id), [])
        XCTAssertEqual(dati.abbonamenti[id]!.stato(oggi: "2026-12-31"), .inProva(fino: "2027-01-05"))
        dati.creaAddebitiMaturati(Momento("2027-02-10"))
        XCTAssertEqual(dati.date(di: id), ["2027-01-05", "2027-02-05"])
        XCTAssertEqual(dati.abbonamenti[id]!.stato(oggi: "2027-01-05"), .attivo)
    }

    func testPausaERipresa() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-01-01"), Momento("2026-06-20")).abbonamento
        dati.mettiInPausa(id, dal: "2026-07-01", al: nil, Momento("2026-06-20"))
        dati.creaAddebitiMaturati(Momento("2026-08-20"))
        XCTAssertEqual(dati.date(di: id).last, "2026-06-01")
        XCTAssertEqual(dati.abbonamenti[id]!.stato(oggi: "2026-08-20"), .inPausa(fino: nil))
        XCTAssertNil(dati.abbonamenti[id]!.prossimaScadenza(dopo: "2026-08-20"))

        dati.riprendi(id, dal: "2026-09-01", Momento("2026-08-20"))
        XCTAssertEqual(dati.abbonamenti[id]!.prossimaScadenza(dopo: "2026-08-20"), "2026-09-01")
        dati.creaAddebitiMaturati(Momento("2026-10-02"))
        XCTAssertEqual(dati.date(di: id).suffix(3), ["2026-06-01", "2026-09-01", "2026-10-01"])
    }

    func testAnnullareUnaPausaInProgramma() {
        var dati = Dati()
        let id = dati.aggiungi(.prova(dal: "2026-01-01"), Momento("2026-06-20")).abbonamento
        dati.mettiInPausa(id, dal: "2026-07-01", al: "2026-09-01", Momento("2026-06-20"))
        dati.riprendi(id, dal: "2026-06-20", Momento("2026-06-20"))
        XCTAssertEqual(dati.abbonamenti[id]!.pause, [])
    }

    func testDopoLaDisdettaNonSiPagaPiu() {
        var dati = Dati()
        let oggi = Momento("2026-12-27")
        let id = dati.aggiungi(.prova(dal: "2026-06-15"), oggi).abbonamento
        let fine = dati.fineSeDisdici(id, oggi: oggi.oggi)
        XCTAssertEqual(fine, "2027-01-15")
        dati.disdici(id, attivoFino: fine, oggi)
        XCTAssertEqual(dati.abbonamenti[id]!.stato(oggi: "2027-01-15"), .disdetto(fino: "2027-01-15"))
        XCTAssertEqual(dati.abbonamenti[id]!.stato(oggi: "2027-01-16"), .terminato(il: "2027-01-15"))
        dati.creaAddebitiMaturati(Momento("2027-03-01"))
        XCTAssertEqual(dati.date(di: id).last, "2026-12-15")

        dati.annullaDisdetta(id, Momento("2027-01-10"))
        dati.creaAddebitiMaturati(Momento("2027-02-01"))
        XCTAssertEqual(dati.date(di: id).last, "2027-01-15")
    }

    func testAbbonarsiDiNuovoSommaSulloStessoServizio() {
        var dati = Dati()
        let (servizio, primo) = dati.aggiungi(.prova("NOW", 10_00, dal: "2026-01-10"), Momento("2026-03-20"))
        dati.disdici(primo, attivoFino: "2026-04-10", Momento("2026-03-20"))
        let (stesso, _) = dati.aggiungi(.prova("now ", 15_00, dal: "2026-09-10"), Momento("2026-10-20"))
        XCTAssertEqual(servizio, stesso)
        XCTAssertEqual(Libro(dati, oggi: "2026-10-20").scheda(servizio)!.speso.tutto, Euro(60_00))
        XCTAssertEqual(dati.servizi.quante, 1)
    }

    func testAbbonarsiDiNuovoNonCancellaLeNote() {
        var dati = Dati()
        let (servizio, _) = dati.aggiungi(.prova("NOW", dal: "2026-01-10") {
            $0.note = "Codice cliente nella mail"
            $0.paginaDisdetta = "https://example.com/disdici"
        }, Momento("2026-03-20"))
        dati.aggiungi(.prova("now", dal: "2026-09-10"), Momento("2026-10-20"))
        XCTAssertEqual(dati.servizi[servizio]?.nome, "NOW")
        XCTAssertEqual(dati.servizi[servizio]?.note, "Codice cliente nella mail")
        XCTAssertEqual(dati.servizi[servizio]?.paginaDisdetta, "https://example.com/disdici")
    }

    func testEliminareUnServizioToglieTutto() {
        var dati = Dati()
        let (servizio, _) = dati.aggiungi(.prova(dal: "2026-01-10"), Momento("2026-03-20"))
        dati.eliminaServizio(servizio, Momento("2026-03-20"))
        XCTAssertTrue(dati.senzaServizi)
        XCTAssertTrue(dati.addebiti.vuota && dati.abbonamenti.vuota && dati.prezzi.vuota)
        XCTAssertEqual(dati.creaAddebitiMaturati(Momento("2027-03-20")), 0)
        XCTAssertEqual(dati.addebiti.tutte.count, 3, "Le righe eliminate restano, per la sincronizzazione")
    }

    // MARK: Organizzazione

    func testEliminareCategoriaTagEMetodo() {
        let oggi = Momento("2026-12-31")
        var dati = Dati.iniziali(il: oggi.adesso) { "\($0)" }
        let tag = dati.tag(chiamato: "lavoro", oggi)!
        XCTAssertEqual(dati.tag(chiamato: " LAVORO ", oggi), tag)
        XCTAssertNil(dati.tag(chiamato: "  ", oggi))
        let carta = MetodoPagamento(nome: "Vecchia carta")
        dati.metodi.metti(carta, il: oggi.adesso)
        let (servizio, id) = dati.aggiungi(.prova(dal: "2026-12-01") {
            $0.categoria = CategoriaIniziale.casa.id
            $0.tag = [tag]
            $0.metodo = carta.id
        }, oggi)

        dati.elimina(categoria: CategoriaIniziale.casa.id, spostandoIn: CategoriaIniziale.altro.id, oggi)
        dati.elimina(tag: tag, oggi)
        dati.elimina(metodo: carta.id, sostituendoCon: nil, oggi)
        XCTAssertEqual(dati.servizi[servizio]?.categoria, CategoriaIniziale.altro.id)
        XCTAssertEqual(dati.servizi[servizio]?.tag, [])
        XCTAssertNil(dati.abbonamenti[id]?.metodo)
        let libro = Libro(dati, oggi: oggi.oggi)
        XCTAssertEqual(libro.nomeMetodo(dati.addebiti(di: id)[0].metodo), "Vecchia carta")
        XCTAssertEqual(libro.metodi, [])
    }
}
