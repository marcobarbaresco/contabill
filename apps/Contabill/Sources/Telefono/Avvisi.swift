import ContabillCore
import Foundation
import UserNotifications

/// Gli avvisi sul telefono. Quali e quando lo decide `Libro.avvisi`; qui si
/// scrivono i testi e si mettono in coda.
enum Avvisi {
    private static var centro: UNUserNotificationCenter { .current() }

    /// Minuti dalla mezzanotte. Di partenza le nove.
    static var orario: Int {
        get { UserDefaults.standard.object(forKey: "orarioAvvisi") as? Int ?? 9 * 60 }
        set { UserDefaults.standard.set(newValue, forKey: "orarioAvvisi") }
    }

    /// Quando arriva un avviso: alla sua ora, se l'anticipo è in ore, o a quella scelta.
    private static func minuti(_ avviso: Avviso) -> Int {
        if let suoi = avviso.minuti { suoi } else { orario }
    }

    /// Per esempio «sabato 9 gennaio alle 18:00».
    static func quandoArriva(_ avviso: Avviso) -> String {
        let giorno = avviso.giorno.istante(), minuti = minuti(avviso)
        let ora = Calendar.current.date(bySettingHour: minuti / 60, minute: minuti % 60, second: 0, of: giorno) ?? giorno
        return String(localized: "\(giorno.formatted(.dateTime.weekday(.wide).day().month(.wide))) alle \(ora.formatted(date: .omitted, time: .shortened))")
    }

    static var permesso: UNAuthorizationStatus {
        get async { await centro.notificationSettings().authorizationStatus }
    }

    /// Chiede il permesso una volta sola, poi mette in coda gli avvisi.
    static func chiediPermesso() async {
        guard await permesso == .notDetermined else { return }
        if (try? await centro.requestAuthorization(options: [.alert, .sound])) == true { Modello.condiviso.aggiornaTelefono() }
    }

    /// Sostituisce tutti gli avvisi in coda. iOS ne accetta 64: `Libro.avvisi` si
    /// ferma prima, e i successivi si aggiungono alla prossima apertura.
    static func programma(_ libro: Libro) async {
        guard await permesso == .authorized else { return }
        let richieste = libro.avvisi().map { avviso in
            let (titolo, testo) = testi(avviso, libro)
            var quando = DateComponents(year: avviso.giorno.anno, month: avviso.giorno.mese, day: avviso.giorno.giorno)
            quando.hour = minuti(avviso) / 60
            quando.minute = minuti(avviso) % 60
            return UNNotificationRequest(identifier: avviso.id, content: contenuto(titolo, testo, servizio: avviso.servizio),
                                         trigger: UNCalendarNotificationTrigger(dateMatching: quando, repeats: false))
        }
        centro.removeAllPendingNotificationRequests()
        for richiesta in richieste { try? await centro.add(richiesta) }
    }

    /// Un avviso vero tra cinque secondi, per vedere se arrivano.
    static func prova() async -> Bool {
        let contenuto = contenuto(String(localized: "Gli avvisi funzionano"), String(localized: "Così ti avviserò prima dei rinnovi e dei termini per disdire."), servizio: nil)
        let tra = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        return (try? await centro.add(UNNotificationRequest(identifier: "prova", content: contenuto, trigger: tra))) != nil
    }

    private static func contenuto(_ titolo: String, _ testo: String, servizio: UUID?) -> UNNotificationContent {
        let contenuto = UNMutableNotificationContent()
        contenuto.title = titolo
        contenuto.body = testo
        contenuto.sound = .default
        if let servizio {
            contenuto.threadIdentifier = servizio.uuidString
            contenuto.userInfo = ["servizio": servizio.uuidString]
        }
        return contenuto
    }

    static func testi(_ avviso: Avviso, _ libro: Libro) -> (titolo: String, testo: String) {
        let nome = libro.dati.servizi[avviso.servizio]?.nome ?? ""
        let abbonamento = libro.dati.abbonamenti[avviso.abbonamento]
        let prezzo = avviso.costo.euro.testo
        // Il testo si legge il giorno dell'avviso: «oggi» e «domani» si contano da lì.
        let giorni = avviso.data.giorni(da: avviso.giorno)

        switch avviso.tipo {
        case .rinnovo:
            let titolo = switch giorni {
            case 0: String(localized: "\(nome) si rinnova oggi")
            case 1: String(localized: "\(nome) si rinnova domani")
            default: String(localized: "\(nome) si rinnova \(avviso.data.conArticolo)")
            }
            guard let metodo = libro.nomeMetodo(abbonamento?.metodo) else { return (titolo, String(localized: "Prossimo addebito di \(prezzo)")) }
            return (titolo, String(localized: "Prossimo addebito di \(prezzo) con \(metodo)"))
        case .termine:
            let titolo = switch giorni {
            case 0: String(localized: "\(nome): oggi è l’ultimo giorno per disdire")
            case 1: String(localized: "\(nome): disdici entro domani")
            default: String(localized: "\(nome): disdici entro \(avviso.data.conArticolo)")
            }
            return (titolo, String(localized: "Altrimenti \(avviso.rinnovo.conArticolo) si rinnova a \(prezzo)"))
        case .fineProva:
            return (String(localized: "\(nome): la prova finisce \(avviso.rinnovo.conArticolo)"),
                    String(localized: "Se non disdici entro \(avviso.data.conArticolo) paghi \(prezzo) \(abbonamento?.frequenza.dopoIlPrezzo ?? "")"))
        }
    }
}
