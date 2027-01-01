import XCTest
@testable import ContabillCore

/// I numeri delle schermate approvate, ricostruiti dall'archivio di esempio.
final class LibroTests: XCTestCase {
    private let libro: Libro = {
        let (dati, quando) = Dati.esempio()
        return Libro(dati, oggi: quando.oggi)
    }()

    private func servizio(_ nome: String) -> UUID { libro.dati.servizio(chiamato: nome)!.id }
    private func nomi(_ voci: [VoceAbbonamento]) -> [String] { voci.map(\.servizio.nome) }

    func testRiepilogoDelMese() {
        let dicembre = libro.mese(MeseCivile(anno: 2026, mese: 12)!)
        XCTAssertEqual(dicembre.totale.tutto, Euro(138_81))
        XCTAssertEqual(dicembre.totale.addebitato, Euro(100_92))
        XCTAssertEqual(dicembre.totale.previsto, Euro(37_89))
        XCTAssertEqual(dicembre.totale.daConfermare, Euro(24_95))
        XCTAssertEqual(dicembre.giorni.map(\.giorno), [1, 3, 12, 15, 18, 22, 28, 30])
        XCTAssertEqual(dicembre.giorni.map { $0.voci[0].stato },
                       [.confermato, .confermato, .confermato, .confermato, .daConfermare, .daConfermare, .previsto, .previsto])
    }

    func testRiepilogoDellAnno() {
        let anno = libro.anno(2026)
        XCTAssertEqual(anno.totale.tutto, Euro(1_752_79))
        XCTAssertEqual(anno.mesi.map(\.totale.tutto.centesimi),
                       [155_76, 105_86, 341_86, 127_82, 127_82, 138_81, 99_81, 99_81, 138_81, 138_81, 138_81, 138_81])
        XCTAssertEqual(anno.picco?.servizio, servizio("Assicurazione auto"))
        XCTAssertEqual(anno.picco?.euro, Euro(236_00))
        XCTAssertEqual(anno.picco?.data.mese, 3)
    }

    func testCostoMensile() {
        let elenco = libro.abbonamenti()
        XCTAssertEqual(elenco.costoMensile, Euro(151_65))
        XCTAssertEqual(elenco.costoAnnuo, Euro(1_819_74))
        let assicurazione = elenco.piuAvanti.first { $0.servizio.nome == "Assicurazione auto" }!
        XCTAssertEqual([assicurazione.costoAnnuo, assicurazione.costoMensile], [Euro(236_00), Euro(19_67)])
        XCTAssertEqual(elenco.attivi, 9)
        XCTAssertEqual(nomi(elenco.entro7Giorni), ["Telefono", "Fibra di casa", "Palestra", "Netflix"])
        XCTAssertEqual(nomi(elenco.piuAvanti),
                       ["Audible", "Amazon Prime", "Spotify", "Disney+", "iCloud+", "Canva", "Assicurazione auto"])
        XCTAssertEqual(elenco.piuAvanti[0].stato, .inProva(fino: "2027-01-05"))
        XCTAssertEqual(elenco.piuAvanti[1].termineVicino, TermineDisdetta(entro: "2027-01-08", rinnovo: "2027-01-09"))
        XCTAssertEqual(elenco.piuAvanti[3].stato, .disdetto(fino: "2027-01-15"))
        XCTAssertNil(elenco.piuAvanti[6].termineVicino, "Il 13 marzo è ancora lontano")
    }

    func testUltimiTreMesi() {
        let elenco = libro.elenco(Filtro(.ultimi(3)))
        XCTAssertEqual(elenco.giorni, "2026-10-01"..."2026-12-31")
        XCTAssertEqual(elenco.totale.tutto, Euro(416_43))
        XCTAssertEqual(elenco.totale.previsto, Euro(37_89))
        XCTAssertEqual(elenco.mesi.map(\.mese.mese), [12, 11, 10])
        XCTAssertEqual(elenco.mesi[0].voci.map(\.data.giorno), [30, 28, 22, 18, 15, 12, 3, 1])
        XCTAssertEqual(elenco.mesi[1].totale.tutto, Euro(138_81))
    }

