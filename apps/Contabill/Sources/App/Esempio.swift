#if DEBUG
import ContabillCore
import Foundation
import SwiftUI
import UIKit
import WidgetKit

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

    private static func metodo(_ tipo: MetodoPagamento.Tipo) -> MetodoPagamento? { dati.metodi.righe.first { $0.tipo == tipo } }

    /// Il metodo di cui fotografare la scheda.
    static var metodoAperto: MetodoPagamento? { schermata == "scheda-metodo" ? metodo(.paypal) : nil }

    /// Apre la schermata e, quando è ferma, lo scrive in uscita per lo script.
    static func apri(in navigazione: Navigazione, _ modello: Modello) async {
        if argomenti.contains("-prova-salvataggio") { salvaProva(modello) }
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
        case "modifica", "avvisami": navigazione.pannello = .modifica(abbonamento("Netflix"))
        case "disdetta": navigazione.pannello = .disdetta(abbonamento("Amazon Prime"))
        case "pausa": navigazione.pannello = .pausa(abbonamento("Palestra"))
        case "addebito": navigazione.pannello = modello.libro.daConfermare.last.map { .addebito($0.id) }
        case "da-confermare": navigazione.apri(.daConfermare)
        case "calendario": navigazione.apri(.calendario)
        case "impostazioni": navigazione.apri(.impostazioni)
        case "categorie": navigazione.apri(.categorie)
        case "tag": navigazione.apri(.tag)
        case "metodi", "tipo-metodo": navigazione.apri(.metodi)
        case "avvisi": navigazione.apri(.avvisi)
        case "copie": navigazione.apri(.copie)
        case "widget": navigazione.widget = true
        case "metodo": if let carta = dati.metodi[metodo(.paypal)?.addebitaSu] { navigazione.apri(.metodo(carta.id)) }
        case "scheda-metodo": navigazione.apri(.metodi)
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

    /// Mette un abbonamento inventato nell'archivio vero, quello su file: al prossimo
    /// avvio l'app deve ritrovarlo.
    private static func salvaProva(_ modello: Modello) {
        guard modello.libro.dati.senzaServizi else { return }
        var modulo = ModuloAbbonamento(inizio: modello.libro.oggi.aggiungendo(mesi: -5))
        modulo.nome = "Salvato e ritrovato"
        modulo.costo = Costo(Euro(9_99))
        modulo.categoria = CategoriaIniziale.altro.id
        modello.esegui { $0.aggiungi(modulo, $1) }
    }

    /// Gli elenchi sullo schermo: SwiftUI non permette di scorrerli da fuori.
    private static var elenchi: [UICollectionView] {
        func dentro(_ vista: UIView) -> [UICollectionView] { [vista as? UICollectionView].compactMap(\.self) + vista.subviews.flatMap(dentro) }
        return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).flatMap(dentro)
    }

    /// `print` aspetterebbe di riempire il suo spazio prima di scrivere.
    private static func scrivi(_ testo: String) { FileHandle.standardOutput.write(Data("\(testo)\n".utf8)) }
}

/// I widget disegnati dentro l'app, alle misure che hanno sul telefono.
struct ProvaWidget: View {
    private let giornata = Giornata(date: Date(), oggi: Esempio.quando.oggi, vetrina: Vetrina(Libro(Esempio.dati, oggi: Esempio.quando.oggi)))

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    cornice(172, 76, .scheda) { VistaSpesa(giornata: giornata, famiglia: .accessoryRectangular).foregroundStyle(.white) }
                    cornice(172, 76, .scheda) { VistaRinnovi(giornata: giornata, famiglia: .accessoryRectangular).foregroundStyle(.white) }
                }
                HStack(spacing: 20) {
                    cornice(170, 170, .scheda) { VistaSpesa(giornata: giornata, famiglia: .systemSmall) }
                    cornice(170, 170, .superficie) { VistaRinnovi(giornata: giornata, famiglia: .systemSmall) }
                }
                cornice(360, 170, .superficie) { VistaRinnovi(giornata: giornata, famiglia: .systemMedium) }
                cornice(360, 376, .superficie) { VistaRinnovi(giornata: giornata, famiglia: .systemLarge) }
            }
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .background(.sfondo)
    }

    private func cornice(_ larga: CGFloat, _ alta: CGFloat, _ sfondo: Color, @ViewBuilder _ vista: () -> some View) -> some View {
        vista().padding(alta < 100 ? 8 : 16).frame(width: larga, height: alta).background(sfondo, in: .rect(cornerRadius: 24, style: .continuous))
    }
}
#endif
