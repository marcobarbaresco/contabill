import Foundation

// Categorie, tag e metodi di pagamento: creazione, modifica di più voci insieme
// ed eliminazione senza lasciare riferimenti rotti.

extension Dati {
    /// Un archivio nuovo, con le categorie di partenza nella lingua del telefono.
    public static func iniziali(il adesso: Date, nome: (CategoriaIniziale) -> String) -> Dati {
        var dati = Dati()
        for categoria in CategoriaIniziale.allCases {
            dati.categorie.metti(
                Categoria(id: categoria.id, nome: nome(categoria), tinta: categoria.tinta, ordine: categoria.rawValue),
                il: adesso
            )
        }
        return dati
    }

    /// Il tag con quel nome: se non c'è, lo crea.
    public mutating func tag(chiamato nome: String, _ quando: Momento) -> UUID? {
        let pulito = nome.ripulito
        guard !pulito.isEmpty else { return nil }
        if let esistente = tag.righe.first(where: { $0.nome.normalizzata == pulito.normalizzata }) { return esistente.id }
        let nuovo = Tag(nome: pulito)
        tag.metti(nuovo, il: quando.adesso)
        return nuovo.id
    }

    // MARK: Più voci insieme

    public mutating func assegna(categoria: UUID, a quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali { servizi.cambia(id, il: quando.adesso) { $0.categoria = categoria } }
    }

    public mutating func aggiungi(tag: UUID, aiServizi quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali { servizi.cambia(id, il: quando.adesso) { $0.tag.insert(tag) } }
    }

    public mutating func togli(tag: UUID, aiServizi quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali { servizi.cambia(id, il: quando.adesso) { $0.tag.remove(tag) } }
    }

    public mutating func aggiungi(tag: UUID, agliAddebiti quali: some Sequence<UUID>, _ quando: Momento) {
        for id in quali { addebiti.cambia(id, il: quando.adesso) { $0.tag.insert(tag) } }
    }

    /// Cambia il metodo degli abbonamenti ancora aperti. Gli addebiti già
    /// avvenuti restano pagati con quello di allora.
    public mutating func assegna(metodo: UUID?, a quali: some Sequence<UUID>, _ quando: Momento) {
        let scelti = Set(quali)
        for abbonamento in abbonamenti.righe where scelti.contains(abbonamento.servizio) {
            if case .terminato = abbonamento.stato(oggi: quando.oggi) { continue }
            abbonamenti.cambia(abbonamento.id, il: quando.adesso) { $0.metodo = metodo }
        }
    }

    // MARK: Eliminazione

    /// I servizi della categoria passano a un'altra.
    public mutating func elimina(categoria: UUID, spostandoIn altra: UUID, _ quando: Momento) {
        guard categoria != altra else { return }
        assegna(categoria: altra, a: servizi.righe.filter { $0.categoria == categoria }.map(\.id), quando)
        categorie.elimina(categoria, il: quando.adesso)
    }

    public mutating func elimina(tag id: UUID, _ quando: Momento) {
        for servizio in servizi.righe where servizio.tag.contains(id) {
            servizi.cambia(servizio.id, il: quando.adesso) { $0.tag.remove(id) }
        }
        for addebito in addebiti.righe where addebito.tag.contains(id) {
            addebiti.cambia(addebito.id, il: quando.adesso) { $0.tag.remove(id) }
        }
        tag.elimina(id, il: quando.adesso)
    }

    /// Gli abbonamenti aperti passano all'altro metodo, se indicato. Lo storico
    /// continua a mostrare quello eliminato.
    public mutating func elimina(metodo: UUID, sostituendoCon altro: UUID?, _ quando: Momento) {
        for abbonamento in abbonamenti.righe where abbonamento.metodo == metodo {
            if case .terminato = abbonamento.stato(oggi: quando.oggi) { continue }
            abbonamenti.cambia(abbonamento.id, il: quando.adesso) { $0.metodo = altro }
        }
        metodi.elimina(metodo, il: quando.adesso)
    }
}
