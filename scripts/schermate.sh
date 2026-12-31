#!/bin/bash
# Avvia l'app nel simulatore con i dati di esempio e fotografa le schermate: tutte in
# chiaro e in scuro, qualcuna in inglese e con i caratteri molto grandi. Senza un Mac
# è l'unico modo di vederle prima del telefono.
#
# Uso: schermate.sh <Contabill.app> <cartella di uscita>
# Solo la build Debug conosce gli argomenti -esempio e -schermata.
set -euo pipefail
app=$1
uscita=$2
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
schermate=(riepilogo riepilogo-fondo abbonamenti abbonamenti-fondo addebiti servizio servizio-fondo prezzi nuovo nuovo-frase
           nuovo-fondo modifica-fondo disdetta pausa addebito da-confermare calendario cerca impostazioni categorie tag metodi
           avvisi copie vuota)
principali=(riepilogo abbonamenti addebiti servizio nuovo-frase)
registro=$(mktemp)
mkdir -p "$uscita"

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
  xcrun simctl io "$telefono" screenshot --type=png "$uscita/$2.png" 2> /dev/null
  sips -s format jpeg -s formatOptions 80 --resampleWidth 804 "$uscita/$2.png" --out "$uscita/$2.jpg" > /dev/null
  rm "$uscita/$2.png"
}

for tema in light dark; do
  xcrun simctl ui "$telefono" appearance "$tema"
  for schermata in "${schermate[@]}"; do fotografa "$schermata" "$schermata-$tema" it it_IT; done
done
xcrun simctl ui "$telefono" appearance light
for schermata in "${principali[@]}"; do fotografa "$schermata" "$schermata-inglese" en en_US; done
xcrun simctl ui "$telefono" content_size accessibility-large
for schermata in "${principali[@]}"; do fotografa "$schermata" "$schermata-grande" it it_IT; done
ls "$uscita" | wc -l
