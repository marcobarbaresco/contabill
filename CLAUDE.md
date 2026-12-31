# CLAUDE.md: regole di lavoro per Contabill

App iPhone nativa (Swift e SwiftUI), sviluppata senza Mac: si compila solo su
GitHub Actions e si installa da TestFlight.

## Vincoli

- **La repo è pubblica.** Mai segreti, chiavi, Team ID, dati personali, estratti
  conto o abbonamenti reali, nemmeno negli esempi. I test usano dati inventati.
- Nessun `.xcodeproj` nella repo: lo genera XcodeGen da `apps/Contabill/project.yml`.
- Il bundle ID è scritto **solo** in `project.yml`. Quello attuale
  (`com.marcobarbaresco.contabill-test`) è di prova, il definitivo sarà
  `com.marcobarbaresco.contabill`. Non aggiungere altre copie.
- Firma solo in `testflight.yml`. Non caricare come artifact i log di firma.
- Non modificare impostazioni o segreti della repo: dire all'utente cosa fare.
- Nessuna dipendenza esterna senza un motivo scritto qui.

## Struttura

| Percorso | Contenuto |
| --- | --- |
| `apps/Contabill/` | Interfaccia SwiftUI, risorse, `project.yml` |
| `packages/ContabillCore/` | Logica: solo Foundation, con test su Linux |
| `.github/` | Workflow e azione che sceglie Xcode e genera il progetto |
| `scripts/` | Diagnostica dell'App ID e revoca dei certificati temporanei |

Le schermate chiamano la logica, mai il contrario. Tutto ciò che decide un
numero o una data sta in `ContabillCore` e ha un test.

## Regole sui dati

- **Servizio** (chi paghi), **abbonamento** (condizioni in un periodo) e
  **addebito** (singolo pagamento) restano separati. Un servizio può avere più
  abbonamenti nel tempo.
- I totali sommano gli addebiti, mai prezzo × mesi.
- Addebito: previsto, poi presunto alla scadenza, poi confermato. Ogni totale
  dice quanto è ancora da confermare.
- Frequenza di pagamento e durata dell'impegno sono campi distinti.
- Un annuale conta per intero nel mese in cui si paga.
- In valuta estera vale l'importo in euro addebitato; il prezzo originale resta.
- Un rimborso è un addebito negativo. Un addebito può dividersi tra più servizi.
- Importi in centesimi interi con la valuta. Date senza ora né fuso orario.
- Un rinnovo del 31 cade a fine mese in quelli corti, poi torna al 31.
- Il futuro si calcola, il passato si salva, una sola volta.
- Ogni riga ha identificativo generato sul telefono, data di modifica e
  cancellazione reversibile.
- L'esportazione e il ripristino completi servono anche a passare dall'app di
  prova a quella definitiva: farli presto.

## Fase 1: abbonamenti a mano

Ordine: base installata, logica, archivio con esportazione e ripristino,
abbonamenti, addebiti e totali, scadenze e avvisi, funzioni iPhone (widget,
Comandi Rapidi, Face ID, aggiunta rapida con Apple Intelligence), rifinitura.

Sezioni: Riepilogo, Abbonamenti, Addebiti, Cerca. Fuori dalla fase 1: banca,
server, importazione da file, sincronizzazione, spese singole.

Apple Intelligence propone e l'utente conferma. Non calcola mai un totale.

## Stile

- Palette Laguna nel catalogo dei colori, in chiaro e scuro. **Corallo**
  (`AccentColor`) solo per ciò che si tocca o è selezionato, **blu** (`Scheda`)
  per i dati.
- Componenti di sistema ovunque possibile: adottano Liquid Glass da soli. Vetro
  su navigazione e comandi, mai sui contenuti, mai vetro su vetro.
- Testi in italiano; dalla prima schermata vera, catalogo italiano e inglese.
- Testo dinamico, VoiceOver, trasparenza e movimento ridotti vanno rispettati.

## CI

| Workflow | Quando | Cosa fa |
| --- | --- | --- |
| `test-linux.yml` | Pull request, push su `main`, a mano | `swift test` sui package |
| `build-simulator.yml` | Pull request che toccano l'app, a mano | Compila senza firma |
| `testflight.yml` | Push su `main`, a mano, ogni due mesi | Firma e carica su TestFlight |
| `rilancia-build.yml` | Dopo una build Mac non riuscita | La rilancia, fino a 10 volte, solo se mancava un Mac libero |

- Xcode 27.2 su runner `xcode-27`. Per cambiarlo: `XCODE_VERSION` nei due
  workflow Mac, `xcodeVersion` in `project.yml` e questa riga.
- Segreti richiesti: `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`.
- Numero di build = numero di esecuzione di `testflight.yml`.
- Il job `keepalive` riattiva il workflow ogni mese, perché GitHub spegne quelli
  programmati dopo 60 giorni senza attività.
- App ID senza capability. Se ne serve una: prima si attiva su
  developer.apple.com, poi si aggiunge a entitlements e `project.yml`.

## Metodo

1. Si lavora su un ramo con pull request. Il merge lo decide l'utente, perché
   avvia una build su TestFlight.
2. Dopo ogni push controllare la CI e correggere finché è verde. Mai dire che
   funziona se non lo è.
3. L'interfaccia non si vede da qui: dire all'utente cosa controllare sul telefono.
