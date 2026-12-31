import ContabillCore
import SwiftUI

/// Tutto su un servizio: quanto è costato da sempre, quando si rinnova, entro
/// quando disdire, come è cambiato il prezzo.
struct ServizioView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione
    let id: UUID

    var body: some View {
        if let scheda = modello.libro.scheda(id) {
            contenuto(scheda)
        } else {
            // Può succedere aprendo un avviso di un servizio appena eliminato.
            ContentUnavailableView("Questo servizio non c’è più", systemImage: Simbolo.abbonamenti)
        }
    }

    private func contenuto(_ scheda: SchedaServizio) -> some View {
        let libro = modello.libro
        return List {
            testata(scheda)
            speso(scheda)
            if let principale = scheda.principale { condizioni(principale, scheda.termine, libro) }
            if scheda.prezzi.count > 1, let principale = scheda.principale { storicoPrezzi(scheda.prezzi, principale.id) }
            ultimiAddebiti(scheda)
            if !scheda.altri.isEmpty { altriPeriodi(scheda.altri) }
            if !scheda.servizio.note.isEmpty { Riquadro(Text("Note")) { Text(scheda.servizio.note).textSelection(.enabled) } }
            if case .terminato? = scheda.principale?.stato {} else {
                Riquadro { CollegamentoDisdetta(servizio: scheda.servizio) }
            }
        }
        .elencoContabill()
        #if DEBUG
        .defaultScrollAnchor(Esempio.dalFondo ? .bottom : nil)
        #endif
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Altre azioni", systemImage: Simbolo.altro) {
                    if let principale = scheda.principale { AzioniAbbonamento(voce: principale) }
                    Divider()
                    Button("Aggiungi un addebito", systemImage: Simbolo.aggiungi) { navigazione.pannello = .nuovoAddebito(servizio: id) }
                }
            }
            if let principale = scheda.principale {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Modifica") { navigazione.pannello = .modifica(principale.id) }.fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: Testata

    private func testata(_ scheda: SchedaServizio) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Tessera(scheda.servizio.nome, scheda.categoria?.tinta, lato: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scheda.servizio.nome).font(.title.bold()).foregroundStyle(.testo)
                        Text(sottotitolo(scheda)).font(.subheadline).foregroundStyle(.testoSecondario)
                    }
                }
                if !scheda.tag.isEmpty {
                    AFlusso { ForEach(scheda.tag) { Pillola(testo: $0.nome) } }.foregroundStyle(.testo)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
        }
    }

    private func sottotitolo(_ scheda: SchedaServizio) -> String {
        let categoria = scheda.categoria?.nome
        let stato: String? = switch scheda.principale?.stato {
        case .attivo: scheda.dal.map { String(localized: "attivo da \($0.meseAnno)") }
        case .inProva(let fino): String(localized: "in prova fino \(fino.conAl)")
        case .inPausa(let fino?): String(localized: "in pausa, riprende \(fino.conArticolo)")
        case .inPausa(nil): String(localized: "in pausa")
        case .disdetto(let fino): String(localized: "disdetto, attivo fino \(fino.conAl)")
        case .terminato(let il): String(localized: "terminato \(il.conArticolo)")
        case nil: nil
        }
        return [categoria, stato].compactMap(\.self).joined(separator: ", ").conIniziale
    }

    // MARK: Totale

    private func speso(_ scheda: SchedaServizio) -> some View {
        let massimo = scheda.anni.map(\.totale.centesimi).max() ?? 0
        return Riquadro {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(scheda.speso.addebitato.testo).font(.largeTitle.bold()).cifra()
                    Text("Speso da sempre, in \(scheda.speso.avvenuti) addebiti").font(.subheadline).foregroundStyle(.testoSecondario)
                }
                .accessibilityElement(children: .combine)
                ForEach(scheda.anni.prefix(5), id: \.anno) { voce in
                    BarraAnno(anno: voce.anno, totale: voce.totale, quota: massimo > 0 ? Double(max(0, voce.totale.centesimi)) / Double(massimo) : 0,
                              corrente: voce.anno == modello.libro.oggi.anno)
                }
            }
            .padding(.vertical, 6)
            if scheda.speso.daConfermare != .zero {
                let quali = scheda.addebiti.filter { $0.stato == .daConfermare }.map(\.id)
                HStack {
                    Text("\(scheda.speso.daConfermare.testo) da confermare").foregroundStyle(.testoSecondario)
                    Spacer()
                    Button("Conferma tutti") { withAnimation { modello.esegui { $0.conferma(quali, $1) } } }.buttonStyle(.tenue)
                }
            }
        }
    }

    // MARK: Condizioni

    @ViewBuilder private func condizioni(_ voce: VoceAbbonamento, _ termine: TermineDisdetta?, _ libro: Libro) -> some View {
        let oggi = libro.oggi
        Riquadro {
            if let prossimo = voce.prossimo, let costo = voce.costo {
                RigaValore(etichetta: "Prossimo rinnovo", valore: "\(prossimo.breve(oggi: oggi)), \(costo.euro.testo)")
                if let originale = costo.originale { RigaValore(etichetta: "Prezzo originale", valore: originale.testo) }
            } else if let costo = voce.costo {
                RigaValore(etichetta: "Prezzo", valore: "\(costo.euro.testo) \(voce.abbonamento.frequenza.dopoIlPrezzo)")
            }
            if voce.abbonamento.frequenza != .mensile {
                RigaValore(etichetta: "Si rinnova", valore: voce.abbonamento.frequenza.nome)
            }
            if let termine {
                RigaValore(etichetta: "Disdici entro", valore: termine.entro.breve(oggi: oggi), colore: .scadenza)
            }
            if let metodo = libro.nomeMetodo(voce.abbonamento.metodo) { RigaValore(etichetta: "Pagato con", valore: metodo) }
            RigaValore(etichetta: "Avviso", valore: anticipoScritto(voce.abbonamento.avviso))
        }
    }

    // MARK: Prezzi

    private func storicoPrezzi(_ prezzi: [PuntoPrezzo], _ abbonamento: UUID) -> some View {
        Riquadro(Text("Storico prezzi")) {
            NavigationLink(value: Destinazione.prezzi(abbonamento)) {
                GraficoPrezzi(prezzi: Array(prezzi.suffix(3))).padding(.vertical, 4)
            }
            .navigationLinkIndicatorVisibility(.hidden)
        }
    }

    // MARK: Addebiti

    @ViewBuilder private func ultimiAddebiti(_ scheda: SchedaServizio) -> some View {
        if !scheda.addebiti.isEmpty {
            Riquadro(Text("Ultimi addebiti")) {
                ForEach(scheda.addebiti.prefix(3)) { voce in
                    Button { navigazione.pannello = .addebito(voce.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(voce.data.completa).foregroundStyle(.testoSecondario)
                                if voce.stato == .daConfermare { Text("Da confermare").font(.footnote).foregroundStyle(.testoSecondario) }
                            }
                            Spacer()
                            ImportoConNota(importo: voce.euro.testo)
                        }
                        .contentShape(.rect)
                    }
                }
                if scheda.addebiti.count > 3 {
                    Button("Vedi tutti") {
                        var filtro = Filtro(.sempre)
                        filtro.servizi = [id]
                        navigazione.mostraAddebiti(filtro)
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func altriPeriodi(_ periodi: [VoceAbbonamento]) -> some View {
        Riquadro(Text("Altri periodi")) {
            ForEach(periodi) { periodo in
                Button { navigazione.pannello = .modifica(periodo.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(intervallo(periodo.abbonamento)).foregroundStyle(.testo)
                            Text(periodo.abbonamento.frequenza.nome).font(.subheadline).foregroundStyle(.testoSecondario)
                        }
                        Spacer()
                        ImportoConNota(importo: periodo.costo?.euro.testo ?? "")
                    }
                    .contentShape(.rect)
                }
            }
        }
    }

    private func intervallo(_ abbonamento: Abbonamento) -> String {
        guard let fine = abbonamento.attivoFino else { return String(localized: "Da \(abbonamento.inizio.meseAnno)") }
        return "\(abbonamento.inizio.meseAnno) – \(fine.meseAnno)".conIniziale
    }
}

private struct BarraAnno: View {
    let anno: Int
    let totale: Euro
    let quota: Double
    let corrente: Bool

    var body: some View {
        HStack(spacing: 14) {
            Text(verbatim: String(anno)).foregroundStyle(.testoSecondario).monospacedDigit()
            GeometryReader { spazio in
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(corrente ? Color.dato : .barra)
                    .frame(width: max(4, spazio.size.width * quota), height: 12)
                    .frame(maxHeight: .infinity)
            }
            .frame(height: 22)
            Text(totale.testo).fontWeight(.semibold).monospacedDigit().foregroundStyle(.testo).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Il prezzo a gradini: ogni gradino è una variazione, con la sua data.
private struct GraficoPrezzi: View {
    let prezzi: [PuntoPrezzo]
    @ScaledMetric(relativeTo: .subheadline) private var scala: CGFloat = 1

    var body: some View {
        let scala = min(scala, 1.4)
        GeometryReader { spazio in
            let passo = spazio.size.width / CGFloat(prezzi.count)
            let minimo = prezzi.map(\.costo.euro.centesimi).min() ?? 0, massimo = prezzi.map(\.costo.euro.centesimi).max() ?? 0
            let sopra = 26 * scala
            func y(_ prezzo: PuntoPrezzo) -> CGFloat {
                massimo == minimo ? sopra + 13 : sopra + 26 * (1 - CGFloat(prezzo.costo.euro.centesimi - minimo) / CGFloat(massimo - minimo))
            }
            Path { linea in
                for (numero, prezzo) in prezzi.enumerated() {
                    let da = CGPoint(x: CGFloat(numero) * passo + (numero == 0 ? 2 : 0), y: y(prezzo))
                    if numero == 0 { linea.move(to: da) } else { linea.addLine(to: da) }
                    linea.addLine(to: CGPoint(x: CGFloat(numero + 1) * passo - (numero == prezzi.count - 1 ? 2 : 0), y: y(prezzo)))
                }
            }
            .stroke(.dato, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

            ForEach(Array(prezzi.enumerated()), id: \.element.id) { numero, prezzo in
                let x = CGFloat(numero) * passo + (numero == 0 ? 2 : 8)
                HStack(spacing: 6) {
                    Text(prezzo.costo.euro.testo).foregroundStyle(.testo)
                    if let variazione = prezzo.variazione {
                        Text(variazione.variazione).foregroundStyle(variazione > 0 ? .scadenza : .dato)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .fixedSize()
                .modifier(DaSinistra())
                .offset(x: x, y: y(prezzo) - 26 * scala)
                Text(prezzo.dal.meseAnno.conIniziale)
                    .font(.footnote).foregroundStyle(.testoSecondario).fixedSize()
                    .modifier(DaSinistra())
                    .offset(x: CGFloat(numero) * passo + (numero == 0 ? 2 : 0), y: sopra + 26 + 10)
            }
        }
        .frame(height: 26 * scala + 26 + 10 + 20 * scala)
        .accessibilityElement()
        .accessibilityLabel(Text("Storico prezzi"))
        .accessibilityValue(Text(descrizione))
    }

    private var descrizione: String {
        prezzi.map { "\($0.dal.meseAnno), \($0.costo.euro.testo)" + ($0.variazione.map { ", \($0.variazione)" } ?? "") }.joined(separator: ". ")
    }
}

/// Mette la vista con l'angolo in alto a sinistra nell'origine.
private struct DaSinistra: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