    func testSchedaDiNetflix() {
        let scheda = libro.scheda(servizio("Netflix"))!
        XCTAssertEqual(scheda.speso.tutto, Euro(456_66))
        XCTAssertEqual(scheda.speso.avvenuti, 34)
        XCTAssertEqual(scheda.anni.map(\.anno), [2026, 2025, 2024])
        XCTAssertEqual(scheda.anni.map(\.totale.centesimi), [167_88, 158_88, 129_90])
        XCTAssertEqual(scheda.principale?.prossimo, "2027-01-03")
        XCTAssertEqual(scheda.termine?.entro, "2027-01-02")
        XCTAssertEqual(scheda.dal, "2024-03-03")
        XCTAssertEqual(scheda.prezzi.map(\.dal), ["2024-03-03", "2025-10-03"])
        XCTAssertEqual(scheda.prezzi.last?.variazione, 77)
        XCTAssertEqual(scheda.addebiti.prefix(3).map(\.data), ["2026-12-03", "2026-11-03", "2026-10-03"])
        XCTAssertEqual(Set(scheda.tag.map(\.nome)), ["famiglia", "streaming"])
    }

    func testDaControllare() {
        XCTAssertEqual(libro.daControllare(), [
            .prova(servizio: servizio("Audible"), fino: "2027-01-05", poi: Costo(Euro(9_99)), frequenza: .mensile),
            .conferme(quante: 2, servizi: [servizio("iCloud+"), servizio("Canva")], totale: Euro(24_95)),
        ])
    }

    func testProssimiRinnovi() {
        // Amazon Prime è oltre i primi quattro, ma il termine per disdire è vicino.
        XCTAssertEqual(nomi(libro.prossimiRinnovi(4)), ["Telefono", "Fibra di casa", "Palestra", "Netflix", "Amazon Prime"])
    }

    /// Il criterio della previsione: la somma di ciò che arriverà davvero.
    func testPrevisioneADodiciMesi() {
        let attesa = 12 * (13_99 + 11_99 + 9_99 + 2_99 + 21_96 + 39_00 + 9_99 + 27_90) + 49_90 + 236_00
        XCTAssertEqual(libro.previsione().tutto, Euro(attesa))
        XCTAssertEqual(libro.elenco(Filtro(.prossimi(12))).totale.tutto, Euro(attesa))
        XCTAssertEqual(libro.elenco(Filtro(.prossimi(12))).mesi.first?.mese, MeseCivile(anno: 2026, mese: 12))
    }

    func testIFiltriSiCombinano() {
        var filtro = Filtro(.anno(2026))
        filtro.categorie = [CategoriaIniziale.intrattenimento.id]
        XCTAssertEqual(libro.elenco(filtro).totale.tutto, Euro(12 * 13_99 + 12 * 11_99 + 7 * 10_99))
        let famiglia = libro.dati.tag.righe.first { $0.nome == "famiglia" }!.id
        filtro.tag = [famiglia]
        XCTAssertEqual(libro.elenco(filtro).totale.tutto, Euro(167_88))
        filtro.stati = [.daConfermare]
        XCTAssertEqual(libro.elenco(filtro).mesi, [])
        XCTAssertTrue(filtro.restringe)

        var conto = Filtro(.anno(2026))
        conto.metodi = [libro.metodi.first { $0.nome == "Conto corrente" }!.id]
        XCTAssertEqual(libro.elenco(conto).totale.tutto, Euro(10 * 39_00 + 12 * 27_90 + 236_00))
    }

    func testLeCategorieSommateDannoIlTotale() {
        let totali = libro.categorie.map { categoria in
            var filtro = Filtro(.sempre)
            filtro.categorie = [categoria.id]
            return libro.elenco(filtro).totale.tutto
        }
        XCTAssertEqual(totali.somma, libro.elenco(Filtro(.sempre)).totale.tutto)
    }

