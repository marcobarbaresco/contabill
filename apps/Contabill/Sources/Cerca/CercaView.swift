import ContabillCore
import SwiftUI

/// La ricerca in tutto l'archivio: servizi, tag, note e importi.
struct CercaView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    @State private var testo = ""

    var body: some View {
        let libro = modello.libro
        let pulito = testo.trimmingCharacters(in: .whitespaces)
        let esito = libro.cerca(pulito)
        List {
            if pulito.isEmpty { sfoglia(libro) } else { risultati(esito, libro) }
        }
        .elencoContabill()
        .overlay { if !pulito.isEmpty, esito.vuoto { ContentUnavailableView.search(text: pulito) } }
        .navigationTitle("Cerca")
        .toolbarTitleDisplayMode(.inlineLarge)
        .searchable(text: $testo, prompt: "Servizi, tag, note o importi")
    }

    // MARK: A campo vuoto

    /// Le categorie e i tag in uso: un tocco apre i loro addebiti.
    @ViewBuilder private func sfoglia(_ libro: Libro) -> some View {
        let servizi = libro.servizi
        let categorie = libro.categorie.filter { categoria in servizi.contains { $0.categoria == categoria.id } }
        if !categorie.isEmpty {
            Riquadro(Text("Per categoria")) {
                ForEach(categorie) { categoria in
                    let quanti = servizi.count { $0.categoria == categoria.id }
                    riga(categoria.nome, categoria.tinta, quanti) { mostra(\.categorie, categoria.id) }
                }
            }
        }
        let tag = libro.tag.filter { tag in servizi.contains { $0.tag.contains(tag.id) } }
        if !tag.isEmpty {
            Riquadro(Text("Per tag")) {
                ForEach(tag) { tag in
                    let quanti = servizi.count { $0.tag.contains(tag.id) }
                    riga(tag.nome, nil, quanti) { mostra(\.tag, tag.id) }
                }
            }
        }
    }

    private func riga(_ nome: String, _ tinta: Tinta?, _ servizi: Int, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            HStack(spacing: 12) {
                if let tinta { Pallino(tinta: tinta) }
                Text(nome).foregroundStyle(.testo)
                Spacer(minLength: 4)
                Text("\(servizi) servizi").font(.subheadline).foregroundStyle(.testoSecondario)
                Freccia()
            }
            .contentShape(.rect)
        }
    }

    private func mostra(_ quale: WritableKeyPath<Filtro, Set<UUID>>, _ id: UUID) {
        var filtro = Filtro(.ultimi(12))
        filtro[keyPath: quale] = [id]
        navigazione.mostraAddebiti(filtro)
    }

    // MARK: Risultati

    @ViewBuilder private func risultati(_ esito: EsitoRicerca, _ libro: Libro) -> some View {
        if !esito.servizi.isEmpty {
            Riquadro(Text("Servizi")) {
                ForEach(esito.servizi) { servizio in
                    let speso = libro.scheda(servizio.id)?.speso.addebitato ?? .zero
                    NavigationLink(value: Destinazione.servizio(servizio.id)) {
                        RigaServizio(nome: servizio.nome, tinta: libro.categoria(di: servizio.id)?.tinta, dettaglio: libro.categoria(di: servizio.id)?.nome ?? "") {
                            ImportoConNota(importo: speso.testo, nota: String(localized: "da sempre"))
                        }
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                }
            }
        }
        if !esito.tag.isEmpty {
            Riquadro(Text("Tag")) {
                ForEach(esito.tag) { tag in
                    riga(tag.nome, nil, libro.servizi.count { $0.tag.contains(tag.id) }) { mostra(\.tag, tag.id) }
                }
            }
        }
        if !esito.addebiti.isEmpty {
            Riquadro(Text("Addebiti")) {
                ForEach(esito.addebiti) { voce in
                    Button { navigazione.pannello = .addebito(voce.id) } label: {
                        RigaServizio(nome: libro.dati.servizi[voce.servizio]?.nome ?? "", tinta: libro.categoria(di: voce.servizio)?.tinta,
                                     dettaglio: voce.nota.isEmpty ? voce.data.completa : "\(voce.data.completa), \(voce.nota)") {
                            ImportoConNota(importo: voce.euro.testo)
                        }
                    }
                }
            }
        }
    }
}
