#!/usr/bin/env python3
"""Koddaki çevrilebilir metinleri (derleyicinin .stringsdata çıktısı) String Catalog ile karşılaştırır.
Önce Scripts/build.sh çalıştırılmalı. Eksik çeviri varsa 1 ile çıkar."""
import glob, json, os, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
catalog = json.load(open(os.path.join(root, "Mola/Resources/Localizable.xcstrings"), encoding="utf-8"))["strings"]

code = set()
for path in glob.glob(os.path.join(root, "build/**/*.stringsdata"), recursive=True):
    for items in json.load(open(path, encoding="utf-8")).get("tables", {}).values():
        code.update(item["key"] for item in items)
code.discard("")

LANGUAGES = {"de": "Almanca", "en": "İngilizce"}
missing = sorted(
    (k, name) for k in code for lang, name in LANGUAGES.items()
    if lang not in catalog.get(k, {}).get("localizations", {})
)
unused = sorted(k for k in catalog if k not in code)
print(f"Kodda {len(code)} metin, katalogda {len(catalog)}.")
for k, name in missing:
    print(f"  {name} çevirisi yok:", repr(k))
for k in unused:
    print("  Kodda artık yok:", repr(k))
sys.exit(1 if missing else 0)