    func testRicerca() {
        XCTAssertEqual(libro.cerca("netf").servizi.map(\.nome), ["Netflix"])
        XCTAssertEqual(libro.cerca("netf").addebiti.count, 34)
        XCTAssertEqual(libro.cerca("STREAM").servizi.map(\.nome), ["Disney+", "Netflix", "Spotify"])
        XCTAssertEqual(libro.cerca("STREAM").tag.map(\.nome), ["streaming"])
        XCTAssertEqual(libro.cerca("intratten").servizi.count, 4)
        XCTAssertEqual(Set(libro.cerca("236").addebiti.map(\.euro)), [Euro(236_00)])
        XCTAssertEqual(libro.cerca("27.9").addebiti.first?.euro, Euro(27_90))
        XCTAssertTrue(libro.cerca("  ").vuoto)
    }

    func testCalendario() {
        let gennaio = libro.calendario(MeseCivile(anno: 2027, mese: 1)!)
        XCTAssertEqual(gennaio["2027-01-05"]?.count, 2, "Fine della prova e primo addebito")
        XCTAssertEqual(gennaio["2027-01-08"]?.map(\.tipo), [.termine(rinnovo: "2027-01-09")])
        XCTAssertEqual(gennaio["2027-01-15"]?.map(\.tipo), [.fineAccesso])
        XCTAssertNil(gennaio["2027-01-02"], "Il termine dei mensili non si segna: è sempre il giorno prima")
        XCTAssertEqual(libro.calendario(MeseCivile(anno: 2027, mese: 3)!)["2027-03-13"]?.count, 1)
    }

    func testCartaInScadenza() {
        var dati = libro.dati
        let carta = libro.metodi.first { $0.nome == "Carta" }!
        dati.metodi.cambia(carta.id, il: Date()) { $0.scadenza = MeseCivile(anno: 2027, mese: 1) }
        let controlli = Libro(dati, oggi: libro.oggi).daControllare()
        XCTAssertEqual(controlli.last, .carta(metodo: carta.id, scade: MeseCivile(anno: 2027, mese: 1)!, abbonamenti: 7))
    }

    func testArchivioVuoto() {
        let vuoto = Libro(Dati(), oggi: "2026-12-27")
        XCTAssertEqual(vuoto.mese(MeseCivile(vuoto.oggi)).totale.tutto, .zero)
        XCTAssertEqual(vuoto.anno(2026).mesi.count, 12)
        XCTAssertNil(vuoto.anno(2026).picco)
        XCTAssertTrue(vuoto.abbonamenti().vuoto)
        XCTAssertEqual(vuoto.elenco(Filtro(.sempre)).mesi, [])
        XCTAssertEqual(vuoto.anni, [2026])
        XCTAssertEqual(vuoto.daControllare(), [])
        XCTAssertEqual(vuoto.avvisi(), [])
    }

    func testDieciAnniDiStoricoRestanoVeloci() {
        var dati = Dati()
        for n in 0..<60 { dati.aggiungi(.prova("Servizio \(n)", 9_99, dal: "2016-01-15"), Momento("2026-12-27")) }
        XCTAssertEqual(dati.addebiti.quante, 60 * 132)
        let inizio = Date()
        let libro = Libro(dati, oggi: "2026-12-27")
        _ = (libro.anno(2026), libro.mese(MeseCivile(libro.oggi)), libro.abbonamenti(), libro.elenco(Filtro(.sempre)), libro.avvisi())
        XCTAssertLessThan(Date().timeIntervalSince(inizio), 2)
    }
}

final class ScadenzeTests: XCTestCase {
    private func termine(_ oggi: DataCivile, dal: DataCivile, _ frequenza: Frequenza = .mensile,
                         _ altro: (inout Abbonamento) -> Void = { _ in }) -> TermineDisdetta? {
        var abbonamento = Abbonamento(servizio: UUID(), frequenza: frequenza, inizio: dal)
        altro(&abbonamento)
        return abbonamento.termineDisdetta(oggi: oggi)
    }

