import AppIntents
import ContabillCore
import CoreSpotlight
import SwiftUI

// Le azioni per Comandi Rapidi, Spotlight e Siri. Leggono e aprono, ma nessuna
// salva da sola: un abbonamento nuovo si controlla sempre nella scheda.

struct AggiungiAbbonamento: AppIntent {
    static let title: LocalizedStringResource = "Aggiungi abbonamento"
    static let description = IntentDescription("Apre la scheda di un nuovo abbonamento, compilata se scrivi una frase.")
    static let supportedModes: IntentModes = .foreground
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Frase", description: "Per esempio: Netflix 13,99 al mese dal 3 marzo")
    var frase: String?

    static var parameterSummary: some ParameterSummary { Summary("Aggiungi l’abbonamento \(\.$frase)") }

    @MainActor func perform() async throws -> some IntentResult {
        Navigazione.condivisa.pannello = .nuovo(frase: frase ?? "")
        return .result()
    }
}

struct SpesaDelMese: AppIntent {
    static let title: LocalizedStringResource = "Spesa del mese"
    static let description = IntentDescription("Quanto spendi in abbonamenti questo mese, compresi gli addebiti previsti.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<IntentCurrencyAmount> & ProvidesDialog {
        Modello.condiviso.aggiornaGiorno()
        let libro = Modello.condiviso.libro
        let mese = libro.mese(MeseCivile(libro.oggi))
        let totale = mese.totale
        let frase: IntentDialog = totale.previsto > .zero
            ? "Questo mese spendi \(totale.tutto.testo), di cui \(totale.previsto.testo) ancora da pagare."
            : "Questo mese spendi \(totale.tutto.testo)."
        return .result(value: IntentCurrencyAmount(amount: totale.tutto.decimale, currencyCode: "EUR"), dialog: frase)
    }
}

struct ProssimiRinnovi: AppIntent {
    static let title: LocalizedStringResource = "Prossimi rinnovi"
    static let description = IntentDescription("I prossimi abbonamenti che si rinnovano, con data e importo.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<[ServizioEntita]> & ProvidesDialog & ShowsSnippetView {
        Modello.condiviso.aggiornaGiorno()
        let libro = Modello.condiviso.libro
        let rinnovi = libro.prossimiRinnovi()
        let entita = rinnovi.map { ServizioEntita($0.servizio, libro) }
        guard let primo = rinnovi.first, let data = primo.prossimo, let costo = primo.costo else {
            return .result(value: [], dialog: "Non c’è nessun rinnovo in arrivo.", view: RinnoviInBreve(voci: [], libro: libro))
        }
        return .result(value: entita, dialog: "Il primo è \(primo.servizio.nome), \(data.conArticolo), \(costo.euro.testo).", view: RinnoviInBreve(voci: rinnovi, libro: libro))
    }
}

/// Il riquadro mostrato da Siri e Comandi Rapidi.
private struct RinnoviInBreve: View {
    let voci: [VoceAbbonamento]
    let libro: Libro

    var body: some View {
        VStack(spacing: 12) {
            ForEach(voci) { voce in
                RigaServizio(nome: voce.servizio.nome, tinta: libro.categoria(di: voce.servizio.id)?.tinta,
                             dettaglio: voce.prossimo?.relativa(oggi: libro.oggi) ?? "", urgente: voce.termineVicino != nil) {
                    ImportoConNota(importo: voce.costo?.euro.testo ?? "")
                }
            }
        }
        .padding()
    }
}

// MARK: - Un servizio, per il sistema

struct ApriServizio: OpenIntent {
    static let title: LocalizedStringResource = "Apri servizio"
    static let description = IntentDescription("Apre la scheda di un servizio.")

    @Parameter(title: "Servizio")
    var target: ServizioEntita

    @MainActor func perform() async throws -> some IntentResult {
        Navigazione.condivisa.mostra(servizio: target.id)
        return .result()
    }
}

/// Un servizio come lo vedono Spotlight e Comandi Rapidi.
struct ServizioEntita: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Servizio")
    static let defaultQuery = RicercaServizi()

    let id: UUID
    let nome: String
    let categoria: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(nome)", subtitle: "\(categoria)", image: DisplayRepresentation.Image(systemName: Simbolo.abbonamenti))
    }

    @MainActor init(_ servizio: Servizio, _ libro: Libro) {
        id = servizio.id
        nome = servizio.nome
        categoria = libro.categoria(di: servizio.id)?.nome ?? ""
    }
}

struct RicercaServizi: EntityStringQuery {
    @MainActor func entities(for identifiers: [UUID]) async throws -> [ServizioEntita] {
        let libro = Modello.condiviso.libro
        return identifiers.compactMap { libro.dati.servizi[$0] }.map { ServizioEntita($0, libro) }
    }

    @MainActor func entities(matching string: String) async throws -> [ServizioEntita] {
        let libro = Modello.condiviso.libro
        return libro.servizi.filter { $0.nome.normalizzata.contains(string.normalizzata) }.map { ServizioEntita($0, libro) }
    }

    @MainActor func suggestedEntities() async throws -> [ServizioEntita] {
        let libro = Modello.condiviso.libro
        return libro.servizi.map { ServizioEntita($0, libro) }
    }
}

/// Le frasi pronte: compaiono in Spotlight e in Comandi Rapidi senza configurare nulla.
struct AzioniPronte: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .navy

    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AggiungiAbbonamento(), phrases: ["Aggiungi un abbonamento in \(.applicationName)"], shortTitle: "Aggiungi", systemImageName: "plus")
        AppShortcut(intent: ProssimiRinnovi(), phrases: ["Prossimi rinnovi in \(.applicationName)"], shortTitle: "Prossimi rinnovi", systemImageName: "calendar")
        AppShortcut(intent: SpesaDelMese(), phrases: ["Spesa del mese in \(.applicationName)"], shortTitle: "Spesa del mese", systemImageName: "eurosign.circle")
    }
}

// MARK: - Spotlight

/// I servizi nella ricerca del telefono. Con il blocco attivo non compaiono.
enum Spotlight {
    static func aggiorna(_ libro: Libro) async {
        let indice = CSSearchableIndex.default()
        // Si riscrive tutto: sono poche voci, e così un servizio eliminato sparisce.
        try? await indice.deleteAppEntities(ofType: ServizioEntita.self)
        guard !Blocco.condiviso.attivo else { return }
        try? await indice.indexAppEntities(libro.servizi.map { ServizioEntita($0, libro) })
    }
}
