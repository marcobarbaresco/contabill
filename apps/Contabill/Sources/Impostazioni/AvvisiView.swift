import ContabillCore
import SwiftUI
import UserNotifications

/// A che ora arrivano gli avvisi e quali sono i prossimi.
struct AvvisiView: View {
    @Environment(Modello.self) private var modello
    @Environment(\.openURL) private var apri
    @Environment(\.scenePhase) private var fase
    @State private var permesso: UNAuthorizationStatus?
    @State private var orario = Avvisi.orario
    @State private var provaInviata = false

    var body: some View {
        let libro = modello.libro
        let prossimi = libro.avvisi(massimo: 8)
        List {
            Riquadro {
                switch permesso {
                case .denied:
                    Button("Attivali nelle impostazioni del telefono") {
                        if let pagina = URL(string: UIApplication.openNotificationSettingsURLString) { apri(pagina) }
                    }
                    .azione()
                case .notDetermined:
                    Button("Attiva gli avvisi") { Task { await Avvisi.chiediPermesso(); await aggiorna() } }.azione()
                default:
                    DatePicker(selection: ora, displayedComponents: .hourAndMinute) { Text("Ora degli avvisi").foregroundStyle(.testoSecondario) }
                    Button("Mandami un avviso di prova") {
                        Task { provaInviata = await Avvisi.prova() }
                    }
                    .azione()
                }
            } piede: {
                if permesso == .denied {
                    Text("Ora sono disattivati: Contabill non può avvisarti prima dei rinnovi.").foregroundStyle(.scadenza)
                } else if provaInviata {
                    Text("Arriva tra cinque secondi. Se torni alla schermata Home lo vedi come gli altri.")
                } else {
                    Text("Quanto prima lo scegli in ogni abbonamento. Quelli in ore arrivano all’ora calcolata, non a questa.")
                }
            }
            if !prossimi.isEmpty {
                Riquadro(Text("I prossimi")) {
                    ForEach(prossimi) { avviso in
                        let testi = Avvisi.testi(avviso, libro)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(avviso.minuti == nil ? avviso.giorno.relativa(oggi: libro.oggi) : Avvisi.quandoArriva(avviso).conIniziale).font(.footnote.weight(.semibold)).foregroundStyle(.dato)
                            Text(testi.titolo).fontWeight(.semibold).foregroundStyle(.testo)
                            Text(testi.testo).font(.subheadline).foregroundStyle(.testoSecondario)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .elencoContabill()
        .navigationTitle("Avvisi")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: fase) { await aggiorna() }
    }

    private func aggiorna() async { permesso = await Avvisi.permesso }

    private var ora: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: orario / 60, minute: orario % 60, second: 0, of: Date()) ?? Date()
        } set: { nuova in
            let parti = Calendar.current.dateComponents([.hour, .minute], from: nuova)
            orario = (parti.hour ?? 9) * 60 + (parti.minute ?? 0)
            Avvisi.orario = orario
            modello.aggiornaTelefono()
        }
    }
}