    func testSenzaPreavvisoCETempoFinoAlGiornoPrima() {
        XCTAssertEqual(termine("2026-12-27", dal: "2026-01-03"), TermineDisdetta(entro: "2027-01-02", rinnovo: "2027-01-03"))
        XCTAssertEqual(termine("2027-01-02", dal: "2026-01-03")?.entro, "2027-01-02")
        XCTAssertEqual(termine("2027-01-03", dal: "2026-01-03")?.entro, "2027-02-02")
    }

    func testSeIlPreavvisoEPassatoValeIlRinnovoDopo() {
        // Palestra con 30 giorni di preavviso: per gennaio è tardi.
        XCTAssertEqual(termine("2026-12-27", dal: "2026-01-01") { $0.preavviso = .giorni(30) },
                       TermineDisdetta(entro: "2027-01-02", rinnovo: "2027-02-01"))
        XCTAssertEqual(termine("2026-12-27", dal: "2026-03-14", .annuale) { $0.preavviso = .giorni(30) },
                       TermineDisdetta(entro: "2027-02-12", rinnovo: "2027-03-14"))
    }

    func testImpegnoAnnualePagatoOgniMese() {
        XCTAssertEqual(termine("2026-12-27", dal: "2026-05-10") { $0.impegno = 12 },
                       TermineDisdetta(entro: "2027-05-09", rinnovo: "2027-05-10"))
        XCTAssertEqual(termine("2027-05-10", dal: "2026-05-10") { $0.impegno = 12 }?.rinnovo, "2028-05-10")
        // Un vincolo che non si rinnova, una volta finito, non conta più.
        XCTAssertEqual(termine("2028-06-20", dal: "2026-05-10") { $0.impegno = 24; $0.impegnoSiRinnova = false },
                       TermineDisdetta(entro: "2028-07-09", rinnovo: "2028-07-10"))
    }

    func testInProvaSiDisdicePrimaDellaFine() {
        XCTAssertEqual(termine("2026-12-27", dal: "2026-12-05") { $0.fineProva = "2027-01-05"; $0.impegno = 12 },
                       TermineDisdetta(entro: "2027-01-04", rinnovo: "2027-01-05"))
    }

    func testChiHaDisdettoNonHaTermini() {
        XCTAssertNil(termine("2026-12-27", dal: "2026-05-10") { $0.attivoFino = "2027-01-10" })
        XCTAssertNil(termine("2026-12-27", dal: "2026-05-10") { $0.pause = [Pausa(dal: "2026-12-01")] })
    }
}

final class AvvisiTests: XCTestCase {
    private func avvisi(_ oggi: DataCivile, _ moduli: ModuloAbbonamento..., massimo: Int = 60) -> [Avviso] {
        var dati = Dati()
        for modulo in moduli { dati.aggiungi(modulo, Momento(oggi)) }
        return Libro(dati, oggi: oggi).avvisi(massimo: massimo)
    }

    func testMensile() {
        let lista = avvisi("2026-12-27", .prova(dal: "2026-06-03"))
        XCTAssertEqual(lista.count, 12)
        XCTAssertEqual(lista[0].tipo, .rinnovo)
        XCTAssertEqual(lista[0].giorno, "2027-01-01")
        XCTAssertEqual(lista[0].data, "2027-01-03")
    }

    func testAnnualeAvvisaPerDisdire() {
        // Termine e rinnovo a un giorno di distanza: basta un avviso.
        let lista = avvisi("2026-12-27", .prova(dal: "2026-01-09", .annuale))
        XCTAssertEqual(lista.map(\.tipo), [.termine])
        XCTAssertEqual(lista[0].giorno, "2027-01-06")
        XCTAssertEqual(lista[0].rinnovo, "2027-01-09")
    }

    func testConPreavvisoLungoAvvisaDueVolte() {
        let lista = avvisi("2026-12-27", .prova(dal: "2026-03-14", .annuale) { $0.preavviso = .giorni(30) })
        XCTAssertEqual(lista.map(\.tipo), [.termine, .rinnovo])
        XCTAssertEqual(lista.map(\.giorno), ["2027-02-10", "2027-03-12"])
    }

