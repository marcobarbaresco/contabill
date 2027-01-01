import ContabillCore
import SwiftUI

/// Tutti gli addebiti di un periodo, divisi per mese. Il totale segue i filtri.
struct AddebitiView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @State private var modifica = EditMode.inactive
    @State private var scelti: Set<UUID> = []
    @State private var scegliDate = false

    var body: some View {
        @Bindable var navigazione = navigazione
        let libro = modello.libro
        let elenco = libro.elenco(navigazione.filtro)
        List(selection: $scelti) {
            if !elenco.mesi.isEmpty { Intestazione(cifra: elenco.totale.tutto.testo, nota: navigazione.filtro.periodo.descrizione(elenco.giorni, oggi: libro.oggi),
                                                       cifre: cifre(elenco.totale)) }
            ForEach(elenco.mesi) { mese in
                Riquadro(Text(mese.mese.nome(oggi: libro.oggi)), valore: mese.totale.tutto.testo) {
                    ForEach(mese.voci) { voce in
                        RigaVoce(voce: voce, libro: libro, inModifica: modifica.isEditing)
                            .selectionDisabled(voce.stato == .previsto)
                    }
                }
            }
        }
        .elencoContabill()
        .overlay { if elenco.mesi.isEmpty { vuoto(libro) } }
        .safeAreaBar(edge: .top) { BarraFiltri(filtro: $navigazione.filtro, libro: libro, scegliDate: $scegliDate) }
        .environment(\.editMode, $modifica)
        .navigationTitle("Addebiti")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar { barra(elenco, libro) }
        .toolbarVisibility(modifica.isEditing ? .hidden : .automatic, for: .tabBar)
        .onChange(of: modifica.isEditing) { _, attiva in if !attiva { scelti = [] } }
        .sheet(isPresented: $scegliDate) { SceltaDate(filtro: $navigazione.filtro).environment(\.inFoglio, true) }
    }

    /// Di che cosa è fatto il totale. Se è tutto dello stesso tipo non serve dirlo.
    private func cifre(_ totale: Totale) -> [Cifra] {
        let parti = [
            Cifra("Confermati", totale.confermato.testo, colore: .dato, parte: (.dato, totale.confermato.centesimi)),
            Cifra("Da confermare", totale.daConfermare.testo, colore: .scadenza, parte: (.scadenza, totale.daConfermare.centesimi)),
            Cifra("Previsti", totale.previsto.testo, colore: .testoSecondario, parte: (.barra, totale.previsto.centesimi)),
        ].filter { $0.parte?.peso != 0 }
        return parti.count > 1 ? parti : []
    }

    private func vuoto(_ libro: Libro) -> some View {
        ContentUnavailableView {
            Label("Nessun addebito qui", systemImage: Simbolo.addebiti)
        } description: {
            if navigazione.filtro.restringe { Text("Prova con un altro periodo o togli i filtri.") }
        } actions: {
            if navigazione.filtro.restringe { Button("Togli i filtri") { navigazione.filtro = Filtro(navigazione.filtro.periodo) } }
        }
        .foregroundStyle(.testo)
    }

    // MARK: Barra

    @ToolbarContentBuilder private func barra(_ elenco: ElencoAddebiti, _ libro: Libro) -> some ToolbarContent {
        if modifica.isEditing {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Fine") { withAnimation { modifica = .inactive } }.fontWeight(.semibold)
            }
            ToolbarItemGroup(placement: .bottomBar) { piuVoci(libro) }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Esporta e modifica", systemImage: Simbolo.esporta) {
                    Section("Esporta questo elenco") {
                        ShareLink("File Excel", item: FileDaCondividere.excel(libro, navigazione.filtro), preview: SharePreview("Contabill"))
                        ShareLink("File CSV", item: FileDaCondividere.csv(libro, navigazione.filtro), preview: SharePreview("Contabill"))
                    }
                    Button("Modifica più voci insieme", systemImage: Simbolo.selezione) { withAnimation { modifica = .active } }
                        .disabled(elenco.mesi.isEmpty)
                }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            BarraAggiungi(sezione: .addebiti)
        }
    }

    @ViewBuilder private func piuVoci(_ libro: Libro) -> some View {
        Button("Conferma") { applica { $0.conferma(scelti, $1) } }.disabled(scelti.isEmpty)
        Spacer()
        Menu("Tag") {
            ForEach(libro.tag) { tag in Button(tag.nome) { applica { $0.aggiungi(tag: tag.id, agliAddebiti: scelti, $1) } } }
        }
        .disabled(scelti.isEmpty || libro.tag.isEmpty)
        Spacer()
        Button("Elimina", role: .destructive) { applica { $0.eliminaAddebiti(scelti, $1) } }.disabled(scelti.isEmpty)
    }

    private func applica(_ operazione: (inout Dati, Momento) -> Void) {
        withAnimation {
            modello.esegui(operazione)
            modifica = .inactive
        }
    }
}

