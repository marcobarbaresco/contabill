import XCTest
@testable import ContabillCore

final class VetrinaTests: XCTestCase {
    private let libro: Libro = {
        let (dati, quando) = Dati.esempio()
        return Libro(dati, oggi: quando.oggi)
    }()

    func testDiceLeStesseCifreDellApp() {
        let vetrina = Vetrina(libro), oggi = libro.oggi
        let mese = libro.mese(MeseCivile(oggi)).totale
        XCTAssertEqual(vetrina.spesa(oggi: oggi).totale, mese.tutto)
        XCTAssertEqual(vetrina.spesa(oggi: oggi).previsto, mese.previsto)
        XCTAssertEqual(vetrina.prossimi(4, oggi: oggi).map(\.servizio), libro.prossimiRinnovi(4).prefix(4).map(\.servizio.id))
    }

    func testRestaGiustaSenzaAprireLApp() {
        let vetrina = Vetrina(libro)
        // Dopo un mese il confronto è con un archivio aggiornato quel giorno.
        let dopo = libro.oggi.aggiungendo(mesi: 1)
        var dati = libro.dati
        dati.creaAddebitiMaturati(Momento(adesso: Date(), oggi: dopo))
        let aggiornato = Libro(dati, oggi: dopo)
        XCTAssertEqual(vetrina.spesa(oggi: dopo).totale, aggiornato.mese(MeseCivile(dopo)).totale.tutto)
        XCTAssertEqual(vetrina.prossimi(3, oggi: dopo).map(\.nome), aggiornato.prossimiRinnovi(3).prefix(3).map(\.servizio.nome))
    }

    func testIlTermineAccompagnaIlSuoRinnovo() {
        let voci = Vetrina(libro).prossimi(20, oggi: libro.oggi)
        let annuale = voci.first { $0.nome == "Amazon Prime" }
        XCTAssertEqual(annuale?.entro, annuale?.data.aggiungendo(giorni: -1))
        let prova = voci.first { $0.nome == "Audible" }
        XCTAssertEqual(prova?.entro, prova?.data.aggiungendo(giorni: -1), "La fine della prova conta anche se è mensile")
        XCTAssertNil(voci.first { $0.nome == "Netflix" }?.entro, "Per un mensile il termine non è importante")
    }

    func testSiRilegge() throws {
        let vetrina = Vetrina(libro)
        XCTAssertEqual(try JSONDecoder().decode(Vetrina.self, from: JSONEncoder().encode(vetrina)), vetrina)
    }
}
