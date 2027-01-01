import ContabillArchivio
import ContabillCore
import Foundation
import Observation
import WidgetKit

/// Lo stato dell'app: i dati, il giorno di oggi e le operazioni che li cambiano.
///
/// Ogni operazione passa da `esegui`: cambia i dati, li salva e ricalcola totali
/// ed elenchi. Se il salvataggio non riesce, sullo schermo resta tutto com'era.
@Observable
final class Modello {
    static let condiviso = Modello()

    /// Totali, elenchi e scadenze, ricalcolati a ogni modifica.
    private(set) var libro: Libro
    /// Il motivo per cui l'archivio non si apre. In quel caso non si tocca nulla.
    private(set) var archivioBloccato: String?
    /// L'ultimo errore da mostrare.
    var errore: String?

    @ObservationIgnored private var archivio: Archivio?
    @ObservationIgnored private var seguito: Task<Void, Never>?

    private init() {
        libro = Libro(Dati(), oggi: Self.adesso.oggi)
        apri()
    }

    var quando: Momento { Self.adesso }

    /// L'ora attuale. Con i dati di esempio il tempo è fermo.
    private static var adesso: Momento {
        #if DEBUG
        if Esempio.attivo { return Esempio.quando }
        #endif
        return Momento()
    }

    // MARK: Archivio

    static let cartella = URL.applicationSupportDirectory.appending(path: "Contabill", directoryHint: .isDirectory)

    func apri() {
        do {
            #if DEBUG
            if Esempio.attivo { return try apri(Archivio(percorso: ":memory:"), Esempio.dati) }
            #endif
            try FileManager.default.createDirectory(at: Self.cartella, withIntermediateDirectories: true)
            let percorso = Self.cartella.appending(path: "contabill.sqlite").path(percentEncoded: false)
            let archivio = try Archivio(percorso: percorso) { try $0.copia(in: Self.nuovaCopia("aggiornamento")) }
            try apri(archivio, archivio.leggi())
        } catch {
            archivioBloccato = "\(error)"
        }
    }

    private func apri(_ archivio: Archivio, _ letti: Dati) throws {
        let quando = Self.adesso
        var dati = letti
        if dati.categorie.tutte.isEmpty { dati.categorie = Dati.iniziali(il: quando.adesso, nome: \.nome).categorie }
        dati.creaAddebitiMaturati(quando)
        try archivio.scrivi(da: archivio.leggi(), a: dati)
        self.archivio = archivio
        archivioBloccato = nil
        libro = Libro(dati, oggi: quando.oggi)
        prosegui()
    }

    /// Il percorso di un file nuovo, dove mettere da parte l'archivio.
    private static func nuovaCopia(_ motivo: String) throws -> String {
        let copie = cartella.appending(path: "Copie", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: copie, withIntermediateDirectories: true)
        // Si tengono solo le ultime: i nomi cominciano con la data, quindi sono in ordine.
        let vecchie = try FileManager.default.contentsOfDirectory(at: copie, includingPropertiesForKeys: nil).sorted { $0.path() < $1.path() }
        for vecchia in vecchie.dropLast(4) { try? FileManager.default.removeItem(at: vecchia) }
        let nome = "\(DataCivile(Date()).iso)-\(Int(Date().timeIntervalSince1970))-\(motivo).sqlite"
        return copie.appending(path: nome).path(percentEncoded: false)
    }

    // MARK: Operazioni

    /// Esegue un'operazione e la salva. Restituisce `nil` se il salvataggio non riesce.
    @discardableResult
    func esegui<Esito>(_ operazione: (inout Dati, Momento) throws -> Esito) -> Esito? {
        guard let archivio else { return nil }
        let quando = Self.adesso
        var dati = libro.dati
        do {
            let esito = try operazione(&dati, quando)
            try archivio.scrivi(da: libro.dati, a: dati)
            libro = Libro(dati, oggi: quando.oggi)
            prosegui()
            return esito
        } catch {
            errore = String(localized: "Non sono riuscito a salvare. I dati sono rimasti com’erano. Dettaglio: \("\(error)")")
            return nil
        }
    }

    /// Da chiamare quando l'app torna in primo piano o cambia il giorno.
    func aggiornaGiorno() {
        guard archivio != nil, Self.adesso.oggi != libro.oggi else { return }
        esegui { $0.creaAddebitiMaturati($1) }
    }

    /// Sostituisce tutto con una copia di sicurezza, dopo aver messo da parte i dati attuali.
    func ripristina(_ copia: CopiaDiSicurezza) -> Bool {
        let esito: Void? = esegui { dati, quando in
            if !dati.senzaServizi { try archivio?.copia(in: Self.nuovaCopia("ripristino")) }
            dati = copia.dati
            dati.creaAddebitiMaturati(quando)
        }
        return esito != nil
    }

    /// Dopo una modifica: riprogramma gli avvisi e aggiorna i widget e la ricerca del telefono.
    /// Aspetta un istante, così a più modifiche di seguito corrisponde un solo giro.
    private func prosegui() {
        seguito?.cancel()
        #if DEBUG
        if Esempio.attivo { return }
        #endif
        seguito = Task { [libro] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            Self.aggiornaWidget(libro)
            await Avvisi.programma(libro)
            guard !Task.isCancelled else { return }
            await Spotlight.aggiorna(libro)
        }
    }

    /// Con il blocco attivo i widget non mostrano nulla: stanno anche sulla schermata di blocco.
    private static func aggiornaWidget(_ libro: Libro) {
        VetrinaCondivisa.scrivi(Blocco.condiviso.attivo ? nil : Vetrina(libro))
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Quando cambiano le impostazioni degli avvisi o il blocco.
    func aggiornaTelefono() { prosegui() }
}
