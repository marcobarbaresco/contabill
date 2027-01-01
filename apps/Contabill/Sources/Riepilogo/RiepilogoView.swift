import ContabillCore
import SwiftUI

/// La prima schermata: quanto spendi questo mese, cosa controllare, cosa sta per
/// rinnovarsi e com'è andato l'anno.
struct RiepilogoView: View {
    @Environment(Modello.self) private var modello
    @Environment(Navigazione.self) private var navigazione

    var body: some View {
        let libro = modello.libro
        Group {
            if libro.dati.senzaServizi {
                Benvenuto()
            } else {
                List {
                    SchedaMese(libro: libro)
                    DaControllare(libro: libro)
                    RinnoviVicini(libro: libro)
                    AnnoInCifre(libro: libro)
                }
                .elencoContabill()
            }
        }
        .navigationTitle("Riepilogo")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Calendario", systemImage: Simbolo.calendario) { navigazione.apri(.calendario) }
                Button("Impostazioni", systemImage: Simbolo.impostazioni) { navigazione.apri(.impostazioni) }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) { PulsanteAggiungi() }
        }
    }
}

/// Ad archivio vuoto: che cosa fa l'app e da dove cominciare.
private struct Benvenuto: View {
    @Environment(Navigazione.self) private var navigazione

    var body: some View {
        ContentUnavailableView {
            Label("Comincia da un abbonamento", systemImage: Simbolo.abbonamenti)
        } description: {
            Text("Scrivi per esempio «Netflix 13,99 al mese dal 3 marzo». Contabill ricostruisce gli addebiti passati e ti avvisa prima dei prossimi.").foregroundStyle(.testoSecondario)
        } actions: {
            Button("Aggiungi il primo") { navigazione.pannello = .nuovo(frase: "") }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.suAccento)
            Button("Ho una copia di sicurezza") { navigazione.apri(.copie) }.azione()
        }
        .foregroundStyle(.testo)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.sfondo)
    }
}

// MARK: - Il mese

/// La scheda blu: il totale del mese e i suoi addebiti giorno per giorno.
private struct SchedaMese: View {
    let libro: Libro

    var body: some View {
        let mese = libro.mese(MeseCivile(libro.oggi))
        Section {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(mese.mese.nome(oggi: libro.oggi)).font(.headline)
                    CifraGrande(testo: mese.totale.tutto.testo)
                    if let sommario = sommario(mese) { Text(sommario).font(.subheadline).foregroundStyle(.schedaTesto) }
                }
                .accessibilityElement(children: .combine)
                if sommario(mese) == nil {
                    Cifre([Cifra("Già addebitati", mese.totale.addebitato.testo), Cifra("Entro \(mese.mese.ultimo.soloGiorno)", mese.totale.previsto.testo)],
                          colore: .white, etichette: .schedaTesto)
                }
                StrisciaMese(riepilogo: mese, libro: libro)
                Legenda()
            }
            .foregroundStyle(.white)
            .padding(.vertical, 6)
            .listRowBackground(Color.scheda)
        }
    }

    /// Una frase, se c'è una cosa sola da dire. Altrimenti parlano le cifre.
    private func sommario(_ mese: RiepilogoMese) -> String? {
        let fine = mese.mese.ultimo.soloGiorno
        let totale = mese.totale
        if totale.tutto == .zero && mese.giorni.isEmpty { return String(localized: "Nessun addebito questo mese") }
        if totale.previsto == .zero { return String(localized: "Tutto già addebitato") }
        if totale.addebitato == .zero { return String(localized: "Tutto in arrivo entro \(fine)") }
        return nil
    }
}

/// Il numero più importante della schermata. Segue la grandezza dei caratteri scelta.
struct CifraGrande: View {
    let testo: String
    var colore: Color = .white
    @ScaledMetric(relativeTo: .largeTitle) private var misura: CGFloat = 42

    var body: some View {
        Text(testo).font(.system(size: misura, weight: .bold)).tracking(-0.8).cifra(colore)
    }
}

private struct Legenda: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { voci }
            VStack(alignment: .leading, spacing: 6) { voci }
        }
        .font(.footnote)
        .foregroundStyle(.schedaTesto)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var voci: some View {
        voce("Confermati", .confermato)
        voce("Da confermare", .daConfermare)
        voce("Previsti", .previsto)
    }

    private func voce(_ nome: LocalizedStringKey, _ stato: Voce.Stato) -> some View {
        HStack(spacing: 6) {
            Canvas { contesto, misura in
                contesto.disegnaBarra(CGRect(origin: .zero, size: misura), stato, .white)
            }
            .frame(width: 10, height: 10)
            Text(nome)
        }
    }
}

