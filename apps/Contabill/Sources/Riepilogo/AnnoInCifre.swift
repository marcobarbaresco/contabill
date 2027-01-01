import ContabillCore
import SwiftUI

/// La spesa mese per mese di un anno, con quella prevista fino a dicembre.
struct AnnoInCifre: View {
    @Environment(Navigazione.self) private var navigazione
    let libro: Libro
    @State private var scelto: Int?

    var body: some View {
        let anno = scelto ?? libro.oggi.anno
        let riepilogo = libro.anno(anno)
        let previsione = libro.previsione()

        Riquadro {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(riepilogo.totale.tutto.testo).font(.title.bold()).cifra(.dato)
                        Text(nota(riepilogo)).font(.subheadline).foregroundStyle(.testoSecondario)
                    }
                    Spacer(minLength: 0)
                    sceltaAnno(anno).fixedSize()
                }
                GraficoAnno(riepilogo: riepilogo, oggi: libro.oggi) { mese in
                    navigazione.mostraAddebiti(Filtro(.date(mese.primo, mese.ultimo)))
                }
            }
            .padding(.vertical, 4)

            if previsione.tutto > .zero {
                Button { navigazione.mostraAddebiti(Filtro(.prossimi(12))) } label: {
                    HStack(spacing: 12) {
                        RigaValore(etichetta: "Prossimi 12 mesi", valore: previsione.tutto.testo, colore: .dato)
                        Freccia()
                    }
                    .contentShape(.rect)
                }
            }
        }
    }

    /// L'anno mostrato, che è anche il pulsante per cambiarlo.
    @ViewBuilder private func sceltaAnno(_ anno: Int) -> some View {
        let testo = String(anno)
        if libro.anni.count > 1 {
            Menu {
                Picker("Anno", selection: Binding { anno } set: { scelto = $0 }) {
                    ForEach(libro.anni, id: \.self) { Text(verbatim: String($0)).tag($0) }
                }
            } label: {
                PillolaFiltro(testo: testo, acceso: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Anno"))
            .accessibilityValue(Text(verbatim: testo))
        } else {
            Text(verbatim: testo).font(.subheadline.weight(.semibold)).foregroundStyle(.testoSecondario)
        }
    }

    private func nota(_ riepilogo: RiepilogoAnno) -> String {
        if let picco = riepilogo.picco {
            let nome = libro.dati.servizi[picco.servizio]?.nome ?? ""
            let mese = picco.data.istante().formatted(.dateTime.month(.wide))
            return String(localized: "A \(mese) c’è \(nome), \(picco.euro.testo)")
        }
        if riepilogo.totale.previsto > .zero { return String(localized: "Di cui \(riepilogo.totale.previsto.testo) ancora previsti") }
        return String(localized: "Tutti gli addebiti dell’anno")
    }
}

/// Dodici barre. Il mese in corso è più scuro, quelli futuri sono tratteggiati.
private struct GraficoAnno: View {
    let riepilogo: RiepilogoAnno
    let oggi: DataCivile
    let apri: (MeseCivile) -> Void
    @ScaledMetric(relativeTo: .caption) private var carattere: CGFloat = 12

    var body: some View {
        let massimo = riepilogo.mesi.map(\.totale.tutto.centesimi).max() ?? 0
        let piuCaro = riepilogo.mesi.first { $0.totale.tutto.centesimi == massimo && massimo > 0 }?.mese
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(riepilogo.mesi) { voce in
                let corrente = voce.mese == MeseCivile(oggi)
                let alta = massimo > 0 ? 80 * CGFloat(max(0, voce.totale.tutto.centesimi)) / CGFloat(massimo) : 0
                Button { apri(voce.mese) } label: {
                    VStack(spacing: 6) {
                        // La cifra solo sul mese più caro, senza allargare la colonna.
                        Color.clear.frame(height: 14).overlay {
                            if voce.mese == piuCaro {
                                Text(voce.totale.tutto.decimale.formatted(.number.precision(.fractionLength(2)))).font(.system(size: min(carattere, 15), weight: .semibold)).foregroundStyle(.testo).fixedSize()
                            }
                        }
                        barra(alta, corrente: corrente, futuro: voce.mese > MeseCivile(oggi))
                        Text(voce.mese.iniziale)
                            .font(.system(size: min(carattere, 18), weight: corrente ? .bold : .regular))
                            .foregroundStyle(.testoSecondario)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(voce.mese.nomeCompleto))
                .accessibilityValue(Text(voce.totale.tutto.testo))
            }
        }
        .background(alignment: .bottom) {
            Rectangle().fill(.asse).frame(height: 1).padding(.bottom, min(carattere, 18) * 1.2 + 5)
        }
    }

    @ViewBuilder private func barra(_ alta: CGFloat, corrente: Bool, futuro: Bool) -> some View {
        let forma = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Group {
            if futuro {
                forma.strokeBorder(.barra, style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.6]))
            } else {
                forma.fill(corrente ? Color.dato : .barra)
            }
        }
        .frame(width: 20, height: max(alta, alta > 0 ? 4 : 0))
    }
}