extension Periodo {
    /// «Da ottobre a dicembre», «Tutto il 2026», «Dal 3 marzo al 5 aprile».
    func descrizione(_ giorni: ClosedRange<DataCivile>, oggi: DataCivile) -> String {
        switch self {
        case .questoMese:
            return MeseCivile(oggi).nome(oggi: oggi)
        case .anno(let anno):
            return String(localized: "Tutto il \(String(anno))")
        case .ultimi, .sempre:
            let da = giorni.lowerBound, a = giorni.upperBound
            if da.anno == a.anno {
                let mese = Date.FormatStyle.dateTime.month(.wide)
                return String(localized: "Da \(da.istante().formatted(mese)) a \(a.istante().formatted(mese))")
            }
            return String(localized: "Da \(da.meseAnno) a \(a.meseAnno)")
        case .prossimi:
            return String(localized: "Da domani a \(giorni.upperBound.meseAnno)")
        case .date(let a, let b):
            if MeseCivile(a).giorni == a...b { return MeseCivile(a).nomeCompleto }
            return "\(a.completa) – \(b.completa)"
        }
    }

    /// Il testo del pulsante.
    var nome: String {
        switch self {
        case .questoMese: String(localized: "Questo mese")
        case .ultimi(let mesi): String(localized: "Ultimi \(mesi) mesi")
        case .anno(let anno): String(anno)
        case .sempre: String(localized: "Da sempre")
        case .prossimi(let mesi): String(localized: "Prossimi \(mesi) mesi")
        case .date(let a, let b): MeseCivile(a).giorni == a...b ? MeseCivile(a).nomeCompleto : String(localized: "Date scelte")
        }
    }
}

// MARK: - Filtri

/// I filtri in una riga che scorre: il periodo c'è sempre, gli altri si accendono
/// quando nascondono qualcosa.
private struct BarraFiltri: View {
    @Binding var filtro: Filtro
    let libro: Libro
    @Binding var scegliDate: Bool

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Menu {
                    let periodi: [Periodo] = [.questoMese, .ultimi(3), .ultimi(12), .sempre, .prossimi(12)]
                    Picker("Periodo", selection: $filtro.periodo) {
                        ForEach(periodi, id: \.self) { Text($0.nome).tag($0) }
                    }
                    Picker("Anno", selection: $filtro.periodo) {
                        ForEach(libro.anni, id: \.self) { Text(verbatim: String($0)).tag(Periodo.anno($0)) }
                    }
                    Button("Scegli le date…", systemImage: Simbolo.calendario) { scegliDate = true }
                } label: {
                    PillolaFiltro(testo: filtro.periodo.nome, acceso: true)
                }
                filtro("Categoria", libro.categorie.map { ($0.id, $0.nome) }, $filtro.categorie)
                if !libro.tag.isEmpty { filtro("Tag", libro.tag.map { ($0.id, $0.nome) }, $filtro.tag) }
                if !libro.metodi.isEmpty { filtro("Metodo", libro.metodi.map { ($0.id, $0.nome) }, $filtro.metodi) }
                filtro("Servizio", libro.servizi.map { ($0.id, $0.nome) }, $filtro.servizi)
                Menu {
                    ForEach([Voce.Stato.confermato, .daConfermare, .previsto], id: \.self) { stato in
                        Toggle(stato.nome.conIniziale, isOn: Binding { filtro.stati.contains(stato) } set: { scelto in
                            if scelto { filtro.stati.insert(stato) } else { filtro.stati.remove(stato) }
                        })
                    }
                    .menuActionDismissBehavior(.disabled)
                } label: {
                    PillolaFiltro(testo: filtro.stati.count == 1 ? filtro.stati.first!.nome.conIniziale : String(localized: "Stato"), acceso: !filtro.stati.isEmpty)
                }
                if filtro.restringe {
                    Button { filtro = Filtro(filtro.periodo) } label: { PillolaFiltro(testo: String(localized: "Togli i filtri"), acceso: false) }
                }
            }
            .buttonStyle(.plain)
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .padding(.vertical, 6)
    }

    private func filtro(_ nome: LocalizedStringResource, _ voci: [(UUID, String)], _ scelte: Binding<Set<UUID>>) -> some View {
        let nomi = voci.filter { scelte.wrappedValue.contains($0.0) }.map(\.1)
        return Menu {
            SceltaMultipla(voci, scelte)
        } label: {
            PillolaFiltro(testo: nomi.count > 1 ? "\(String(localized: nome)) (\(nomi.count))" : nomi.first ?? String(localized: nome), acceso: !nomi.isEmpty)
        }
    }
}

