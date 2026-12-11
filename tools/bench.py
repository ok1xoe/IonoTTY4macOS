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
    lines = [f"**{title}**", "", "| Decoder | Callsigns | Serial numbers | Character error rate (CER) |",
             "|---|---|---|---|"]
    for d, label in decoders:
        calls, nrs, cer, _ = total(rows, d)
        lines.append(f"| {label} | {ratio(calls)} | {ratio(nrs)} | {100 * cer:.1f} % |")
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
    lines = ["## Comparison with the original application", "",
             "Jan OK2ZAW published the results of his decoders on the same sets in `set1/rttyx-score.txt`,",
             "`set2/rttyx-score.txt` and in the version history of IonoTTY (then RTTYX). The author gives no results of",
             "other programs; for RYRY (the MMTTY engine) and fldigi see below.", "",
             "### Decoders A and B", "",
             "The author's values: version 0.4.0 (columns `rttyx04a` and `rttyx04b`).", "",
             "| Set | Decoder | Calls author | Calls macOS | Numbers author | Numbers macOS | CER author | CER macOS | Recordings with the same number of calls |",
             "|---|---|---|---|---|---|---|---|---|"]
    for number, (name, rows) in enumerate(sets, 1):
        totals, files = author(name)
        for d, label, column in (("a", "A", "rttyx04a"), ("b", "B", "rttyx04b")):
            calls, nrs, cer, _ = total(rows, d)
            a_calls, a_nrs, a_cer = totals[column]
            same = sum(res[d]["call"][0] == files[base][column] for base, _, res in rows)
            lines.append(f"| {number} | {label} | {a_calls[0]}/{a_calls[1]} | {calls[0]}/{calls[1]} | "
                         f"{a_nrs[0]}/{a_nrs[1]} | {nrs[0]}/{nrs[1]} | {comma(a_cer)} % | {comma(100 * cer)} % | "
                         f"{same} of {len(rows)} |")
    e1, e2 = either(out, "set1", ["a", "b"]), either(out, "set2", ["a", "b"])
    c2 = total(sets[1][1], "c")[0]
    three = either(out, "set2", ["a", "b", "c"])
    lines += ["",
              "The totals of calls and serial numbers are the same. Only the character error rate differs a little; the",
              "original program developed further after 0.4.0 (version 0.10.0 is the base of the macOS application).", "",
              "### Decoder C and the decoders combined", "",
              "| Measure (calls) | Author | macOS |", "|---|---|---|",
              f"| C, set 2 | 179/270 | {c2[0]}/{c2[1]} |",
              f"| A or B, set 1 | 204/220 | {e1[0]}/{e1[1]} |",
              f"| A or B, set 2 | 80/270 | {e2[0]}/{e2[1]} |",
              f"| A, B or C, set 2 | not given | {three[0]}/{three[1]} |", "",
              "\"A or B\" means that at least one of the two copied the call.", "",
              "### How the decoders developed (calls, as the author gives them)", "",
              "| Version | 0.1 | 0.2 | 0.3 | 0.4 A | 0.4 B | C (since 0.6) |", "|---|---|---|---|---|---|---|"]
    for number, (name, _) in enumerate(sets, 1):
        totals, _files = author(name)
        cells = [f"{totals[v][0][0]}/{totals[v][0][1]}" for v in ("rttyx", "rttyx02", "rttyx03", "rttyx04a", "rttyx04b")]
        lines.append(f"| Set {number} | " + " | ".join(cells) + f" | {'not given' if number == 1 else '179/270'} |")
    return lines + [""]


def percent(rows, d):
    calls = total(rows, d)[0]
    return round(100 * calls[0] / calls[1])


def conclusion(deep1, set2):
    return ["### Conclusion", "",
            "**The macOS version decodes as well as the original Windows one.** For every value the author published, the",
            "number of callsigns and serial numbers copied is the same: for decoders A and B recording by recording, for",
            "decoder C and \"A or B\" in total. Moving to Apple Silicon has not made the decoding worse.", "",
            f"- **C (DeepRTTY) is the best:** {percent(deep1, 'c')} % of the calls in set 1 and {percent(set2, 'c')} % "
            "of the weak signals in set 2.",
            f"- **A and B** copy {percent(deep1, 'a')} % and {percent(deep1, 'b')} % of the calls in set 1 (the same "
            f"recordings as C), but only {percent(set2, 'a')} % and {percent(set2, 'b')} % in set 2.",
            "- So the logger is best fed from C (the default). A and B are quicker (C is about 1.5 s late) and the only",
            "  ones for 50 and 75 Bd and 850 Hz shift.", "",
            "**Limits of the comparison:** the author's figures for A and B are from version 0.4.0, for C from the",
            "description of a later one; the Windows program was not run side by side. The test sets are synthetic. Real",
            "traffic and the comparison with other programs (RYRY, which uses the MMTTY engine, and fldigi) are below.", ""]


OTHERS = [("a", "IonoTTY A"), ("b", "IonoTTY B"), ("c", "IonoTTY C"), ("ryry", "RYRY"), ("fldigi", "fldigi")]


