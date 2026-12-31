import XCTest
@testable import ContabillCore

final class LettoreTests: XCTestCase {
    private let lettore = Lettore(oggi: "2026-12-27", nomi: ["Netflix casa", "Corso di chitarra"],
                                  metodi: [MetodoPagamento(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!, nome: "Carta blu")])

    private func leggi(_ frase: String) -> SchedaLetta { lettore.leggi(frase) }

    func testLaFraseDelleSchermate() {
        let scheda = leggi("YouTube Premium 13,99 al mese dal 2 gennaio")
        XCTAssertEqual(scheda.nome, "YouTube Premium")
        XCTAssertEqual(scheda.noto?.categoria, .intrattenimento)
        XCTAssertEqual(scheda.importo, 13_99)
        XCTAssertEqual(scheda.frequenza, .mensile)
        XCTAssertEqual(scheda.inizio, "2027-01-02", "A fine dicembre il 2 gennaio è il prossimo")
        XCTAssertEqual(scheda.campi, 5)
    }

    func testLaFraseDelPiano() {
        let scheda = leggi("Netflix 13,99 al mese dal 3 marzo")
        XCTAssertEqual(scheda.nome, "Netflix")
        XCTAssertEqual(scheda.importo, 13_99)
        XCTAssertEqual(scheda.inizio, "2026-03-03", "Il 3 marzo è quello passato")
    }

    func testImporti() {
        let casi: [(String, Int, String?)] = [
            ("Spotify 11,99 €", 11_99, "EUR"), ("Spotify €11.99", 11_99, "EUR"), ("Spotify a 12 euro", 12_00, "EUR"),
            ("Spotify 12 euro e 50", 12_50, "EUR"), ("Assicurazione auto 1.236,50 all'anno", 1_236_50, nil),
            ("Affitto 1.200 euro al mese", 1_200_00, "EUR"), ("ChatGPT $20 al mese", 20_00, "USD"), ("ChatGPT 20 dollari al mese", 20_00, "USD"),
            ("Palestra 39 al mese", 39_00, nil), ("Palestra 39,5 al mese", 39_50, nil), ("Notion 8 £ al mese", 8_00, "GBP"),
        ]
        for (frase, centesimi, valuta) in casi {
            let scheda = leggi(frase)
            XCTAssertEqual(scheda.importo, centesimi, frase)
            XCTAssertEqual(scheda.valuta, valuta, frase)
        }
    }

    /// I numeri che non sono prezzi: nel nome, nella data, nella frequenza.
    func testINumeriCheNonSonoPrezzi() {
        let office = leggi("Microsoft 365 99 euro all'anno dal 5/6/2026")
        XCTAssertEqual(office.nome, "Microsoft 365")
        XCTAssertEqual(office.importo, 99_00)
        XCTAssertEqual(office.frequenza, .annuale)
        XCTAssertEqual(office.inizio, "2026-06-05")

        let ogniTre = leggi("Palestra ogni 3 mesi 105,00 dal 10 ottobre")
        XCTAssertEqual(ogniTre.importo, 105_00)
        XCTAssertEqual(ogniTre.frequenza, .trimestrale)
        XCTAssertEqual(ogniTre.inizio, "2026-10-10")

        XCTAssertEqual(leggi("1Password 35,88 all'anno").importo, 35_88)
        XCTAssertNil(leggi("Netflix dal 3 marzo").importo)
        XCTAssertNil(leggi("Microsoft 365").importo)
    }

    func testFrequenze() {
        let casi: [(String, Frequenza)] = [
            ("x 5 € mensile", .mensile), ("x 5 €/mese", .mensile), ("x 5 € a month", .mensile), ("x 5 € ogni mese", .mensile),
            ("x 5 € all’anno", .annuale), ("x 5 € annuale", .annuale), ("x 5 €/anno", .annuale), ("x 5 € yearly", .annuale),
            ("x 5 € ogni 4 settimane", Frequenza(ogni: 4, .settimana)), ("x 5 € every 2 months", .bimestrale), ("x 5 € ogni due anni", Frequenza(ogni: 2, .anno)),
            ("x 5 € trimestrale", .trimestrale), ("x 5 € semestrale", .semestrale), ("x 5 € bimestrale", .bimestrale),
            ("x 5 € quadrimestrale", Frequenza(ogni: 4, .mese)), ("x 5 € a settimana", .settimanale),
        ]
        for (frase, frequenza) in casi { XCTAssertEqual(leggi(frase).frequenza, frequenza, frase) }
        XCTAssertNil(leggi("Netflix 13,99").frequenza)
    }

