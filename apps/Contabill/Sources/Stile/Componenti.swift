import ContabillCore
import SwiftUI

// MARK: - Elenchi

extension View {
    /// L'aspetto comune di elenchi e moduli: stile di sistema, sfondo della palette.
    func elencoContabill() -> some View { modifier(ElencoContabill()) }

    /// Un testo grande con cifre: larghezza fissa e, se serve, un po' più piccolo.
    func cifra(_ colore: Color = .testo) -> some View {
        monospacedDigit().foregroundStyle(colore).minimumScaleFactor(0.6).lineLimit(1).contentTransition(.numericText())
    }
}

private struct ElencoContabill: ViewModifier {
    @Environment(\.inFoglio) private var inFoglio

    func body(content: Content) -> some View {
        content
            .listStyle(.insetGrouped)
            .listSectionSpacing(18)
            .scrollContentBackground(.hidden)
            // Anche sotto la tastiera, altrimenti intorno a «Fine» si vede il fondo di sistema.
            .background { (inFoglio ? Color.sfondoFoglio : .sfondo).ignoresSafeArea() }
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

/// La scheda in cima a un elenco: la cifra più importante e, sotto, ciò che la compone.
struct Intestazione: View {
    let cifra: String
    let nota: String
    var cifre: [Cifra] = []

    var body: some View {
        Riquadro {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(cifra).font(.title.bold()).cifra(.dato)
                    Text(nota).font(.subheadline).foregroundStyle(.testoSecondario)
                }
                .accessibilityElement(children: .combine)
                if !cifre.isEmpty {
                    BarraParti(voci: cifre)
                    Cifre(cifre)
                }
            }
            .padding(.vertical, 6)
            .scorrono([cifra] + cifre.map(\.valore))
            .selectionDisabled()
        }
    }
}

/// Un valore con la sua etichetta sotto.
struct Cifra {
    let etichetta: Text
    let valore: String
    var colore: Color = .testo
    /// Il colore che la ritrova nella barra, e quanto è lunga la sua parte.
    var parte: (colore: Color, peso: Int)?

    init(_ etichetta: LocalizedStringKey, _ valore: String, colore: Color = .testo, parte: (colore: Color, peso: Int)? = nil) {
        self.etichetta = Text(etichetta)
        self.valore = valore
        self.colore = colore
        self.parte = parte
    }

    init(verbatim etichetta: String, _ valore: String) {
        self.etichetta = Text(verbatim: etichetta)
        self.valore = valore
    }
}

/// Di quali parti è fatto un totale, in proporzione.
private struct BarraParti: View {
    let voci: [Cifra]

    var body: some View {
        let parti = voci.compactMap(\.parte)
        let totale = parti.map(\.peso).reduce(0, +)
        // Con un rimborso più grande degli addebiti le proporzioni non hanno senso.
        if parti.count > 1, parti.allSatisfy({ $0.peso > 0 }) {
            GeometryReader { spazio in
                let libero = spazio.size.width - CGFloat(parti.count - 1) * 3
                HStack(spacing: 3) {
                    ForEach(parti.indices, id: \.self) { numero in
                        Rectangle().fill(parti[numero].colore)
                            .frame(width: numero == parti.count - 1 ? nil : max(5, libero * CGFloat(parti[numero].peso) / CGFloat(totale)))
                    }
                }
            }
            .frame(height: 12)
            .clipShape(.capsule)
            .accessibilityHidden(true)
        }
    }
}

/// Poche cifre in fila, ognuna con la sua etichetta. Dentro una frase si perderebbero.
struct Cifre: View {
    private let voci: [Cifra]
    private let colore: Color?
    private let colorino: Color

    /// `colore` vale per tutte, per esempio sulla scheda blu.
    init(_ voci: [Cifra], colore: Color? = nil, etichette: Color = .testoSecondario) {
        self.voci = voci
        self.colore = colore
        colorino = etichette
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            inFila(.title3.bold())
            inFila(.headline)
            VStack(spacing: 8) {
                ForEach(voci.indices, id: \.self) { numero in
                    HStack {
                        etichetta(voci[numero]).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        valore(voci[numero], .headline)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .scorrono(voci.map(\.valore))
    }

    private func inFila(_ carattere: Font) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(voci.indices, id: \.self) { numero in
                if numero > 0 { Spacer(minLength: 14) }
                VStack(alignment: .leading, spacing: 2) {
                    valore(voci[numero], carattere)
                    etichetta(voci[numero])
                }
                .fixedSize()
                .accessibilityElement(children: .combine)
            }
            // Due sole voci restano vicine, senza correre ai bordi.
            if voci.count < 3 { Spacer(minLength: 0) }
        }
    }

    private func valore(_ voce: Cifra, _ carattere: Font) -> some View {
        Text(voce.valore).font(carattere).monospacedDigit().foregroundStyle(colore ?? voce.colore).contentTransition(.numericText())
    }

    private func etichetta(_ voce: Cifra) -> some View {
        HStack(spacing: 5) {
            if let parte = voce.parte { Circle().fill(parte.colore).frame(width: 9, height: 9).accessibilityHidden(true) }
            voce.etichetta.font(.footnote).foregroundStyle(colorino)
        }
    }
}

/// Etichetta a sinistra, valore in evidenza a destra.
struct RigaValore: View {
    let etichetta: LocalizedStringKey
    let valore: String
    var colore: Color = .testo
    var simbolo: String?
    var bollo: Bollo?

