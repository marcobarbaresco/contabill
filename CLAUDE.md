# CLAUDE.md: regole di lavoro per Contabill

App iPhone nativa (Swift e SwiftUI), sviluppata senza Mac: si compila solo su
GitHub Actions e si installa da TestFlight.

## Vincoli

- **La repo è pubblica.** Mai segreti, chiavi, Team ID, dati personali, estratti
  conto o abbonamenti reali, nemmeno negli esempi. I test usano dati inventati.
- Nessun `.xcodeproj` nella repo: lo genera XcodeGen da `apps/Contabill/project.yml`.
- Il bundle ID è scritto **solo** in `project.yml` (`CONTABILL_ID`): App ID del widget
  (`.widgets`) e App Group (`group.`) lo ricavano da lì. Quello attuale
  (`com.marcobarbaresco.contabill-test`) è di prova, il definitivo sarà
  `com.marcobarbaresco.contabill`. Non aggiungere altre copie.
- Firma solo in `testflight.yml`. Non caricare come artifact i log di firma.
- Non modificare impostazioni o segreti della repo: dire all'utente cosa fare.
- Nessuna dipendenza esterna senza un motivo scritto qui.

## Struttura

| Percorso | Contenuto |
| --- | --- |
| `apps/Contabill/Sources/` | Interfaccia: una cartella per sezione, più `App`, `Stile`, `Rapida` (frase e ricevuta) e `Telefono` (avvisi, blocco, azioni) |
| `apps/Contabill/Widget/` | L'estensione con i widget |
| `apps/Contabill/Condivisi/` | L'aspetto dei widget e il file che l'app lascia loro |
| `apps/Contabill/Resources/` | Colori, icona e testi |
| `packages/ContabillCore/` | `ContabillCore`: la logica, solo Foundation. `ContabillArchivio`: l'archivio SQLite, con la libreria di sistema. Test su Linux |
| `.github/` | Workflow e azione che sceglie Xcode e genera il progetto |
| `scripts/` | Schermate, traduzioni, errori di compilazione, App ID e certificati |

Le schermate chiamano la logica, mai il contrario. Tutto ciò che decide un
numero o una data sta in `ContabillCore` e ha un test.

- `Dati` è l'intero archivio in memoria. Ogni operazione è una funzione `mutating`
  di `Dati` (`CasiDUso/`); totali, elenchi e scadenze li calcola `Libro`.
- L'app cambia i dati solo con `Modello.esegui`, che salva la differenza in una
  transazione. Se il salvataggio fallisce, a schermo resta tutto com'era.
- Il widget non apre l'archivio: legge `Vetrina`, che l'app riscrive a ogni modifica.
  Con il blocco attivo resta vuoto.
- **Schema SQLite**: una versione già pubblicata non si tocca più. Si aggiunge un
  passo in fondo a `Schema.swift`. Prima di aggiornare, l'app mette da parte una copia.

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
- PayPal, Apple e simili possono addebitare su una carta o su un conto (`addebitaSu`), mai su
  un altro metodo collegato. L'addebito resta pagato con PayPal. Un metodo si salva solo con
  `salva(metodo:)`, che scioglie i collegamenti non validi.
- Importi in centesimi interi con la valuta. Date senza ora né fuso orario.
- Un rinnovo del 31 cade a fine mese in quelli corti, poi torna al 31.
- Avvisi e preavvisi tengono la loro unità (`Durata`): un mese non è 30 giorni. Le ore si
  contano da quando comincia il giorno del rinnovo, o da quando finisce quello del termine.
- Il futuro si calcola, il passato si salva, una sola volta.
- Ogni riga ha identificativo generato sul telefono, data di modifica e
  cancellazione reversibile.
- La copia di sicurezza serve anche a passare dall'app di prova a quella
  definitiva: un campo nuovo va sempre letto e scritto anche lì.

## Cosa c'è e cosa manca

