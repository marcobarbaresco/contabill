import ContabillCore
import SwiftUI

/// Il mese come una striscia di giorni, con ogni addebito alla sua data. Pieno
/// vuol dire confermato, a righe da confermare, tratteggiato previsto.
struct StrisciaMese: View {
    let riepilogo: RiepilogoMese
    let libro: Libro
    @Environment(\.accessibilityReduceMotion) private var fermo
    /// Le barre crescono una volta sola, all'apertura dell'app.
    private static var cresciute = false
    @State private var crescita: CGFloat = StrisciaMese.cresciute ? 1 : 0

    var body: some View {
        Barre(riepilogo: riepilogo, libro: libro, crescita: crescita)
            .accessibilityElement()
            .accessibilityLabel(Text("Addebiti giorno per giorno"))
            .accessibilityValue(Text(descrizione))
            .onAppear {
                guard !Self.cresciute else { return }
                Self.cresciute = true
                withAnimation(fermo ? nil : .smooth(duration: 0.7).delay(0.15)) { crescita = 1 }
            }
    }

    private var descrizione: String {
        riepilogo.giorni.flatMap(\.voci).map { voce in
            let nome = libro.dati.servizi[voce.servizio]?.nome ?? ""
            return "\(voce.data.giornoMese), \(nome), \(voce.euro.testo), \(voce.stato.nome)"
        }.joined(separator: ". ")
    }
}

/// Il disegno della striscia, con le barre alte quanto dice `crescita`, da 0 a 1.
private struct Barre: View, Animatable {
    let riepilogo: RiepilogoMese
    let libro: Libro
    nonisolated var crescita: CGFloat
    nonisolated var animatableData: CGFloat {
        get { crescita }
        set { crescita = newValue }
    }
    @ScaledMetric(relativeTo: .caption) private var carattere: CGFloat = 12

    private static let barre: CGFloat = 84, larghezzaBarra: CGFloat = 10
    /// Lo spazio per la scritta «oggi».
    private var sopra: CGFloat { min(carattere, 20) * 1.3 + 4 }

    var body: some View {
        Canvas { contesto, misura in disegna(contesto, misura) }
            .frame(height: sopra + Self.barre + 8 + min(carattere, 20) * 1.3)
    }

    private func disegna(_ contesto: GraphicsContext, _ misura: CGSize) {
        let base = sopra + Self.barre
        let passo = (misura.width - Self.larghezzaBarra) / CGFloat(riepilogo.mese.quantiGiorni - 1)
        func centro(_ giorno: Int) -> CGFloat { Self.larghezzaBarra / 2 + CGFloat(giorno - 1) * passo }
        func testo(_ scritta: String, _ peso: Font.Weight, _ colore: Color) -> GraphicsContext.ResolvedText {
            contesto.resolve(Text(scritta).font(.system(size: min(carattere, 20), weight: peso)).foregroundStyle(colore))
        }

        var asse = Path()
        asse.move(to: CGPoint(x: 0, y: base + 0.5))
        asse.addLine(to: CGPoint(x: misura.width, y: base + 0.5))
        contesto.stroke(asse, with: .color(.schedaAsse), lineWidth: 1)

        // La più alta riempie tutto lo spazio, le altre in proporzione.
        let massimo = riepilogo.giorni.map { $0.voci.map { max(0, $0.euro.centesimi) }.reduce(0, +) }.max() ?? 0
        var finoA = -CGFloat.infinity
        for giorno in riepilogo.giorni {
            let x = centro(giorno.giorno)
            var y = base
            for voce in giorno.voci where voce.euro > .zero && massimo > 0 {
                let alta = max(9, Self.barre * CGFloat(voce.euro.centesimi) / CGFloat(massimo)) * crescita
                // Appena nata è più sottile del suo bordo.
                guard alta > 2 else { continue }
                let tinta = libro.categoria(di: voce.servizio)?.tinta ?? .ardesia
                contesto.disegnaBarra(CGRect(x: x - Self.larghezzaBarra / 2, y: y - alta, width: Self.larghezzaBarra, height: alta), voce.stato, tinta.sullaScheda)
                y -= alta + 2
            }
            // Due giorni vicini: si scrive solo il primo, il secondo si sovrapporrebbe.
            let numero = testo("\(giorno.giorno)", .regular, .schedaTesto)
            let larga = numero.measure(in: misura).width
            if x - larga / 2 > finoA {
                contesto.draw(numero, at: CGPoint(x: min(max(x, larga / 2), misura.width - larga / 2), y: base + 8), anchor: .top)
                finoA = x + larga / 2 + 3
            }
        }

        if MeseCivile(libro.oggi) == riepilogo.mese {
            let x = centro(libro.oggi.giorno)
            var linea = Path()
            linea.move(to: CGPoint(x: x, y: sopra - 2))
            linea.addLine(to: CGPoint(x: x, y: base + 4))
            contesto.stroke(linea, with: .color(.white), lineWidth: 1.4)
            let oggi = testo(String(localized: "oggi"), .semibold, .white)
            let meta = oggi.measure(in: misura).width / 2
            contesto.draw(oggi, at: CGPoint(x: min(max(x, meta), misura.width - meta), y: sopra - 4), anchor: .bottom)
        }
    }
}

extension Voce.Stato {
    var nome: String {
        switch self {
        case .previsto: String(localized: "previsto")
        case .daConfermare: String(localized: "da confermare")
        case .confermato: String(localized: "confermato")
        }
    }
}

extension GraphicsContext {
    /// Una barra con il segno del suo stato.
    func disegnaBarra(_ riquadro: CGRect, _ stato: Voce.Stato, _ colore: Color) {
        let raggio = min(3, riquadro.width / 3)
        switch stato {
        case .confermato:
            fill(Path(roundedRect: riquadro, cornerRadius: raggio), with: .color(colore))
        case .daConfermare:
            let forma = Path(roundedRect: riquadro.insetBy(dx: 0.75, dy: 0.75), cornerRadius: raggio - 0.5)
            var righe = Path()
            for y in stride(from: riquadro.minY - riquadro.width, to: riquadro.maxY + riquadro.width, by: 5) {
                righe.move(to: CGPoint(x: riquadro.minX, y: y + riquadro.width))
                righe.addLine(to: CGPoint(x: riquadro.maxX, y: y))
            }
            var dentro = self
            dentro.clip(to: forma)
            dentro.stroke(righe, with: .color(colore), lineWidth: 2)
            stroke(forma, with: .color(colore), lineWidth: 1.5)
        case .previsto:
            stroke(Path(roundedRect: riquadro.insetBy(dx: 0.8, dy: 0.8), cornerRadius: raggio - 0.5), with: .color(colore),
                   style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.6]))
        }
    }
}
