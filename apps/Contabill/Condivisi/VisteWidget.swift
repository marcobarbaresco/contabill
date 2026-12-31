import ContabillCore
import SwiftUI
import WidgetKit

// L'aspetto dei widget. Sta qui e non nell'estensione perché l'app possa
// disegnarli nella schermata di prova, l'unico modo di vederli senza un Mac.

/// Un giorno del widget: gli stessi dati, visti da «oggi».
nonisolated struct Giornata: TimelineEntry {
    let date: Date
    let oggi: DataCivile
    let vetrina: Vetrina?
}

/// La spesa del mese, con quanto deve ancora arrivare.
struct VistaSpesa: View {
    let giornata: Giornata
    let famiglia: WidgetFamily
    @Environment(\.widgetRenderingMode) private var resa

    var body: some View {
        if let vetrina = giornata.vetrina {
            let spesa = vetrina.spesa(oggi: giornata.oggi)
            let mese = MeseCivile(giornata.oggi).nome(oggi: giornata.oggi)
            switch famiglia {
            case .accessoryInline:
                Text("\(mese): \(spesa.totale.testo)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(mese).font(.headline).widgetAccentable()
                    Text(spesa.totale.testo).font(.title3.bold()).monospacedDigit()
                    Text(resto(spesa.previsto)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                piccolo(mese, spesa)
            }
        } else {
            WidgetVuoto(famiglia: famiglia)
        }
    }

    private func piccolo(_ mese: String, _ spesa: (totale: Euro, previsto: Euro)) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(mese).font(.headline).widgetAccentable()
            Text(spesa.totale.testo).font(.system(size: 30, weight: .bold)).tracking(-0.5).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
            Spacer(minLength: 0)
            BarraSpesa(quota: quota(spesa))
            Text(resto(spesa.previsto)).font(.footnote).foregroundStyle(resa == .fullColor ? Color.schedaTesto : .white).padding(.top, 6)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func resto(_ previsto: Euro) -> String {
        previsto > .zero ? String(localized: "\(previsto.testo) da pagare") : String(localized: "Tutto già addebitato")
    }

    private func quota(_ spesa: (totale: Euro, previsto: Euro)) -> Double {
        spesa.totale > .zero ? Double(max(0, (spesa.totale - spesa.previsto).centesimi)) / Double(spesa.totale.centesimi) : 0
    }
}

/// Pieno ciò che è già stato addebitato, tratteggiato il resto: come nell'app.
private struct BarraSpesa: View {
    let quota: Double

    var body: some View {
        GeometryReader { spazio in
            let pieno = spazio.size.width * quota
            HStack(spacing: 3) {
                if quota > 0 { Capsule().fill(.white).frame(width: max(6, quota < 1 ? pieno - 3 : pieno)) }
                if quota < 1 { Capsule().strokeBorder(.white, style: StrokeStyle(lineWidth: 1.4, dash: [3, 2.6])) }
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

/// I prossimi rinnovi, con in evidenza quelli da disdire in tempo.
struct VistaRinnovi: View {
    let giornata: Giornata
    let famiglia: WidgetFamily

    var body: some View {
        let quanti = switch famiglia {
        case .systemSmall, .systemMedium: 3
        case .systemLarge: 7
        case .accessoryRectangular: 2
        default: 1
        }
        let voci = giornata.vetrina?.prossimi(quanti, oggi: giornata.oggi) ?? []
        if let prima = voci.first {
            switch famiglia {
            case .accessoryInline:
                Text("\(prima.nome) \(prima.data.relativa(oggi: giornata.oggi).lowercased()), \(prima.euro.testo)")
            case .accessoryRectangular:
                // Due rinnovi in settantadue punti di altezza: di più non ci sta.
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(voci) { voce in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 4) {
                                Text(voce.nome).fontWeight(.semibold).widgetAccentable()
                                Spacer(minLength: 0)
                                Text(voce.euro.testo).monospacedDigit().layoutPriority(1)
                            }
                            .font(.subheadline)
                            Text(quando(voce)).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .lineLimit(1)
            case .systemSmall:
                VStack(alignment: .leading, spacing: 8) {
                    titolo
                    ForEach(voci) { voce in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(voce.nome).font(.subheadline.weight(.semibold)).foregroundStyle(.testo)
                            HStack {
                                Text(voce.data.giornoCorto).foregroundStyle(voce.entro == nil ? .testoSecondario : .scadenza)
                                Spacer(minLength: 2)
                                Text(voce.euro.testo).monospacedDigit().foregroundStyle(.testoSecondario)
                            }
                            .font(.caption)
                        }
                        .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            default:
                VStack(alignment: .leading, spacing: famiglia == .systemLarge ? 11 : 7) {
                    titolo
                    ForEach(voci) { voce in
                        if let pagina = URL(string: "contabill://servizio/\(voce.servizio)") { Link(destination: pagina) { riga(voce) } }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            WidgetVuoto(famiglia: famiglia, senzaRinnovi: giornata.vetrina != nil)
        }
    }

    private var titolo: some View { Text("Prossimi rinnovi").font(.headline).foregroundStyle(.testo).widgetAccentable() }

    private func riga(_ voce: Vetrina.Voce) -> some View {
        HStack(spacing: 10) {
            Tessera(voce.nome, voce.tinta, lato: 28)
            VStack(alignment: .leading, spacing: 0) {
                Text(voce.nome).font(.subheadline.weight(.semibold)).foregroundStyle(.testo)
                Text(quando(voce)).font(.caption).foregroundStyle(voce.entro == nil ? .testoSecondario : .scadenza)
            }
            Spacer(minLength: 4)
            Text(voce.euro.testo).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.testo)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func quando(_ voce: Vetrina.Voce) -> String {
        let data = voce.data.relativa(oggi: giornata.oggi)
        // A termine passato non c'è più niente da decidere.
        guard let entro = voce.entro, entro >= giornata.oggi else { return data }
        return String(localized: "\(data), disdici entro \(entro.soloGiorno)")
    }
}

/// Senza dati: l'app non è mai stata aperta, è bloccata o non c'è nulla in arrivo.
private struct WidgetVuoto: View {
    let famiglia: WidgetFamily
    var senzaRinnovi = false

    var body: some View {
        let testo: LocalizedStringKey = senzaRinnovi ? "Nessun rinnovo in arrivo" : "Apri Contabill"
        if famiglia == .accessoryInline {
            Text(testo)
        } else {
            VStack(spacing: 6) {
                Image(systemName: senzaRinnovi ? "checkmark.circle" : "lock.fill").font(.title3).widgetAccentable()
                Text(testo).font(.footnote).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
