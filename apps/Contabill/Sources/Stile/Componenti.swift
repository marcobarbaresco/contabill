import ContabillCore
import SwiftUI

// MARK: - Elenchi

extension View {
    /// L'aspetto comune di elenchi e moduli: stile di sistema, sfondo della palette.
    func elencoContabill() -> some View { modifier(ElencoContabill()) }

    /// Un testo grande con cifre: larghezza fissa e, se serve, un po' più piccolo.
    func cifra(_ colore: Color = .testo) -> some View {
        monospacedDigit().foregroundStyle(colore).minimumScaleFactor(0.6).lineLimit(1)
    }
}

private struct ElencoContabill: ViewModifier {
    @Environment(\.inFoglio) private var inFoglio

    func body(content: Content) -> some View {
        content
            .listStyle(.insetGrouped)
            .listSectionSpacing(18)
            .scrollContentBackground(.hidden)
            .background(inFoglio ? Color.sfondoFoglio : .sfondo)
            .foregroundStyle(.testo)
            .contentMargins(.top, 8, for: .scrollContent)
    }
}

/// Una sezione di un elenco, con il fondo delle schede e il titolo in grassetto.
struct Riquadro<Contenuto: View, Piede: View>: View {
    @Environment(\.inFoglio) private var inFoglio
    private let titolo: Text?
    private let valore: String?
    private let contenuto: Contenuto
    private let piede: Piede

    init(_ titolo: Text? = nil, valore: String? = nil, @ViewBuilder contenuto: () -> Contenuto, @ViewBuilder piede: () -> Piede) {
        self.titolo = titolo
        self.valore = valore
        self.contenuto = contenuto()
        self.piede = piede()
    }

    var body: some View {
        Section {
            contenuto
                .listRowBackground(inFoglio ? Color.superficieFoglio : .superficie)
                .listRowSeparatorTint(inFoglio ? Color.separatoreFoglio : .separatoreChiaro)
        } header: {
            if let titolo {
                HStack(alignment: .firstTextBaseline) {
                    titolo.font(.title3.bold()).foregroundStyle(.testo)
                    Spacer()
                    if let valore {
                        Text(valore).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(.testoSecondario)
                    }
                }
                .textCase(nil)
                .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
        } footer: {
            piede.font(.subheadline).foregroundStyle(.testoSecondario).listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 0, trailing: 4))
        }
    }
}

extension Riquadro where Piede == EmptyView {
    init(_ titolo: Text? = nil, valore: String? = nil, @ViewBuilder contenuto: () -> Contenuto) {
        self.init(titolo, valore: valore, contenuto: contenuto) { EmptyView() }
    }
}

/// Un contenuto senza scheda in cima a un elenco. Sta nel titolo di una sezione
/// vuota perché le righe vengono tagliate dagli angoli arrotondati.
struct Testata<Contenuto: View>: View {
    @ViewBuilder let contenuto: Contenuto

    var body: some View {
        Section {} header: {
            contenuto
                .frame(maxWidth: .infinity, alignment: .leading)
                .textCase(nil)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
        }
    }
}

/// Una cifra grande in cima a un elenco, con la sua spiegazione.
struct Intestazione: View {
    let cifra: String
    let nota: String

