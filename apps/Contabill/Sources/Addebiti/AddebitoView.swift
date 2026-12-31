import ContabillCore
import SwiftUI

/// Un addebito da controllare, correggere o aggiungere a mano, anche come rimborso.
struct AddebitoView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.dismiss) private var chiudi

    private let id: UUID?
    private let servizio: UUID
    private let abbonamento: UUID?
    private let daConfermare: Bool
    private let originale: ImportoEstero?
    @State private var data: DataCivile
    @State private var importo: String
    @State private var rimborso: Bool
    @State private var metodo: UUID?
    @State private var tag: Set<UUID>
    @State private var nota: String
    @State private var chiediElimina = false

    /// Un addebito già in elenco.
    init(id: UUID) {
        let addebito = Modello.condiviso.libro.dati.addebiti[id]
        self.id = id
        servizio = addebito?.servizio ?? UUID()
        abbonamento = addebito?.abbonamento
        daConfermare = addebito?.stato == .presunto
        originale = addebito?.costo.originale
        let centesimi = addebito?.costo.euro.centesimi ?? 0
        _data = State(initialValue: addebito?.data ?? Modello.condiviso.libro.oggi)
        _importo = State(initialValue: Bozza.scritto(abs(centesimi)))
        _rimborso = State(initialValue: centesimi < 0)
        _metodo = State(initialValue: addebito?.metodo)
        _tag = State(initialValue: addebito?.tag ?? [])
        _nota = State(initialValue: addebito?.nota ?? "")
    }

    /// Uno nuovo, per un servizio.
    init(servizio: UUID) {
        let libro = Modello.condiviso.libro
        id = nil
        self.servizio = servizio
        abbonamento = libro.scheda(servizio)?.principale?.id
        daConfermare = false
        originale = nil
        _data = State(initialValue: libro.oggi)
        _importo = State(initialValue: "")
        _rimborso = State(initialValue: false)
        _metodo = State(initialValue: libro.scheda(servizio)?.principale?.abbonamento.metodo)
        _tag = State(initialValue: [])
        _nota = State(initialValue: "")
    }

    var body: some View {
        let libro = modello.libro
        NavigationStack {
            List {
                Riquadro {
                    LabeledContent {
                        TextField("0,00 €", text: $importo).keyboardType(.decimalPad).fontWeight(.semibold).multilineTextAlignment(.trailing)
                    } label: {
                        Text("Importo").foregroundStyle(.testoSecondario)
                    }
                    if let originale { RigaValore(etichetta: "Prezzo originale", valore: originale.testo) }
                    DatePicker(selection: $data.comeData, displayedComponents: .date) { Text("Data").foregroundStyle(.testoSecondario) }
                    Toggle(isOn: $rimborso) { Text("È un rimborso").foregroundStyle(.testoSecondario) }
                } piede: {
                    if daConfermare {
                        Text("L’ha calcolato l’app dalla ricorrenza. Se l’importo o la data sono diversi, correggili prima di confermare.")
                    } else if rimborso {
                        Text("Un rimborso si toglie dal totale del servizio.")
                    }
                }
                Riquadro {
                    NavigationLink { SceltaMetodo(scelta: $metodo) } label: {
                        RigaValore(etichetta: "Pagato con", valore: libro.nomeMetodo(metodo) ?? String(localized: "Non indicato"))
                    }
                    NavigationLink { SceltaTag(scelti: $tag) } label: {
                        RigaValore(etichetta: "Tag", valore: libro.tag.filter { tag.contains($0.id) }.map(\.nome).joined(separator: ", ").nonVuoto ?? String(localized: "Nessuno"))
                    }
                    TextField("Nota", text: $nota, axis: .vertical).lineLimit(1...4)
                }
                if let id {
                    Riquadro {
                        Button("Vedi il servizio") {
                            chiudi()
                            navigazione.mostra(servizio: servizio)
                        }
                        .azione()
                        Button("Elimina addebito", role: .destructive) { chiediElimina = true }
                            .azione(cancella: true)
                            .confirmationDialog("Eliminare questo addebito?", isPresented: $chiediElimina, titleVisibility: .visible) {
                                Button("Elimina", role: .destructive) {
                                    let fatto: Void? = modello.esegui { $0.eliminaAddebiti([id], $1) }
                                    if fatto != nil { chiudi() }
                                }
                            } message: {
                                Text("Non verrà ricreato.")
                            }
                    }
                }
            }
            .elencoContabill()
            .navigationTitle(libro.dati.servizi[servizio]?.nome ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { BarraPannello(conferma: daConfermare ? "Conferma" : "Salva", attivo: costo != nil, azione: salva) }
        }
        .presentationDetents([.medium, .large])
    }

    private var costo: Costo? {
        guard let euro = Euro(scritto: importo), euro > .zero else { return nil }
        return Costo(rimborso ? .zero - euro : euro, originale: originale)
    }

    private func salva() {
        guard let costo else { return }
        let fatto: Void? = modello.esegui { dati, quando in
            guard let id else {
                dati.aggiungiAddebito(a: servizio, abbonamento: abbonamento, data: data, costo: costo, metodo: metodo, tag: tag, nota: nota, quando)
                return
            }
            dati.correggi(id, quando) {
                $0.data = data
                $0.costo = costo
                $0.metodo = metodo
                $0.tag = tag
                $0.nota = nota
            }
        }
        if fatto != nil { chiudi() }
    }
}

extension String {
    var nonVuoto: String? { isEmpty ? nil : self }
}