L'app copre gli abbonamenti inseriti a mano, in quattro sezioni: Riepilogo, Abbonamenti,
Addebiti, Cerca. Tutto il resto (banca, importazione da file, server, sincronizzazione, spese
singole) sta nelle [issue](https://github.com/marcobarbaresco/contabill/issues). Non si
aggiunge nulla che non abbia una issue.

Apple Intelligence propone e l'utente conferma. Non calcola mai un totale. Prima
leggono le regole (`Lettore`), lei riempie solo ciò che manca, e quello che non si
ritrova nel testo viene scartato (`SchedaLetta.verificata`).

## Stile

- Palette Laguna nel catalogo dei colori, in chiaro e scuro. **Corallo**
  (`AccentColor`) solo per ciò che si tocca o è selezionato, **blu** (`Scheda`)
  per i dati.
- Componenti di sistema ovunque possibile: adottano Liquid Glass da soli. Vetro
  su navigazione e comandi, mai sui contenuti, mai vetro su vetro.
- Colori e simboli solo da `Stile/Colori.swift` e `Stile/Simboli.swift`.
- Nei moduli i simboli hanno un colore per gruppo (`Bollo`): blu i costi, petrolio pagamento
  e tag, ambra avvisi e disdetta. La testata prende la tinta della categoria.
- Testi in italiano nel codice, inglese in `Localizable.xcstrings`. Con un numero
  servono singolare e plurale in entrambe le lingue. La CI segnala quelli mancanti.
- Animazioni solo da `Stile/Movimento.swift`, brevi e mai tra le sezioni in basso: la riga
  che si apre, il pannello che nasce dal +, le cifre che scorrono, le barre del mese.
- Testo dinamico, VoiceOver, trasparenza e movimento ridotti vanno rispettati.

## CI

| Workflow | Quando | Cosa fa |
| --- | --- | --- |
| `test-linux.yml` | Pull request, push su `main`, a mano | `swift test` sui package |
| `build-simulator.yml` | Pull request che toccano l'app, a mano | Compila senza firma, fotografa le schermate, controlla le traduzioni |
| `testflight.yml` | Push su `main`, a mano, ogni due mesi | Firma e carica su TestFlight |
| `rilancia-build.yml` | Dopo una build Mac non riuscita | La rilancia, fino a 10 volte, solo se mancava un Mac libero |
| `labels.yml` | Apertura di una pull request | Mette la label del tipo, letta dal nome del branch |

- Xcode 27.2 su runner `xcode-27`. Per cambiarlo: `XCODE_VERSION` nei due
  workflow Mac, `xcodeVersion` in `project.yml` e questa riga.
- Segreti richiesti: `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`.
- Numero di build = numero di esecuzione di `testflight.yml`.
- Il job `keepalive` riattiva il workflow ogni mese, perché GitHub spegne quelli
  programmati dopo 60 giorni senza attività.
- Capability: solo **App Groups**, su entrambi gli App ID. Se ne serve un'altra: prima si
  attiva su developer.apple.com, poi si aggiunge a `Contabill.entitlements`.

## Issue e priorità

Le issue sono l'unico elenco di cose da fare. Niente fasi né altri file.

- Ognuna ha una label di tipo (`feature`, `improvement`, `fix`) e una di priorità
  (`priority: high`, `priority: medium`, `priority: low`). La priorità la decide l'utente.
- Al massimo tre in `high`.
- «Prossima» vuol dire la più importante tra quelle che non aspettano altre issue. A pari
  priorità vengono prima i `fix`, poi le più vecchie.
- Una richiesta fatta in chat diventa una issue prima del codice, se non si fa subito.
- Una issue grande si divide in più issue quando si comincia, non prima.
- La pull request la chiude con `Closes #12` nella descrizione.
- Sono pubbliche: nessun dato personale e nessuna schermata con abbonamenti veri.

## Branch e pull request

Un solo branch fisso, `main`, sempre pubblicabile. Ogni modifica ha un branch breve, il cui
nome comincia con il tipo:

| Branch | Label | Per |
| --- | --- | --- |
| `feat/…` | `feature` | Qualcosa di nuovo per chi usa l'app |
| `fix/…` | `fix` | Qualcosa che non funzionava |
| `improve/…` | `improvement` | Qualcosa che c'era già, fatto meglio |
| `docs/…` | `docs` | Solo testi |
| `chore/…` | `chore` | CI, script, codice interno |

- Una pull request ha un solo scopo. Un errore trovato lungo la strada va in un branch suo.
- Il titolo dice cosa cambia per chi usa l'app: diventa il commit su `main` (squash) e
  una riga delle novità.
- Resta in draft finché manca qualcosa, anche da parte dell'utente.
- Una funzionalità grande resta nel suo branch finché non è utilizzabile.
- Dopo il merge il branch si cancella.

## Versioni

Merge, build e versione sono tre cose diverse:

- **Build**: una per ogni merge che tocca l'app. Arriva solo all'utente, nel gruppo
  interno di TestFlight.
- **Versione**: un gruppo di novità per gli amici, nel gruppo esterno. Quando pubblicarla
  lo decide l'utente. Una piccola novità da sola aspetta la successiva.

Regole:

- `MARKETING_VERSION` in `project.yml` sale **una volta per versione**, non a ogni
  modifica. Se esiste già il tag `v` del numero attuale, quella versione è pubblicata: la
  prima pull request che tocca l'app passa alla successiva (0.3.0, poi 0.4.0).
- Alla pubblicazione l'utente aggiunge la build al gruppo esterno, e si crea il tag
  (`v0.4.0`) sul suo commit, con le novità generate da `.github/release.yml`.
- Un errore grave (dati persi, totali sbagliati, app bloccata) esce subito come 0.4.1: branch
  `fix/…` dal tag, `testflight.yml` lanciato a mano su quel branch, poi la correzione va anche
  su `main`. Un errore lieve esce con la versione successiva.
- Le build scadono dopo 90 giorni: agli amici ne serve una nuova almeno ogni due mesi.
- 1.0.0 è la prima versione sull'App Store, con il bundle ID definitivo.

## Metodo

1. Si lavora su un branch con pull request. Il merge lo decide l'utente, perché
   avvia una build su TestFlight.
2. Dopo ogni push controllare la CI e correggere finché è verde. Mai dire che
   funziona se non lo è.
3. Guardare le schermate nel branch `schermate`, che `build-simulator` riscrive a ogni
   esecuzione, in chiaro e scuro. Una schermata nuova si aggiunge a `Esempio.swift` e
   a `schermate.sh`. Le immagini mostrano solo i dati inventati di `DatiDiEsempio`.
4. Avvisi, Face ID, fotocamera e Apple Intelligence nel simulatore non si provano:
   dire all'utente cosa controllare sul telefono.
5. Si scrive in italiano, ma i termini tecnici restano in inglese: branch, label, commit,
   merge, tag, release, draft, build. Niente traduzioni forzate.
6. Niente firme automatiche: né `Co-Authored-By: Claude` nei commit né "Generated by Claude Code"
   nelle pull request. Chi ha lavorato si vede già tra i contributor.
