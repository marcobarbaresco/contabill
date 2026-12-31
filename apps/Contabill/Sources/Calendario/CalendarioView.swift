import ContabillCore
import SwiftUI

/// Addebiti, termini per disdire e fine delle prove, giorno per giorno.
struct CalendarioView: View {
    @Environment(Modello.self) private var modello
    @State private var mese = MeseCivile(Modello.condiviso.libro.oggi)
    @State private var scelto: DataCivile?

    var body: some View {
        let libro = modello.libro
        let eventi = libro.calendario(mese)
        // Nel mese in corso ciò che è passato si vede toccando il giorno.
        let giorni = eventi.keys.sorted().filter { giorno in
            if let scelto { return giorno == scelto }
            return mese != MeseCivile(libro.oggi) || giorno >= libro.oggi
        }
        List {
            Riquadro {
                VStack(spacing: 12) {
                    testata(libro)
                    Griglia(mese: mese, oggi: libro.oggi, eventi: eventi, scelto: $scelto)
                }
                .padding(.vertical, 6)
            } piede: {
                Legenda()
            }
            ForEach(giorni, id: \.self) { giorno in
                Riquadro(Text(giorno.relativa(oggi: libro.oggi)), valore: totale(eventi[giorno] ?? [])) {
                    ForEach(eventi[giorno] ?? []) { RigaEvento(evento: $0, libro: libro) }
                }
            }
            if giorni.isEmpty {
                Text(scelto != nil ? "Niente in questo giorno" : eventi.isEmpty ? "Niente in questo mese" : "Nient’altro in questo mese")
                    .foregroundStyle(.testoSecondario).frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
        }
        .elencoContabill()
        .navigationTitle("Calendario")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if mese != MeseCivile(libro.oggi) {
                ToolbarItem(placement: .topBarTrailing) { Button("Oggi") { vai(a: MeseCivile(libro.oggi)) } }
            }
        }
    }

    private func testata(_ libro: Libro) -> some View {
        HStack {
            Text(mese.nomeCompleto).font(.title3.bold())
            Spacer()
            Button("Mese precedente", systemImage: Simbolo.sinistra) { vai(a: mese.aggiungendo(-1)) }
            Button("Mese successivo", systemImage: Simbolo.destra) { vai(a: mese.aggiungendo(1)) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.tenue)
    }

    private func vai(a nuovo: MeseCivile) {
        withAnimation {
            mese = nuovo
            scelto = nil
        }
    }

    /// Solo ciò che si paga: termini e prove non sono addebiti.
    private func totale(_ eventi: [EventoCalendario]) -> String? {
        let importi = eventi.compactMap { evento -> Euro? in
            if case .addebito = evento.tipo { evento.costo?.euro } else { nil }
        }
        return importi.count > 1 ? importi.somma.testo : nil
    }
}

private struct Griglia: View {
    let mese: MeseCivile
    let oggi: DataCivile
    let eventi: [DataCivile: [EventoCalendario]]
    @Binding var scelto: DataCivile?

    var body: some View {
        // Il primo giorno della settimana dipende dal paese: qui 1 è lunedì.
        let calendario = Calendar.current
        let inizio = (calendario.firstWeekday + 5) % 7 + 1
        let nomi = calendario.veryShortStandaloneWeekdaySymbols
        let vuoti = (mese.primo.giornoSettimana - inizio + 7) % 7
        let righe = (vuoti + mese.quantiGiorni + 6) / 7

        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { posto in
                    Text(nomi[(calendario.firstWeekday - 1 + posto) % 7].uppercased())
                        .font(.caption.weight(.semibold)).foregroundStyle(.testoSecondario).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(0..<righe, id: \.self) { riga in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { colonna in
                        let numero = riga * 7 + colonna - vuoti + 1
                        if let giorno = DataCivile(anno: mese.anno, mese: mese.mese, giorno: numero) {
                            casella(giorno)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
        }
    }

    private func casella(_ giorno: DataCivile) -> some View {
        let quali = eventi[giorno] ?? []
        let acceso = scelto == giorno
        return Button {
            withAnimation { scelto = acceso ? nil : giorno }
        } label: {
            VStack(spacing: 3) {
                Text(verbatim: "\(giorno.giorno)")
                    .fontWeight(giorno == oggi || acceso ? .bold : .regular)
                    .monospacedDigit()
                    .foregroundStyle(acceso ? Color.suAccento : giorno == oggi ? .dato : .testo)
                    .frame(width: 34, height: 34)
                    .background { if acceso { Circle().fill(Color.accentColor) } else if giorno == oggi { Circle().strokeBorder(.dato, lineWidth: 1.5) } }
                HStack(spacing: 3) {
                    ForEach(quali.prefix(3)) { Punto(tipo: $0.tipo) }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(giorno.completa))
        .accessibilityValue(Text("\(quali.count) eventi"))
        .accessibilityAddTraits(acceso ? .isSelected : [])
    }
}

/// Il segno di un evento: pieno se già addebitato, vuoto se previsto, ambra per le scadenze.
private struct Punto: View {
    let tipo: EventoCalendario.Tipo

    var body: some View {
        switch tipo {
        case .addebito(.previsto): Circle().strokeBorder(.dato, lineWidth: 1.4).frame(width: 6, height: 6)
        case .addebito: Circle().fill(.dato).frame(width: 6, height: 6)
        case .fineProva, .termine: Circle().fill(.scadenza).frame(width: 6, height: 6)
        case .fineAccesso: Circle().fill(.testoSecondario).frame(width: 6, height: 6)
        }
    }
}

private struct Legenda: View {
    var body: some View {
        AFlusso(spazio: 14) {
            voce("Addebitato", .addebito(.confermato))
            voce("Previsto", .addebito(.previsto))
            voce("Da decidere", .fineProva)
        }
        .font(.footnote)
        .accessibilityHidden(true)
    }

    private func voce(_ nome: LocalizedStringKey, _ tipo: EventoCalendario.Tipo) -> some View {
        HStack(spacing: 6) {
            Punto(tipo: tipo)
            Text(nome)
        }
    }
}

private struct RigaEvento: View {
    let evento: EventoCalendario
    let libro: Libro

    var body: some View {
        NavigationLink(value: Destinazione.servizio(evento.servizio)) {
            RigaServizio(nome: libro.dati.servizi[evento.servizio]?.nome ?? "", tinta: libro.categoria(di: evento.servizio)?.tinta,
                         dettaglio: dettaglio, urgente: urgente, spento: spento) {
                if let importo { ImportoConNota(importo: importo, spento: spento) }
            }
        }
        .navigationLinkIndicatorVisibility(.hidden)
    }

    private var dettaglio: String {
        switch evento.tipo {
        case .addebito(let stato): stato.nome.conIniziale
        case .fineProva: String(localized: "Finisce la prova gratuita")
        case .termine(let rinnovo): String(localized: "Ultimo giorno per disdire, si rinnova \(rinnovo.conArticolo)")
        case .fineAccesso: String(localized: "Ultimo giorno di utilizzo")
        }
    }

    private var urgente: Bool {
        switch evento.tipo {
        case .fineProva, .termine: true
        default: false
        }
    }

    private var spento: Bool { evento.tipo == .addebito(.previsto) }

    /// L'importo di un termine è quello del rinnovo che si può evitare: è già nel testo.
    private var importo: String? {
        if case .addebito = evento.tipo { evento.costo?.euro.testo } else { nil }
    }
}
