import XCTest
@testable import ContabillCore

final class DateTests: XCTestCase {
    func testAndataERitornoSuDueSecoli() {
        var precedente = DataCivile(giorniDal1970: -40_001)
        for n in -40_000...40_000 {
            let data = DataCivile(giorniDal1970: n)
            XCTAssertEqual(data.giorniDal1970, n)
            XCTAssertLessThan(precedente, data)
            precedente = data
        }
    }

    func testGiorniNoti() {
        XCTAssertEqual(DataCivile(giorniDal1970: 0), "1970-01-01")
        XCTAssertEqual(("2026-12-31" as DataCivile).giornoSettimana, 4)  // giovedì
        XCTAssertEqual(("2027-01-03" as DataCivile).giornoSettimana, 7)  // domenica
        XCTAssertEqual(("2027-03-01" as DataCivile).giorni(da: "2026-03-01"), 365)
        XCTAssertEqual(("2028-03-01" as DataCivile).giorni(da: "2027-03-01"), 366)
    }

    func testDateInesistenti() {
        XCTAssertNil(DataCivile(anno: 2027, mese: 2, giorno: 29))
        XCTAssertNotNil(DataCivile(anno: 2028, mese: 2, giorno: 29))
        XCTAssertNil(DataCivile(anno: 2100, mese: 2, giorno: 29))
        XCTAssertNil(DataCivile(anno: 2027, mese: 13, giorno: 1))
        XCTAssertNil(DataCivile(iso: "2027-1-1"))
        XCTAssertNil(DataCivile(iso: "31/12/2026"))
    }

    func testMesi() {
        XCTAssertEqual(MeseCivile(anno: 2026, mese: 12)!.aggiungendo(1), MeseCivile(anno: 2027, mese: 1))
        XCTAssertEqual(MeseCivile(anno: 2027, mese: 1)!.aggiungendo(-13), MeseCivile(anno: 2025, mese: 12))
        XCTAssertEqual(MeseCivile(anno: 2028, mese: 2)!.ultimo, "2028-02-29")
        XCTAssertEqual(MeseCivile(anno: 2027, mese: 3)!.mesi(da: MeseCivile(anno: 2026, mese: 12)!), 3)
    }

    func testIlGiornoDipendeSoloDalFuso() {
        // Le 23:30 UTC del 31 dicembre a Roma sono già il primo gennaio.
        let istante = Date(timeIntervalSince1970: 1_798_759_800)
        XCTAssertEqual(DataCivile(istante, fuso: .gmt), "2026-12-31")
        XCTAssertEqual(DataCivile(istante, fuso: TimeZone(identifier: "Europe/Rome")!), "2027-01-01")
        let andataRitorno = ("2027-03-28" as DataCivile).istante(fuso: TimeZone(identifier: "Europe/Rome")!)
        XCTAssertEqual(DataCivile(andataRitorno, fuso: TimeZone(identifier: "Europe/Rome")!), "2027-03-28")
    }
}

final class FrequenzaTests: XCTestCase {
    func testIl31TornaAl31() {
        let date = Frequenza.mensile.date(da: "2027-01-31", in: "2027-01-01"..."2027-06-30")
        XCTAssertEqual(date, ["2027-01-31", "2027-02-28", "2027-03-31", "2027-04-30", "2027-05-31", "2027-06-30"])
    }

    func testIl29FebbraioTornaNegliAnniBisestili() {
        let date = Frequenza.annuale.date(da: "2028-02-29", in: "2028-01-01"..."2032-12-31")
        XCTAssertEqual(date, ["2028-02-29", "2029-02-28", "2030-02-28", "2031-02-28", "2032-02-29"])
    }

    func testPrimaDellInizioNonCiSonoDate() {
        XCTAssertEqual(Frequenza.mensile.date(da: "2027-05-10", in: "2027-01-01"..."2027-06-30"), ["2027-05-10", "2027-06-10"])
        XCTAssertEqual(Frequenza.mensile.date(da: "2027-05-10", in: "2027-01-01"..."2027-04-30"), [])
    }

    /// La scorciatoia per arrivare all'intervallo dà lo stesso risultato di
    /// contare tutte le date una per una.
    func testIntervalliLontani() {
        let frequenze = [Frequenza(ogni: 1, .giorno), Frequenza(ogni: 10, .giorno), .settimanale, Frequenza(ogni: 4, .settimana),
                         .mensile, .bimestrale, Frequenza(ogni: 5, .mese), .annuale, Frequenza(ogni: 2, .anno)]
        for frequenza in frequenze {
            for inizio: DataCivile in ["2020-01-31", "2020-02-29", "2021-07-15"] {
                for giorno: DataCivile in ["2025-02-28", "2025-03-01", "2027-12-31"] {
                    let intervallo = giorno...giorno.aggiungendo(giorni: 800)
                    let contate = (0...4_000).map { frequenza.data(numero: $0, da: inizio) }.filter(intervallo.contains)
                    XCTAssertEqual(frequenza.date(da: inizio, in: intervallo), contate, "\(frequenza) da \(inizio)")
                }
            }
        }
    }

    func testVolteAllAnno() {
        XCTAssertEqual(Frequenza.mensile.volteAllAnno, 12)
        XCTAssertEqual(Frequenza.trimestrale.volteAllAnno, 4)
        XCTAssertEqual(Frequenza.annuale.volteAllAnno, 1)
        XCTAssertEqual(Frequenza(ogni: 2, .anno).volteAllAnno, 0.5)
        XCTAssertEqual(Frequenza.settimanale.volteAllAnno, Decimal(string: "52.1775"))
    }
}

final class ImportiTests: XCTestCase {
    func testSommeEsatte() {
        XCTAssertEqual((0..<1_000).map { _ in Euro(10) }.somma, Euro(100_00))
        XCTAssertEqual(Decimal(string: "15164.5")!.arrotondato, 15_165)
        XCTAssertEqual(Decimal(string: "-15164.5")!.arrotondato, -15_165)
    }

    func testImportiScrittiAMano() {
        let casi: [(String, Int?)] = [
            ("13,99", 13_99), ("13.99", 13_99), ("13,9", 13_90), ("13", 13_00), ("13,", 13_00), (",5", 50), (" 1 299,50 € ", 1_299_50),
            ("1.299", 1_299_00), ("1.299,00", 1_299_00), ("1,299.00", 1_299_00), ("-4,50", -4_50), ("0", 0),
            ("", nil), ("abc", nil), ("1,2345", nil), ("12,x", nil), ("99999999999999999999", nil),
        ]
        for (testo, centesimi) in casi { XCTAssertEqual(Euro(scritto: testo)?.centesimi, centesimi, testo) }
    }
}

final class VersioneAppTests: XCTestCase {
    func testMostraVersioneEBuild() {
        let versione = VersioneApp(info: ["CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "7"])
        XCTAssertEqual(versione.etichetta, "Versione 0.1.0 (7)")
        XCTAssertEqual(VersioneApp(info: [:]).etichetta, "Versione ? (?)")
    }
}
