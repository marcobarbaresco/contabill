import SwiftUI
import VisionKit

/// La fotocamera per documenti di sistema: trova i bordi e raddrizza da sola.
struct Scanner: UIViewControllerRepresentable {
    static var disponibile: Bool {
        #if DEBUG
        // Nel simulatore non c'è, ma nelle immagini delle schermate si deve vedere.
        if Esempio.attivo { return true }
        #endif
        return VNDocumentCameraViewController.isSupported
    }

    let fatto: (UIImage) -> Void
    @Environment(\.dismiss) private var chiudi

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let fotocamera = VNDocumentCameraViewController()
        fotocamera.delegate = context.coordinator
        return fotocamera
    }

    func updateUIViewController(_ fotocamera: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinatore { Coordinatore(self) }

    final class Coordinatore: NSObject, VNDocumentCameraViewControllerDelegate {
        private let scanner: Scanner

        init(_ scanner: Scanner) { self.scanner = scanner }

        func documentCameraViewController(_ fotocamera: VNDocumentCameraViewController, didFinishWith scansione: VNDocumentCameraScan) {
            scanner.chiudi()
            if scansione.pageCount > 0 { scanner.fatto(scansione.imageOfPage(at: 0)) }
        }

        func documentCameraViewControllerDidCancel(_ fotocamera: VNDocumentCameraViewController) { scanner.chiudi() }

        func documentCameraViewController(_ fotocamera: VNDocumentCameraViewController, didFailWithError errore: any Error) { scanner.chiudi() }
    }
}
