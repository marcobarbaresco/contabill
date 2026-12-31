/// Un pezzo di testo riconosciuto in una foto, con la sua posizione.
public struct PezzoDiTesto: Hashable, Sendable {
    public let testo: String
    public let sinistra: Double
    /// Il centro in verticale, crescente verso il basso.
    public let centro: Double
    public let altezza: Double

    public init(testo: String, sinistra: Double, centro: Double, altezza: Double) {
        self.testo = testo
        self.sinistra = sinistra
        self.centro = centro
        self.altezza = altezza
    }
}

extension [PezzoDiTesto] {
    /// Ricompone le righe: in una ricevuta «Totale» sta a sinistra e la cifra a
    /// destra, ma il riconoscimento le restituisce come due pezzi separati.
    public var righe: [String] {
        var gruppi: [[PezzoDiTesto]] = []
        for pezzo in sorted(by: { $0.centro < $1.centro }) {
            if let vicino = gruppi.last?.last, abs(vicino.centro - pezzo.centro) < Swift.min(vicino.altezza, pezzo.altezza) / 2 {
                gruppi[gruppi.count - 1].append(pezzo)
            } else {
                gruppi.append([pezzo])
            }
        }
        return gruppi.map { $0.sorted { $0.sinistra < $1.sinistra }.map(\.testo).joined(separator: " ") }
    }
}