    func testFineProva() {
        let lista = avvisi("2026-12-27", .prova(dal: "2026-12-05") { $0.fineProva = "2027-01-05" })
        XCTAssertEqual(lista[0].tipo, .fineProva)
        XCTAssertEqual(lista[0].giorno, "2027-01-02", "Due giorni prima dell'ultimo giorno utile")
        XCTAssertEqual(lista[1].data, "2027-02-05")
        XCTAssertEqual(lista.filter { $0.rinnovo == "2027-01-05" }.count, 1)
    }

    func testAlMassimoSessantaIPiuVicini() {
        let moduli = (1...10).map { n in ModuloAbbonamento.prova("S\(n)", dal: DataCivile(anno: 2026, mese: 6, giorno: n)!) }
        var dati = Dati()
        for modulo in moduli { dati.aggiungi(modulo, Momento("2026-12-27")) }
        let lista = Libro(dati, oggi: "2026-12-27").avvisi()
        XCTAssertEqual(lista.count, 60)
        XCTAssertEqual(lista, lista.sorted { $0.giorno < $1.giorno })
        XCTAssertEqual(Set(lista.map(\.id)).count, 60)
        XCTAssertLessThan(lista.last!.giorno, "2027-07-15")
    }

    func testSettimaneEMesi() {
        let annuale = ModuloAbbonamento.prova(dal: "2026-03-31", .annuale) { $0.preavviso = .mesi(1); $0.avviso = .settimane(2) }
        let lista = avvisi("2026-12-27", annuale)
        XCTAssertEqual(lista.map(\.data), ["2027-02-28", "2027-03-31"], "Un mese prima del 31 marzo è fine febbraio")
        XCTAssertEqual(lista.map(\.giorno), ["2027-02-14", "2027-03-17"])
        XCTAssertNil(lista[0].minuti, "L'ora è quella delle impostazioni")
        XCTAssertEqual(avvisi("2026-12-27", .prova(dal: "2026-03-31", .annuale) { $0.avviso = .mesi(1) })[0].giorno, "2027-02-28")
    }

    func testOreContateDaQuandoSuccede() {
        // Un rinnovo avviene quando comincia il suo giorno.
        func rinnovo(_ ore: Int) -> Avviso { avvisi("2026-12-27", .prova(dal: "2026-06-10") { $0.avviso = .ore(ore) })[0] }
        XCTAssertEqual([rinnovo(1).giorno, rinnovo(12).giorno, rinnovo(24).giorno, rinnovo(30).giorno], ["2027-01-09", "2027-01-09", "2027-01-09", "2027-01-08"])
        XCTAssertEqual([rinnovo(1).minuti, rinnovo(12).minuti, rinnovo(24).minuti, rinnovo(30).minuti], [23 * 60, 12 * 60, 0, 18 * 60])

        // Un termine scade quando il suo giorno finisce: tre ore prima sono le 21 di quel giorno.
        let termine = avvisi("2026-12-27", .prova(dal: "2026-01-09", .annuale) { $0.avviso = .ore(3) })[0]
        XCTAssertEqual(termine.tipo, .termine)
        XCTAssertEqual([termine.data, termine.giorno], ["2027-01-08", "2027-01-08"])
        XCTAssertEqual(termine.minuti, 21 * 60)
    }

    func testIlGiornoStesso() {
        XCTAssertEqual(avvisi("2026-12-27", .prova(dal: "2026-06-03") { $0.avviso = .giorni(0) })[0].giorno, "2027-01-03")
    }

    func testPrimoAvvisoDellaScheda() {
        var dati = Dati()
        dati.aggiungi(.prova("Altro", dal: "2026-06-28"), Momento("2026-12-27"))
        let quando = Momento("2026-12-27")
        let id = dati.aggiungi(.prova(dal: "2026-06-10"), quando).abbonamento
        XCTAssertEqual(dati.primoAvviso(con: .prova("Nuovo", dal: "2026-12-05") { $0.avviso = .settimane(1) }, quando)?.giorno, "2026-12-29")
        XCTAssertEqual(dati.primoAvviso(con: .prova(dal: "2026-06-10") { $0.avviso = .ore(6) }, modificando: id, quando)?.giorno, "2027-01-09")
        XCTAssertNil(dati.primoAvviso(con: .prova(dal: "2026-06-10") { $0.avviso = nil }, modificando: id, quando))
        XCTAssertEqual(dati.abbonamenti.quante, 2, "I dati veri non cambiano")
    }

