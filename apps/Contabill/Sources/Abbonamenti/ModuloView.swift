import ContabillCore
import PhotosUI
import SwiftUI

/// La scheda di un abbonamento, nuovo o da modificare. Per uno nuovo basta una
/// frase o la foto di una ricevuta: l'app compila i campi e chi la usa controlla.
struct ModuloView: View {
    enum Campo: Hashable { case nome, categoria, tag, prezzo, frequenza, inizio, prova, metodo, pagina }
    private enum Fuoco: Hashable { case frase, prezzo, inEuro, pagina, note }

    @Environment(Modello.self) private var modello
    @Environment(\.dismiss) private var chiudi

    private let modifica: UUID?
    @State private var bozza: Bozza
    @State private var iniziale: Bozza
    @State private var frase: String
    /// I campi scritti a mano: una nuova lettura della frase non li tocca.
    @State private var aMano: Set<Campo> = []
    @State private var compilati = 0
    @State private var lettura = Lettura.ferma
    @State private var chiediPortata = false
    @State private var chiediScarta = false
    @State private var chiediElimina = false
    @State private var scansiona = false
    @State private var scegliFoto = false
    @State private var foto: PhotosPickerItem?
    @FocusState private var fuoco: Fuoco?

    enum Lettura: Equatable {
        case ferma, inCorso, senzaEsito
    }

    init(frase: String) {
        modifica = nil
        let bozza = Bozza(oggi: Modello.condiviso.libro.oggi)
        _bozza = State(initialValue: bozza)
        _iniziale = State(initialValue: bozza)
        _frase = State(initialValue: frase)
    }

    init(modifica id: UUID) {
        modifica = id
        let libro = Modello.condiviso.libro
        let bozza = libro.dati.modulo(di: id, oggi: libro.oggi).map(Bozza.init) ?? Bozza(oggi: libro.oggi)
        _bozza = State(initialValue: bozza)
        _iniziale = State(initialValue: bozza)
        _frase = State(initialValue: "")
    }

    var body: some View {
        NavigationStack {
            List {
                if modifica == nil { sezioneFrase }
                sezioneServizio
                sezionePrezzo
                sezioneExtra
                sezioneDisdetta
                if modifica != nil { sezioneElimina }
            }
            .elencoContabill()
            .navigationTitle(modifica == nil ? "Nuovo abbonamento" : "Modifica")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { barra }
            .scrollDismissesKeyboard(.interactively)
            #if DEBUG
            .navigationDestination(isPresented: .constant(Esempio.schermata == "avvisami")) { sceltaAvviso }
            #endif
        }
        .interactiveDismissDisabled(bozza != iniziale)
        .task(id: frase) { await leggiFrase() }
        .photosPicker(isPresented: $scegliFoto, selection: $foto, matching: .images)
        .onChange(of: foto) { _, scelta in
            guard let scelta else { return }
            foto = nil
            Task { await leggi(scelta) }
        }
        .fullScreenCover(isPresented: $scansiona) {
            Scanner { immagine in Task { await leggi(immagine) } }.ignoresSafeArea()
        }
        .confirmationDialog("Da quando vale la modifica?", isPresented: $chiediPortata, titleVisibility: .visible) {
            Button("Dal prossimo addebito") { salvaModifica(.daOra) }
            Button("Correggi anche gli addebiti passati") { salvaModifica(.ancheIlPassato) }
        } message: {
            Text("Gli addebiti già confermati non cambiano mai.")
        }
    }

    // MARK: Barra

