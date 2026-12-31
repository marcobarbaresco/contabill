import ContabillCore
import SwiftUI

/// Registra una disdetta già fatta: da quando non si paga più.
struct DisdettaView: View {
    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi
    let id: UUID
    @State private var fino: DataCivile

    init(id: UUID) {
        self.id = id
        let libro = Modello.condiviso.libro
        _fino = State(initialValue: libro.dati.fineSeDisdici(id, oggi: libro.oggi))
    }

    var body: some View {
        let libro = modello.libro
        let abbonamento = libro.dati.abbonamenti[id]
        let servizio = libro.dati.servizi[abbonamento?.servizio]
        NavigationStack {
            List {
                Riquadro {
                    DatePicker(selection: $fino.comeData, displayedComponents: .date) {
                        Text("Attivo fino al").foregroundStyle(.testoSecondario)
                    }
                } piede: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Da quel giorno non prevedo altri addebiti. Quanto hai speso finora resta nello storico.")
                        if let termine = abbonamento?.termineDisdetta(oggi: libro.oggi) {
                            Text("Per non pagare il rinnovo del \(termine.rinnovo.giornoMese) devi disdire entro \(termine.entro.conArticolo).").foregroundStyle(.scadenza)
                        }
                    }
                }
                if let servizio {
                    Riquadro { CollegamentoDisdetta(servizio: servizio) } piede: {
                        Text("Contabill non può disdire al posto tuo: fallo sul sito, poi torna qui e segnalo.")
                    }
                }
            }
            .elencoContabill()
            .navigationTitle(servizio?.nome ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                BarraPannello(conferma: "Ho disdetto") {
                    let fatto: Void? = modello.esegui { $0.disdici(id, attivoFino: fino, $1) }
                    if fatto != nil { chiudi() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Apre la pagina per disdire o, se non è nota, una ricerca.
struct CollegamentoDisdetta: View {
    let servizio: Servizio

    var body: some View {
        if let pagina = servizio.paginaDisdetta.flatMap(URL.init(string:)), pagina.scheme?.hasPrefix("http") == true {
            Link(destination: pagina) { Label("Apri la pagina per disdire", systemImage: Simbolo.pagina).frame(maxWidth: .infinity) }.fontWeight(.semibold)
        } else if let ricerca = ServiziNoti.ricercaDisdetta(servizio.nome) {
            Link(destination: ricerca) { Label("Cerca come disdire", systemImage: Simbolo.pagina).frame(maxWidth: .infinity) }.fontWeight(.semibold)
        }
    }
}

/// Sospende gli addebiti per un periodo.
struct PausaView: View {
    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi
    let id: UUID
    @State private var dal: DataCivile
    @State private var al: DataCivile?

    init(id: UUID) {
        self.id = id
        _dal = State(initialValue: Modello.condiviso.libro.oggi)
    }

    var body: some View {
        let libro = modello.libro
        NavigationStack {
            List {
                Riquadro {
                    DatePicker(selection: $dal.comeData, displayedComponents: .date) { Text("In pausa dal").foregroundStyle(.testoSecondario) }
                    Toggle(isOn: Binding { al != nil } set: { al = $0 ? dal.aggiungendo(mesi: 1) : nil }) {
                        Text("So quando riprende").foregroundStyle(.testoSecondario)
                    }
                    if let fine = al {
                        DatePicker(selection: Binding { fine } set: { al = $0 }.comeData, in: dal.aggiungendo(giorni: 1).istante()..., displayedComponents: .date) {
                            Text("Riprende il").foregroundStyle(.testoSecondario)
                        }
                    }
                } piede: {
                    Text("Durante la pausa non ci sono addebiti né avvisi.")
                }
            }
            .elencoContabill()
            .navigationTitle(libro.dati.servizi[libro.dati.abbonamenti[id]?.servizio]?.nome ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                BarraPannello(conferma: "Metti in pausa") {
                    let fatto: Void? = modello.esegui { $0.mettiInPausa(id, dal: dal, al: al, $1) }
                    if fatto != nil { chiudi() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// I due pulsanti in alto di ogni pannello: chiudi e conferma.
struct BarraPannello: ToolbarContent {
    @Environment(\.dismiss) private var chiudi
    let conferma: LocalizedStringKey
    var attivo = true
    let azione: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Chiudi", systemImage: Simbolo.chiudi) { chiudi() }.labelStyle(.iconOnly)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(conferma, action: azione)
                .fontWeight(.semibold)
                .foregroundStyle(.suAccento)
                .buttonStyle(.glassProminent)
                .tint(.accentColor)
                .disabled(!attivo)
        }
    }
}
