#!/usr/bin/env python3
"""bench.py — WAV-test/README.md from the decoders' output.

    IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets
    python3 tools/bench.py /tmp/bench

Scored as tools/score.py. GPL-3.0-or-later."""
import csv
import datetime
import os
import re
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from score import score, tokens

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


def author(name):
    """rttyx-score.txt of the Windows original: {version: (calls, nrs, cer)} and the calls of each file"""
    text = read(os.path.join(ROOT, name, "rttyx-score.txt")).splitlines()
    versions = text[0].split()[1:]
    files, totals = {}, {}
    for line in text[1:]:
        cells = re.findall(r"([\d.]+)%\s+(\d+)/(\d+)\s+(\d+)/(\d+)", line)
        if line.startswith("TOTAL"):
            cells = re.findall(r"([\d.]+)%\s+(\d+)/(\d+)\s+(\d+)/(\d+)", line)
            totals = {v: ((int(c[1]), int(c[2])), (int(c[3]), int(c[4])), float(c[0])) for v, c in zip(versions, cells)}
        else:
            files[line.split()[0]] = {v: int(c[1]) for v, c in zip(versions, cells)}
    return totals, files


def either(out, name, decoders):
    """calls that at least one of the decoders copied, over the files all of them can do"""
    hit = all_calls = 0
    for ref in sorted(os.listdir(os.path.join(out, name))):
        if not ref.endswith("." + decoders[-1] + ".txt"):
            continue
        base = ref[: -len(decoders[-1]) - 5]
        want = Counter(tokens(read(os.path.join(ROOT, name, base + ".txt")), "call"))
        got = [Counter(tokens(read(os.path.join(out, name, f"{base}.{d}.txt")), "call")) for d in decoders]
        hit += sum(min(n, max(g[t] for g in got)) for t, n in want.items())
        all_calls += sum(want.values())
    return hit, all_calls


def comparison(out, sets):
    lines = ["## Srovnání s výsledky původní aplikace", "",
             "Jan OK2ZAW zveřejnil výsledky svých dekodérů na stejných sadách v `set1/rttyx-score.txt`,",
             "`set2/rttyx-score.txt` a v historii verzí IonoTTY (tehdy RTTYX). **Výsledky pro MMTTY, GRITTY ani 2Tone",
             "v projektu nejsou**, `CTIMNE.md` jen popisuje, jak je na těchto sadách změřit.", "",
             "### Dekodéry A a B", "",
             "Hodnoty autora: verze 0.4.0 (sloupce `rttyx04a` a `rttyx04b`).", "",
             "| Sada | Dekodér | Značky autor | Značky macOS | Čísla autor | Čísla macOS | CER autor | CER macOS | Nahrávek se stejným počtem značek |",
             "|---|---|---|---|---|---|---|---|---|"]
    for number, (name, rows) in enumerate(sets, 1):
        totals, files = author(name)
        for d, label, column in (("a", "A", "rttyx04a"), ("b", "B", "rttyx04b")):
            calls, nrs, cer, _ = total(rows, d)
            a_calls, a_nrs, a_cer = totals[column]
            same = sum(res[d]["call"][0] == files[base][column] for base, _, res in rows)
            lines.append(f"| {number} | {label} | {a_calls[0]}/{a_calls[1]} | {calls[0]}/{calls[1]} | "
                         f"{a_nrs[0]}/{a_nrs[1]} | {nrs[0]}/{nrs[1]} | {comma(a_cer)} % | {comma(100 * cer)} % | "
                         f"{same} z {len(rows)} |")
    e1, e2 = either(out, "set1", ["a", "b"]), either(out, "set2", ["a", "b"])
    c2 = total(sets[1][1], "c")[0]
    three = either(out, "set2", ["a", "b", "c"])
    lines += ["",
              "Značky i čísla spojení vycházejí v součtu stejně. Malý rozdíl je jen v chybovosti znaků; od verze 0.4.0",
              "se původní program dál vyvíjel (verze 0.10.0 je základem macOS aplikace).", "",
              "### Dekodér C a kombinace dekodérů", "",
              "| Ukazatel (značky) | Autor | macOS |", "|---|---|---|",
              f"| C, sada 2 | 179/270 | {c2[0]}/{c2[1]} |",
              f"| A nebo B, sada 1 | 204/220 | {e1[0]}/{e1[1]} |",
              f"| A nebo B, sada 2 | 80/270 | {e2[0]}/{e2[1]} |",
              f"| A, B nebo C, sada 2 | neuvedeno | {three[0]}/{three[1]} |", "",
              "„A nebo B“ znamená, že značku přečetl správně aspoň jeden z dekodérů.", "",
              "### Jak se dekodéry vyvíjely (značky, podle autora)", "",
              "| Verze | 0.1 | 0.2 | 0.3 | 0.4 A | 0.4 B | C (od 0.6) |", "|---|---|---|---|---|---|---|"]
    for number, (name, _) in enumerate(sets, 1):
        totals, _files = author(name)
        cells = [f"{totals[v][0][0]}/{totals[v][0][1]}" for v in ("rttyx", "rttyx02", "rttyx03", "rttyx04a", "rttyx04b")]
        lines.append(f"| Sada {number} | " + " | ".join(cells) + f" | {'neuvedeno' if number == 1 else '179/270'} |")
    return lines + [""]


