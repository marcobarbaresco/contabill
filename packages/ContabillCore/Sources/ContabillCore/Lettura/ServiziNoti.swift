import Foundation

/// Un servizio che l'app riconosce dal nome, con la categoria già scelta.
public struct ServizioNoto: Identifiable, Hashable, Sendable {
    public let nome: String
    public let categoria: CategoriaIniziale
    /// Altri modi di scriverlo, già normalizzati.
    let alias: [String]
    /// La pagina ufficiale per disdire. Solo se verificata: altrimenti l'app
    /// propone una ricerca, che non porta mai a una pagina sbagliata.
    public let paginaDisdetta: String?

    public var id: String { nome }

    fileprivate init(_ nome: String, _ categoria: CategoriaIniziale, _ alias: [String] = [], disdetta: String? = nil) {
        self.nome = nome
        self.categoria = categoria
        self.alias = [nome.normalizzata] + alias
        self.paginaDisdetta = disdetta
    }

    fileprivate static func apple(_ nome: String, _ categoria: CategoriaIniziale = .intrattenimento, _ alias: [String] = []) -> ServizioNoto {
        ServizioNoto(nome, categoria, alias, disdetta: "https://apps.apple.com/account/subscriptions")
    }
}

public enum ServiziNoti {
    /// Pagine per disdire controllate a dicembre 2026 sui siti dei servizi.
    public static let tutti: [ServizioNoto] = [
        // Intrattenimento
        ServizioNoto("Netflix", .intrattenimento, disdetta: "https://www.netflix.com/cancelplan"),
        ServizioNoto("Spotify", .intrattenimento, ["spotify premium"], disdetta: "https://www.spotify.com/account/"),
        ServizioNoto("Disney+", .intrattenimento, ["disney plus", "disney"], disdetta: "https://help.disneyplus.com/it/article/disneyplus-cancel"),
        ServizioNoto("Prime Video", .intrattenimento, ["amazon prime video"]),
        ServizioNoto("YouTube Premium", .intrattenimento, ["youtube"], disdetta: "https://www.youtube.com/paid_memberships"),
        ServizioNoto("YouTube Music", .intrattenimento, disdetta: "https://www.youtube.com/paid_memberships"),
        .apple("Apple Music"), .apple("Apple TV", .intrattenimento, ["apple tv+", "apple tv plus"]),
        .apple("Apple Arcade"), .apple("Apple One"),
        ServizioNoto("NOW", .intrattenimento, ["now tv"]),
        ServizioNoto("Sky", .intrattenimento, ["sky tv", "sky wifi"], disdetta: "https://assistenza.sky.it/abbonamento/guida-info-disdetta-sky"),
        ServizioNoto("DAZN", .intrattenimento, disdetta: "https://my.dazn.com/it-IT/myaccount/subscription/cancel"),
        ServizioNoto("HBO Max", .intrattenimento, ["max"]),
        ServizioNoto("Paramount+", .intrattenimento, ["paramount plus", "paramount"]),
        ServizioNoto("discovery+", .intrattenimento, ["discovery plus"]),
        ServizioNoto("Infinity+", .intrattenimento, ["mediaset infinity", "infinity plus", "infinity"]),
        ServizioNoto("TIMVISION", .intrattenimento, ["tim vision"]),
        ServizioNoto("Crunchyroll", .intrattenimento), ServizioNoto("MUBI", .intrattenimento),
        ServizioNoto("Audible", .intrattenimento), ServizioNoto("Storytel", .intrattenimento),
        ServizioNoto("Kindle Unlimited", .intrattenimento, ["kindle"]),
        ServizioNoto("Amazon Music", .intrattenimento, ["amazon music unlimited"]),
        ServizioNoto("TIDAL", .intrattenimento), ServizioNoto("Deezer", .intrattenimento),
        ServizioNoto("SoundCloud", .intrattenimento), ServizioNoto("Twitch", .intrattenimento, ["twitch turbo"]),
        ServizioNoto("Patreon", .intrattenimento), ServizioNoto("Letterboxd", .intrattenimento),
        ServizioNoto("PlayStation Plus", .intrattenimento, ["ps plus", "playstation"], disdetta: "https://www.playstation.com/it-it/support/store/cancel-ps-store-subscription/"),
        ServizioNoto("Xbox Game Pass", .intrattenimento, ["game pass", "xbox"], disdetta: "https://account.microsoft.com/services"),
        ServizioNoto("Nintendo Switch Online", .intrattenimento, ["nintendo online", "nintendo"]),
        ServizioNoto("EA Play", .intrattenimento), ServizioNoto("GeForce NOW", .intrattenimento),
        ServizioNoto("Corriere della Sera", .intrattenimento, ["corriere"]), ServizioNoto("la Repubblica", .intrattenimento, ["repubblica"]),
        ServizioNoto("Il Sole 24 Ore", .intrattenimento, ["sole 24 ore"]), ServizioNoto("Il Post", .intrattenimento),
        ServizioNoto("La Gazzetta dello Sport", .intrattenimento, ["gazzetta"]), ServizioNoto("The New York Times", .intrattenimento, ["new york times", "nyt"]),

        // Software e IA
        ServizioNoto("Amazon Prime", .software, ["amazon", "prime"], disdetta: "https://www.amazon.it/gp/primecentral"),
        .apple("iCloud+", .software, ["icloud", "icloud plus"]),
        ServizioNoto("Google One", .software, disdetta: "https://one.google.com/settings"),
        ServizioNoto("Google AI Pro", .software, ["gemini", "gemini advanced"], disdetta: "https://one.google.com/settings"),
        ServizioNoto("ChatGPT", .software, ["chatgpt plus", "openai", "chat gpt"], disdetta: "https://help.openai.com/en/articles/7232927-canceling-your-chatgpt-subscription"),
        ServizioNoto("Claude", .software, ["claude pro", "claude max", "anthropic"], disdetta: "https://claude.ai/settings/billing"),
        ServizioNoto("Perplexity", .software), ServizioNoto("Midjourney", .software), ServizioNoto("Cursor", .software),
        ServizioNoto("GitHub", .software, ["github copilot", "copilot"], disdetta: "https://github.com/settings/billing"),
        ServizioNoto("Microsoft 365", .software, ["office 365", "office", "onedrive"], disdetta: "https://account.microsoft.com/services"),
        ServizioNoto("Adobe", .software, ["adobe creative cloud", "creative cloud", "photoshop", "lightroom"], disdetta: "https://helpx.adobe.com/it/manage-account/using/cancel-subscription.html"),
        ServizioNoto("Dropbox", .software, disdetta: "https://help.dropbox.com/billing/cancel-subscription"),
        ServizioNoto("Canva", .software), ServizioNoto("Figma", .software), ServizioNoto("Notion", .software),
        ServizioNoto("Evernote", .software), ServizioNoto("Todoist", .software), ServizioNoto("1Password", .software),
        ServizioNoto("Bitwarden", .software), ServizioNoto("Dashlane", .software), ServizioNoto("NordVPN", .software),
        ServizioNoto("Proton", .software, ["proton mail", "protonvpn", "proton vpn"]), ServizioNoto("Surfshark", .software),
        ServizioNoto("Apple Developer Program", .software, ["apple developer"]), ServizioNoto("JetBrains", .software),
        ServizioNoto("Aruba", .software), ServizioNoto("LinkedIn Premium", .software, ["linkedin"]), ServizioNoto("Duolingo", .software),
        ServizioNoto("Telegram Premium", .software, ["telegram"]), ServizioNoto("X Premium", .software, ["twitter blue"]),

        // Telefono e internet
        ServizioNoto("ho. Mobile", .telefono, ["ho mobile", "ho."]), ServizioNoto("Iliad", .telefono),
        ServizioNoto("TIM", .telefono), ServizioNoto("Vodafone", .telefono), ServizioNoto("WindTre", .telefono, ["wind tre", "wind"]),
        ServizioNoto("Fastweb", .telefono), ServizioNoto("Very Mobile", .telefono), ServizioNoto("Kena Mobile", .telefono, ["kena"]),
        ServizioNoto("PosteMobile", .telefono, ["poste mobile"]), ServizioNoto("CoopVoce", .telefono), ServizioNoto("Lyca Mobile", .telefono),
        ServizioNoto("spusu", .telefono), ServizioNoto("Tiscali", .telefono), ServizioNoto("Eolo", .telefono), ServizioNoto("Starlink", .telefono),
        ServizioNoto("Fibra di casa", .telefono, ["fibra", "internet di casa", "adsl"]),

        // Casa e utenze
        ServizioNoto("Enel Energia", .casa, ["enel"]), ServizioNoto("Eni Plenitude", .casa, ["plenitude", "eni"]), ServizioNoto("A2A", .casa),
        ServizioNoto("Edison", .casa), ServizioNoto("Hera", .casa), ServizioNoto("Sorgenia", .casa), ServizioNoto("Octopus Energy", .casa, ["octopus"]),
        ServizioNoto("Luce", .casa, ["bolletta della luce", "elettricita"]), ServizioNoto("Gas", .casa, ["bolletta del gas"]),
        ServizioNoto("Acqua", .casa, ["bolletta dell'acqua"]), ServizioNoto("Affitto", .casa), ServizioNoto("Condominio", .casa, ["spese condominiali"]),
        ServizioNoto("Canone RAI", .casa, ["canone rai tv", "rai"]), ServizioNoto("Verisure", .casa),

        // Salute e sport
        ServizioNoto("Palestra", .salute, ["gym"]), ServizioNoto("Piscina", .salute), ServizioNoto("McFIT", .salute),
        ServizioNoto("Virgin Active", .salute), ServizioNoto("FitActive", .salute, ["fit active"]), ServizioNoto("Anytime Fitness", .salute),
        ServizioNoto("Fitprime", .salute), ServizioNoto("Strava", .salute), .apple("Apple Fitness+", .salute, ["apple fitness"]),
        ServizioNoto("Komoot", .salute), ServizioNoto("Garmin Connect+", .salute, ["garmin"]), ServizioNoto("Headspace", .salute),
        ServizioNoto("Calm", .salute), ServizioNoto("Zwift", .salute),

        // Trasporti
        ServizioNoto("Telepass", .trasporti), ServizioNoto("UnipolMove", .trasporti, ["unipol move"]), ServizioNoto("Uber One", .trasporti, ["uber"]),
        ServizioNoto("Abbonamento treno", .trasporti, ["trenitalia", "treno"]), ServizioNoto("Abbonamento autobus", .trasporti, ["autobus", "bus"]),
        ServizioNoto("Parcheggio", .trasporti, ["garage"]), ServizioNoto("Tesla Premium Connectivity", .trasporti, ["tesla"]),

        // Assicurazioni
        ServizioNoto("Assicurazione auto", .assicurazioni, ["rc auto", "polizza auto"]),
        ServizioNoto("Assicurazione moto", .assicurazioni, ["polizza moto"]),
        ServizioNoto("Assicurazione casa", .assicurazioni, ["polizza casa"]),
        ServizioNoto("Assicurazione sanitaria", .assicurazioni, ["polizza sanitaria"]),
        ServizioNoto("Assicurazione", .assicurazioni, ["polizza"]),

        // Altro
        ServizioNoto("Glovo Prime", .altro, ["glovo"]), ServizioNoto("Deliveroo Plus", .altro, ["deliveroo"]),
        ServizioNoto("Revolut", .altro, ["revolut premium", "revolut metal", "revolut ultra"]), ServizioNoto("N26", .altro),
        ServizioNoto("American Express", .altro, ["amex"]), ServizioNoto("Tinder", .altro), ServizioNoto("HelloFresh", .altro),
    ]

    /// Il servizio con quel nome o con un suo alias.
    public static func chiamato(_ nome: String) -> ServizioNoto? {
        let cercato = nome.normalizzata
        return tutti.first { $0.alias.contains(cercato) }
    }

    /// Per la scelta da elenco: prima chi comincia con il testo, poi chi lo contiene.
    public static func suggeriti(per testo: String, massimo: Int = 8) -> [ServizioNoto] {
        let cercato = testo.normalizzata
        guard !cercato.isEmpty else { return [] }
        let inizio = tutti.filter { $0.alias.contains { $0.hasPrefix(cercato) } }
        let dentro = tutti.filter { noto in !inizio.contains(noto) && noto.alias.contains { $0.contains(cercato) } }
        return Array((inizio + dentro).prefix(massimo))
    }

    /// Dove cercare come disdire, quando la pagina ufficiale non è nota.
    public static func ricercaDisdetta(_ nome: String) -> URL? {
        var indirizzo = URLComponents(string: "https://www.google.com/search")
        indirizzo?.queryItems = [URLQueryItem(name: "q", value: "come disdire \(nome)")]
        return indirizzo?.url
    }
}