    func testDate() {
        let casi: [(String, DataCivile)] = [
            ("x 5 € dal 15/12/2026", "2026-12-15"), ("x 5 € dal 15.12.26", "2026-12-15"), ("x 5 € dal 15/12", "2026-12-15"),
            ("x 5 € dal 1° novembre", "2026-11-01"), ("x 5 € dal 3 mar 2024", "2024-03-03"), ("x 5 € da marzo 2024", "2024-03-01"),
            ("x 5 € da ottobre", "2026-10-01"), ("x 5 € da oggi", "2026-12-27"), ("x 5 € da domani", "2026-12-28"),
            ("x 5 € since March 3, 2024", "2024-03-03"), ("x 5 € from 2025-02-28", "2025-02-28"), ("x 5 € dal 20 gennaio", "2027-01-20"),
            ("x 5 € dall'8 marzo", "2026-03-08"), ("x 5 € a partire dal 10 febbraio 2027", "2027-02-10"),
        ]
        for (frase, data) in casi {
            XCTAssertEqual(leggi(frase).inizio, data, frase)
            XCTAssertEqual(leggi(frase).importo, 5_00, frase)
        }
        XCTAssertNil(leggi("x 13.12 €").inizio, "Senza anno, con il punto è un prezzo")
        XCTAssertEqual(leggi("x 13.12 €").importo, 13_12)
        XCTAssertNil(leggi("x 5 € dal 31 febbraio").inizio)
    }

    func testProvaGratuita() {
        let finoA = leggi("Audible 9,99 al mese in prova fino al 5 gennaio")
        XCTAssertEqual(finoA.nome, "Audible")
        XCTAssertEqual(finoA.importo, 9_99)
        XCTAssertEqual(finoA.fineProva, "2027-01-05")
        XCTAssertEqual(finoA.inizio, "2026-12-27")
        XCTAssertEqual(leggi("MUBI 7 giorni gratis poi 11,99 al mese").fineProva, "2027-01-03")
        XCTAssertEqual(leggi("MUBI 7 giorni gratis poi 11,99 al mese").importo, 11_99)
        XCTAssertEqual(leggi("Canva prova gratuita di 30 giorni, 12 € al mese").fineProva, "2027-01-26")
        XCTAssertEqual(leggi("Strava 30-day free trial then €10.99 monthly").fineProva, "2027-01-26")
        XCTAssertEqual(leggi("Strava free trial until January 10, €10.99 monthly").fineProva, "2027-01-10")
    }

    func testNomi() {
        XCTAssertEqual(leggi("aggiungi corso di yoga 45 euro al mese").nome, "Corso di yoga")
        XCTAssertNil(leggi("aggiungi corso di yoga 45 euro al mese").noto)
        XCTAssertEqual(leggi("corso di chitarra 60 al mese").nome, "Corso di chitarra")
        XCTAssertEqual(leggi("netflix casa 5,99").nome, "Netflix casa")
        XCTAssertEqual(leggi("13,99 al mese per Netflix").nome, "Netflix")
        XCTAssertEqual(leggi("45 euro al mese per il corso di yoga").nome, "Corso di yoga")
        XCTAssertEqual(leggi("ho. mobile 9,99 al mese").nome, "ho. Mobile")
        XCTAssertEqual(leggi("Pago Disney plus 10,99").nome, "Disney+")
        XCTAssertEqual(leggi("Abbonamento a Il Post 8 € al mese").nome, "Il Post")
        XCTAssertNil(leggi("13,99 al mese").nome)
        XCTAssertNil(leggi("").nome)
        XCTAssertEqual(leggi("").campi, 0)
    }

    func testMetodoDiPagamento() {
        let scheda = leggi("Spotify 11,99 al mese con carta blu")
        XCTAssertEqual(scheda.metodo, UUID(uuidString: "00000000-0000-0000-0000-0000000000AA"))
        XCTAssertEqual(scheda.nome, "Spotify")
        XCTAssertNil(leggi("Spotify 11,99 al mese con carta rossa").metodo)
    }

    func testRicevuta() {
        let scheda = lettore.leggiRicevuta([
            "Ricevuta", "Numero ordine 8841203", "Data: 3 dicembre 2026", "Spotify Premium Individual", "Piano mensile",
            "Imponibile 9,83 €", "IVA 22% 2,16 €", "Totale 11,99 €", "Visa •••• 4417",
        ])
        XCTAssertEqual(scheda.nome, "Spotify")
        XCTAssertEqual(scheda.importo, 11_99)
        XCTAssertEqual(scheda.frequenza, .mensile)
        XCTAssertEqual(scheda.inizio, "2026-12-03")

        let inglese = lettore.leggiRicevuta(["Receipt from Notion Labs", "Date paid December 22, 2026", "Amount paid", "$10.00", "Plus plan, monthly"])
        XCTAssertEqual(inglese.nome, "Notion")
        XCTAssertEqual(inglese.importo, 10_00)
        XCTAssertEqual(inglese.valuta, "USD")
        XCTAssertEqual(inglese.inizio, "2026-12-22")
        XCTAssertEqual(lettore.leggiRicevuta([]).campi, 0)
    }