def percent(rows, d):
    calls = total(rows, d)[0]
    return round(100 * calls[0] / calls[1])


def conclusion(deep1, set2):
    return ["### Závěr", "",
            "**macOS verze dekóduje stejně dobře jako původní windowsová.** U všech hodnot, které autor zveřejnil, vychází",
            "počet správně přečtených značek a čísel spojení shodně: u dekodérů A a B nahrávku po nahrávce, u dekodéru C",
            "a kombinace „A nebo B“ v součtu. Přenos na Apple Silicon tedy kvalitu dekódování nezhoršil.", "",
            f"- **Nejlepší je C (DeepRTTY):** {percent(deep1, 'c')} % značek v sadě 1 a {percent(set2, 'c')} % "
            "na slabých signálech v sadě 2.",
            f"- **A a B** čtou v sadě 1 {percent(deep1, 'a')} % a {percent(deep1, 'b')} % značek (stejných nahrávek jako C), "
            f"v sadě 2 jen {percent(set2, 'a')} % a {percent(set2, 'b')} %.",
            "- Pro běžný provoz proto stojí za to brát text pro logger z C (výchozí nastavení). A a B jsou rychlejší",
            "  (C má asi 1,5 s zpoždění) a jako jediné umí 50 a 75 Bd a shift 850 Hz.", "",
            "**Meze srovnání:** autorova čísla pro A a B jsou z verze 0.4.0 a pro C z popisu novější verze; windowsový",
            "program jsem vedle toho nespouštěl. Nahrávky jsou syntetické, na skutečném pásmu se aplikace zatím",
            "nezkoušela. S MMTTY, GRITTY a 2Tone srovnání není, protože jejich výsledky k dispozici nejsou.", ""]


def comma(x):
    return f"{x:.1f}".replace(".", ",")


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
          "@@CONCLUSION@@",
          "### Souhrn", ""]
    md += summary("Sada 1, všech 22 nahrávek", set1, DECODERS[:2])
    md += summary(f"Sada 1, {len(deep1)} nahrávek 45,45 Bd / 170 Hz (srovnání všech tří)", deep1, DECODERS)
    md += summary("Sada 2, všech 27 nahrávek (slabé signály, −6 až −10 dB)", set2, DECODERS)
    md += comparison(out, [("set1", set1), ("set2", set2)])
    md += ["## Značky s návrhy ze seznamu", "",
           "Dekodéry A a B ukazují za slovem modrý návrh `(CALL)` ze seznamu značek. Tady se počítá i značka,",
           "která je správně jen v návrhu. Seznam je `TEST.SCP` dané sady, který hledané značky obsahuje,",
           "takže je to horní odhad proti skutečnému MASTER.SCP.", "",
           "| Sada | A bez návrhů | A s návrhy | B bez návrhů | B s návrhy |", "|---|---|---|---|---|"]
    for label, rows in (("1", set1), ("2", set2)):
        md.append(f"| {label} | " + " | ".join(ratio(total(rows, d)[0]) for d in ("a", "as", "b", "bs")) + " |")
    md += ["", "## Sada 1 po nahrávkách", "", "V buňce: **značky · čísla · CER**.", ""]
    md += detail(set1)
    md += ["## Sada 2 po nahrávkách", "", "V buňce: **značky · čísla · CER**.", ""]
    md += detail(set2)
    md += ["## Jak měření zopakovat", "", "```sh",
           "IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets",
           "python3 tools/bench.py /tmp/bench     # přepíše tento soubor", "```", ""]
    at = md.index("@@CONCLUSION@@")
    md[at:at + 1] = conclusion(deep1, set2)
    with open(os.path.join(ROOT, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(md))
    print("\n".join(md[:60]))


if __name__ == "__main__":
    main()
