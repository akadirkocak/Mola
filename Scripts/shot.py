#!/usr/bin/env python3
"""Test günlüğünün son satırındaki Mola pencerelerinin ekran görüntüsünü alır.
Pencere kimliğiyle çeker (screencapture -l): üstte başka bir uygulamanın penceresi olsa bile
yalnızca Mola penceresi görüntüye girer.
Kullanım: Scripts/shot.py <günlük> <çıktı.png> [pencere sınıfı parçası]"""
import re, subprocess, sys

log, out = sys.argv[1], sys.argv[2]
want = sys.argv[3] if len(sys.argv) > 3 else ""
lines = [l for l in open(log, encoding="utf-8") if l.startswith("t=")]
if not lines:
    sys.exit("günlük boş")
wins = re.findall(r'"(\S+) #(\d+) L(-?\d+) a([\d.]+) key=(\w+) (-?\d+),(-?\d+) (\d+)x(\d+)"', lines[-1])
wins = [w for w in wins if want in w[0]]
if not wins:
    sys.exit("pencere yok: " + lines[-1][:200])
for i, (cls, number, level, alpha, key, x, y, w, h) in enumerate(wins):
    name = out if len(wins) == 1 else out.replace(".png", f"-{i}.png")
    subprocess.run(["screencapture", "-x", "-o", "-l", number, name], check=True)
    print(cls.split("10")[-1] if "BreakPanel" in cls else cls, f"L{level} alpha={alpha} key={key} {w}x{h} ->", name)
