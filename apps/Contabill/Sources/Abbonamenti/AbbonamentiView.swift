import ContabillCore
import SwiftUI

/// Tutti gli abbonamenti, ordinati per scadenza.
struct AbbonamentiView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @State private var filtro = Filtro()
    @State private var ordine = Ordine.scadenza
    @State private var modifica = EditMode.inactive
    @State private var scelti: Set<UUID> = []

    enum Ordine: CaseIterable {
        case scadenza, costo, nome
    }

    var body: some View {
        let libro = modello.libro
        let elenco = libro.abbonamenti(filtro)
        List(selection: $scelti) {
            if !elenco.vuoto {
                Intestazione(cifra: "\(elenco.costoMensile.testo) \(Frequenza.mensile.dopoIlPrezzo)",
                             nota: String(localized: "Gli annuali contano per un dodicesimo"),
                             cifre: [Cifra("In un anno", elenco.costoAnnuo.testo), Cifra("Attivi", String(elenco.attivi))])
            }
            sezioni(elenco, libro)
        }
        .elencoContabill()
        .overlay { if elenco.vuoto { vuoto(filtrato: filtro.restringe) } }
        .environment(\.editMode, $modifica)
        .navigationTitle("Abbonamenti")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar { barra(libro) }
        .toolbarVisibility(modifica.isEditing ? .hidden : .automatic, for: .tabBar)
        .onChange(of: modifica.isEditing) { _, attiva in if !attiva { scelti = [] } }
    }

    // MARK: Elenco

    @ViewBuilder private func sezioni(_ elenco: ElencoAbbonamenti, _ libro: Libro) -> some View {
        switch ordine {
        case .scadenza:
            sezione(Text("Entro una settimana"), elenco.entro7Giorni, libro)
            sezione(elenco.entro7Giorni.isEmpty ? Text("In ordine di scadenza") : Text("Più avanti"), elenco.piuAvanti, libro)
        case .costo:
            sezione(Text("Dal più caro"), (elenco.entro7Giorni + elenco.piuAvanti).sorted { ($0.costoAnnuo ?? .zero) > ($1.costoAnnuo ?? .zero) }, libro)
        case .nome:
            sezione(Text("In ordine alfabetico"), (elenco.entro7Giorni + elenco.piuAvanti).sorted { $0.servizio.nome.normalizzata < $1.servizio.nome.normalizzata }, libro)
        }
        sezione(Text("In pausa"), elenco.inPausa, libro)
        sezione(Text("Terminati"), elenco.terminati, libro)
    }

    @ViewBuilder private func sezione(_ titolo: Text, _ voci: [VoceAbbonamento], _ libro: Libro) -> some View {
        if !voci.isEmpty {
            Riquadro(titolo) {
                ForEach(voci) { voce in
                    RigaCheApre(voce.servizio.id, da: Riga(.abbonamenti, voce.id)) { RigaAbbonamento(voce: voce, libro: libro) }
                    .swipeActions(edge: .trailing) { AzioniVeloci(voce: voce) }
                    .contextMenu { AzioniAbbonamento(voce: voce) }
                }
            }
        }
    }

    private func vuoto(filtrato: Bool) -> some View {
        ContentUnavailableView {
            Label(filtrato ? "Nessun abbonamento con questi filtri" : "Nessun abbonamento", systemImage: Simbolo.abbonamenti)
        } actions: {
            if filtrato {
                Button("Togli i filtri") { filtro = Filtro() }
            } else {
                Button("Aggiungi il primo") { navigazione.pannello = .nuovo(frase: "") }.buttonStyle(.borderedProminent).foregroundStyle(.suAccento)
            }
        }
        .foregroundStyle(.testo)
    }

    // MARK: Barra

    @ToolbarContentBuilder private func barra(_ libro: Libro) -> some ToolbarContent {
        if modifica.isEditing {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Fine") { withAnimation { modifica = .inactive } }.fontWeight(.semibold)
            }
            ToolbarItemGroup(placement: .bottomBar) { piuVoci(libro) }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Filtri e ordine", systemImage: Simbolo.filtri) { menuFiltri(libro) }
                    .tint(filtro.restringe ? .accentColor : nil)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            BarraAggiungi(sezione: .abbonamenti)
        }
    }

    @ViewBuilder private func menuFiltri(_ libro: Libro) -> some View {
        Picker("Ordina", selection: $ordine) {
            Text("Per scadenza").tag(Ordine.scadenza)
            Text("Per costo").tag(Ordine.costo)
            Text("Per nome").tag(Ordine.nome)
        }
        Section("Mostra solo") {
            Menu("Categoria") { SceltaMultipla("Tutte le categorie", libro.categorie.map { ($0.id, $0.nome) }, $filtro.categorie) }
            if !libro.tag.isEmpty { Menu("Tag") { SceltaMultipla("Tutti i tag", libro.tag.map { ($0.id, $0.nome) }, $filtro.tag) } }
            if !libro.metodi.isEmpty { Menu("Metodo di pagamento") { SceltaMultipla("Tutti i metodi", libro.metodi.map { ($0.id, $0.nome) }, $filtro.metodi) } }
            if filtro.restringe { Button("Togli i filtri", systemImage: Simbolo.chiudi) { filtro = Filtro() } }
        }
        Section {
            Button("Modifica più voci insieme", systemImage: Simbolo.selezione) { withAnimation { modifica = .active } }
        }
    }

    /// Le azioni su più servizi: categoria, tag e metodo.
    @ViewBuilder private func piuVoci(_ libro: Libro) -> some View {
        let servizi = Set(scelti.compactMap { libro.dati.abbonamenti[$0]?.servizio })
        Menu("Categoria") {
            ForEach(libro.categorie) { categoria in
                Button(categoria.nome) { applica { $0.assegna(categoria: categoria.id, a: servizi, $1) } }
            }
        }
        .disabled(servizi.isEmpty)
        Spacer()
        Menu("Tag") {
            Section("Aggiungi") {
                ForEach(libro.tag) { tag in Button(tag.nome) { applica { $0.aggiungi(tag: tag.id, aiServizi: servizi, $1) } } }
            }
            Section("Togli") {
                ForEach(libro.tag) { tag in Button(tag.nome) { applica { $0.togli(tag: tag.id, aiServizi: servizi, $1) } } }
            }
        }
        .disabled(servizi.isEmpty || libro.tag.isEmpty)
        Spacer()
        Menu("Metodo") {
            ForEach(libro.metodi) { metodo in
                Button(metodo.nome) { applica { $0.assegna(metodo: metodo.id, a: servizi, $1) } }
            }
        }
        .disabled(servizi.isEmpty || libro.metodi.isEmpty)
    }

    private func applica(_ operazione: (inout Dati, Momento) -> Void) {
        modello.esegui(operazione)
        withAnimation { modifica = .inactive }
    }
}

