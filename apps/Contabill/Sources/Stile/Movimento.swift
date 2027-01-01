import SwiftUI

// Le animazioni dell'app. Sono poche e brevi, e con «Riduci movimento» non si vedono.

extension EnvironmentValues {
    /// Dove si ritrovano il punto toccato e la schermata che ne nasce.
    @Entry var spazioZoom: Namespace.ID?
}

extension View {
    /// La schermata si apre dal punto segnato con lo stesso identificativo. Senza un punto
    /// di partenza arriva come sempre.
    func siApre(da origine: AnyHashable?) -> some View { modifier(Apertura(origine: origine)) }

    /// Quando una di queste cifre cambia, scorre fino al nuovo valore.
    func scorrono(_ cifre: [String]) -> some View { modifier(Scorrimento(cifre: cifre)) }
}

private struct Apertura: ViewModifier {
    @Environment(\.spazioZoom) private var spazio
    @Environment(\.accessibilityReduceMotion) private var fermo
    let origine: AnyHashable?

    func body(content: Content) -> some View {
        if let origine, let spazio, !fermo {
            content.navigationTransition(.zoom(sourceID: origine, in: spazio))
        } else {
            content
        }
    }
}

private struct Scorrimento: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var fermo
    let cifre: [String]

    func body(content: Content) -> some View {
        content.animation(fermo ? nil : .snappy, value: cifre)
    }
}

/// Una riga che si apre e diventa la scheda del suo servizio.
struct RigaCheApre<Contenuto: View>: View {
    @Environment(\.spazioZoom) private var spazio
    private let servizio: UUID
    private let riga: Riga
    private let contenuto: Contenuto

    init(_ servizio: UUID, da riga: Riga, @ViewBuilder contenuto: () -> Contenuto) {
        self.servizio = servizio
        self.riga = riga
        self.contenuto = contenuto()
    }

    var body: some View {
        NavigationLink(value: Destinazione.servizio(servizio, da: riga)) {
            if let spazio {
                contenuto.matchedTransitionSource(id: AnyHashable(riga), in: spazio) { $0.background(.superficie).clipShape(.rect(cornerRadius: 12)) }
            } else {
                contenuto
            }
        }
        .navigationLinkIndicatorVisibility(.hidden)
    }
}

/// Il + nella barra di una sezione: il pannello del nuovo abbonamento nasce da qui.
struct BarraAggiungi: ToolbarContent {
    @Environment(\.spazioZoom) private var spazio
    let sezione: Sezione

    var body: some ToolbarContent {
        if let spazio {
            ToolbarItem(placement: .topBarTrailing) { PulsanteAggiungi(sezione: sezione) }
                .matchedTransitionSource(id: AnyHashable(sezione), in: spazio)
        } else {
            ToolbarItem(placement: .topBarTrailing) { PulsanteAggiungi(sezione: sezione) }
        }
    }
}
