import ContabillCore
import SwiftUI

/// Tutte le variazioni di prezzo di un abbonamento, con la possibilità di
/// aggiungerne una passata o di togliere quelle sbagliate.
struct StoricoPrezziView: View {
    @Environment(Modello.self) private var modello
    let id: UUID
    @State private var prezzo = ""
    @State private var valuta = "EUR"
    @State private var inEuro = ""
    @State private var dal = Modello.condiviso.libro.oggi

    var body: some View {
        let libro = modello.libro
        let listino = libro.listino(di: id)
        let nome = libro.dati.servizi[libro.dati.abbonamenti[id]?.servizio]?.nome ?? ""
        List {
            Riquadro {
                ForEach(Array(listino.enumerated().reversed()), id: \.element.id) { numero, voce in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(voce.dal.completa).foregroundStyle(.testo)
                            if let originale = voce.costo.originale { Text(originale.testo).font(.subheadline).foregroundStyle(.testoSecondario) }
                        }
                        Spacer()
                        if numero > 0, let variazione = variazione(listino[numero - 1], voce) {
                            Text(variazione.variazione).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(variazione > 0 ? .scadenza : .dato)
                        }
                        ImportoConNota(importo: voce.costo.euro.testo)
                    }
                    .swipeActions {
                        if listino.count > 1 {
                            Button("Elimina", systemImage: Simbolo.elimina, role: .destructive) { modello.esegui { $0.eliminaPrezzo(voce.id, $1) } }
                        }
                    }
                }
            } piede: {
                Text("Ogni addebito non ancora confermato usa il prezzo in vigore in quel giorno.")
            }
            Riquadro(Text("Aggiungi una variazione")) {
                CampoPrezzo(prezzo: $prezzo, valuta: $valuta)
                if valuta != "EUR" {
                    LabeledContent {
                        TextField("0,00 €", text: $inEuro).keyboardType(.decimalPad).fontWeight(.semibold).multilineTextAlignment(.trailing)
                    } label: {
                        Text("Addebito in euro").foregroundStyle(.testoSecondario)
                    }
                }
                DatePicker(selection: $dal.comeData, displayedComponents: .date) { Text("Dal").foregroundStyle(.testoSecondario) }
                Button("Aggiungi") { aggiungi() }.azione().disabled(costo == nil)
            }
        }
        .elencoContabill()
        .tastieraChiudibile()
        .navigationTitle(nome)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var costo: Costo? { Bozza.costo(prezzo: prezzo, valuta: valuta, inEuro: inEuro) }

    private func aggiungi() {
        guard let costo else { return }
        let fatto: Void? = modello.esegui { $0.cambiaPrezzo(di: id, a: costo, dal: dal, $1) }
        if fatto != nil {
            prezzo = ""
            inEuro = ""
        }
    }

    /// In decimi di punto percentuale.
    private func variazione(_ prima: Prezzo, _ dopo: Prezzo) -> Int? {
        let a = prima.costo.euro.centesimi, b = dopo.costo.euro.centesimi
        return a > 0 ? Int((Double(b - a) * 1_000 / Double(a)).rounded()) : nil
    }
}