    var body: some View {
        Testata {
            VStack(alignment: .leading, spacing: 2) {
                Text(cifra).font(.title.bold()).cifra(.dato)
                Text(nota).font(.subheadline).foregroundStyle(.testoSecondario)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Etichetta a sinistra, valore in evidenza a destra.
struct RigaValore: View {
    let etichetta: LocalizedStringKey
    let valore: String
    var colore: Color = .testo

    var body: some View {
        LabeledContent {
            Text(valore).fontWeight(.semibold).monospacedDigit().foregroundStyle(colore).multilineTextAlignment(.trailing)
        } label: {
            Text(etichetta).foregroundStyle(.testoSecondario)
        }
        .frame(minHeight: 28)
    }
}

/// La freccia delle righe che aprono qualcosa, quando la riga è un pulsante.
struct Freccia: View {
    var body: some View {
        Image(systemName: Simbolo.destra).font(.footnote.weight(.bold)).foregroundStyle(.freccia).accessibilityHidden(true)
    }
}

/// Il colore di una categoria.
struct Pallino: View {
    let tinta: Tinta

    var body: some View {
        Circle().fill(tinta.fondo).frame(width: 12, height: 12).accessibilityHidden(true)
    }
}

// MARK: - Servizi

/// Le iniziali del servizio, con la tinta della categoria. Niente loghi: così non
/// c'è un problema di marchi se un giorno l'app viene pubblicata.
struct Tessera: View {
    let nome: String
    let tinta: Tinta
    var lato: CGFloat = 38
    @ScaledMetric(relativeTo: .body) private var scala: CGFloat = 1

    init(_ nome: String, _ tinta: Tinta?, lato: CGFloat = 38) {
        self.nome = nome
        self.tinta = tinta ?? .ardesia
        self.lato = lato
    }

    init(_ servizio: UUID, in libro: Libro, lato: CGFloat = 38) {
        self.init(libro.dati.servizi[servizio]?.nome ?? "", libro.categoria(di: servizio)?.tinta, lato: lato)
    }

    private var iniziali: String {
        let prime = nome.filter { $0.isLetter || $0.isNumber }.prefix(2)
        // «iCloud» resta iC, «ho.» diventa Ho.
        return prime.dropFirst().first?.isUppercase == true ? String(prime) : String(prime).conIniziale
    }

    var body: some View {
        let misura = lato * min(scala, 1.4)
        Text(iniziali)
            .font(.system(size: misura * 0.4, weight: .bold))
            .foregroundStyle(tinta.testo)
            .frame(width: misura, height: misura)
            .background(tinta.fondo, in: .rect(cornerRadius: misura * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// La riga comune a tutti gli elenchi: tessera, nome, dettaglio e importo.
struct RigaServizio<Coda: View>: View {
    let nome: String
    let tinta: Tinta?
    let dettaglio: String
    var urgente = false
    var spento = false
    @ViewBuilder let coda: Coda
    @Environment(\.dynamicTypeSize) private var grandezza

    var body: some View {
        // Con i caratteri molto grandi l'importo va sotto il nome.
        let sopraSotto = grandezza.isAccessibilitySize
        let disposizione = sopraSotto ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 0))
        HStack(alignment: sopraSotto ? .top : .center, spacing: 12) {
            Tessera(nome, tinta)
            disposizione {
                VStack(alignment: .leading, spacing: 1) {
                    Text(nome).fontWeight(.semibold).foregroundStyle(spento ? .testoSecondario : .testo)
                    Text(dettaglio).font(.subheadline).foregroundStyle(urgente ? .scadenza : .testoSecondario)
                }
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                if !sopraSotto { Spacer(minLength: 8) }
                coda
            }
        }
        .contentShape(.rect)
    }
}

/// L'importo a destra, con una nota sotto.
struct ImportoConNota: View {
    let importo: String
    var nota: String?
    var spento = false
    @Environment(\.dynamicTypeSize) private var grandezza

    var body: some View {
        VStack(alignment: grandezza.isAccessibilitySize ? .leading : .trailing, spacing: 1) {
            Text(importo).fontWeight(.semibold).monospacedDigit().foregroundStyle(spento ? .testoSecondario : .testo)
            if let nota { Text(nota).font(.subheadline).foregroundStyle(.testoSecondario) }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

// MARK: - Pulsanti e tag

extension View {
    /// Un'azione scritta su una riga: corallo perché si tocca, rossa se cancella.
    func azione(cancella: Bool = false) -> some View { modifier(Azione(cancella: cancella)) }
}

private struct Azione: ViewModifier {
    @Environment(\.isEnabled) private var attiva
    let cancella: Bool

    func body(content: Content) -> some View {
        content.fontWeight(.semibold).foregroundStyle(cancella ? Color.red : .accentColor).opacity(attiva ? 1 : 0.45)
    }
}

/// Il pulsante che conclude un pannello, in alto a destra.
struct PulsantePrincipale: View {
    let titolo: LocalizedStringKey
    var attivo = true
    let azione: () -> Void
    @Environment(\.suAccentoFisso) private var colore

    var body: some View {
        Button(action: azione) { Text(titolo).fontWeight(.semibold).foregroundStyle(attivo ? colore : .testoSecondario) }
            .buttonStyle(.glassProminent)
            .tint(.accentColor)
            .disabled(!attivo)
    }
}

/// Una pillola con del testo, per i tag.
struct Pillola: View {
    let testo: String
    @Environment(\.inFoglio) private var inFoglio
    var suScheda = false

    var body: some View {
        Text(testo)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(suScheda || inFoglio ? Color.tenue : .superficie, in: .capsule)
    }
}

/// Un pulsante dentro una scheda: visibile, ma meno dell'azione principale.
struct StileTenue: ButtonStyle {
    var testo: Color = .accentColor
    @Environment(\.isEnabled) private var attivo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(testo)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(.tenue, in: .capsule)
            .opacity(configuration.isPressed || !attivo ? 0.55 : 1)
            .contentShape(.capsule)
    }
}

extension ButtonStyle where Self == StileTenue {
    static var tenue: StileTenue { StileTenue() }
}

/// Il pulsante principale di una schermata, nella barra in alto.
struct PulsanteAggiungi: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.suAccentoFisso) private var colore

    var body: some View {
        Button { navigazione.pannello = .nuovo(frase: "") } label: {
            Image(systemName: Simbolo.aggiungi).foregroundStyle(colore)
        }
        .buttonStyle(.glassProminent)
        .tint(.accentColor)
        .accessibilityLabel(Text("Nuovo abbonamento"))
    }
}

/// Dispone le pillole una dopo l'altra e va a capo quando serve.
nonisolated struct AFlusso: Layout {
    var spazio: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let righe = disponi(subviews, larghezza: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? righe.larghezza, height: righe.altezza)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let righe = disponi(subviews, larghezza: bounds.width)
        for (vista, punto) in zip(subviews, righe.punti) {
            vista.place(at: CGPoint(x: bounds.minX + punto.x, y: bounds.minY + punto.y), proposal: .unspecified)
        }
    }

    private func disponi(_ viste: Subviews, larghezza: CGFloat) -> (punti: [CGPoint], larghezza: CGFloat, altezza: CGFloat) {
        var punti: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, alta: CGFloat = 0, piuLarga: CGFloat = 0
        for vista in viste {
            let misura = vista.sizeThatFits(.unspecified)
            if x > 0, x + misura.width > larghezza {
                x = 0
                y += alta + spazio
                alta = 0
            }
            punti.append(CGPoint(x: x, y: y))
            x += misura.width + spazio
            alta = max(alta, misura.height)
            piuLarga = max(piuLarga, x - spazio)
        }
        return (punti, piuLarga, y + alta)
    }
}

// MARK: - Collegamenti

extension Binding where Value == DataCivile {
    /// Per i selettori di data di sistema.
    var comeData: Binding<Date> {
        Binding<Date> { wrappedValue.istante() } set: { wrappedValue = DataCivile($0) }
    }
}

extension Binding {
    /// Vero finché c'è un valore. Chiudendo, il valore torna vuoto.
    func presente<Dentro: Sendable>() -> Binding<Bool> where Value == Dentro? {
        Binding<Bool> { wrappedValue != nil } set: { if !$0 { wrappedValue = nil } }
    }
}
