#!/bin/bash
# Avvia l'app nel simulatore con i dati di esempio e fotografa le schermate, in
# chiaro e in scuro. Senza un Mac è l'unico modo di vederle prima del telefono.
#
# Uso: schermate.sh <Contabill.app> <cartella di uscita>
# Solo la build Debug conosce gli argomenti -esempio e -schermata.
set -euo pipefail
app=$1
uscita=$2
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
schermate=(riepilogo riepilogo-fondo abbonamenti addebiti servizio servizio-fondo nuovo nuovo-frase da-confermare
           calendario cerca impostazioni categorie disdetta addebito vuota)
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

for tema in light dark; do
  xcrun simctl ui "$telefono" appearance "$tema"
  for schermata in "${schermate[@]}"; do
    # Se una schermata non si apre, le altre servono lo stesso.
    xcrun simctl terminate "$telefono" "$bundle" 2> /dev/null || true
    if ! xcrun simctl launch "$telefono" "$bundle" -esempio -schermata "$schermata" -AppleLanguages "(it)" -AppleLocale it_IT > /dev/null; then
      echo "::warning::La schermata $schermata non si è aperta"
      continue
    fi
    sleep "${ATTESA:-6}"
    xcrun simctl io "$telefono" screenshot --type=png "$uscita/$schermata-$tema.png" 2> /dev/null
    sips -s format jpeg -s formatOptions 80 --resampleWidth 804 "$uscita/$schermata-$tema.png" --out "$uscita/$schermata-$tema.jpg" > /dev/null
    rm "$uscita/$schermata-$tema.png"
  done
done
ls "$uscita"
