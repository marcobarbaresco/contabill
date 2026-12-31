import ContabillCore
import SwiftUI

struct ImpostazioniView: View {
    @Environment(Modello.self) private var modello
    @Environment(Blocco.self) private var blocco

    var body: some View {
        let libro = modello.libro
        List {
            Riquadro(Text("Organizza")) {
                voce("Categorie", Simbolo.categorie, .categorie, "\(libro.categorie.count)")
                voce("Tag", Simbolo.tag, .tag, "\(libro.tag.count)")
                voce("Metodi di pagamento", Simbolo.metodi, .metodi, "\(libro.metodi.count)")
            }
            Riquadro(Text("Avvisi e protezione")) {
                voce("Avvisi", Simbolo.avvisi, .avvisi, "")
                Toggle(isOn: Binding { blocco.attivo } set: { nuovo in Task { await blocco.imposta(nuovo) } }) {
                    Etichetta("Blocca con Face ID", Simbolo.blocco)
                }
            } piede: {
                if let problema = blocco.problema {
                    Text(problema).foregroundStyle(.scadenza)
                } else {
                    Text("Con il blocco servono Face ID o il codice per aprire l’app. I widget restano vuoti e i servizi non compaiono nella ricerca del telefono.")
                }
            }
            Riquadro(Text("I tuoi dati")) {
                voce("Esporta e ripristina", Simbolo.copie, .copie, "")
            } piede: {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tutto resta sul telefono e nel backup del telefono. L’app non invia nulla.")
                    Text("Versione \(VersioneApp(info: Bundle.main.infoDictionary ?? [:]).etichetta)")
                }
            }
        }
        .elencoContabill()
        .navigationTitle("Impostazioni")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func voce(_ nome: LocalizedStringKey, _ simbolo: String, _ destinazione: Destinazione, _ valore: String) -> some View {
        NavigationLink(value: destinazione) {
            LabeledContent {
                Text(valore).foregroundStyle(.testoSecondario)
            } label: {
                Etichetta(nome, simbolo)
            }
        }
    }
}

/// Il nome di una voce con il suo simbolo. Corallo se la voce fa subito qualcosa.
struct Etichetta: View {
    private let nome: LocalizedStringKey
    private let simbolo: String
    private let azione: Bool

    init(_ nome: LocalizedStringKey, _ simbolo: String, azione: Bool = false) {
        self.nome = nome
        self.simbolo = simbolo
        self.azione = azione
    }

    var body: some View {
        if azione {
            Label(nome, systemImage: simbolo).azione()
        } else {
            Label { Text(nome).foregroundStyle(.testo) } icon: { Image(systemName: simbolo).foregroundStyle(.testoSecondario) }
        }
    }
}
