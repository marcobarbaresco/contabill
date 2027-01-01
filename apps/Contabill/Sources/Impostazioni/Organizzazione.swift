import ContabillCore
import SwiftUI

// Categorie, tag e metodi di pagamento.

// MARK: - Categorie

struct CategorieView: View {
    @Environment(Modello.self) private var modello
    @State private var aperta: Categoria?

    var body: some View {
        let libro = modello.libro
        List {
            Riquadro {
                ForEach(libro.categorie) { categoria in
                    Button { aperta = categoria } label: {
                        HStack(spacing: 12) {
                            Tessera(categoria.nome, categoria.tinta)
                            Text(categoria.nome).foregroundStyle(.testo).alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                            Spacer()
                            Text(verbatim: "\(libro.servizi.count { $0.categoria == categoria.id })").foregroundStyle(.testoSecondario).monospacedDigit()
                            Freccia()
                        }
                        .contentShape(.rect)
                    }
                }
                .onMove { da, a in
                    var ordine = libro.categorie
                    ordine.move(fromOffsets: da, toOffset: a)
                    modello.esegui { dati, quando in
                        for (posto, categoria) in ordine.enumerated() where categoria.ordine != posto + 1 {
                            dati.categorie.cambia(categoria.id, il: quando.adesso) { $0.ordine = posto + 1 }
                        }
                    }
                }
            } piede: {
                Text("Ogni servizio ne ha una sola, così la somma delle categorie dà sempre il totale. Tieni premuto per riordinare.")
            }
        }
        .elencoContabill()
        .navigationTitle("Categorie")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Nuova categoria", systemImage: Simbolo.aggiungi) {
                    aperta = Categoria(nome: "", tinta: .prugna, ordine: (libro.categorie.map(\.ordine).max() ?? 0) + 1)
                }
            }
        }
        .sheet(item: $aperta) { SchedaCategoria($0).environment(\.inFoglio, true) }
    }
}

private struct SchedaCategoria: View {
    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi
    @State private var categoria: Categoria
    @State private var elimina = false

    init(_ categoria: Categoria) { _categoria = State(initialValue: categoria) }

