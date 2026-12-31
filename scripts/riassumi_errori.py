#!/usr/bin/env python3
"""Riunisce tutti gli errori di compilazione in un'unica annotazione.

GitHub mostra al massimo dieci annotazioni per passaggio: con più errori, gli
altri si perderebbero e servirebbe un'altra build per vederli.

Uso: riassumi_errori.py <log di xcodebuild>
"""
import os
import re
import sys

radice = os.environ.get("GITHUB_WORKSPACE", "") + "/"
righe, viste = [], set()
for riga in open(sys.argv[1], errors="replace"):
    trovata = re.match(r"(?P<dove>/[^:]+:\d+:\d+): (?P<tipo>error|warning): (?P<testo>.+)", riga)
    if trovata:
        testo = f"{trovata['tipo']} {trovata['dove'].removeprefix(radice)}: {trovata['testo'].strip()}"
    elif re.match(r"(error|xcodebuild: error|ld: |Undefined symbol)", riga):
        testo = riga.strip()
    else:
        continue
    if testo not in viste:
        viste.add(testo)
        righe.append(testo)

righe.sort(key=lambda r: not r.startswith("error"))
errori = sum(r.startswith("error") for r in righe)
if righe:
    testo = "\n".join(righe)[:60000].replace("%", "%25").replace("\r", "").replace("\n", "%0A")
    print(f"::{'error' if errori else 'notice'} title=Riassunto: {errori} errori, {len(righe) - errori} avvisi::{testo}")
