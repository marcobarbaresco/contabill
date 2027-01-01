import ContabillCore
import SwiftUI

// Le schermate da cui si sceglie il valore di un campo.

/// Una riga che apre un elenco di valori e mostra quello scelto.
struct RigaScelta<Valore: Hashable>: View {
    private let etichetta: LocalizedStringKey
    private let voci: [(valore: Valore, nome: String)]
    private let vuoto: String
    private let simbolo: ((Valore) -> String)?
    @Binding private var scelta: Valore

    init(_ etichetta: LocalizedStringKey, _ voci: [(Valore, String)], _ scelta: Binding<Valore>, vuoto: String = "", simbolo: ((Valore) -> String)? = nil) {
        self.etichetta = etichetta
        self.voci = voci.map { (valore: $0.0, nome: $0.1) }
        self.vuoto = vuoto
        self.simbolo = simbolo
        _scelta = scelta
    }

    /// Per i campi facoltativi con un elenco di soli valori veri.
    init<Dentro>(_ etichetta: LocalizedStringKey, _ voci: [(Dentro, String)], _ scelta: Binding<Valore>, vuoto: String) where Valore == Dentro? {
        self.init(etichetta, voci.map { (Optional($0.0), $0.1) }, scelta, vuoto: vuoto)
    }

    var body: some View {
        NavigationLink {
            ElencoDiValori(titolo: etichetta, voci: voci, simbolo: simbolo, scelta: $scelta)
        } label: {
            RigaValore(etichetta: etichetta, valore: voci.first { $0.valore == scelta }?.nome ?? vuoto)
        }
    }
}

struct ElencoDiValori<Valore: Hashable>: View {
    @Environment(\.dismiss) private var chiudi
    let titolo: LocalizedStringKey
    let voci: [(valore: Valore, nome: String)]
    var simbolo: ((Valore) -> String)?
    @Binding var scelta: Valore