    @ToolbarContentBuilder private var barra: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Chiudi", systemImage: Simbolo.chiudi) { if bozza == iniziale { chiudi() } else { chiediScarta = true } }
                .labelStyle(.iconOnly)
                .confirmationDialog("Scartare le modifiche?", isPresented: $chiediScarta, titleVisibility: .visible) {
                    Button("Scarta", role: .destructive) { chiudi() }
                }
        }
        ToolbarItem(placement: .confirmationAction) { PulsantePrincipale(titolo: "Salva", attivo: bozza.completa.problemi.isEmpty, azione: salva) }
    }

    private func salva() {
        let modulo = bozza.completa
        guard let modifica else {
            if modello.esegui({ $0.aggiungi(modulo, $1) }) != nil { finito(modulo) }
            return
        }
        if modello.libro.dati.serveLaPortata(per: modifica, modulo, oggi: modello.libro.oggi) {
            fuoco = nil
            chiediPortata = true
        } else {
            salvaModifica(.ancheIlPassato)
        }
    }

    private func salvaModifica(_ portata: Portata) {
        guard let modifica else { return }
        let modulo = bozza.completa
        if modello.esegui({ $0.modifica(modifica, con: modulo, portata, $1) }) != nil { finito(modulo) }
    }

    private func finito(_ modulo: ModuloAbbonamento) {
        // Il permesso per gli avvisi si chiede solo quando ha senso.
        if modulo.avviso != nil { Task { await Avvisi.chiediPermesso() } }
        chiudi()
    }

    // MARK: Frase e ricevuta

    private var sezioneFrase: some View {
        Riquadro {
            VStack(alignment: .leading, spacing: 8) {
                Text("Descrivilo in una frase").font(.subheadline).foregroundStyle(.testoSecondario)
                TextField("Netflix 13,99 al mese dal 3 marzo", text: $frase, axis: .vertical)
                    .font(.title3.weight(.semibold))
                    .focused($fuoco, equals: .frase)
                    .submitLabel(.done)
                    .onChange(of: frase) { _, nuova in
                        // In un campo su più righe il tasto Fine scrive un a capo.
                        guard nuova.contains("\n") else { return }
                        frase = nuova.replacingOccurrences(of: "\n", with: " ")
                        fuoco = nil
                    }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        testoEsito
                        Spacer(minLength: 0)
                        menuRicevuta
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        testoEsito
                        menuRicevuta
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var testoEsito: some View {
        Text(esito).font(.footnote.weight(.semibold)).foregroundStyle(lettura == .senzaEsito ? .scadenza : .dato)
    }

    private var menuRicevuta: some View {
        Menu {
            if Scanner.disponibile { Button("Scansiona un foglio", systemImage: Simbolo.scansiona) { scansiona = true } }
            Button("Scegli un’immagine", systemImage: Simbolo.foto) { scegliFoto = true }
        } label: {
            // Non un'etichetta: negli elenchi riserva al simbolo una colonna intera.
            HStack(spacing: 8) {
                Image(systemName: Simbolo.ricevuta).accessibilityHidden(true)
                Text("Ricevuta")
            }
        }
        .menuStyle(.button)
        .buttonStyle(StileTenue(testo: .testo))
        .disabled(lettura == .inCorso)
    }

    private var esito: LocalizedStringKey {
        switch lettura {
        case .inCorso: "Sto leggendo…"
        case .senzaEsito: "Non ho trovato prezzo o servizio. Compila i campi qui sotto."
        case .ferma: compilati > 0 ? "\(compilati) campi compilati, controllali" : ""
        }
    }

    private func leggiFrase() async {
        guard modifica == nil else { return }
        guard !frase.isEmpty else {
            // Cancellata la frase, se ne va anche ciò che aveva compilato.
            if compilati > 0 { applica(SchedaLetta()) }
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        let regole = Lettore(modello.libro).leggi(frase)
        applica(regole)

        // Se le regole non bastano ci prova Apple Intelligence, a frase finita.
        guard regole.nome == nil || regole.importo == nil, frase.split(separator: " ").count >= 3, LetturaIntelligente.disponibile else { return }
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        lettura = .inCorso
        let modello = await LetturaIntelligente.leggi(frase, oggi: modello.libro.oggi)
        lettura = .ferma
        guard !Task.isCancelled, let modello else { return }
        applica(regole.completata(con: modello))
    }

    private func leggi(_ scelta: PhotosPickerItem) async {
        lettura = .inCorso
        guard let dati = try? await scelta.loadTransferable(type: Data.self), let immagine = UIImage(data: dati) else {
            lettura = .senzaEsito
            return
        }
        await leggi(immagine)
    }

    private func leggi(_ immagine: UIImage) async {
        lettura = .inCorso
        let righe = await LetturaRicevuta.righe(di: immagine)
        var scheda = Lettore(modello.libro).leggiRicevuta(righe)
        if !righe.isEmpty, LetturaIntelligente.disponibile,
           let modello = await LetturaIntelligente.leggi(righe.joined(separator: "\n"), oggi: modello.libro.oggi) {
            // Sul prezzo valgono le regole, che lo cercano vicino al totale.
            scheda = scheda.completata(con: modello)
        }
        applica(scheda)
        lettura = scheda.nome == nil && scheda.importo == nil ? .senzaEsito : .ferma
    }

    /// Riempie i campi. Ciò che questa lettura non trova torna al valore di partenza.
    private func applica(_ scheda: SchedaLetta) {
        if !aMano.contains(.nome) { compila(nome: scheda.nome ?? "", noto: scheda.noto) }
        metti(scheda.importo.map(Bozza.scritto), in: \.prezzo, .prezzo)
        metti(scheda.valuta, in: \.valuta, .prezzo)
        metti(scheda.frequenza, in: \.modulo.frequenza, .frequenza)
        metti(scheda.inizio, in: \.modulo.inizio, .inizio)
        metti(scheda.fineProva, in: \.modulo.fineProva, .prova)
        metti(scheda.metodo, in: \.modulo.metodo, .metodo)
        compilati = scheda.campi
    }

    /// Un servizio già usato porta con sé categoria, tag e pagina, uno noto solo categoria e pagina.
    private func compila(nome: String, noto: ServizioNoto?) {
        bozza.modulo.nome = nome
        let dati = modello.libro.dati
        let mio = dati.servizio(chiamato: nome), noto = noto ?? ServiziNoti.chiamato(nome)
        let categoria: UUID? = mio?.categoria ?? noto.flatMap { dati.categorie[$0.categoria.id]?.id } ?? iniziale.modulo.categoria
        metti(categoria, in: \.modulo.categoria, .categoria)
        metti(mio?.tag, in: \.modulo.tag, .tag)
        metti(mio?.paginaDisdetta ?? noto?.paginaDisdetta, in: \.modulo.paginaDisdetta, .pagina)
    }

    /// Un campo scritto a mano non si tocca.
    private func metti<Valore>(_ valore: Valore?, in percorso: WritableKeyPath<Bozza, Valore>, _ campo: Campo) {
        if !aMano.contains(campo) { bozza[keyPath: percorso] = valore ?? iniziale[keyPath: percorso] }
    }

    /// Un collegamento che ricorda se il campo è stato cambiato a mano.
    private func campo<Valore: Equatable & Sendable>(_ percorso: WritableKeyPath<Bozza, Valore> & Sendable, _ campo: Campo) -> Binding<Valore> {
        Binding { bozza[keyPath: percorso] } set: { nuovo in
            guard bozza[keyPath: percorso] != nuovo else { return }
            bozza[keyPath: percorso] = nuovo
            aMano.insert(campo)
        }
    }

    // MARK: Servizio

    private var sezioneServizio: some View {
        let libro = modello.libro
        return Riquadro {
            if modifica == nil {
                NavigationLink {
                    SceltaServizio(testo: bozza.modulo.nome) { nome, noto in
                        aMano.insert(.nome)
                        compila(nome: nome, noto: noto)
                    }
                } label: {
                    RigaValore(etichetta: "Servizio", valore: bozza.modulo.nome.isEmpty ? String(localized: "Scegli") : bozza.modulo.nome,
                               colore: bozza.modulo.nome.isEmpty ? .accentColor : .testo)
                }
            } else {
                LabeledContent {
                    TextField("Nome", text: campo(\.modulo.nome, .nome)).fontWeight(.semibold).multilineTextAlignment(.trailing)
                } label: {
                    Text("Servizio").foregroundStyle(.testoSecondario)
                }
            }
            RigaScelta("Categoria", libro.categorie.map { ($0.id, $0.nome) }, campo(\.modulo.categoria, .categoria), vuoto: String(localized: "Nessuna"))
        } piede: {
            if modifica == nil, giaAttivo { Text("Hai già un abbonamento attivo a questo servizio: ne aggiungi un secondo.").foregroundStyle(.scadenza) }
        }
    }

    /// Vero se il servizio ha già un abbonamento non terminato.
    private var giaAttivo: Bool {
        let libro = modello.libro
        guard let servizio = libro.dati.servizio(chiamato: bozza.modulo.nome) else { return false }
        return libro.abbonamenti(di: servizio.id).contains { abbonamento in
            if case .terminato = abbonamento.stato(oggi: libro.oggi) { false } else { true }
        }
    }

    // MARK: Prezzo e date

    private var sezionePrezzo: some View {
        Riquadro {
            CampoPrezzo(prezzo: campo(\.prezzo, .prezzo), valuta: campo(\.valuta, .prezzo))
                .focused($fuoco, equals: .prezzo)
            if bozza.valuta != "EUR" {
                LabeledContent {
                    TextField("0,00 €", text: $bozza.inEuro).keyboardType(.decimalPad).fontWeight(.semibold).multilineTextAlignment(.trailing)
                        .focused($fuoco, equals: .inEuro)
                } label: {
                    Text("Addebito in euro").foregroundStyle(.testoSecondario)
                }
            }
            NavigationLink {
                SceltaFrequenza(scelta: campo(\.modulo.frequenza, .frequenza))
            } label: {
                RigaValore(etichetta: "Si rinnova", valore: bozza.modulo.frequenza.nome)
            }
            DatePicker(selection: campo(\.modulo.inizio, .inizio).comeData, displayedComponents: .date) {
                Text("Dal").foregroundStyle(.testoSecondario)
            }
            Toggle(isOn: Binding { bozza.modulo.fineProva != nil } set: { attiva in
                aMano.insert(.prova)
                bozza.modulo.fineProva = attiva ? bozza.modulo.inizio.aggiungendo(mesi: 1) : nil
            }) {
                Text("Prova gratuita").foregroundStyle(.testoSecondario)
            }
            if let fineProva = bozza.modulo.fineProva {
                let scelta = Binding { fineProva } set: { nuova in
                    aMano.insert(.prova)
                    bozza.modulo.fineProva = nuova
                }
                DatePicker(selection: scelta.comeData, in: bozza.modulo.inizio.istante()..., displayedComponents: .date) {
                    Text("Primo addebito").foregroundStyle(.testoSecondario)
                }
            }
        }
    }

    /// Quanto costa in un anno e cosa succederà salvando.
    private var riepilogo: String? {
        let modulo = bozza.completa
        guard modulo.problemi.isEmpty, let annuo = modulo.costoAnnuo else { return nil }
        let costo = String(localized: "In un anno sono \(annuo.testo).")
        guard modifica == nil else { return costo }
        let oggi = modello.libro.oggi, primo = modulo.primoAddebito
        guard primo <= oggi else { return costo + " " + String(localized: "Il primo addebito compare \(primo.conArticolo).") }
        let passati = modulo.frequenza.date(da: primo, in: primo...oggi).count
        return costo + " " + String(localized: "Ricostruisco \(passati) addebiti passati, da confermare.")
    }

    // MARK: Pagamento, avvisi e tag

    private var sezioneExtra: some View {
        let libro = modello.libro
        return Riquadro {
            NavigationLink {
                SceltaMetodo(scelta: campo(\.modulo.metodo, .metodo))
            } label: {
                RigaValore(etichetta: "Pagato con", valore: libro.nomeMetodo(bozza.modulo.metodo) ?? String(localized: "Non indicato"))
            }
            NavigationLink { sceltaAvviso } label: { RigaValore(etichetta: "Avvisami", valore: anticipoScritto(bozza.modulo.avviso)) }
            NavigationLink {
                SceltaTag(scelti: campo(\.modulo.tag, .tag))
            } label: {
                LabeledContent {
                    let nomi = libro.tag.filter { bozza.modulo.tag.contains($0.id) }.map(\.nome)
                    if nomi.isEmpty {
                        Text("Nessuno").fontWeight(.semibold).foregroundStyle(.testo)
                    } else {
                        HStack(spacing: 6) { ForEach(nomi.prefix(2), id: \.self) { Pillola(testo: $0) } ; if nomi.count > 2 { Text(verbatim: "+\(nomi.count - 2)") } }
                            .foregroundStyle(.testo)
                    }
                } label: {
                    Text("Tag").foregroundStyle(.testoSecondario)
                }
            }
        } piede: {
            if let riepilogo { Text(riepilogo) }
        }
    }

    private var sceltaAvviso: some View {
        SceltaDurata(titolo: "Avvisami", comuni: [nil, .giorni(0), .giorni(1), .giorni(2), .giorni(3), .settimane(1), .settimane(2), .mesi(1)],
                     unita: [.ora, .giorno, .settimana, .mese], scritta: anticipoScritto, scelta: $bozza.modulo.avviso) { scelta in
            guard scelta != nil else { return String(localized: "Per questo abbonamento non arrivano avvisi.") }
            // Un esempio vero dice più di una regola, soprattutto con le ore.
            let modulo = bozza.completa
            guard modulo.problemi.isEmpty, let avviso = modello.libro.dati.primoAvviso(con: modulo, modificando: modifica, modello.quando) else {
                return scelta?.unita == .ora ? String(localized: "Le ore si contano dalla mezzanotte in cui comincia il giorno del rinnovo.") : ""
            }
            return String(localized: "Il prossimo arriva \(Avvisi.quandoArriva(avviso)).")
        }
    }

    // MARK: Disdetta

    private var sezioneDisdetta: some View {
        Riquadro {
            NavigationLink {
                SceltaDurata(titolo: "Preavviso", comuni: [nil, .settimane(1), .settimane(2), .mesi(1), .mesi(2), .mesi(3)], unita: [.giorno, .settimana, .mese],
                             scritta: { $0?.testo ?? String(localized: "Nessuno") }, scelta: $bozza.modulo.preavviso) { _ in
                    String(localized: "Quanto prima del rinnovo il contratto ti chiede di disdire.")
                }
            } label: {
                RigaValore(etichetta: "Preavviso", valore: bozza.modulo.preavviso?.testo ?? String(localized: "Nessuno"))
            }
            NavigationLink {
                SceltaDurata(titolo: "Impegno minimo", comuni: [nil, .mesi(6), .mesi(12), .mesi(18), .mesi(24), .mesi(36)], unita: [.mese],
                             scritta: { impegnoScritto($0?.quante) },
                             scelta: Binding { bozza.modulo.impegno.map(Durata.mesi) } set: { bozza.modulo.impegno = $0?.quante }) { _ in
                    String(localized: "Per quanto tempo il contratto ti lega, anche se paghi ogni mese.")
                }
            } label: {
                RigaValore(etichetta: "Impegno minimo", valore: impegnoScritto(bozza.modulo.impegno))
            }
            if bozza.modulo.impegno != nil {
                Toggle(isOn: $bozza.modulo.impegnoSiRinnova) { Text("L’impegno si rinnova").foregroundStyle(.testoSecondario) }
            }
            LabeledContent {
                TextField("https://", text: campo(\.modulo.paginaDisdetta, .pagina))
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .fontWeight(.semibold).multilineTextAlignment(.trailing).focused($fuoco, equals: .pagina)
            } label: {
                Text("Pagina per disdire").foregroundStyle(.testoSecondario)
            }
            TextField("Note", text: $bozza.modulo.note, axis: .vertical).lineLimit(1...6).focused($fuoco, equals: .note)
        } piede: {
            Text("Preavviso e impegno servono a calcolare entro quando disdire.")
        }
    }

    private var sezioneElimina: some View {
        Riquadro {
            Button("Elimina abbonamento", systemImage: Simbolo.elimina, role: .destructive) { chiediElimina = true }
                .azione(cancella: true)
                .confirmationDialog("Eliminare questo abbonamento?", isPresented: $chiediElimina, titleVisibility: .visible) {
                    Button("Elimina con i suoi addebiti", role: .destructive) { elimina() }
                } message: {
                    Text("Se lo hai solo disdetto, usa «Ho disdetto»: così lo storico resta.")
                }
        }
    }

    private func elimina() {
        guard let modifica, let servizio = modello.libro.dati.abbonamenti[modifica]?.servizio else { return }
        let ultimo = modello.libro.abbonamenti(di: servizio).count == 1
        let fatto: Void? = modello.esegui { dati, quando in
            if ultimo { dati.eliminaServizio(servizio, quando) } else { dati.eliminaAbbonamento(modifica, quando) }
        }
        if fatto != nil { chiudi() }
    }
}

/// Il prezzo con la sua valuta, scelta da un piccolo menu.
struct CampoPrezzo: View {
    @Binding var prezzo: String
    @Binding var valuta: String

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField("0,00", text: $prezzo).keyboardType(.decimalPad).fontWeight(.semibold).multilineTextAlignment(.trailing)
                Menu {
                    Picker("Valuta", selection: $valuta) {
                        ForEach(Bozza.valute, id: \.self) { Text(verbatim: "\($0)  \(Locale.current.localizedString(forCurrencyCode: $0) ?? "")").tag($0) }
                    }
                } label: {
                    Text(verbatim: valuta == "EUR" ? "€" : valuta).fontWeight(.semibold).foregroundStyle(Color.accentColor)
                }
                .accessibilityLabel(Text("Valuta"))
            }
        } label: {
            Text("Prezzo").foregroundStyle(.testoSecondario)
        }
    }
}
