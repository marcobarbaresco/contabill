import SwiftUI
import UIKit

extension View {
    /// Per gli elenchi con campi da scrivere: la tastiera si chiude con «Fine», toccando
    /// fuori dal campo o trascinando. Il tastierino dei numeri non ha un tasto Invio.
    func tastieraChiudibile() -> some View {
        scrollDismissesKeyboard(.interactively)
            .background { ToccoFuori().accessibilityHidden(true) }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                        .fontWeight(.semibold)
                }
            }
    }
}

/// Chiude la tastiera a un tocco fuori dai campi. Un gesto di SwiftUI sull'elenco
/// toglierebbe il tocco a righe e pulsanti: questo ascolta soltanto.
private struct ToccoFuori: UIViewRepresentable {
    func makeUIView(context: Context) -> Ascolto { Ascolto() }
    func updateUIView(_ vista: Ascolto, context: Context) {}

    final class Ascolto: UIView, UIGestureRecognizerDelegate {
        private let gesto = UITapGestureRecognizer()

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            gesto.cancelsTouchesInView = false
            gesto.delegate = self
            gesto.addTarget(self, action: #selector(chiudi))
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        // Il gesto vive sulla finestra solo finché l'elenco è sullo schermo.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            gesto.view?.removeGestureRecognizer(gesto)
            window?.addGestureRecognizer(gesto)
        }

        @objc private func chiudi() { window?.endEditing(true) }

        func gestureRecognizer(_ gesto: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool {
            guard let toccata = tocco.view else { return false }
            // Un altro campo tiene aperta la tastiera. Il menu Copia e Incolla sta fuori
            // dalla schermata, e non deve chiuderla.
            return !toccata.antenati.contains { $0 is any UITextInput } && toccata.radice === radice
        }

        func gestureRecognizer(_ gesto: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
    }
}

extension UIView {
    /// La vista stessa e quelle che la contengono, finestra esclusa.
    fileprivate var antenati: [UIView] { Array(sequence(first: self) { $0.superview }.prefix { !($0 is UIWindow) }) }
    /// La vista più esterna della schermata, subito sotto la finestra.
    fileprivate var radice: UIView? { antenati.last }
}