/// Le voci di un menu in cui se ne possono scegliere più d'una. La prima toglie il filtro
/// ed è scelta quando non ce n'è: con una spunta sempre presente i testi restano fermi,
/// perché iOS le riserva lo spazio solo se almeno una voce ce l'ha.
struct SceltaMultipla<Valore: Hashable>: View {
    private let tutte: LocalizedStringKey
    private let voci: [(id: Valore, nome: String)]
    @Binding private var scelte: Set<Valore>

    init(_ tutte: LocalizedStringKey, _ voci: [(Valore, String)], _ scelte: Binding<Set<Valore>>) {
        self.tutte = tutte
        self.voci = voci.map { (id: $0.0, nome: $0.1) }
        _scelte = scelte
    }

    var body: some View {
        Group {
            Toggle(tutte, isOn: Binding { scelte.isEmpty } set: { _ in scelte = [] })
            ForEach(voci, id: \.id) { voce in
                Toggle(voce.nome, isOn: Binding { scelte.contains(voce.id) } set: { scelta in
                    if scelta { scelte.insert(voce.id) } else { scelte.remove(voce.id) }
                })
            }
        }
        .menuActionDismissBehavior(.disabled)
    }
}

/// Una riga dell'elenco: quando scade, quanto costa e in che stato è.
struct RigaAbbonamento: View {
    let voce: VoceAbbonamento
    let libro: Libro