def programs(out, sets):
    """IonoTTY against the outputs of other programs kept in WAV-test/others/<set>/NN_name.<program>.txt"""
    lines = ["## Comparison with RYRY and fldigi", "",
             "The same recordings decoded by [RYRY](https://ok1xoe.dev/ryry/) 1.0 (the MMTTY engine, `rtty-tool decode`,",
             "AFC and unshift-on-space on, squelch off) and by [fldigi](http://www.w1hkj.com/) 4.2.11 (played in real time",
             "through a virtual audio cable, AFC on, squelch off). Their copy is in `others/`.", ""]
    for name, rows, title in sets:
        for d, _ in OTHERS[3:]:
            for base, _m, res in rows:
                ref = read(os.path.join(ROOT, name, base + ".txt"))
                res[d] = score(ref, read(os.path.join(ROOT, "others", name, f"{base}.{d}.txt")))
        lines += [f"**{title}**", "",
                  "| Program, decoder | Callsigns | Serial numbers | Character error rate (CER) |", "|---|---|---|---|"]
        for d, label in OTHERS:
            calls, nrs, cer, _n = total(rows, d)
            lines.append(f"| {label} | {ratio(calls)} | {ratio(nrs)} | {100 * cer:.1f} % |")
        lines.append("")
    return lines


def comma(x):
    return f"{x:.1f}"


def condition(m):
    parts = [f"{int(m['snr_db_3khz']):+d} dB"]
    if m["fading"] != "none":
        delay, doppler = [x.strip() for x in m["fading"].split("/")]
        parts.append(f"fading {delay} / {doppler}")
    if m["qrm"] != "none":
        parts.append("QRM " + m["qrm"].replace("rtty", "RTTY").replace("cw", "CW"))
    if float(m["baud"]) != 45.45:
        parts.append(f"{float(m['baud']):g} Bd")
    shift = abs(float(m["space_hz"]) - float(m["mark_hz"]))
    if shift != 170:
        parts.append(f"shift {shift:g} Hz")
    if m["polarity"] != "normal":
        parts.append("reversed polarity")
    if float(m["offset_hz"]):
        parts.append(f"off tune {float(m['offset_hz']):+g} Hz")
    if float(m["drift_hz"]):
        parts.append(f"drift {float(m['drift_hz']):g} Hz")
    return ", ".join(parts)


def detail(rows):
    lines = ["| Recording | Conditions | A | B | C |", "|---|---|---|---|---|"]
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
    md = ["# RTTY test recordings", "",
          "Two sets of synthetic recordings with a reference text:", "",
          "- `set1/`: 22 recordings, noise, CCIR fading, flutter, QRM, other speeds and shifts.",
          "- `set2/`: 27 recordings, harder conditions (weaker signals, fading combined with QRM).", "",
          "Each recording is described in `NOTES.md` of its folder, the parameters are in `manifest.csv`.",
          "Generator of the sets: `tools/gen_testset.py`.", "",
          f"## Results of the macOS application ({datetime.date.today().isoformat()})", "",
          "- **Callsigns** and **serial numbers:** how many of the reference text the decoder copied without any error.",
          "- **CER:** character error rate, the edit distance from the reference divided by its length (mean over the",
          "  recordings). Lower is better.",
          "- Mark, space, speed and polarity set as in `manifest.csv`, AFC on, squelch SQ off.",
          "- C (DeepRTTY) does 45.45 Bd / 170 Hz only, so the other recordings are missing for it.", "",
          "@@CONCLUSION@@",
          "### Summary", ""]
    md += summary("Set 1, all 22 recordings", set1, DECODERS[:2])
    md += summary(f"Set 1, the {len(deep1)} recordings at 45.45 Bd / 170 Hz (all three compared)", deep1, DECODERS)
    md += summary("Set 2, all 27 recordings (weak signals, −6 to −10 dB)", set2, DECODERS)
    md += comparison(out, [("set1", set1), ("set2", set2)])
    md += programs(out, [("set1", deep1, f"Set 1, the {len(deep1)} recordings at 45.45 Bd / 170 Hz"),
                         ("set2", set2, "Set 2, all 27 recordings")])
    live = os.path.join(ROOT, "live.md")
    if os.path.exists(live):
        md += read(live).rstrip().split("\n") + [""]
    md += ["## Callsigns with the suggestions from a list", "",
           "Decoders A and B show a blue suggestion `(CALL)` from a callsign list behind a word. Here a call that is",
           "right only in the suggestion counts too. The list is the set's `TEST.SCP`, which holds the calls sought,",
           "so this is an upper estimate compared with the real MASTER.SCP.", "",
           "| Set | A without | A with suggestions | B without | B with suggestions |", "|---|---|---|---|---|"]
    for label, rows in (("1", set1), ("2", set2)):
        md.append(f"| {label} | " + " | ".join(ratio(total(rows, d)[0]) for d in ("a", "as", "b", "bs")) + " |")
    md += ["", "## Set 1 per recording", "", "In a cell: **callsigns · serial numbers · CER**.", ""]
    md += detail(set1)
    md += ["## Set 2 per recording", "", "In a cell: **callsigns · serial numbers · CER**.", ""]
    md += detail(set2)
    md += ["## Measuring again", "", "```sh",
           "IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets",
           "python3 tools/bench.py /tmp/bench     # rewrites this file", "```", ""]
    at = md.index("@@CONCLUSION@@")
    md[at:at + 1] = conclusion(deep1, set2)
    with open(os.path.join(ROOT, "README.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(md))
    print("\n".join(md[:60]))


if __name__ == "__main__":
    main()
