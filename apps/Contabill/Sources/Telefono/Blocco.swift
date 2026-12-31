import LocalAuthentication
import Observation
import SwiftUI

/// Il blocco facoltativo con Face ID.
///
/// La copertura sta in una finestra a parte, sopra tutto: così nasconde anche i
/// pannelli aperti, e chi stava compilando una scheda la ritrova com'era.
@Observable
final class Blocco {
    static let condiviso = Blocco()

    private(set) var attivo: Bool
    /// Perché il blocco non si può attivare.
    private(set) var problema: String?
    /// Vero se bisogna farsi riconoscere.
    private(set) var bloccato: Bool
    /// Vero fino al primo riconoscimento: prima non si disegna nulla.
    private(set) var appenaAperta: Bool

    @ObservationIgnored private var inCorso = false
    @ObservationIgnored private var rifiutato = false
    @ObservationIgnored private var finestra: UIWindow?

    private init() {
        var acceso = UserDefaults.standard.bool(forKey: "blocco")
        #if DEBUG
        if Esempio.attivo { acceso = false }
        #endif
        attivo = acceso
        bloccato = acceso
        appenaAperta = acceso
    }

    func cambia(fase: ScenePhase) {
        // Spento il blocco non deve restare nessuna copertura, nemmeno quella messa
        // mentre compariva la richiesta di Face ID per spegnerlo.
        guard attivo else { return scopri() }
        switch fase {
        case .background:
            bloccato = true
            rifiutato = false
            copri()
        case .active where bloccato:
            copri()
            // Dopo un rifiuto si riprova solo a mano, o la richiesta tornerebbe all'infinito.
            if !rifiutato { Task { await sblocca() } }
        case .active:
            scopri()
        default:
            // Nasconde i contenuti anche tra le app recenti.
            copri()
        }
    }

    func sblocca() async {
        guard bloccato, !inCorso else { return }
        if await riconosci() {
            bloccato = false
            appenaAperta = false
            scopri()
        } else {
            rifiutato = true
        }
    }

    /// Accende o spegne il blocco. In entrambi i casi serve farsi riconoscere.
    func imposta(_ nuovo: Bool) async {
        guard nuovo != attivo else { return }
        problema = nil
        guard LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            problema = String(localized: "Prima imposta un codice nelle impostazioni del telefono.")
            return
        }
        guard await riconosci() else { return }
        attivo = nuovo
        bloccato = false
        appenaAperta = false
        scopri()
        UserDefaults.standard.set(nuovo, forKey: "blocco")
        await Spotlight.aggiorna(Modello.condiviso.libro)
    }

    /// Face ID e, se non riesce, il codice del telefono.
    private func riconosci() async -> Bool {
        inCorso = true
        defer { inCorso = false }
        let motivo = String(localized: "Per aprire Contabill")
        return (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: motivo)) == true
    }

    // MARK: Copertura

    private func copri() {
        guard finestra == nil, let scena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let nuova = UIWindow(windowScene: scena)
        nuova.windowLevel = .alert + 1
        nuova.rootViewController = UIHostingController(rootView: Copertura().environment(self))
        nuova.isHidden = false
        finestra = nuova
    }

    private func scopri() {
        finestra?.isHidden = true
        finestra = nil
    }
}

/// Ciò che si vede quando l'app è bloccata o tra le app recenti.
struct Copertura: View {
    @Environment(Blocco.self) private var blocco

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: Simbolo.lucchetto).font(.system(size: 44)).foregroundStyle(.dato).accessibilityHidden(true)
            Text(verbatim: "Contabill").font(.title.bold()).foregroundStyle(.testo)
            if blocco.bloccato {
                Button("Sblocca") { Task { await blocco.sblocca() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .foregroundStyle(.suAccento)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.sfondo)
        .ignoresSafeArea()
    }
}