    func testSenzaAvvisiOPassati() {
        XCTAssertEqual(avvisi("2026-12-27", .prova(dal: "2026-06-03") { $0.avviso = nil }), [])
        // L'avviso per il 28 dicembre sarebbe stato ieri: si parte da gennaio.
        XCTAssertEqual(avvisi("2026-12-27", .prova(dal: "2026-06-28")).first?.data, "2027-01-28")
    }
}

final class MetodiTests: XCTestCase {
    func testTipoDalNome() {
        let casi: [(String, MetodoPagamento.Tipo)] = [("PayPal", .paypal), ("Conto BancoProva", .conto), ("Addebito SEPA", .conto), ("Apple", .apple),
                                                      ("Visa 1234", .carta), ("Sconto Oro", .carta), ("Contanti", .altro), ("", .carta)]
        for (nome, tipo) in casi { XCTAssertEqual(MetodoPagamento.Tipo(dalNome: nome), tipo, nome) }
    }

    // MARK: Metodi collegati

    private let oggi = Momento("2026-12-31")

    /// Due carte, PayPal che addebita sulla prima, e un abbonamento per ciascuna delle due vie.
    private func archivio() -> (dati: Dati, carta: UUID, nuova: UUID, paypal: UUID, diretto: UUID, tramite: UUID) {
        var dati = Dati()
        let carta = MetodoPagamento(nome: "Carta blu", scadenza: MeseCivile(anno: 2027, mese: 1)), nuova = MetodoPagamento(nome: "Carta verde")
        let paypal = MetodoPagamento(nome: "PayPal", tipo: .paypal, addebitaSu: carta.id)
        for metodo in [carta, nuova, paypal] { dati.salva(metodo: metodo, oggi) }
        let diretto = dati.aggiungi(.prova("Diretto", dal: "2026-12-01") { $0.metodo = carta.id }, oggi).abbonamento
        let tramite = dati.aggiungi(.prova("Tramite", dal: "2026-12-02") { $0.metodo = paypal.id }, oggi).abbonamento
        return (dati, carta.id, nuova.id, paypal.id, diretto, tramite)
    }

    func testLaCartaContaAncheGliAbbonamentiTramitePayPal() {
        let prova = archivio()
        let libro = Libro(prova.dati, oggi: oggi.oggi)
        XCTAssertEqual(libro.metodiCollegati(a: prova.carta).map(\.id), [prova.paypal])
        XCTAssertEqual(libro.abbonamentiAperti(con: prova.carta).map(\.id), [prova.diretto])
        XCTAssertEqual(libro.abbonamentiAddebitati(su: prova.carta).map(\.id), [prova.diretto, prova.tramite])
        XCTAssertEqual(libro.abbonamentiAddebitati(su: prova.paypal).map(\.id), [prova.tramite])
        XCTAssertEqual(libro.daControllare().last, .carta(metodo: prova.carta, scade: MeseCivile(anno: 2027, mese: 1)!, abbonamenti: 2))
    }

    /// Anche se nessuno la usa direttamente, la carta dietro PayPal va segnalata.
    func testLaCartaSiSegnalaAncheConISoliAbbonamentiTramitePayPal() {
        var prova = archivio()
        prova.dati.abbonamenti.cambia(prova.diretto, il: oggi.adesso) { $0.metodo = prova.nuova }
        XCTAssertEqual(Libro(prova.dati, oggi: oggi.oggi).daControllare().last,
                       .carta(metodo: prova.carta, scade: MeseCivile(anno: 2027, mese: 1)!, abbonamenti: 1))
    }