    func testRicomporreLeRigheDellaRicevuta() {
        let pezzi = [
            PezzoDiTesto(testo: "11,99 €", sinistra: 0.7, centro: 0.52, altezza: 0.04), PezzoDiTesto(testo: "Netflix", sinistra: 0.1, centro: 0.1, altezza: 0.06),
            PezzoDiTesto(testo: "Totale", sinistra: 0.1, centro: 0.51, altezza: 0.04), PezzoDiTesto(testo: "2,16 €", sinistra: 0.7, centro: 0.46, altezza: 0.04),
            PezzoDiTesto(testo: "IVA", sinistra: 0.1, centro: 0.455, altezza: 0.04),
        ]
        XCTAssertEqual(pezzi.righe, ["Netflix", "IVA 2,16 €", "Totale 11,99 €"])
        XCTAssertEqual(lettore.leggiRicevuta(pezzi.righe).importo, 11_99)
    }

    func testCompletare() {
        var regole = SchedaLetta()
        regole.importo = 5_00
        var modello = SchedaLetta()
        modello.importo = 9_00
        modello.valuta = "USD"
        modello.nome = "Corso"
        let esito = regole.completata(con: modello)
        XCTAssertEqual(esito.importo, 5_00)
        XCTAssertNil(esito.valuta)
        XCTAssertEqual(esito.nome, "Corso")
    }

    func testCiòCheIlModelloInventaSiScarta() {
        let oggi: DataCivile = "2026-12-27"
        var proposta = SchedaLetta()
        proposta.nome = "Corso di chitarra"
        proposta.importo = 45_00
        proposta.valuta = "EUR"
        proposta.frequenza = .mensile
        proposta.inizio = "2026-12-03"

        let testo = "da dicembre, il giorno 3, pago 45 euro al mese per la chitarra"
        XCTAssertEqual(proposta.verificata(su: testo, oggi: oggi), proposta, "C’è tutto: non si toglie nulla")

        let senzaNome = proposta.verificata(su: "il giorno 3 pago 45 euro per il corsivo", oggi: oggi)
        XCTAssertNil(senzaNome.nome)
        XCTAssertEqual(senzaNome.importo, 45_00)

        let senzaPrezzo = proposta.verificata(su: "chitarra dal 3", oggi: oggi)
        XCTAssertNil(senzaPrezzo.importo)
        XCTAssertNil(senzaPrezzo.valuta, "Una valuta senza prezzo non serve")

        XCTAssertNil(proposta.verificata(su: "chitarra 45 euro", oggi: oggi).inizio)
        proposta.inizio = "2026-12-27"
        XCTAssertEqual(proposta.verificata(su: "chitarra 45 euro da oggi", oggi: oggi).inizio, oggi)
        proposta.inizio = "1926-12-27"
        XCTAssertNil(proposta.verificata(su: "chitarra 45 euro dal 27", oggi: oggi).inizio, "Una data impossibile")

        proposta.inizio = nil
        proposta.fineProva = "2027-01-15"
        XCTAssertNil(proposta.verificata(su: "chitarra 45 euro fino al 15 gennaio", oggi: oggi).fineProva, "Nessuna prova nel testo")
        XCTAssertEqual(proposta.verificata(su: "chitarra 45 euro, gratis fino al 15 gennaio", oggi: oggi).fineProva, "2027-01-15")

        proposta.importo = 1_234_50
        XCTAssertEqual(proposta.verificata(su: "chitarra 1.234,50", oggi: oggi).importo, 1_234_50)
    }

    func testCatalogo() {
        XCTAssertEqual(ServiziNoti.chiamato("disney PLUS")?.nome, "Disney+")
        XCTAssertEqual(ServiziNoti.suggeriti(per: "net").first?.nome, "Netflix")
        XCTAssertEqual(Set(ServiziNoti.tutti.map(\.nome)).count, ServiziNoti.tutti.count, "Nomi doppi")
        let alias = ServiziNoti.tutti.flatMap(\.alias)
        let doppi = Dictionary(grouping: alias, by: { $0 }).filter { $1.count > 1 }.keys
        XCTAssertEqual(doppi.sorted(), [], "Alias doppi")
        XCTAssertEqual(alias.filter { $0 != $0.normalizzata }, [], "Gli alias vanno scritti già normalizzati")
        for noto in ServiziNoti.tutti {
            guard let pagina = noto.paginaDisdetta else { continue }
            XCTAssertEqual(URL(string: pagina)?.scheme, "https", noto.nome)
        }
        XCTAssertEqual(ServiziNoti.ricercaDisdetta("Il Post")?.absoluteString, "https://www.google.com/search?q=come%20disdire%20Il%20Post")
    }
}
