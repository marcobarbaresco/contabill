#if DEBUG
import ContabillCore
import Foundation
import UIKit

/// L'app con dati inventati, aperta su una schermata precisa: serve allo script
/// che fotografa le schermate nel simulatore. Nella versione installata non c'è.
enum Esempio {
    private static let argomenti = ProcessInfo.processInfo.arguments
    static let attivo = argomenti.contains("-esempio")

    static let schermata: String = {
        guard let posto = argomenti.firstIndex(of: "-schermata"), posto + 1 < argomenti.count else { return "" }
        return argomenti[posto + 1]
    }()

    private static let archivio = Dati.esempio(nome: \.nome)
    static let quando = archivio.quando
    static var dati: Dati { schermata == "vuota" ? Dati() : archivio.dati }

    /// Le schermate lunghe si fotografano anche dal fondo.
    static let dalFondo = schermata.hasSuffix("-fondo")

    static func apri(in navigazione: Navigazione, _ modello: Modello) {
        guard attivo else { return }
        for simbolo in Simbolo.tutti where UIImage(systemName: simbolo) == nil { print("SIMBOLO MANCANTE \(simbolo)") }

        let dati = modello.libro.dati
        func servizio(_ nome: String) -> UUID { dati.servizio(chiamato: nome)?.id ?? UUID() }
        func abbonamento(_ nome: String) -> UUID { modello.libro.abbonamenti(di: servizio(nome)).first?.id ?? UUID() }

        switch schermata {
        case "abbonamenti", "abbonamenti-fondo": navigazione.sezione = .abbonamenti
        case "addebiti": navigazione.sezione = .addebiti
        case "cerca": navigazione.sezione = .cerca
        case "servizio", "servizio-fondo": navigazione.mostra(servizio: servizio("Netflix"))
        case "nuovo": navigazione.pannello = .nuovo(frase: "")
        case "nuovo-frase": navigazione.pannello = .nuovo(frase: "YouTube Premium 13,99 al mese dal 2 gennaio")
        case "modifica": navigazione.pannello = .modifica(abbonamento("Netflix"))
        case "disdetta": navigazione.pannello = .disdetta(abbonamento("Amazon Prime"))
        case "pausa": navigazione.pannello = .pausa(abbonamento("Palestra"))
        case "addebito": navigazione.pannello = modello.libro.daConfermare.last.map { .addebito($0.id) }
        case "da-confermare": navigazione.apri(.daConfermare)
        case "calendario": navigazione.apri(.calendario)
        case "impostazioni": navigazione.apri(.impostazioni)
        case "categorie": navigazione.apri(.categorie)
        case "metodi": navigazione.apri(.metodi)
        case "avvisi": navigazione.apri(.avvisi)
        case "copie": navigazione.apri(.copie)
        default: break
        }
    }
}
#endif