// MARK: - Da controllare

private struct DaControllare: View {
    @Environment(Navigazione.self) private var navigazione
    let libro: Libro

    var body: some View {
        let controlli = libro.daControllare()
        if !controlli.isEmpty {
            Riquadro(Text("Da controllare")) {
                ForEach(controlli) { controllo in
                    Button { apri(controllo) } label: { riga(controllo) }
                }
            }
        }
    }

    private func apri(_ controllo: Controllo) {
        switch controllo {
        case .prova(let servizio, _, _, _), .termine(let servizio, _, _): navigazione.apri(.servizio(servizio))
        case .conferme: navigazione.apri(.daConfermare)
        case .carta(let metodo, _, _): navigazione.apri(.metodo(metodo))
        }
    }

    private func riga(_ controllo: Controllo) -> some View {
        let (titolo, nota, urgente) = testi(controllo)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(titolo).fontWeight(.semibold).foregroundStyle(.testo)
                Text(nota).font(.subheadline).foregroundStyle(urgente ? .scadenza : .testoSecondario)
            }
            Spacer(minLength: 4)
            Freccia()
        }
        .contentShape(.rect)
    }

    private func testi(_ controllo: Controllo) -> (titolo: String, nota: String, urgente: Bool) {
        func nome(_ id: UUID) -> String { libro.dati.servizi[id]?.nome ?? "" }
        switch controllo {
        case .prova(let servizio, let fino, let poi, let frequenza):
            let prezzo = poi.map { "\($0.euro.testo) \(frequenza.dopoIlPrezzo)" } ?? ""
            return (String(localized: "\(nome(servizio)): la prova finisce \(fino.soloGiorno)"), String(localized: "Poi \(prezzo)"), true)
        case .termine(let servizio, let termine, let costo):
            return (String(localized: "\(nome(servizio)): disdici entro \(termine.entro.soloGiorno)"),
                    String(localized: "Altrimenti si rinnova \(termine.rinnovo.conArticolo), \(costo?.euro.testo ?? "")"), true)
        case .conferme(let quante, let servizi, let totale):
            return (String(localized: "\(quante) addebiti da confermare"), "\(elencoBreve(servizi.map(nome))), \(totale.testo)", false)
        case .carta(let metodo, let scade, let abbonamenti):
            return (String(localized: "\(libro.nomeMetodo(metodo) ?? "") scade a \(scade.primo.meseAnno)"),
                    String(localized: "\(abbonamenti) abbonamenti da aggiornare"), true)
        }
    }
}

// MARK: - Prossimi rinnovi

private struct RinnoviVicini: View {
    let libro: Libro

    var body: some View {
        let rinnovi = libro.prossimiRinnovi()
        if !rinnovi.isEmpty {
            Riquadro(Text("Prossimi rinnovi")) {
                ForEach(rinnovi) { voce in
                    NavigationLink(value: Destinazione.servizio(voce.servizio.id)) {
                        RigaServizio(nome: voce.servizio.nome, tinta: libro.categoria(di: voce.servizio.id)?.tinta,
                                     dettaglio: dettaglio(voce), urgente: voce.termineVicino != nil) {
                            ImportoConNota(importo: voce.costo?.euro.testo ?? "")
                        }
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                }
            }
        }
    }

    private func dettaglio(_ voce: VoceAbbonamento) -> String {
        guard let data = voce.prossimo else { return "" }
        let quando = data.relativa(oggi: libro.oggi)
        guard let termine = voce.termineVicino else { return quando }
        let entro = termine.entroRispettoA(data)
        if voce.abbonamento.frequenza == .annuale { return String(localized: "Annuale, disdici entro \(entro)") }
        return String(localized: "\(quando), disdici entro \(entro)")
    }
}

extension TermineDisdetta {
    /// Il giorno del termine, senza ripetere il mese se è lo stesso del rinnovo.
    func entroRispettoA(_ altra: DataCivile) -> String {
        MeseCivile(entro) == MeseCivile(altra) ? entro.soloGiorno : entro.conArticolo
    }
}
