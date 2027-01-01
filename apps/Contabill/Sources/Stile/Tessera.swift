import ContabillCore
import SwiftUI
import WidgetKit

/// Le iniziali del servizio, con la tinta della categoria. Niente loghi: così non
/// c'è un problema di marchi se un giorno l'app viene pubblicata.
struct Tessera: View {
    let nome: String
    let tinta: Tinta
    var lato: CGFloat = 38
    /// Su un fondo che ha già la tinta della categoria.
    var invertita = false
    @ScaledMetric(relativeTo: .body) private var scala: CGFloat = 1
    @Environment(\.widgetRenderingMode) private var resa

    init(_ nome: String, _ tinta: Tinta?, lato: CGFloat = 38, invertita: Bool = false) {
        self.nome = nome
        self.tinta = tinta ?? .ardesia
        self.lato = lato
        self.invertita = invertita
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
        // Nei widget trasparenti o colorati dal sistema contano solo le opacità.
        let piena = resa == .fullColor
        Text(iniziali)
            .font(.system(size: misura * 0.4, weight: .bold))
            .foregroundStyle(piena ? (invertita ? tinta.fondo : tinta.testo) : .white)
            .frame(width: misura, height: misura)
            .background(piena ? (invertita ? tinta.testo : tinta.fondo) : .white.opacity(0.2), in: .rect(cornerRadius: misura * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}