/// Un pulsante che dice cosa si sta guardando: corallo quando una scelta è attiva.
struct PillolaFiltro: View {
    let testo: String
    let acceso: Bool

    var body: some View {
        Text(testo)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(acceso ? Color.suAccento : .testo)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(acceso ? Color.accentColor : .superficie, in: .capsule)
            .contentShape(.capsule)
    }
}

private struct SceltaDate: View {
    @Environment(\.dismiss) private var chiudi
    @Binding var filtro: Filtro
    @State private var da = MeseCivile(Modello.condiviso.libro.oggi).primo
    @State private var a = Modello.condiviso.libro.oggi

    var body: some View {
        NavigationStack {
            List {
                Riquadro {
                    DatePicker(selection: $da.comeData, displayedComponents: .date) { Text("Dal").foregroundStyle(.testoSecondario) }
                    DatePicker(selection: $a.comeData, displayedComponents: .date) { Text("Al").foregroundStyle(.testoSecondario) }
                }
            }
            .elencoContabill()
            .navigationTitle("Scegli le date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                BarraPannello(conferma: "Mostra") {
                    filtro.periodo = .date(min(da, a), max(da, a))
                    chiudi()
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Righe

/// Un addebito in un elenco. Quelli da confermare si chiudono con un tocco.
struct RigaVoce: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.dynamicTypeSize) private var grandezza
    let voce: Voce
    let libro: Libro
    var inModifica = false

    var body: some View {
        let nome = libro.dati.servizi[voce.servizio]?.nome ?? ""
        let disposizione = grandezza.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        RigaServizio(nome: nome, tinta: libro.categoria(di: voce.servizio)?.tinta, dettaglio: dettaglio, spento: voce.stato == .previsto) {
            disposizione {
                if voce.stato == .daConfermare, !inModifica {
                    Button("Conferma") { withAnimation { modello.esegui { $0.conferma([voce.id], $1) } } }
                        .buttonStyle(.tenue)
                        .accessibilityLabel(Text("Conferma \(nome)"))
                }
                ImportoConNota(importo: voce.euro.testo, spento: voce.stato == .previsto)
            }
        }
        .onTapGesture(perform: apri)
        .accessibilityAddTraits(.isButton)
        .allowsHitTesting(!inModifica)
        .swipeActions(edge: .trailing) {
            if voce.stato != .previsto {
                Button("Elimina", systemImage: Simbolo.elimina, role: .destructive) { modello.esegui { $0.eliminaAddebiti([voce.id], $1) } }
            }
        }
    }

    private func apri() {
        if voce.stato == .previsto { navigazione.apri(.servizio(voce.servizio)) } else { navigazione.pannello = .addebito(voce.id) }
    }

    private var dettaglio: String {
        if voce.stato == .previsto { return String(localized: "Previsto \(voce.data.soloGiorno)") }
        return voce.nota.isEmpty ? voce.data.giornoMese : "\(voce.data.giornoMese), \(voce.nota)"
    }
}

// MARK: - Da confermare

/// Gli addebiti presunti, da chiudere uno per uno o tutti insieme.
struct DaConfermareView: View {
    @Environment(Modello.self) private var modello
    @State private var chiedi = false

    var body: some View {
        let libro = modello.libro
        let voci = Array(libro.daConfermare.reversed())
        List {
            if !voci.isEmpty {
                Intestazione(cifra: voci.map(\.euro).somma.testo, nota: String(localized: "\(voci.count) addebiti calcolati dall’app. Confermali se li hai visti sul conto."))
                Riquadro {
                    ForEach(voci) { RigaVoce(voce: $0, libro: libro) }
                }
            }
        }
        .elencoContabill()
        .overlay {
            if voci.isEmpty {
                ContentUnavailableView("Tutto confermato", systemImage: Simbolo.conferma, description: Text("I nuovi addebiti compariranno qui alla scadenza.")).foregroundStyle(.testo)
            }
        }
        .navigationTitle("Da confermare")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if voci.count > 1 {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Conferma tutti") { chiedi = true }
                        .fontWeight(.semibold)
                        .confirmationDialog("Confermare \(voci.count) addebiti?", isPresented: $chiedi, titleVisibility: .visible) {
                            Button("Conferma tutti") { withAnimation { modello.esegui { $0.conferma(voci.map(\.id), $1) } } }
                        }
                }
            }
        }
    }
}