    var body: some View {
        List {
            Riquadro {
                ForEach(voci, id: \.valore) { voce in
                    RigaSpunta(nome: voce.nome, simbolo: simbolo?(voce.valore), scelta: voce.valore == scelta) {
                        scelta = voce.valore
                        chiudi()
                    }
                }
            }
        }
        .elencoContabill()
        .navigationTitle(titolo)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Una voce da toccare, con la spunta se è quella scelta.
struct RigaSpunta: View {
    let nome: String
    var simbolo: String?
    let scelta: Bool
    let azione: () -> Void

    var body: some View {
        Button(action: azione) {
            HStack {
                if let simbolo { Image(systemName: simbolo).foregroundStyle(.dato).frame(width: 30, alignment: .leading).accessibilityHidden(true) }
                Text(nome).foregroundStyle(.testo)
                Spacer()
                if scelta { Image(systemName: Simbolo.scelto).fontWeight(.semibold).foregroundStyle(Color.accentColor) }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(scelta ? .isSelected : [])
    }
}

/// Un campo in fondo a un elenco per aggiungere una voce al volo.
struct NuovaVoce: View {
    let suggerimento: LocalizedStringKey
    let aggiungi: (String) -> Void
    @State private var testo = ""

    var body: some View {
        HStack {
            TextField(suggerimento, text: $testo).submitLabel(.done).onSubmit(conferma)
            Button("Aggiungi", action: conferma).buttonStyle(.tenue).disabled(testo.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func conferma() {
        let pulito = testo.trimmingCharacters(in: .whitespaces)
        guard !pulito.isEmpty else { return }
        aggiungi(pulito)
        testo = ""
    }
}

// MARK: - Servizio

struct SceltaServizio: View {
    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi
    @State private var testo: String
    @State private var cercando = true
    let scegli: (String, ServizioNoto?) -> Void

    init(testo: String, scegli: @escaping (String, ServizioNoto?) -> Void) {
        _testo = State(initialValue: testo)
        self.scegli = scegli
    }

    var body: some View {
        let libro = modello.libro
        let pulito = testo.trimmingCharacters(in: .whitespaces)
        let miei = libro.servizi.filter { pulito.isEmpty || $0.nome.normalizzata.contains(pulito.normalizzata) }
        let noti = pulito.isEmpty ? ServiziNoti.tutti : ServiziNoti.suggeriti(per: pulito, massimo: 20)
        let giaMiei = Set(libro.servizi.map(\.nome.normalizzata))
        let esatto = (miei.map(\.nome) + noti.map(\.nome)).contains { $0.normalizzata == pulito.normalizzata }

        List {
            if !pulito.isEmpty, !esatto {
                Riquadro {
                    Button("Usa «\(pulito)»", systemImage: Simbolo.aggiungi) { fine(pulito, nil) }.azione()
                }
            }
            if !miei.isEmpty {
                Riquadro(Text("I tuoi servizi")) {
                    ForEach(miei) { servizio in
                        riga(servizio.nome, libro.categoria(di: servizio.id)) { fine(servizio.nome, nil) }
                    }
                }
            }
            Riquadro(Text("Servizi noti")) {
                ForEach(noti.filter { !giaMiei.contains($0.nome.normalizzata) }) { noto in
                    riga(noto.nome, libro.dati.categorie[noto.categoria.id]) { fine(noto.nome, noto) }
                }
            }
        }
        .elencoContabill()
        .searchable(text: $testo, isPresented: $cercando, prompt: "Nome del servizio")
        .onSubmit(of: .search) { if !pulito.isEmpty { fine(pulito, ServiziNoti.chiamato(pulito)) } }
        .navigationTitle("Servizio")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func riga(_ nome: String, _ categoria: Categoria?, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            RigaServizio(nome: nome, tinta: categoria?.tinta, dettaglio: categoria?.nome ?? "") { EmptyView() }
        }
    }

    private func fine(_ nome: String, _ noto: ServizioNoto?) {
        scegli(nome, noto)
        chiudi()
    }
}

// MARK: - Frequenza

struct SceltaFrequenza: View {
    @Environment(\.dismiss) private var chiudi
    @Binding var scelta: Frequenza

    private static let comuni: [Frequenza] = [.settimanale, Frequenza(ogni: 4, .settimana), .mensile, .bimestrale, .trimestrale, .semestrale, .annuale]

    var body: some View {
        List {
            Riquadro {
                ForEach(Self.comuni, id: \.self) { frequenza in
                    RigaSpunta(nome: frequenza.nome, scelta: frequenza == scelta) {
                        scelta = frequenza
                        chiudi()
                    }
                }
            }
            Riquadro(Text("Un’altra frequenza")) {
                Componi(testo: scelta.nome, numero: Binding { scelta.ogni } set: { scelta = Frequenza(ogni: $0, scelta.unita) },
                        unita: Binding { scelta.unita } set: { scelta = Frequenza(ogni: scelta.ogni, $0) },
                        scelte: [(.giorno, "Giorni"), (.settimana, "Settimane"), (.mese, "Mesi"), (.anno, "Anni")])
            }
        }
        .elencoContabill()
        .navigationTitle("Si rinnova")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Un valore da comporre: il numero con più e meno, l'unità scelta sotto.
private struct Componi<Unita: Hashable>: View {
    let testo: String
    @Binding var numero: Int
    @Binding var unita: Unita
    /// Con una sola unità non c'è nulla da scegliere.
    let scelte: [(valore: Unita, nome: LocalizedStringKey)]

    var body: some View {
        Stepper(value: $numero, in: 1...60) { Text(testo).fontWeight(.semibold) }
        if scelte.count > 1 {
            Picker("Unità", selection: $unita) { ForEach(scelte, id: \.valore) { Text($0.nome).tag($0.valore) } }
                .pickerStyle(.segmented)
                .labelsHidden()
        }
    }
}

// MARK: - Durate

/// Quanto prima o per quanto tempo: le durate più comuni, o una da comporre.
struct SceltaDurata: View {
    @Environment(\.dismiss) private var chiudi
    let titolo: LocalizedStringKey
    let comuni: [Durata?]
    let unita: [Durata.Unita]
    let scritta: (Durata?) -> String
    @Binding var scelta: Durata?
    /// Che cosa comporta la scelta, per esempio quando arriva il prossimo avviso.
    var spiegazione: (Durata?) -> String = { _ in "" }

    var body: some View {
        // Senza una durata scelta si compone a partire dalla più corta.
        let base = scelta.flatMap { $0.quante > 0 ? $0 : nil } ?? Durata(1, unita.contains(.giorno) ? .giorno : unita[0])
        List {
            Riquadro {
                ForEach(comuni, id: \.self) { durata in
                    RigaSpunta(nome: scritta(durata), scelta: durata == scelta) {
                        scelta = durata
                        chiudi()
                    }
                }
            }
            Riquadro(Text("Un’altra durata")) {
                Componi(testo: scritta(base), numero: Binding { base.quante } set: { scelta = Durata($0, base.unita) },
                        unita: Binding { base.unita } set: { scelta = Durata(base.quante, $0) },
                        scelte: unita.map { ($0, Self.nome($0)) })
            } piede: {
                Text(spiegazione(scelta))
            }
        }
        .elencoContabill()
        .navigationTitle(titolo)
        .navigationBarTitleDisplayMode(.inline)
    }

    private static func nome(_ unita: Durata.Unita) -> LocalizedStringKey {
        switch unita {
        case .ora: "Ore"
        case .giorno: "Giorni"
        case .settimana: "Settimane"
        case .mese: "Mesi"
        }
    }
}

// MARK: - Metodo e tag

struct SceltaMetodo: View {
    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi
    @Binding var scelta: UUID?

    var body: some View {
        List {
            Riquadro {
                RigaSpunta(nome: String(localized: "Non indicato"), scelta: scelta == nil) { scegli(nil) }
                ForEach(modello.libro.metodi) { metodo in
                    RigaSpunta(nome: metodo.nome, simbolo: metodo.simbolo, scelta: metodo.id == scelta) { scegli(metodo.id) }
                }
                NuovaVoce(suggerimento: "Nuovo metodo") { nome in
                    let nuovo = MetodoPagamento(nome: nome, tipo: .init(dalNome: nome))
                    let fatto: Void? = modello.esegui { $0.metodi.metti(nuovo, il: $1.adesso) }
                    if fatto != nil { scegli(nuovo.id) }
                }
            } piede: {
                Text("Per esempio il nome della banca o le ultime cifre della carta. Non serve il numero intero.")
            }
        }
        .elencoContabill()
        .navigationTitle("Pagato con")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func scegli(_ id: UUID?) {
        scelta = id
        chiudi()
    }
}

struct SceltaTag: View {
    @Environment(Modello.self) private var modello
    @Binding var scelti: Set<UUID>

    var body: some View {
        List {
            Riquadro {
                ForEach(modello.libro.tag) { tag in
                    RigaSpunta(nome: tag.nome, scelta: scelti.contains(tag.id)) {
                        if !scelti.insert(tag.id).inserted { scelti.remove(tag.id) }
                    }
                }
                NuovaVoce(suggerimento: "Nuovo tag") { nome in
                    if let id = modello.esegui({ $0.tag(chiamato: nome, $1) }) ?? nil { scelti.insert(id) }
                }
            } piede: {
                Text("I tag dicono perché o per chi paghi: lavoro, famiglia, da rivedere.")
            }
        }
        .elencoContabill()
        .navigationTitle("Tag")
        .navigationBarTitleDisplayMode(.inline)
    }
}