    func testSpostandoTuttoSiRicollegaAnchePayPal() {
        var (dati, carta, nuova, paypal, diretto, tramite) = archivio()
        let pagati = dati.addebiti
        dati.sposta(metodo: carta, su: nuova, oggi)
        XCTAssertEqual(dati.abbonamenti[diretto]?.metodo, nuova)
        XCTAssertEqual(dati.abbonamenti[tramite]?.metodo, paypal, "Si paga sempre con PayPal")
        XCTAssertEqual(dati.metodi[paypal]?.addebitaSu, nuova)
        XCTAssertEqual(dati.addebiti, pagati, "Il passato non cambia")
        XCTAssertEqual(Libro(dati, oggi: oggi.oggi).abbonamentiAddebitati(su: carta).count, 0)

        // Su PayPal passano gli abbonamenti, ma PayPal non può addebitare su sé stesso.
        dati.sposta(metodo: nuova, su: paypal, oggi)
        XCTAssertEqual(dati.abbonamenti[diretto]?.metodo, paypal)
        XCTAssertEqual(dati.metodi[paypal]?.addebitaSu, nuova)
    }

    func testEliminandoLaCartaPayPalPassaAlSostituto() {
        let prova = archivio()
        for (sostituto, atteso) in [(prova.nuova, prova.nuova), (prova.paypal, nil), (nil, nil)] as [(UUID?, UUID?)] {
            var dati = prova.dati
            dati.elimina(metodo: prova.carta, sostituendoCon: sostituto, oggi)
            XCTAssertEqual(dati.metodi[prova.paypal]?.addebitaSu, atteso)
            XCTAssertEqual(dati.abbonamenti[prova.diretto]?.metodo, sostituto)
            XCTAssertEqual(dati.abbonamenti[prova.tramite]?.metodo, prova.paypal)
        }
    }

    func testIlCollegamentoHaUnSoloLivello() {
        var (dati, carta, nuova, paypal, _, _) = archivio()
        // Un metodo che non tiene i soldi non può stare dietro a un altro.
        let apple = MetodoPagamento(nome: "Apple", tipo: .apple, addebitaSu: paypal)
        dati.salva(metodo: apple, oggi)
        XCTAssertNil(dati.metodi[apple.id]?.addebitaSu)
        // Una carta non addebita su un'altra.
        var verde = dati.metodi[nuova]!
        verde.addebitaSu = carta
        dati.salva(metodo: verde, oggi)
        XCTAssertNil(dati.metodi[nuova]?.addebitaSu)
        // Se la carta diventa un'altra cosa, PayPal resta senza collegamento.
        var blu = dati.metodi[carta]!
        blu.tipo = .altro
        dati.salva(metodo: blu, oggi)
        XCTAssertNil(dati.metodi[paypal]?.addebitaSu)
    }

    /// Chi scrive «PayPal» e lascia il tipo di partenza può collegarlo lo stesso.
    func testIlNomeBastaPerCollegare() {
        var (dati, carta, _, _, _, _) = archivio()
        let altro = MetodoPagamento(nome: "PayPal di casa", addebitaSu: carta)
        dati.salva(metodo: altro, oggi)
        XCTAssertEqual(dati.metodi[altro.id]?.addebitaSu, carta)
    }

    func testLaCopiaConservaIlCollegamento() throws {
        let prova = archivio()
        let file = try CopiaDiSicurezza(prova.dati, creata: oggi.adesso).file()
        XCTAssertEqual(try CopiaDiSicurezza(file: file).dati, prova.dati)

        // Una copia di prima non ha il campo: si apre, senza collegamento.
        let vecchia = String(decoding: file, as: UTF8.self).split(separator: "\n").filter { !$0.contains("addebitaSu") }.joined(separator: "\n")
        let riletti = try CopiaDiSicurezza(file: Data(vecchia.utf8)).dati
        XCTAssertEqual(riletti.metodi.quante, 3)
        XCTAssertNil(riletti.metodi[prova.paypal]?.addebitaSu)

        // Un collegamento verso una carta che non c'è si toglie.
        var rotti = prova.dati
        rotti.metodi.togli(prova.carta)
        XCTAssertNil(rotti.senzaOrfani.metodi[prova.paypal]?.addebitaSu)
    }
}
