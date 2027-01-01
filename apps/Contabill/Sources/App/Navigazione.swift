import ContabillCore
import Observation
import SwiftUI

nonisolated enum Sezione: Hashable, CaseIterable {
    case riepilogo, abbonamenti, addebiti, cerca
}

/// Le schermate che si aprono dentro una sezione.
enum Destinazione: Hashable {
    /// `da` è la riga toccata: la schermata si apre da lì e lì si richiude.
    case servizio(UUID, da: Riga? = nil)
    case prezzi(UUID), metodo(UUID)
    case daConfermare, calendario
    case impostazioni, categorie, tag, metodi, avvisi, copie
}

/// Una riga da cui si apre un servizio. Lo stesso servizio può stare in più elenchi, e
/// più volte nello stesso: per l'animazione serve sapere quale riga è stata toccata.
nonisolated struct Riga: Hashable {
    nonisolated enum Elenco { case rinnovi, abbonamenti, ricerca, calendario, metodo }

    let elenco: Elenco
    let voce: AnyHashable

    init(_ elenco: Elenco, _ voce: some Hashable) {
        self.elenco = elenco
        self.voce = AnyHashable(voce)
    }
}

/// I pannelli che salgono dal basso.
enum Pannello: Hashable, Identifiable {
    /// `da` è la sezione del pulsante + toccato, se si arriva da lì.
    case nuovo(frase: String, da: Sezione? = nil)
    case modifica(UUID)
    case disdetta(UUID), pausa(UUID)
    case addebito(UUID), nuovoAddebito(servizio: UUID)

    var id: Self { self }
}

/// Dove si trova chi usa l'app. È una sola, perché ci arrivano anche gli avvisi,
/// i Comandi Rapidi e la ricerca del telefono.
@Observable
final class Navigazione {
    static let condivisa = Navigazione()

    var sezione = Sezione.riepilogo
    var percorsi: [Sezione: [Destinazione]] = [:]
    var pannello: Pannello?
    #if DEBUG
    /// Mostra i widget al posto dell'app, per fotografarli.
    var widget = false
    #endif
    /// Il filtro della sezione Addebiti.
    var filtro = Filtro()

    func percorso(_ sezione: Sezione) -> Binding<[Destinazione]> {
        Binding { self.percorsi[sezione] ?? [] } set: { self.percorsi[sezione] = $0 }
    }

    /// Apre una schermata nella sezione corrente.
    func apri(_ destinazione: Destinazione) {
        percorsi[sezione, default: []].append(destinazione)
    }

    func mostra(servizio: UUID) {
        pannello = nil
        sezione = .abbonamenti
        percorsi[.abbonamenti] = [.servizio(servizio)]
    }

    func mostraAddebiti(_ filtro: Filtro) {
        self.filtro = filtro
        percorsi[.addebiti] = []
        sezione = .addebiti
    }
}
