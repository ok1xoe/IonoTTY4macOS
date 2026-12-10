#!/usr/bin/env python3
"""bench.py — WAV-test/README.md from the decoders' output.

    IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets
    python3 tools/bench.py /tmp/bench

Scored as tools/score.py. GPL-3.0-or-later."""
import csv
import datetime
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from score import score

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "WAV-test")
DECODERS = [("a", "A: ML"), ("b", "B: ATC + Bayes"), ("c", "C: DeepRTTY")]


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def load(out, name):
    """rows of one set: (file, manifest line, {decoder: score or None})"""
    rows = []
    with open(os.path.join(ROOT, name, "manifest.csv"), encoding="utf-8") as f:
        for m in csv.DictReader(f):
            base = m["file"][:-4]
            ref = read(os.path.join(ROOT, name, base + ".txt"))
            res = {}
            for d in ("a", "b", "c", "as", "bs"):
                p = os.path.join(out, name, f"{base}.{d}.txt")
                res[d] = score(ref, read(p)) if os.path.exists(p) else None
            rows.append((base, m, res))
    return rows


def total(rows, d):
    got = [r[d] for _, _, r in rows if r[d]]
    calls = (sum(s["call"][0] for s in got), sum(s["call"][1] for s in got))
    nrs = (sum(s["nr"][0] for s in got), sum(s["nr"][1] for s in got))
    # an insertion-ridden copy can exceed 100 % error: as score.py, the plain mean
    return calls, nrs, sum(s["cer"] for s in got) / len(got), len(got)


def ratio(p):
    return f"{p[0]} / {p[1]} ({100 * p[0] / p[1]:.0f} %)"


def summary(title, rows, decoders):
    lines = [f"**{title}**", "", "| Dekodér | Značky | Čísla spojení | Chybovost znaků (CER) |",
             "|---|---|---|---|"]
    for d, label in decoders:
        calls, nrs, cer, _ = total(rows, d)
        lines.append(f"| {label} | {ratio(calls)} | {ratio(nrs)} | {100 * cer:.1f} % |".replace(".", ","))
    return lines + [""]


def condition(m):
    parts = [f"{int(m['snr_db_3khz']):+d} dB"]
    if m["fading"] != "none":
        delay, doppler = [x.strip() for x in m["fading"].split("/")]
        parts.append(f"únik {delay} / {doppler}")
    if m["qrm"] != "none":
        parts.append("QRM " + m["qrm"].replace("rtty", "RTTY").replace("cw", "CW"))
    if float(m["baud"]) != 45.45:
        parts.append(f"{float(m['baud']):g} Bd")
    shift = abs(float(m["space_hz"]) - float(m["mark_hz"]))
    if shift != 170:
        parts.append(f"shift {shift:g} Hz")
    if m["polarity"] != "normal":
        parts.append("obrácená polarita")
    if float(m["offset_hz"]):
        parts.append(f"rozladění {float(m['offset_hz']):+g} Hz")
    if float(m["drift_hz"]):
        parts.append(f"drift {float(m['drift_hz']):g} Hz")
    return ", ".join(parts)


def detail(rows):
    lines = ["| Nahrávka | Podmínky | A | B | C |", "|---|---|---|---|---|"]
    for base, m, res in rows:
        cells = []
        for d, _ in DECODERS:
            s = res[d]
            cells.append("—" if s is None else
                         f"{s['call'][0]}/{s['call'][1]} · {s['nr'][0]}/{s['nr'][1]} · {100 * s['cer']:.0f} %")
        lines.append(f"| {base[:2]} | {condition(m)} | " + " | ".join(cells) + " |")
    return lines + [""]


def main():
    out = sys.argv[1]
    set1, set2 = load(out, "set1"), load(out, "set2")
    deep1 = [r for r in set1 if r[2]["c"]]
    md = ["# Testovací nahrávky RTTY", "",
          "Dvě sady syntetických nahrávek s referenčním textem:", "",
          "- `set1/`: 22 nahrávek, šum, únik CCIR, flutter, QRM, jiné rychlosti a shift.",
          "- `set2/`: 27 nahrávek, těžší podmínky (slabší signály, kombinace úniku a QRM).", "",
          "Popis jednotlivých nahrávek je v `CTIMNE.md` v každé složce, parametry v `manifest.csv`.",
          "Generátor sad: `tools/gen_testset.py`.", "",
          f"## Výsledky macOS aplikace ({datetime.date.today().isoformat()})", "",
          "- **Značky** a **čísla spojení:** kolik jich z referenčního textu dekodér přečetl bez jediné chyby.",
          "- **CER:** chybovost znaků, tedy editační vzdálenost od reference dělená její délkou (průměr přes nahrávky).",
          "  Nižší je lepší.",
          "- Mark, space, rychlost a polarita jsou nastavené podle `manifest.csv`, AFC zapnuté, squelch SQ vypnutý.",
          "- C (DeepRTTY) umí jen 45,45 Bd / 170 Hz, ostatní nahrávky proto u něj chybí.", "",
          "### Souhrn", ""]
    md += summary("Sada 1, všech 22 nahrávek", set1, DECODERS[:2])
    md += summary(f"Sada 1, {len(deep1)} nahrávek 45,45 Bd / 170 Hz (srovnání všech tří)", deep1, DECODERS)
    md += summary("Sada 2, všech 27 nahrávek (slabé signály, −6 až −10 dB)", set2, DECODERS)
    md += ["### Značky s návrhy ze seznamu", "",
           "Dekodéry A a B ukazují za slovem modrý návrh `(CALL)` ze seznamu značek. Tady se počítá i značka,",
           "která je správně jen v návrhu. Seznam je `TEST.SCP` dané sady, který hledané značky obsahuje,",
           "takže je to horní odhad proti skutečnému MASTER.SCP.", "",
           "| Sada | A bez návrhů | A s návrhy | B bez návrhů | B s návrhy |", "|---|---|---|---|---|"]
    for label, rows in (("1", set1), ("2", set2)):
        md.append(f"| {label} | " + " | ".join(ratio(total(rows, d)[0]) for d in ("a", "as", "b", "bs")) + " |")
    md += ["", "### Sada 1 po nahrávkách", "", "V buňce: **značky · čísla · CER**.", ""]
    md += detail(set1)
    md += ["### Sada 2 po nahrávkách", "", "V buňce: **značky · čísla · CER**.", ""]
    md += detail(set2)
    md += ["## Jak měření zopakovat", "", "```sh",
           "IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets",
           "python3 tools/bench.py /tmp/bench     # přepíše tento soubor", "```", ""]
    with open(os.path.join(ROOT, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(md))
    print("\n".join(md[:60]))


if __name__ == "__main__":
    main()