    var body: some View {
        let libro = modello.libro
        let esiste = libro.dati.categorie[categoria.id] != nil
        let altre = libro.categorie.filter { $0.id != categoria.id }
        NavigationStack {
            List {
                Riquadro {
                    HStack(spacing: 12) {
                        Tessera(categoria.nome, categoria.tinta)
                        TextField("Nome", text: $categoria.nome).fontWeight(.semibold)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], spacing: 8) {
                        ForEach(Tinta.allCases, id: \.self) { tinta in
                            Button { categoria.tinta = tinta } label: {
                                Circle().fill(tinta.fondo).frame(width: 32, height: 32)
                                    .overlay { if tinta == categoria.tinta { Circle().strokeBorder(Color.accentColor, lineWidth: 3).frame(width: 44, height: 44) } }
                                    .frame(width: 48, height: 48)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(tinta.nome))
                            .accessibilityAddTraits(tinta == categoria.tinta ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
                if esiste, !altre.isEmpty {
                    Riquadro {
                        Button("Elimina categoria", role: .destructive) { elimina = true }
                            .azione(cancella: true)
                            .confirmationDialog("Dove sposto i suoi servizi?", isPresented: $elimina, titleVisibility: .visible) {
                                ForEach(altre) { altra in
                                    Button(altra.nome) {
                                        let fatto: Void? = modello.esegui { $0.elimina(categoria: categoria.id, spostandoIn: altra.id, $1) }
                                        if fatto != nil { chiudi() }
                                    }
                                }
                            }
                    }
                }
            }
            .elencoContabill()
            .navigationTitle(esiste ? "Categoria" : "Nuova categoria")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                BarraPannello(conferma: "Salva", attivo: !nome.isEmpty) {
                    var pulita = categoria
                    pulita.nome = nome
                    let fatto: Void? = modello.esegui { $0.categorie.metti(pulita, il: $1.adesso) }
                    if fatto != nil { chiudi() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var nome: String { categoria.nome.trimmingCharacters(in: .whitespaces) }
}

extension Tinta {
    fileprivate var nome: String {
        switch self {
        case .magenta: String(localized: "Magenta")
        case .blu: String(localized: "Blu")
        case .verde: String(localized: "Verde")
        case .ambra: String(localized: "Ambra")
        case .petrolio: String(localized: "Petrolio")
        case .terra: String(localized: "Terra")
        case .viola: String(localized: "Viola")
        case .ardesia: String(localized: "Ardesia")
        case .prugna: String(localized: "Prugna")
        case .oliva: String(localized: "Oliva")
        }
    }
}

// MARK: - Tag

struct TagView: View {
    @Environment(Modello.self) private var modello
    @State private var daRinominare: Tag?
    @State private var nome = ""

    var body: some View {
        let libro = modello.libro
        List {
            Riquadro {
                ForEach(libro.tag) { tag in
                    Button {
                        nome = tag.nome
                        daRinominare = tag
                    } label: {
                        HStack {
                            Text(tag.nome).foregroundStyle(.testo)
                            Spacer()
                            Text("\(libro.servizi.count { $0.tag.contains(tag.id) }) servizi").font(.subheadline).foregroundStyle(.testoSecondario)
                        }
                        .contentShape(.rect)
                    }
                    .swipeActions {
                        Button("Elimina", systemImage: Simbolo.elimina, role: .destructive) { modello.esegui { $0.elimina(tag: tag.id, $1) } }
                    }
                }
                NuovaVoce(suggerimento: "Nuovo tag") { testo in modello.esegui { _ = $0.tag(chiamato: testo, $1) } }
            } piede: {
                Text("I tag dicono perché o per chi paghi. Lo stesso servizio può averne più d’uno, quindi i totali per tag non si sommano tra loro.")
            }
        }
        .elencoContabill()
        .navigationTitle("Tag")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rinomina il tag", isPresented: $daRinominare.presente(), presenting: daRinominare) { tag in
            TextField("Nome", text: $nome)
            Button("Annulla", role: .cancel) {}
            Button("Salva") {
                let pulito = nome.trimmingCharacters(in: .whitespaces)
                if !pulito.isEmpty { modello.esegui { $0.tag.cambia(tag.id, il: $1.adesso) { $0.nome = pulito } } }
            }
        }
    }
}

// MARK: - Metodi di pagamento

struct MetodiView: View {
    @Environment(Modello.self) private var modello
    #if DEBUG
    @State private var aperto = Esempio.metodoAperto
    #else
    @State private var aperto: MetodoPagamento?
    #endif

    var body: some View {
        let libro = modello.libro
        List {
            if !libro.metodi.isEmpty {
                Riquadro {
                    ForEach(libro.metodi) { metodo in
                        Button { aperto = metodo } label: {
                            HStack(spacing: 12) {
                                Image(systemName: metodo.simbolo).font(.title3).foregroundStyle(.dato).frame(width: 32).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(metodo.nome).fontWeight(.semibold).foregroundStyle(.testo)
                                    Text(dettaglio(metodo)).font(.subheadline).foregroundStyle(.testoSecondario)
                                }
                                Spacer()
                                Freccia()
                            }
                            .contentShape(.rect)
                        }
                    }
                } piede: {
                    Text("Se una carta scade o cambia, qui trovi gli abbonamenti da aggiornare.")
                }
            }
        }
        .elencoContabill()
        .overlay {
            if libro.metodi.isEmpty {
                ContentUnavailableView("Nessun metodo di pagamento", systemImage: Simbolo.metodi, description: Text("Aggiungi le carte e i conti con cui paghi. Basta un nome, non serve il numero."))
                    .foregroundStyle(.testo)
            }
        }
        .navigationTitle("Metodi di pagamento")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Nuovo metodo", systemImage: Simbolo.aggiungi) { aperto = MetodoPagamento(nome: "") }
            }
        }
        .sheet(item: $aperto) { SchedaMetodo($0).environment(\.inFoglio, true) }
        #if DEBUG
        .onAppear { if Esempio.schermata == "tipo-metodo" { aperto = libro.metodi.first } }
        #endif
    }

    private func dettaglio(_ metodo: MetodoPagamento) -> String {
        let libro = modello.libro
        var parti = [metodo.tipo.nome]
        if let scadenza = metodo.scadenza { parti.append(String(localized: "scade a \(scadenza.primo.meseAnno)")) }
        if let carta = libro.dati.metodi[metodo.addebitaSu] { parti.append(String(localized: "addebita su \(carta.nome)")) }
        parti.append(String(localized: "\(libro.abbonamentiAddebitati(su: metodo.id).count) abbonamenti"))
        return parti.joined(separator: ", ")
    }
}

private struct SchedaMetodo: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.dismiss) private var chiudi
    @State private var metodo: MetodoPagamento
    @State private var elimina = false

    init(_ metodo: MetodoPagamento) { _metodo = State(initialValue: metodo) }

    var body: some View {
        let libro = modello.libro
        let esiste = libro.dati.metodi[metodo.id] != nil
        let abbonamenti = libro.abbonamentiAddebitati(su: metodo.id)
        let carte = metodo.tieneISoldi ? [] : libro.metodi.filter { $0.tieneISoldi && $0.id != metodo.id }
        let scelte: [(UUID?, String)] = [(nil, String(localized: "Non indicato"))] + carte.map { ($0.id, $0.nome) }
        NavigationStack {
            List {
                Riquadro {
                    TextField("Nome", text: $metodo.nome).fontWeight(.semibold)
                    RigaScelta("Tipo", MetodoPagamento.Tipo.allCases.map { ($0, $0.nome) }, $metodo.tipo, simbolo: { $0.simbolo })
                    Toggle(isOn: Binding { metodo.scadenza != nil } set: { metodo.scadenza = $0 ? MeseCivile(libro.oggi).aggiungendo(12) : nil }) {
                        Text("Ha una scadenza").foregroundStyle(.testoSecondario)
                    }
                    if let scadenza = metodo.scadenza { SceltaMese(mese: Binding { scadenza } set: { metodo.scadenza = $0 }, daAnno: min(scadenza.anno, libro.oggi.anno)) }
                } piede: {
                    Text("Per esempio il nome della banca o le ultime cifre della carta. Non serve il numero intero.")
                }
                if !carte.isEmpty {
                    Riquadro {
                        RigaScelta("Addebita su", scelte, $metodo.addebitaSu, vuoto: String(localized: "Non indicato"))
                    } piede: {
                        Text("Se quella carta scade, tra gli abbonamenti da aggiornare trovi anche quelli pagati da qui.")
                    }
                }
                if !abbonamenti.isEmpty {
                    Riquadro {
                        Button {
                            chiudi()
                            navigazione.apri(.metodo(metodo.id))
                        } label: {
                            HStack {
                                Text("Vedi i \(abbonamenti.count) abbonamenti").azione()
                                Spacer()
                                Freccia()
                            }
                        }
                    }
                }
                if esiste {
                    Riquadro {
                        Button("Elimina metodo", role: .destructive) { elimina = true }
                            .azione(cancella: true)
                            .confirmationDialog("Con che cosa lo sostituisco?", isPresented: $elimina, titleVisibility: .visible) {
                                ForEach(libro.metodi.filter { $0.id != metodo.id }) { altro in Button(altro.nome) { togli(sostituendoCon: altro.id) } }
                                Button("Con nessuno", role: .destructive) { togli(sostituendoCon: nil) }
                            } message: {
                                Text("Gli addebiti passati restano pagati con questo metodo.")
                            }
                    }
                }
            }
            .elencoContabill()
            .navigationTitle(esiste ? "Metodo di pagamento" : "Nuovo metodo")
            #if DEBUG
            .navigationDestination(isPresented: .constant(Esempio.schermata == "tipo-metodo")) {
                ElencoDiValori(titolo: "Tipo", voci: MetodoPagamento.Tipo.allCases.map { ($0, $0.nome) }, simbolo: { $0.simbolo }, scelta: $metodo.tipo)
            }
            #endif
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                BarraPannello(conferma: "Salva", attivo: !nome.isEmpty) {
                    var pulito = metodo
                    pulito.nome = nome
                    let fatto: Void? = modello.esegui { $0.salva(metodo: pulito, $1) }
                    if fatto != nil { chiudi() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var nome: String { metodo.nome.trimmingCharacters(in: .whitespaces) }

    private func togli(sostituendoCon altro: UUID?) {
        let fatto: Void? = modello.esegui { $0.elimina(metodo: metodo.id, sostituendoCon: altro, $1) }
        if fatto != nil { chiudi() }
    }
}

/// Mese e anno, come sulle carte.
private struct SceltaMese: View {
    @Binding var mese: MeseCivile
    let daAnno: Int

    var body: some View {
        HStack {
            Text("Scade a fine").foregroundStyle(.testoSecondario)
            Spacer()
            Picker("Mese", selection: Binding { mese.mese } set: { mese = MeseCivile(anno: mese.anno, mese: $0) ?? mese }) {
                ForEach(0..<12, id: \.self) { posto in
                    Text(MeseCivile(anno: mese.anno, mese: posto + 1)?.primo.istante().formatted(.dateTime.month(.wide)) ?? "").tag(posto + 1)
                }
            }
            Picker("Anno", selection: Binding { mese.anno } set: { mese = MeseCivile(anno: $0, mese: mese.mese) ?? mese }) {
                ForEach(daAnno...(daAnno + 15), id: \.self) { Text(verbatim: String($0)).tag($0) }
            }
        }
        .labelsHidden()
    }
}

/// Gli abbonamenti ancora aperti che finiscono su un metodo, anche tramite uno collegato:
/// serve quando la carta cambia.
struct AbbonamentiDelMetodo: View {
    @Environment(Modello.self) private var modello
    let id: UUID

    var body: some View {
        let libro = modello.libro
        let voci = libro.abbonamentiAperti(con: id)
        let collegati = libro.metodiCollegati(a: id)
        let tutti = libro.abbonamentiAddebitati(su: id)
        List {
            if !voci.isEmpty {
                Riquadro {
                    ForEach(voci) { voce in
                        RigaCheApre(voce.servizio.id, da: Riga(.metodo, voce.id)) { RigaAbbonamento(voce: voce, libro: libro) }
                    }
                } piede: {
                    Text("Aggiorna la carta sul sito di ogni servizio, poi spostali qui sotto.")
                }
            }
            ForEach(collegati) { collegato in
                let sue = libro.abbonamentiAperti(con: collegato.id)
                if !sue.isEmpty {
                    Riquadro(Text("Tramite \(collegato.nome)")) {
                        ForEach(sue) { voce in
                            RigaCheApre(voce.servizio.id, da: Riga(.metodo, voce.id)) { RigaAbbonamento(voce: voce, libro: libro) }
                        }
                    } piede: {
                        Text("Qui basta aggiornare il pagamento su \(collegato.nome).")
                    }
                }
            }
            // Un metodo collegato può passare solo a una carta o a un conto.
            let altri = libro.metodi.filter { $0.id != id && (!voci.isEmpty || $0.tieneISoldi) }
            if !tutti.isEmpty, !altri.isEmpty {
                Riquadro {
                    Menu("Sposta tutti su un altro metodo") {
                        ForEach(altri) { altro in
                            Button(altro.nome) { withAnimation { modello.esegui { $0.sposta(metodo: id, su: altro.id, $1) } } }
                        }
                    }
                    .azione()
                }
            }
        }
        .elencoContabill()
        .overlay { if tutti.isEmpty { ContentUnavailableView("Nessun abbonamento con questo metodo", systemImage: Simbolo.metodi).foregroundStyle(.testo) } }
        .navigationTitle(libro.nomeMetodo(id) ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}
