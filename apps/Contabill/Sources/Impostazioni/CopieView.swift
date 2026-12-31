import ContabillCore
import SwiftUI
import UniformTypeIdentifiers

/// Esportazione in Excel o CSV, copia di sicurezza e ripristino.
struct CopieView: View {
    @Environment(Modello.self) private var modello
    @State private var scegli = false
    @State private var letta: CopiaDiSicurezza?
    @State private var esito: LocalizedStringKey?
    @State private var problema: LocalizedStringKey?

    var body: some View {
        let libro = modello.libro
        List {
            Riquadro(Text("Esporta")) {
                ShareLink(item: FileDaCondividere.excel(libro), preview: SharePreview("Contabill")) { Etichetta("File Excel", Simbolo.esporta, azione: true) }
                ShareLink(item: FileDaCondividere.csv(libro), preview: SharePreview("Contabill")) { Etichetta("File CSV", Simbolo.esporta, azione: true) }
            } piede: {
                Text("Tutti gli addebiti da sempre. Il file Excel ha anche un foglio con gli abbonamenti.")
            }
            .disabled(libro.dati.senzaServizi)
            Riquadro(Text("Copia di sicurezza")) {
                ShareLink(item: FileDaCondividere.copia(libro), preview: SharePreview("Contabill")) { Etichetta("Crea una copia", Simbolo.esporta, azione: true) }
                    .disabled(libro.dati.senzaServizi)
                Button { scegli = true } label: { Etichetta("Ripristina da una copia", Simbolo.importa, azione: true) }
            } piede: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("La copia contiene tutto, anche categorie, tag e prezzi. Salvala su iCloud Drive o dove preferisci: serve per passare a un altro telefono o a un’altra versione dell’app.")
                    if let esito { Text(esito).foregroundStyle(.dato).fontWeight(.semibold) }
                    if let problema { Text(problema).foregroundStyle(.scadenza).fontWeight(.semibold) }
                }
            }
        }
        .elencoContabill()
        .navigationTitle("Esporta e ripristina")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $scegli, allowedContentTypes: [.json]) { leggi($0) }
        .confirmationDialog("Sostituire i dati attuali?", isPresented: $letta.presente(), titleVisibility: .visible, presenting: letta) { copia in
            Button("Ripristina", role: .destructive) {
                esito = modello.ripristina(copia) ? "Copia ripristinata." : nil
            }
        } message: { copia in
            Text("La copia è del \(DataCivile(copia.creata).completa). Servizi: \(copia.dati.servizi.quante), addebiti: \(copia.dati.addebiti.quante). Sostituirà tutto quello che c’è ora.")
        }
    }

    private func leggi(_ scelta: Result<URL, any Error>) {
        esito = nil
        problema = nil
        guard case .success(let file) = scelta else { return }
        // Il file sta fuori dall'app: va chiesto e poi restituito l'accesso.
        let aperto = file.startAccessingSecurityScopedResource()
        defer { if aperto { file.stopAccessingSecurityScopedResource() } }
        do {
            letta = try CopiaDiSicurezza(file: Data(contentsOf: file))
        } catch CopiaDiSicurezza.Errore.troppoRecente {
            problema = "Questa copia viene da una versione più recente. Aggiorna l’app e riprova."
        } catch {
            problema = "Questo file non è una copia di Contabill."
        }
    }
}