    var body: some View {
        LabeledContent {
            HStack(spacing: 8) {
                if let simbolo { Image(systemName: simbolo).foregroundStyle(.dato).accessibilityHidden(true) }
                Text(valore).fontWeight(.semibold).monospacedDigit().foregroundStyle(colore).multilineTextAlignment(.trailing)
            }
        } label: {
            EtichettaCampo(etichetta, bollo)
        }
        .frame(minHeight: 28)
    }
}

/// Un simbolo su un quadratino colorato. Nei moduli il colore dice il gruppo, non la riga.
struct Bollo: View {
    let simbolo: String
    let tinta: Tinta
    @ScaledMetric(relativeTo: .body) private var scala: CGFloat = 1

    init(_ simbolo: String, _ tinta: Tinta) {
        self.simbolo = simbolo
        self.tinta = tinta
    }

    var body: some View {
        let lato = 29 * min(scala, 1.4)
        Image(systemName: simbolo)
            .font(.system(size: lato * 0.5, weight: .semibold))
            .foregroundStyle(tinta.testo)
            .frame(width: lato, height: lato)
            .background(tinta.fondo, in: .rect(cornerRadius: lato * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Il nome di un campo, con il suo simbolo se ne ha uno.
struct EtichettaCampo: View {
    private let titolo: LocalizedStringKey
    private let bollo: Bollo?

    init(_ titolo: LocalizedStringKey, _ bollo: Bollo? = nil) {
        self.titolo = titolo
        self.bollo = bollo
    }

    var body: some View {
        HStack(spacing: 12) {
            if let bollo { bollo }
            // Il separatore parte dal nome, anche se sotto c'è altro.
            Text(titolo).foregroundStyle(.testoSecondario).alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
    }
}

/// Con che cosa si paga, con il simbolo del tipo di metodo: accanto al nome o, nei
/// moduli, sul bollo.
struct RigaMetodo: View {
    let metodo: UUID?
    let libro: Libro
    var tinta: Tinta?

    var body: some View {
        let simbolo = metodo.flatMap { libro.dati.metodi[$0]?.simbolo }
        RigaValore(etichetta: "Pagato con", valore: libro.nomeMetodo(metodo) ?? String(localized: "Non indicato"),
                   simbolo: tinta == nil ? simbolo : nil, bollo: tinta.map { Bollo(simbolo ?? Simbolo.metodi, $0) })
    }
}

/// Tutti i tag, a capo quando serve: nessuno resta nascosto.
struct RigaTag: View {
    let nomi: [String]
    var bollo: Bollo?

    var body: some View {
        if nomi.isEmpty {
            RigaValore(etichetta: "Tag", valore: String(localized: "Nessuno"), bollo: bollo)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                EtichettaCampo("Tag", bollo)
                AFlusso { ForEach(nomi, id: \.self) { Pillola(testo: $0) } }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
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

    var body: some View {
        Text(testo)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.dato)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.dato.opacity(0.14), in: .capsule)
    }
}

/// Un pulsante dentro una scheda: visibile, ma meno dell'azione principale.
struct StileTenue: ButtonStyle {
    @Environment(\.isEnabled) private var attivo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(.tenue, in: .capsule)
            .opacity(configuration.isPressed || !attivo ? 0.55 : 1)
            .contentShape(.capsule)
    }
}

/// Un modo di cominciare, accanto al campo da scrivere: si vede più degli altri pulsanti.
struct StileIngresso: ButtonStyle {
    @Environment(\.isEnabled) private var attivo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed || !attivo ? 0.55 : 1)
            .contentShape(.rect)
    }
}

extension ButtonStyle where Self == StileTenue {
    static var tenue: StileTenue { StileTenue() }
}

/// Il pulsante principale di una schermata, nella barra in alto.
struct PulsanteAggiungi: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.suAccentoFisso) private var colore
    let sezione: Sezione

    var body: some View {
        Button { navigazione.pannello = .nuovo(frase: "", da: sezione) } label: {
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
