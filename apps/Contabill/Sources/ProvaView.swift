import ContabillCore
import SwiftUI

/// Schermata provvisoria: serve solo a verificare firma, TestFlight e tema.
struct ProvaView: View {
    private let versione = VersioneApp(info: Bundle.main.infoDictionary ?? [:])

    var body: some View {
        ZStack {
            Color("Sfondo").ignoresSafeArea()

            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Contabill")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text(versione.etichetta)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color("SchedaTesto"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(Color("Scheda"), in: .rect(cornerRadius: 26))

                Label("L’app è installata e funziona", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Color("Testo"))
            }
            .padding(16)
        }
    }
}

#Preview {
    ProvaView()
}
