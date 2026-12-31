import SwiftUI
import UserNotifications

@main
struct ContabillApp: App {
    @UIApplicationDelegateAdaptor(Delegato.self) private var delegato
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            Radice()
                .environment(Modello.condiviso)
                .environment(Navigazione.condivisa)
                .environment(Blocco.condiviso)
        }
        .onChange(of: fase, initial: true) { _, nuova in
            Blocco.condiviso.cambia(fase: nuova)
            if nuova == .active { Modello.condiviso.aggiornaGiorno() }
        }
    }
}

/// Riceve gli eventi che SwiftUI non espone: il tocco su un avviso e il cambio di giorno.
final class Delegato: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions opzioni: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // I titoli della barra sarebbero neri: SwiftUI non dà modo di cambiarli.
        let titoli: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor(named: "Testo") ?? .label]
        UINavigationBar.appearance().titleTextAttributes = titoli
        UINavigationBar.appearance().largeTitleTextAttributes = titoli
        return true
    }

    /// Chiamata a mezzanotte, quando cambia il fuso e quando si corregge l'ora.
    func applicationSignificantTimeChange(_ application: UIApplication) {
        Modello.condiviso.aggiornaGiorno()
    }

    nonisolated func userNotificationCenter(_ centro: UNUserNotificationCenter, willPresent avviso: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ centro: UNUserNotificationCenter, didReceive risposta: UNNotificationResponse) async {
        guard let testo = risposta.notification.request.content.userInfo["servizio"] as? String, let servizio = UUID(uuidString: testo) else { return }
        await MainActor.run { Navigazione.condivisa.mostra(servizio: servizio) }
    }
}
