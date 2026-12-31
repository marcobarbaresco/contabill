import ContabillCore
import SwiftUI

/// La palette Laguna. Ogni colore ha un compito solo: corallo (`accentColor`) per
/// ciò che si tocca, blu per i dati, ambra per le scadenze, tinte per le categorie.
extension ShapeStyle where Self == Color {
    static var sfondo: Color { Color("Sfondo") }
    static var sfondoFoglio: Color { Color("SfondoFoglio") }
    static var superficie: Color { Color("Superficie") }
    static var superficieFoglio: Color { Color("SuperficieFoglio") }
    static var separatoreChiaro: Color { Color("Separatore") }
    static var separatoreFoglio: Color { Color("SeparatoreFoglio") }
    /// Lo sfondo di pulsanti e tag dentro una scheda.
    static var tenue: Color { Color("Tenue") }

    static var testo: Color { Color("Testo") }
    static var testoSecondario: Color { Color("TestoSecondario") }
    static var freccia: Color { Color("Freccia") }
    static var suAccento: Color { Color("SuAccento") }
    /// Termini per disdire, fine delle prove, aumenti di prezzo.
    static var scadenza: Color { Color("Scadenza") }

    static var dato: Color { Color("Dato") }
    static var barra: Color { Color("Barra") }
    static var asse: Color { Color("Asse") }

    // La scheda blu del mese.
    static var scheda: Color { Color("Scheda") }
    static var schedaTesto: Color { Color("SchedaTesto") }
    static var schedaAsse: Color { Color("SchedaAsse") }
}

extension Tinta {
    var fondo: Color { Color("\(rawValue)-fondo") }
    var testo: Color { Color("\(rawValue)-testo") }
    /// Più chiara, per stare sulla scheda blu.
    var sullaScheda: Color { Color("\(rawValue)-scheda") }
}

extension EnvironmentValues {
    /// Nei pannelli il tema scuro usa superfici un po' più chiare.
    @Entry var inFoglio = false
    /// Il colore del testo sul corallo, fissato per il tema in uso. Dentro i pulsanti
    /// di vetro il sistema cambia tema da solo, e `suAccento` diventerebbe bianco.
    @Entry var suAccentoFisso = Color.white
}
