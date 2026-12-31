#!/usr/bin/env python3
"""Controlla che ogni testo dell'app sia nel catalogo, con la traduzione in inglese.

Compilando, Xcode scrive nei file .stringsdata i testi che ha trovato nel codice:
è l'unico elenco esatto, perché tiene conto anche del tipo dei valori inseriti.

Uso: controlla_testi.py <DerivedData> <Localizable.xcstrings>
"""
import json
import pathlib
import re
import sys

trovati = set()
for file in pathlib.Path(sys.argv[1]).rglob("*.stringsdata"):
    for tabella, voci in json.loads(file.read_text()).get("tables", {}).items():
        if tabella == "Localizable":
            trovati |= {voce["key"] for voce in voci}
if not trovati:
    print("::warning::Nessun testo trovato nella build: il controllo delle traduzioni non ha potuto lavorare")
    sys.exit()

catalogo = json.load(open(sys.argv[2]))["strings"]
da_tradurre = {testo for testo in trovati if re.search(r"[^\W\d_]{2}", re.sub(r"%(\d+\$)?(@|lld)", "", testo))}
senza = sorted(testo for testo in da_tradurre if "en" not in catalogo.get(testo, {}).get("localizations", {}))
inutili = sorted(testo for testo in catalogo if testo not in trovati)

if inutili:
    print(f"::notice title=Testi non più usati::{'%0A'.join(inutili)}")
if senza:
    print(f"::error title=Testi senza traduzione in inglese::{'%0A'.join(testo.replace('%', '%25') for testo in senza)}")
    sys.exit(1)
print(f"{len(da_tradurre)} testi, tutti tradotti")