    var body: some View {
        RigaServizio(nome: voce.servizio.nome, tinta: libro.categoria(di: voce.servizio.id)?.tinta,
                     dettaglio: dettaglio, urgente: urgente, spento: spento) {
            ImportoConNota(importo: importo, nota: nota, spento: spento)
        }
    }

    private var dettaglio: String {
        switch voce.stato {
        case .inProva(let fino): return String(localized: "In prova fino \(fino.conAl)")
        case .disdetto(let fino): return String(localized: "Disdetto, attivo fino \(fino.conAl(oggi: libro.oggi))")
        case .terminato(let il): return String(localized: "Terminato \(il.conArticolo)")
        case .inPausa(let fino?): return String(localized: "Riprende \(fino.conArticolo)")
        case .inPausa(nil): return String(localized: "In pausa")
        case .attivo:
            guard let prossimo = voce.prossimo else { return "" }
            let quando = prossimo.relativa(oggi: libro.oggi)
            return voce.termineVicino.map { String(localized: "\(quando), disdici entro \($0.entroRispettoA(prossimo))") } ?? quando
        }
    }

    private var urgente: Bool {
        if case .inProva = voce.stato { return true }
        return voce.termineVicino != nil
    }

    private var spento: Bool {
        switch voce.stato {
        case .terminato, .inPausa: true
        default: false
        }
    }

    private var importo: String {
        if case .disdetto = voce.stato { return Euro.zero.testo }
        return voce.costo?.euro.testo ?? ""
    }

    private var nota: String {
        switch voce.stato {
        case .disdetto: String(localized: "da pagare")
        case .inProva: String(localized: "poi \(voce.abbonamento.frequenza.dopoIlPrezzo)")
        default: voce.abbonamento.frequenza.dopoIlPrezzo
        }
    }
}

// MARK: - Azioni

/// Le due azioni più usate, trascinando la riga.
private struct AzioniVeloci: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    let voce: VoceAbbonamento

    var body: some View {
        switch voce.stato {
        case .attivo, .inProva:
            Button("Disdici", systemImage: Simbolo.disdici) { navigazione.pannello = .disdetta(voce.id) }.tint(.accentColor)
            Button("Pausa", systemImage: Simbolo.pausa) { navigazione.pannello = .pausa(voce.id) }.tint(.dato)
        case .inPausa:
            Button("Riprendi", systemImage: Simbolo.riprendi) { modello.esegui { $0.riprendi(voce.id, dal: $1.oggi, $1) } }.tint(.dato)
        case .disdetto:
            Button("Annulla disdetta", systemImage: Simbolo.annulla) { modello.esegui { $0.annullaDisdetta(voce.id, $1) } }.tint(.dato)
        case .terminato:
            EmptyView()
        }
    }
}

/// Tutto ciò che si può fare con un abbonamento. Compare nel menu della riga e
/// nella scheda del servizio.
struct AzioniAbbonamento: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    let voce: VoceAbbonamento
    var conModifica = true

    var body: some View {
        if conModifica { Button("Modifica", systemImage: Simbolo.modifica) { navigazione.pannello = .modifica(voce.id) } }
        switch voce.stato {
        case .attivo, .inProva:
            Button("Ho disdetto", systemImage: Simbolo.disdici) { navigazione.pannello = .disdetta(voce.id) }
            Button("Metti in pausa", systemImage: Simbolo.pausa) { navigazione.pannello = .pausa(voce.id) }
        case .inPausa:
            Button("Riprendi da oggi", systemImage: Simbolo.riprendi) { modello.esegui { $0.riprendi(voce.id, dal: $1.oggi, $1) } }
            Button("Ho disdetto", systemImage: Simbolo.disdici) { navigazione.pannello = .disdetta(voce.id) }
        case .disdetto:
            Button("Annulla la disdetta", systemImage: Simbolo.annulla) { modello.esegui { $0.annullaDisdetta(voce.id, $1) } }
        case .terminato:
            Button("Mi sono riabbonato", systemImage: Simbolo.riprendi) { navigazione.pannello = .nuovo(frase: voce.servizio.nome) }
        }
    }
}
