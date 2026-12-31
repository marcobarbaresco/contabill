import ContabillCore
import UIKit
import Vision

/// Riconosce il testo in una foto, sul telefono.
enum LetturaRicevuta {
    static func righe(di immagine: UIImage) async -> [String] {
        guard let foto = immagine.cgImage else { return [] }
        return await righe(foto, CGImagePropertyOrientation(immagine.imageOrientation))
    }

    @concurrent private static func righe(_ foto: CGImage, _ verso: CGImagePropertyOrientation) async -> [String] {
        var richiesta = RecognizeTextRequest()
        richiesta.recognitionLevel = .accurate
        richiesta.recognitionLanguages = [Locale.Language(identifier: "it-IT"), Locale.Language(identifier: "en-US")]
        // La correzione cambierebbe i nomi dei servizi in parole del dizionario.
        richiesta.usesLanguageCorrection = false
        guard let trovati = try? await richiesta.perform(on: foto, orientation: verso) else { return [] }
        return trovati.compactMap { trovato -> PezzoDiTesto? in
            guard let testo = trovato.topCandidates(1).first?.string else { return nil }
            // Vision misura dal basso, da 0 a 1.
            let sopra = Double(trovato.topLeft.y), sotto = Double(trovato.bottomLeft.y)
            return PezzoDiTesto(testo: testo, sinistra: Double(trovato.topLeft.x), centro: 1 - (sopra + sotto) / 2, altezza: abs(sopra - sotto))
        }.righe
    }
}

extension CGImagePropertyOrientation {
    fileprivate init(_ verso: UIImage.Orientation) {
        self = switch verso {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
