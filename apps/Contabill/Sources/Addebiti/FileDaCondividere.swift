import ContabillCore
import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Un file creato solo quando si sceglie dove mandarlo.
nonisolated struct FileDaCondividere: Transferable, Sendable {
    nonisolated enum Tipo: Sendable { case excel, csv, copia }

    let tipo: Tipo
    let libro: Libro
    let filtro: Filtro
    let parole: ParoleFogli

    @MainActor static func excel(_ libro: Libro, _ filtro: Filtro = Filtro(.sempre)) -> FileDaCondividere {
        FileDaCondividere(tipo: .excel, libro: libro, filtro: filtro, parole: .tradotte)
    }

    @MainActor static func csv(_ libro: Libro, _ filtro: Filtro = Filtro(.sempre)) -> FileDaCondividere {
        FileDaCondividere(tipo: .csv, libro: libro, filtro: filtro, parole: .tradotte)
    }

    @MainActor static func copia(_ libro: Libro) -> FileDaCondividere {
        FileDaCondividere(tipo: .copia, libro: libro, filtro: Filtro(.sempre), parole: .tradotte)
    }

    static var transferRepresentation: some TransferRepresentation {
        // Il tipo giusto fa comparire le app giuste nel menu di condivisione.
        FileRepresentation(exportedContentType: UTType(filenameExtension: "xlsx") ?? .data) { SentTransferredFile(try $0.scrivi()) }
            .exportingCondition { $0.tipo == .excel }
        FileRepresentation(exportedContentType: .commaSeparatedText) { SentTransferredFile(try $0.scrivi()) }
            .exportingCondition { $0.tipo == .csv }
        FileRepresentation(exportedContentType: .json) { SentTransferredFile(try $0.scrivi()) }
            .exportingCondition { $0.tipo == .copia }
    }

    private func scrivi() throws -> URL {
        let nome: String, contenuto: Data
        switch tipo {
        case .excel:
            nome = "Contabill \(libro.oggi.iso).xlsx"
            contenuto = Excel.file([libro.foglioAddebiti(filtro, parole), libro.foglioAbbonamenti(parole)])
        case .csv:
            nome = "Contabill \(libro.oggi.iso).csv"
            contenuto = libro.foglioAddebiti(filtro, parole).csv(virgola: Locale.current.decimalSeparator == ",")
        case .copia:
            nome = "Contabill copia \(libro.oggi.iso).json"
            contenuto = try CopiaDiSicurezza(libro.dati, creata: Date()).file()
        }
        let cartella = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let file = cartella.appending(path: nome)
        try contenuto.write(to: file, options: .atomic)
        return file
    }
}

extension ParoleFogli {
    /// Le parole nella lingua del telefono, già risolte: il file si scrive fuori dallo schermo.
    static var tradotte: ParoleFogli {
        var parole: [Voce: String] = [:]
        for voce in Voce.allCases { parole[voce] = voce.testo }
        let frequenze = Dictionary(uniqueKeysWithValues: Frequenza.Unita.allCases.flatMap { unita in (1...60).map { Frequenza(ogni: $0, unita) } }.map { ($0, $0.nome) })
        return ParoleFogli { [parole] in parole[$0] ?? "" } frequenza: { [frequenze] in frequenze[$0] ?? "" }
    }
}

extension ParoleFogli.Voce {
    fileprivate var testo: String {
        switch self {
        case .addebiti: String(localized: "Addebiti")
        case .abbonamenti: String(localized: "Abbonamenti")
        case .data: String(localized: "Data")
        case .servizio: String(localized: "Servizio")
        case .categoria: String(localized: "Categoria")
        case .tag: String(localized: "Tag")
        case .importo: String(localized: "Importo in euro")
        case .prezzoOriginale: String(localized: "Prezzo originale")
        case .valuta: String(localized: "Valuta")
        case .metodo: String(localized: "Pagato con")
        case .stato: String(localized: "Stato")
        case .nota: String(localized: "Nota")
        case .prezzo: String(localized: "Prezzo")
        case .frequenza: String(localized: "Si rinnova")
        case .dal: String(localized: "Dal")
        case .prossimoRinnovo: String(localized: "Prossimo rinnovo")
        case .disdiciEntro: String(localized: "Disdici entro")
        case .spesoFinora: String(localized: "Speso finora")
        case .previsto: String(localized: "previsto")
        case .daConfermare: String(localized: "da confermare")
        case .confermato: String(localized: "confermato")
        case .inProva: String(localized: "in prova")
        case .attivo: String(localized: "attivo")
        case .inPausa: String(localized: "in pausa")
        case .disdetto: String(localized: "disdetto")
        case .terminato: String(localized: "terminato")
        }
    }
}
