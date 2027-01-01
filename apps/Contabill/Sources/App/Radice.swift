import ContabillCore
import SwiftUI

/// Le quattro sezioni, con la barra di sistema.
struct Radice: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @Environment(Blocco.self) private var blocco
    @Environment(\.colorScheme) private var tema
    @Namespace private var spazio

    var body: some View {
        if blocco.appenaAperta {
            Copertura()
        } else if let motivo = modello.archivioBloccato {
            ArchivioBloccato(motivo: motivo)
        } else {
            sezioni
        }
    }

    private var sezioni: some View {
        @Bindable var modello = modello
        @Bindable var navigazione = navigazione
        return TabView(selection: $navigazione.sezione) {
            Tab("Riepilogo", systemImage: Simbolo.riepilogo, value: Sezione.riepilogo) {
                Pila(sezione: .riepilogo) { RiepilogoView() }
            }
            Tab("Abbonamenti", systemImage: Simbolo.abbonamenti, value: Sezione.abbonamenti) {
                Pila(sezione: .abbonamenti) { AbbonamentiView() }
            }
            Tab("Addebiti", systemImage: Simbolo.addebiti, value: Sezione.addebiti) {
                Pila(sezione: .addebiti) { AddebitiView() }
            }
            // Senza ruolo: con `.prominent`, e a volte con `.search`, il sistema la stacca in un cerchio.
            Tab("Cerca", systemImage: Simbolo.cerca, value: Sezione.cerca) {
                Pila(sezione: .cerca) { CercaView() }
            }
        }
        .sheet(item: $navigazione.pannello) { pannello in
            PannelloView(pannello: pannello).environment(\.spazioZoom, spazio)
        }
        .environment(\.spazioZoom, spazio)
        // Il tocco su una riga del widget: contabill://servizio/<id>
        .onOpenURL { pagina in
            if pagina.host() == "servizio", let servizio = UUID(uuidString: pagina.lastPathComponent) { navigazione.mostra(servizio: servizio) }
        }
        .alert("Qualcosa è andato storto", isPresented: $modello.errore.presente()) {
            Button("OK") {}
        } message: {
            Text(modello.errore ?? "")
        }
        .environment(\.suAccentoFisso, Color(uiColor: UIColor(named: "SuAccento")?.resolvedColor(with: UITraitCollection(userInterfaceStyle: tema == .dark ? .dark : .light)) ?? .white))
        #if DEBUG
        .task { await Esempio.apri(in: navigazione, modello) }
        .fullScreenCover(isPresented: $navigazione.widget) { ProvaWidget() }
        #endif
    }
}

/// Una sezione con le sue schermate interne.
private struct Pila<Contenuto: View>: View {
    @Environment(Navigazione.self) private var navigazione
    let sezione: Sezione
    @ViewBuilder let contenuto: Contenuto

    var body: some View {
        NavigationStack(path: navigazione.percorso(sezione)) {
            contenuto.navigationDestination(for: Destinazione.self) { destinazione in
                switch destinazione {
                case .servizio(let id, let riga): ServizioView(id: id).siApre(da: riga.map { AnyHashable($0) })
                case .prezzi(let id): StoricoPrezziView(id: id)
                case .metodo(let id): AbbonamentiDelMetodo(id: id)
                case .daConfermare: DaConfermareView()
                case .calendario: CalendarioView()
                case .impostazioni: ImpostazioniView()
                case .categorie: CategorieView()
                case .tag: TagView()
                case .metodi: MetodiView()
                case .avvisi: AvvisiView()
                case .copie: CopieView()
                }
            }
        }
    }
}

private struct PannelloView: View {
    let pannello: Pannello

    var body: some View {
        Group {
            switch pannello {
            case .nuovo(let frase, let sezione): ModuloView(frase: frase).siApre(da: sezione.map { AnyHashable($0) })
            case .modifica(let id): ModuloView(modifica: id)
            case .disdetta(let id): DisdettaView(id: id)
            case .pausa(let id): PausaView(id: id)
            case .addebito(let id): AddebitoView(id: id)
            case .nuovoAddebito(let servizio): AddebitoView(servizio: servizio)
            }
        }
        .environment(\.inFoglio, true)
    }
}

/// Se l'archivio non si apre, meglio fermarsi che rischiare di rovinarlo.
private struct ArchivioBloccato: View {
    @Environment(Modello.self) private var modello
    let motivo: String

    var body: some View {
        ContentUnavailableView {
            Label("Non riesco ad aprire l’archivio", systemImage: Simbolo.attenzione)
        } description: {
            Text("I tuoi dati sono ancora sul telefono e non li ho toccati. Se hai appena reinstallato una versione più vecchia, aggiorna l’app.")
            Text(verbatim: motivo).font(.footnote)
        } actions: {
            Button("Riprova") { modello.apri() }.buttonStyle(.borderedProminent)
        }
    }
}
