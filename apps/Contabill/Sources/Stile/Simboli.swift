import ContabillCore

/// I simboli di sistema usati dall'app, tutti qui: un nome sbagliato non dà
/// errori, lascia solo un buco. Lo script delle schermate controlla l'elenco.
nonisolated enum Simbolo {
    static let riepilogo = "chart.bar.fill"
    static let abbonamenti = "arrow.triangle.2.circlepath"
    static let addebiti = "list.bullet.rectangle.portrait"
    static let cerca = "magnifyingglass"

    static let aggiungi = "plus"
    static let calendario = "calendar"
    static let impostazioni = "gearshape"
    static let filtri = "line.3.horizontal.decrease"
    static let esporta = "square.and.arrow.up"
    static let importa = "square.and.arrow.down"
    static let altro = "ellipsis"
    static let scelto = "checkmark"
    static let selezione = "checkmark.circle"
    static let chiudi = "xmark"
    static let modifica = "pencil"
    static let elimina = "trash"
    static let destra = "chevron.right"
    static let sinistra = "chevron.left"

    static let conferma = "checkmark.circle.fill"
    static let disdici = "xmark.circle"
    static let annulla = "arrow.uturn.backward"
    static let pausa = "pause.circle"
    static let riprendi = "play.circle"
    static let prezzo = "eurosign.circle"
    static let rimborso = "arrow.down.left.circle"
    static let pagina = "safari"

    // I campi della scheda di un abbonamento.
    static let importo = "eurosign"
    static let prova = "gift"
    static let primoAddebito = "calendar.badge.clock"
    static let preavviso = "hourglass"
    static let impegno = "doc.text"
    static let note = "note.text"
    static let scegli = "chevron.up.chevron.down"

    static let ricevuta = "camera"
    static let scansiona = "doc.viewfinder"
    static let foto = "photo"

    static let categorie = "square.grid.2x2"
    static let tag = "tag"
    static let metodi = "creditcard"
    static let conto = "building.columns"
    static let borsellino = "wallet.bifold"
    static let telefono = "iphone"
    static let altroMetodo = "banknote"
    static let avvisi = "bell"
    static let blocco = "faceid"
    static let copie = "externaldrive"
    static let attenzione = "exclamationmark.triangle"
    static let lucchetto = "lock.fill"

    static let tutti = [
        riepilogo, abbonamenti, addebiti, cerca, aggiungi, calendario, impostazioni, filtri, esporta, importa, altro, scelto, selezione, chiudi,
        modifica, elimina, destra, sinistra, conferma, disdici, annulla, pausa, riprendi, prezzo, rimborso, pagina, ricevuta, scansiona, foto,
        importo, prova, primoAddebito, preavviso, impegno, note, scegli,
        categorie, tag, metodi, conto, borsellino, telefono, altroMetodo, avvisi, blocco, copie, attenzione, lucchetto,
    ]
}

extension MetodoPagamento {
    /// Chi lascia il tipo di partenza ottiene comunque il simbolo giusto, se il nome lo dice.
    var simbolo: String {
        (tipo == .carta ? Tipo(dalNome: nome) : tipo).simbolo
    }
}

extension MetodoPagamento.Tipo {
    nonisolated var simbolo: String {
        switch self {
        case .carta: Simbolo.metodi
        case .conto: Simbolo.conto
        case .paypal: Simbolo.borsellino
        case .apple: Simbolo.telefono
        case .altro: Simbolo.altroMetodo
        }
    }
}
