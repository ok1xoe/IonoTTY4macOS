#!/usr/bin/env python3
"""score.py — compare decoders' copy with the reference text.

  score.py REF.txt COPY.txt            one file
  score.py DIR                         every NN_name.<decoder>.txt in DIR
                                       against NN_name.txt → a table

Paste or save what each decoder printed as NN_name.<decoder>.txt, e.g.
05_awgn_0dB.gritty.txt, 05_awgn_0dB.2tone.txt, 05_awgn_0dB.rttyx.txt.

Metrics: CER — character error rate (edit distance / reference length) over
the text with whitespace collapsed; calls — reference callsigns copied
exactly; nrs — serials copied exactly (each counted as often as it was
sent). GPL-3.0-or-later."""
import os
import re
import sys
from collections import Counter

CALL = re.compile(r"^(?=.*\d)(?=.*[A-Z])[A-Z0-9]{3,}$")


def norm(s):
    return " ".join(s.upper().replace("\r", " ").replace("\n", " ").split())


def edit(a, b):
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i] + [0] * len(b)
        for j, cb in enumerate(b, 1):
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb))
        prev = cur
    return prev[-1]


def tokens(s, kind):
    out = []
    for t in norm(s).split():
        if kind == "call" and CALL.match(t) and t not in ("599",):
            out.append(t)
        if kind == "nr" and re.fullmatch(r"\d{3}", t) and t != "599":
            out.append(t)
    return out


def score(ref, cop):
    r, c = norm(ref), norm(cop)
    cer = edit(r, c) / max(1, len(r))
    res = {"cer": cer}
    for kind in ("call", "nr"):
        want = Counter(tokens(ref, kind))
        got = Counter(tokens(cop, kind))
        hit = sum(min(n, got[t]) for t, n in want.items())
        res[kind] = (hit, sum(want.values()))
    return res


def fmt(r):
    return f"CER {100 * r['cer']:5.1f} %  calls {r['call'][0]}/{r['call'][1]}  nrs {r['nr'][0]}/{r['nr'][1]}"


def main():
    if len(sys.argv) == 3:
        print(fmt(score(open(sys.argv[1]).read(), open(sys.argv[2]).read())))
        return
    d = sys.argv[1] if len(sys.argv) > 1 else "."
    refs = sorted(f for f in os.listdir(d) if re.fullmatch(r"\d\d_.*\.txt", f) and f.count(".") == 1)
    decoders = sorted({f.split(".")[-2] for f in os.listdir(d) if f.count(".") == 2 and f.endswith(".txt")})
    if not decoders:
        print("no NN_name.<decoder>.txt files found")
        return
    print(f"{'file':38s}" + "".join(f"{x:>24s}" for x in decoders))
    tot = {x: [0.0, 0, 0, 0, 0, 0] for x in decoders}
    for ref in refs:
        base = ref[:-4]
        row = f"{base:38s}"
        for x in decoders:
            p = os.path.join(d, f"{base}.{x}.txt")
            if not os.path.exists(p):
                row += f"{'—':>24s}"
                continue
            r = score(open(os.path.join(d, ref)).read(), open(p).read())
            t = tot[x]
            t[0] += r["cer"]; t[1] += 1; t[2] += r["call"][0]; t[3] += r["call"][1]
            t[4] += r["nr"][0]; t[5] += r["nr"][1]
            row += f"{100 * r['cer']:7.1f}% {r['call'][0]:3d}/{r['call'][1]:<3d} {r['nr'][0]:3d}/{r['nr'][1]:<3d} "
        print(row)
    print(f"{'TOTAL (mean CER, calls, nrs)':38s}" + "".join(
        f"{100 * t[0] / max(1, t[1]):7.1f}% {t[2]:3d}/{t[3]:<3d} {t[4]:3d}/{t[5]:<3d} " for t in tot.values()))


if __name__ == "__main__":
    main()
