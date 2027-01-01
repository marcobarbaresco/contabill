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
            if let principale = scheda.principale { condizioni(principale, scheda, libro) }
            speso(scheda)
            if scheda.prezzi.count > 1, let principale = scheda.principale { storicoPrezzi(scheda.prezzi, principale.id) }
            ultimiAddebiti(scheda)
            if !scheda.altri.isEmpty { altriPeriodi(scheda.altri) }
            if !scheda.servizio.note.isEmpty { Riquadro(Text("Note")) { Text(scheda.servizio.note).textSelection(.enabled) } }
            if case .terminato? = scheda.principale?.stato {} else {
                Riquadro { CollegamentoDisdetta(servizio: scheda.servizio) }
            }
        }
        .elencoContabill()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Altre azioni", systemImage: Simbolo.altro) {
                    if let principale = scheda.principale { AzioniAbbonamento(voce: principale, conModifica: false) }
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
        Testata {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Tessera(scheda.servizio.nome, scheda.categoria?.tinta, lato: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scheda.servizio.nome).font(.title.bold()).foregroundStyle(.testo)
                        if let categoria = scheda.categoria {
                            HStack(spacing: 6) {
                                Pallino(tinta: categoria.tinta)
                                Text(categoria.nome).font(.subheadline).foregroundStyle(.testoSecondario)
                            }
                        }
                        if let stato = stato(scheda) { Text(stato).font(.subheadline.weight(.semibold)).foregroundStyle(.scadenza) }
                    }
                }
                if !scheda.tag.isEmpty { AFlusso { ForEach(scheda.tag) { Pillola(testo: $0.nome) } } }
            }
        }
    }

    /// Solo se non è semplicemente attivo.
    private func stato(_ scheda: SchedaServizio) -> String? {
        switch scheda.principale?.stato {
        case .inProva(let fino): String(localized: "In prova fino \(fino.conAl)")
        case .inPausa(let fino?): String(localized: "In pausa, riprende \(fino.conArticolo)")
        case .inPausa(nil): String(localized: "In pausa")
        case .disdetto(let fino): String(localized: "Disdetto, attivo fino \(fino.conAl)")
        case .terminato(let il): String(localized: "Terminato \(il.conArticolo)")
        case .attivo, nil: nil
        }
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

    @ViewBuilder private func condizioni(_ voce: VoceAbbonamento, _ scheda: SchedaServizio, _ libro: Libro) -> some View {
        let oggi = libro.oggi
        Riquadro {
            Cifre(prezzi(voce, scheda)).padding(.vertical, 6)
            if let originale = voce.costo?.originale { RigaValore(etichetta: "Prezzo originale", valore: originale.testo) }
            if let prossimo = voce.prossimo { RigaValore(etichetta: "Prossimo rinnovo", valore: prossimo.conAttesa(oggi: oggi)) }
            if let termine = scheda.termine {
                RigaValore(etichetta: "Disdici entro", valore: termine.entro.breve(oggi: oggi), colore: .scadenza)
            }
            if voce.abbonamento.metodo != nil { RigaMetodo(metodo: voce.abbonamento.metodo, libro: libro) }
            RigaValore(etichetta: "Avviso", valore: anticipoScritto(voce.abbonamento.avviso))
        }
    }

    /// Quanto costa, quanto pesa nel tempo e da quando.
    private func prezzi(_ voce: VoceAbbonamento, _ scheda: SchedaServizio) -> [Cifra] {
        var cifre: [Cifra] = []
        if let costo = voce.costo { cifre.append(Cifra(verbatim: voce.abbonamento.frequenza.dopoIlPrezzo.conIniziale, costo.euro.testo)) }
        if voce.prossimo != nil {
            if voce.abbonamento.frequenza == .annuale {
                if let mensile = voce.costoMensile { cifre.append(Cifra("In media al mese", mensile.testo)) }
            } else if let annuo = voce.costoAnnuo {
                cifre.append(Cifra("In un anno", annuo.testo))
            }
        }
        if let dal = scheda.dal { cifre.append(Cifra("Abbonato da", dal.meseAnno.conIniziale)) }
        return cifre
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
                    .azione()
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
            Text(verbatim: String(anno)).foregroundStyle(.testoSecondario).monospacedDigit().fixedSize()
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
    @ScaledMetric(relativeTo: .subheadline) private var caratteri: CGFloat = 1

    private var scala: CGFloat { min(caratteri, 1.4) }
    private var sopra: CGFloat { 26 * scala }
    private static let salto: CGFloat = 26

    var body: some View {
        GeometryReader { spazio in
            let passo = spazio.size.width / CGFloat(prezzi.count)
            linea(passo).stroke(.dato, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            ForEach(Array(prezzi.enumerated()), id: \.element.id) { numero, prezzo in
                let x = CGFloat(numero) * passo + 2
                HStack(spacing: 6) {
                    Text(prezzo.costo.euro.testo).foregroundStyle(.testo)
                    Spacer(minLength: 0)
                    if let variazione = prezzo.variazione {
                        Text(variazione.variazione).foregroundStyle(variazione > 0 ? .scadenza : .dato)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: passo - (numero == 0 ? 4 : 10))
                .offset(x: numero == 0 ? x : x + 6, y: y(prezzo) - sopra)
                Text(prezzo.dal.meseAnno.conIniziale)
                    .font(.footnote).foregroundStyle(.testoSecondario).fixedSize()
                    .offset(x: x, y: sopra + Self.salto + 10)
            }
        }
        .frame(height: sopra + Self.salto + 10 + 20 * scala)
        .accessibilityElement()
        .accessibilityLabel(Text("Storico prezzi"))
        .accessibilityValue(Text(descrizione))
    }

    /// Il più caro sta in alto, il più economico in basso.
    private func y(_ prezzo: PuntoPrezzo) -> CGFloat {
        let tutti = prezzi.map(\.costo.euro.centesimi)
        guard let minimo = tutti.min(), let massimo = tutti.max(), massimo > minimo else { return sopra + Self.salto / 2 }
        return sopra + Self.salto * (1 - CGFloat(prezzo.costo.euro.centesimi - minimo) / CGFloat(massimo - minimo))
    }

    private func linea(_ passo: CGFloat) -> Path {
        Path { linea in
            linea.move(to: CGPoint(x: 2, y: y(prezzi[0])))
            for (numero, prezzo) in prezzi.enumerated() {
                linea.addLine(to: CGPoint(x: max(2, CGFloat(numero) * passo), y: y(prezzo)))
                linea.addLine(to: CGPoint(x: CGFloat(numero + 1) * passo - 2, y: y(prezzo)))
            }
        }
    }

    private var descrizione: String {
        prezzi.map { "\($0.dal.meseAnno), \($0.costo.euro.testo)" + ($0.variazione.map { ", \($0.variazione)" } ?? "") }.joined(separator: ". ")
    }
}
