import ContabillCore
import SwiftUI
import WidgetKit

@main
struct ContabillWidget: WidgetBundle {
    var body: some Widget {
        SpesaWidget()
        RinnoviWidget()
    }
}

struct SpesaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "spesa", provider: Fornitore()) { giornata in
            ConFamiglia { VistaSpesa(giornata: giornata, famiglia: $0) }.containerBackground(.scheda, for: .widget)
        }
        .configurationDisplayName("Spesa del mese")
        .description("Quanto spendi in abbonamenti e quanto deve ancora arrivare.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline])
    }
}

struct RinnoviWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "rinnovi", provider: Fornitore()) { giornata in
            ConFamiglia { VistaRinnovi(giornata: giornata, famiglia: $0) }.containerBackground(.superficie, for: .widget)
        }
        .configurationDisplayName("Prossimi rinnovi")
        .description("Cosa si rinnova nei prossimi giorni, con i termini per disdire.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

/// Passa la famiglia alla vista: nell'app, che le disegna fuori dal widget, non c'è.
private struct ConFamiglia<Contenuto: View>: View {
    @Environment(\.widgetFamily) private var famiglia
    @ViewBuilder let contenuto: (WidgetFamily) -> Contenuto

    var body: some View { contenuto(famiglia) }
}

/// Una voce per giorno: a mezzanotte cambiano «domani» e ciò che resta da pagare.
/// Quando l'app cambia qualcosa, chiede lei di ricominciare.
nonisolated struct Fornitore: TimelineProvider {
    func placeholder(in contesto: Context) -> Giornata { Giornata(date: Date(), oggi: DataCivile(Date()), vetrina: .esempio(oggi: DataCivile(Date()))) }

    func getSnapshot(in contesto: Context, completion: @escaping @Sendable (Giornata) -> Void) {
        let vetrina = VetrinaCondivisa.leggi()
        let oggi = DataCivile(Date())
        completion(Giornata(date: Date(), oggi: oggi, vetrina: contesto.isPreview ? vetrina ?? .esempio(oggi: oggi) : vetrina))
    }

    func getTimeline(in contesto: Context, completion: @escaping @Sendable (Timeline<Giornata>) -> Void) {
        let vetrina = VetrinaCondivisa.leggi(), oggi = DataCivile(Date())
        let giornate = (0..<14).map { giorno in
            let data = oggi.aggiungendo(giorni: giorno)
            return Giornata(date: giorno == 0 ? Date() : data.istante(ora: 0, minuto: 0), oggi: data, vetrina: vetrina)
        }
        completion(Timeline(entries: giornate, policy: .atEnd))
    }
}
