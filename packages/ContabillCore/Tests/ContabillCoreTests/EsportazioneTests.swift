import XCTest
@testable import ContabillCore

final class EsportazioneTests: XCTestCase {
    private let libro: Libro = {
        let (dati, quando) = Dati.esempio()
        return Libro(dati, oggi: quando.oggi)
    }()

    private let parole = ParoleFogli(parola: { "\($0)" }, frequenza: { "\($0.ogni) \($0.unita)" })

    func testCSVPerExcelItaliano() throws {
        let csv = String(decoding: libro.foglioAddebiti(Filtro(.questoMese), parole).csv(), as: UTF8.self)
        let righe = csv.components(separatedBy: "\r\n")
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}data;servizio;"))
        XCTAssertEqual(righe[1], "30/12/2026;Fibra di casa;Telefono;;27,90;;;Conto corrente;previsto;")
        XCTAssertEqual(righe.first { $0.contains("Netflix") }, "03/12/2026;Netflix;Intrattenimento;famiglia, streaming;13,99;;;Carta;confermato;")
        XCTAssertEqual(righe.count, 8 + 2)
    }

    func testCSVProteggeISegniSpeciali() {
        let foglio = Foglio(nome: "x", intestazioni: ["a", "b"], righe: [[.testo("uno;due"), .testo("dice \"sì\"")], [.testo("a\nb"), .importo(-4)]])
        XCTAssertEqual(String(decoding: foglio.csv(), as: UTF8.self), "\u{FEFF}a;b\r\n\"uno;due\";\"dice \"\"sì\"\"\"\r\n\"a\nb\";-4,00\r\n")
        XCTAssertEqual(String(decoding: foglio.csv(virgola: false), as: UTF8.self).suffix(8), "\",-4.00\r\n".suffix(8))
    }

    func testExcel() throws {
        let file = Excel.file([libro.foglioAddebiti(Filtro(.sempre), parole), libro.foglioAbbonamenti(parole)])
        XCTAssertEqual(file.prefix(4), Data([0x50, 0x4B, 0x03, 0x04]))
        XCTAssertEqual(Zip.crc32(Data("123456789".utf8)), 0xCBF4_3926)
        // Lo controlla anche uno script con un vero lettore di fogli Excel.
        if let percorso = ProcessInfo.processInfo.environment["CONTABILL_XLSX"] {
            try file.write(to: URL(fileURLWithPath: percorso))
        }
    }

    func testFoglioAbbonamenti() {
        let foglio = libro.foglioAbbonamenti(parole)
        XCTAssertEqual(foglio.righe.count, 11)
        let netflix = foglio.righe.first { $0[0] == .testo("Netflix") }!
        XCTAssertEqual(netflix[3], .importo(Decimal(string: "13.99")!))
        XCTAssertEqual(netflix[7], .data("2027-01-03"))
        XCTAssertEqual(netflix[10], .importo(Decimal(string: "456.66")!))
    }

    func testCopiaDiSicurezza() throws {
        let copia = CopiaDiSicurezza(libro.dati, creata: Date(timeIntervalSince1970: 1_798_000_000))
        let riletta = try CopiaDiSicurezza(file: try copia.file())
        XCTAssertEqual(riletta, copia)
        XCTAssertEqual(try copia.file(), try riletta.file(), "A parità di dati il file è identico")
    }

    func testLeCopieDellaPrimaVersioneSiLeggonoAncora() throws {
        var dati = Dati()
        for (nome, giorni) in [("A", 2), ("B", 7), ("C", 30)] {
            dati.aggiungi(.prova(nome, dal: "2026-06-03") { $0.avviso = .giorni(giorni); $0.preavviso = .giorni(giorni) }, Momento("2026-12-27"))
        }
        // Com'era scritta la versione 1: un numero di giorni, e zero per nessun preavviso.
        var testo = String(decoding: try CopiaDiSicurezza(dati, creata: Date()).file(), as: UTF8.self)
        testo.replace(/\{\s*"quante" : (\d+),\s*"unita" : "giorno"\s*\}/) { $0.1 }
        testo = testo.replacingOccurrences(of: "\"preavviso\" : 2", with: "\"preavviso\" : 0").replacingOccurrences(of: "\"versione\" : 2", with: "\"versione\" : 1")
        XCTAssertTrue(testo.contains("\"avviso\" : 30"))

        let letti = try CopiaDiSicurezza(file: Data(testo.utf8)).dati
        func abbonamento(_ nome: String) -> Abbonamento { letti.abbonamenti.righe.first { $0.servizio == letti.servizio(chiamato: nome)?.id }! }
        XCTAssertEqual(["A", "B", "C"].map { abbonamento($0).avviso }, [.giorni(2), .settimane(1), .giorni(30)])
        XCTAssertEqual(["A", "B", "C"].map { abbonamento($0).preavviso }, [nil, .settimane(1), .giorni(30)])
    }

    func testCopieDaRifiutare() throws {
        XCTAssertThrowsError(try CopiaDiSicurezza(file: Data("ciao".utf8))) { XCTAssertEqual($0 as? CopiaDiSicurezza.Errore, .nonRiconosciuta) }
        XCTAssertThrowsError(try CopiaDiSicurezza(file: Data(#"{"app":"altro","versione":1}"#.utf8)))
        XCTAssertThrowsError(try CopiaDiSicurezza(file: Data(#"{"app":"contabill","versione":99}"#.utf8))) {
            XCTAssertEqual($0 as? CopiaDiSicurezza.Errore, .troppoRecente)
        }
    }

    func testUnFileRovinatoRecuperaIlResto() throws {
        var dati = libro.dati
        let netflix = dati.servizio(chiamato: "Netflix")!
        dati.servizi.togli(netflix.id)
        dati.categorie.togli(CategoriaIniziale.salute.id)
        let recuperati = try CopiaDiSicurezza(file: try CopiaDiSicurezza(dati, creata: Date()).file()).dati
        XCTAssertEqual(recuperati.servizi.quante, 10)
        XCTAssertFalse(recuperati.addebiti.tutte.values.contains { $0.servizio == netflix.id })
        XCTAssertNil(recuperati.servizio(chiamato: "Palestra")?.categoria)
        XCTAssertEqual(recuperati, recuperati.senzaOrfani)
    }
}
