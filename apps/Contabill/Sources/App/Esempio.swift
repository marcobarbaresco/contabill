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

    /// Apre la schermata e, quando è ferma, lo scrive in uscita per lo script.
    static func apri(in navigazione: Navigazione, _ modello: Modello) async {
        guard attivo else { return }
        for simbolo in Simbolo.tutti where UIImage(systemName: simbolo) == nil { scrivi("SIMBOLO MANCANTE \(simbolo)") }

        let dati = modello.libro.dati
        func servizio(_ nome: String) -> UUID { dati.servizio(chiamato: nome)?.id ?? UUID() }
        func abbonamento(_ nome: String) -> UUID { modello.libro.abbonamenti(di: servizio(nome)).first?.id ?? UUID() }

        let nome = schermata.replacingOccurrences(of: "-fondo", with: "")
        switch nome {
        case "abbonamenti": navigazione.sezione = .abbonamenti
        case "addebiti": navigazione.sezione = .addebiti
        case "cerca": navigazione.sezione = .cerca
        case "servizio": navigazione.mostra(servizio: servizio("Netflix"))
        case "prezzi": navigazione.apri(.prezzi(abbonamento("Netflix")))
        case "nuovo": navigazione.pannello = .nuovo(frase: "")
        case "nuovo-frase":
            let inglese = Locale.current.language.languageCode == .english
            navigazione.pannello = .nuovo(frase: inglese ? "YouTube Premium 13.99 a month from January 2" : "YouTube Premium 13,99 al mese dal 2 gennaio")
        case "modifica": navigazione.pannello = .modifica(abbonamento("Netflix"))
        case "disdetta": navigazione.pannello = .disdetta(abbonamento("Amazon Prime"))
        case "pausa": navigazione.pannello = .pausa(abbonamento("Palestra"))
        case "addebito": navigazione.pannello = modello.libro.daConfermare.last.map { .addebito($0.id) }
        case "da-confermare": navigazione.apri(.daConfermare)
        case "calendario": navigazione.apri(.calendario)
        case "impostazioni": navigazione.apri(.impostazioni)
        case "categorie": navigazione.apri(.categorie)
        case "tag": navigazione.apri(.tag)
        case "metodi": navigazione.apri(.metodi)
        case "avvisi": navigazione.apri(.avvisi)
        case "copie": navigazione.apri(.copie)
        default: break
        }

        try? await Task.sleep(for: .seconds(2))
        if schermata.hasSuffix("-fondo") {
            // Le righe si misurano quando compaiono: la prima volta il fondo è solo stimato.
            for _ in 0..<5 {
                for elenco in elenchi { elenco.setContentOffset(CGPoint(x: 0, y: max(0, elenco.contentSize.height + elenco.adjustedContentInset.bottom - elenco.bounds.height)), animated: false) }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
        scrivi("SCHERMATA PRONTA")
    }

    /// Gli elenchi sullo schermo: SwiftUI non permette di scorrerli da fuori.
    private static var elenchi: [UICollectionView] {
        func dentro(_ vista: UIView) -> [UICollectionView] { [vista as? UICollectionView].compactMap(\.self) + vista.subviews.flatMap(dentro) }
        return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).flatMap(dentro)
    }

    /// `print` aspetterebbe di riempire il suo spazio prima di scrivere.
    private static func scrivi(_ testo: String) { FileHandle.standardOutput.write(Data("\(testo)\n".utf8)) }
}
#endif
