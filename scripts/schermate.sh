#!/bin/bash
# Avvia l'app nel simulatore con i dati di esempio e fotografa le schermate: tutte in
# chiaro, le principali anche in scuro, in inglese e con i caratteri molto grandi.
# Senza un Mac è l'unico modo di vederle prima del telefono.
#
# Uso: schermate.sh <Contabill.app> <cartella di uscita>
# Solo la build Debug conosce gli argomenti -esempio e -schermata.
set -euo pipefail
app=$1
uscita=$2
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
schermate=(metodo scheda-metodo riepilogo riepilogo-fondo abbonamenti abbonamenti-fondo addebiti servizio servizio-fondo prezzi nuovo nuovo-frase
           nuovo-fondo modifica modifica-fondo avvisami disdetta pausa addebito da-confermare calendario cerca impostazioni categorie tag metodi
           avvisi copie widget vuota tipo-metodo)
principali=(riepilogo addebiti servizio nuovo-frase)
registro=$(mktemp)
mkdir -p "$uscita"
ls "$app"

telefono=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
dispositivi = json.load(sys.stdin)["devices"]
scelti = [(sistema, d["name"], d["udid"]) for sistema, lista in dispositivi.items() if "iOS" in sistema for d in lista
          if d["name"].startswith("iPhone") and d["name"].endswith(" Pro")]
print(max(scelti)[2])')
xcrun simctl boot "$telefono"
xcrun simctl bootstatus "$telefono" -b > /dev/null
xcrun simctl status_bar "$telefono" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$telefono" "$app"

# fotografa <schermata> <nome del file> <lingua> <paese>
fotografa() {
  xcrun simctl terminate "$telefono" "$bundle" 2> /dev/null || true
  : > "$registro"
  xcrun simctl launch --console-pty "$telefono" "$bundle" -esempio -schermata "$1" -AppleLanguages "($3)" -AppleLocale "$4" > "$registro" 2>&1 &
  # L'app scrive quando la schermata è ferma: il simulatore a volte è molto lento.
  for _ in $(seq 45); do grep -q "SCHERMATA PRONTA" "$registro" && break; sleep 1; done
  grep -q "SCHERMATA PRONTA" "$registro" || echo "::warning::La schermata $1 non si è aperta in tempo"
  grep "SIMBOLO MANCANTE" "$registro" | sort -u || true
  scatta "$2"
}

# scatta <nome del file>
scatta() {
  xcrun simctl io "$telefono" screenshot --type=png "$uscita/$1.png" 2> /dev/null
  sips -s format jpeg -s formatOptions 80 --resampleWidth 804 "$uscita/$1.png" --out "$uscita/$1.jpg" > /dev/null
  rm "$uscita/$1.png"
}

xcrun simctl ui "$telefono" appearance light
for schermata in "${schermate[@]}"; do fotografa "$schermata" "$schermata" it it_IT; done
for schermata in "${principali[@]}"; do fotografa "$schermata" "$schermata-inglese" en en_US; done
xcrun simctl ui "$telefono" appearance dark
for schermata in "${principali[@]}" abbonamenti calendario; do fotografa "$schermata" "$schermata-scuro" it it_IT; done
xcrun simctl ui "$telefono" appearance light
xcrun simctl ui "$telefono" content_size accessibility-large
for schermata in "${principali[@]}"; do fotografa "$schermata" "$schermata-grande" it it_IT; done
xcrun simctl ui "$telefono" content_size large

# L'app vera, con l'archivio su file: prima vuota, poi salva un abbonamento inventato
# e alla riapertura deve ritrovarlo.
vera() {
  xcrun simctl terminate "$telefono" "$bundle" 2> /dev/null || true
  xcrun simctl launch "$telefono" "$bundle" -AppleLanguages "(it)" -AppleLocale it_IT "$@" > /dev/null
  sleep 12
}
vera
scatta vera-vuota
vera -prova-salvataggio
vera
scatta vera-riaperta
ls "$uscita" | wc -l
