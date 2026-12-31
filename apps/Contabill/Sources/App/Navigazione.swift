import ContabillCore
import Observation
import SwiftUI

enum Sezione: Hashable, CaseIterable {
    case riepilogo, abbonamenti, addebiti, cerca
}

/// Le schermate che si aprono dentro una sezione.
enum Destinazione: Hashable {
    case servizio(UUID), prezzi(UUID), metodo(UUID)
    case daConfermare, calendario
    case impostazioni, categorie, tag, metodi, avvisi, copie
}

/// I pannelli che salgono dal basso.
enum Pannello: Hashable, Identifiable {
    case nuovo(frase: String), modifica(UUID)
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
