#!/usr/bin/env python3
"""gen_testset.py — a set of RTTY test recordings for comparing decoders
(IonoTTY, MMTTY, GRITTY, 2Tone …) on the same audio.

Every file carries contest-style overs with random calls and serials (a
decoder cannot guess them), separated by pauses so each over has to be
acquired again. Impairments: AWGN at a stated SNR, Watterson two-path
fading (CCIR 520 good/moderate/poor/flutter), flat Rayleigh QSB, QRM from a
second RTTY station or a CW carrier, frequency drift, an off-tune signal,
other baud rates and shifts, reversed polarity.

SNR is the signal power over the noise power in a 3 kHz bandwidth (the
usual figure; the noise in 250 Hz is 10.8 dB lower).

usage: gen_testset.py OUTDIR [--fs 11025] [--seed 2026]
Writes NN_name.wav, NN_name.txt (the reference text, one over a line) and
manifest.csv. GPL-3.0-or-later.
"""
import argparse
import csv
import math
import os
import random
import wave

import numpy as np

LTRS = {c: i for i, c in enumerate("\0E\nA SIU\rDRJNFCKTZLWHYPQOBG\0MXV") if c != "\0"}
FIGS = {c: i for i, c in enumerate("\0" + "3\n- \a87\r$4',!:(5\")2#6019?&\0./;") if c not in "\0"}

PREFIXES = ["OK", "OL", "OM", "DL", "DK", "G", "M", "F", "I", "IK", "SP", "SQ", "HA", "S5", "9A",
            "YU", "LZ", "YO", "UR", "UA", "EA", "CT", "PA", "ON", "OH", "SM", "LA", "OZ", "K",
            "W", "N", "AA", "VE", "JA", "VK", "ZL", "PY", "LU", "4X", "A6", "ES", "LY", "YL"]


def rand_call(rng):
    p = rng.choice(PREFIXES)
    d = str(rng.randint(0, 9))
    s = "".join(rng.choice("ABCDEFGHIJKLMNOPQRSTUVWXYZ") for _ in range(rng.choice([1, 2, 2, 3, 3])))
    return p + d + s


def make_overs(rng, n):
    """n overs of one station's contest QSOs (CQ, exchange, TU)."""
    me = rand_call(rng)
    serial = rng.randint(1, 900)
    overs = []
    for i in range(n):
        kind = i % 3
        if kind == 0:
            overs.append(f"CQ TEST {me} {me} CQ")
        elif kind == 1:
            him = rand_call(rng)
            nr = f"{serial:03d}"
            overs.append(f"{him} 599 {nr} {nr} {him}")
            serial += 1
        else:
            overs.append(f"TU {me} TEST")
    return me, overs


def baudot_bits(text, stop=1.5, lead_bits=3.0):
    """[(level, duration_in_bits)] — 1 = mark; LTRS/FIGS inserted, UOS
    assumed at the receiver (a space unshifts)."""
    out = [(1, lead_bits)]
    fig = None

    def char(code):
        out.append((0, 1.0))
        for b in range(5):
            out.append(((code >> b) & 1, 1.0))
        out.append((1, stop))

    char(0x1F)
    fig = False
    for ch in text:
        if ch in " \r\n":
            char(LTRS[ch])
            if ch == " ":
                fig = False
            continue
        if ch in LTRS:
            if fig:
                char(0x1F)
                fig = False
            char(LTRS[ch])
        elif ch in FIGS:
            if not fig:
                char(0x1B)
                fig = True
            char(FIGS[ch])
    out.append((1, 2.0))
    return out


def fsk(bits, fs, baud, f_mark, f_space, f_off=None):
    """Phase-continuous AFSK as an analytic signal; the keying is softened
    over ~3 ms like a real modulator's filter."""
    levels = []
    t = 0.0
    total = sum(d for _, d in bits) * fs / baud
    lev = np.empty(int(total) + 1, dtype=np.float64)
    pos = 0.0
    for v, d in bits:
        end = pos + d * fs / baud
        lev[int(pos):int(end)] = v
        pos = end
    lev = lev[:int(pos)]
    k = max(1, int(0.003 * fs))
    lev = np.convolve(lev, np.ones(k) / k, mode="same")
    f = f_space + (f_mark - f_space) * lev
    if f_off is not None:
        f = f + f_off[: len(f)]
    ph = 2 * np.pi * np.cumsum(f) / fs
    return np.exp(1j * ph)


def gauss_process(n, fs, spread_hz, rng_np):
    """Complex Gaussian gain with a Gaussian Doppler spectrum (Watterson):
    `spread_hz` is the two-sigma width. E|g|² = 1."""
    if spread_hz <= 0:
        return np.ones(n, dtype=np.complex128)
    fs_l = 200.0
    m = int(n / fs * fs_l) + 16
    w = rng_np.standard_normal(m) + 1j * rng_np.standard_normal(m)
    F = np.fft.fftfreq(m, 1 / fs_l)
    sigma = spread_hz / 2.0
    W = np.fft.fft(w) * np.exp(-(F ** 2) / (2 * sigma ** 2))
    g = np.fft.ifft(W)
    g /= np.sqrt(np.mean(np.abs(g) ** 2))
    t_l = np.arange(m) / fs_l
    t = np.arange(n) / fs
    return np.interp(t, t_l, g.real) + 1j * np.interp(t, t_l, g.imag)


def channel(x, fs, delay_ms, spread_hz, rng_np):
    if spread_hz is None:
        return x
    if delay_ms <= 0:
        return gauss_process(len(x), fs, spread_hz, rng_np) * x
    d = int(round(delay_ms * 1e-3 * fs))
    g1 = gauss_process(len(x), fs, spread_hz, rng_np)
    g2 = gauss_process(len(x), fs, spread_hz, rng_np)
    x2 = np.concatenate([np.zeros(d, dtype=x.dtype), x[:-d]])
    return (g1 * x + g2 * x2) / np.sqrt(2.0)


def morse(text, fs, wpm, f, n_total, start):
    code = {"A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.",
            "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..", "M": "--", "N": "-.",
            "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-", "U": "..-",
            "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..", "0": "-----",
            "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....", "6": "-....",
            "7": "--...", "8": "---..", "9": "----."}
    dot = 1.2 / wpm
    env = np.zeros(n_total)
    t = start
    while t < n_total / fs:
        for w in text.split():
            for ch in w:
                for el in code.get(ch, ""):
                    dur = dot if el == "." else 3 * dot
                    a, b = int(t * fs), int((t + dur) * fs)
                    env[a:min(b, n_total)] = 1.0
                    t += dur + dot
                t += 2 * dot
            t += 4 * dot
        t += 1.0
    k = max(1, int(0.004 * fs))
    env = np.convolve(env, np.ones(k) / k, mode="same")
    return env * np.exp(2j * np.pi * f * np.arange(n_total) / fs)


def render(cfg, fs, rng, rng_np):
    """One recording → (audio float, reference overs)."""
    baud = cfg.get("baud", 45.45)
    mark = cfg.get("mark", 2125.0)
    shift = cfg.get("shift", 170.0)
    space = mark + shift
    if cfg.get("reverse"):
        mark, space = space, mark            # the station sends reversed
    me, overs = make_overs(rng, cfg.get("overs", 6))
    gap = 2.0
    pieces = [np.zeros(int(1.5 * fs), dtype=np.complex128)]
    for ov in overs:
        # as a contest macro goes out: ~0.4 s of mark first, CR LF around
        pieces.append(fsk(baudot_bits("\r\n" + ov + " \r\n", lead_bits=0.4 * baud), fs, baud, mark, space))
        pieces.append(np.zeros(int(gap * fs), dtype=np.complex128))
    sig = np.concatenate(pieces)
    n = len(sig)
    off = cfg.get("offset", 0.0)
    drift = cfg.get("drift", 0.0)
    if off or drift:
        f_off = off + drift * np.linspace(-0.5, 0.5, n)
        sig = sig * np.exp(2j * np.pi * np.cumsum(f_off) / fs)
    sig = channel(sig, fs, cfg.get("delay_ms", 0.0), cfg.get("spread"), rng_np)

    amp = 0.2
    y = amp * sig
    qrm = cfg.get("qrm")
    if qrm:
        kind, df, rel_db = qrm
        a2 = amp * 10 ** (rel_db / 20)
        if kind == "rtty":
            _, ov2 = make_overs(rng, 12)
            bits = baudot_bits("  ".join(ov2))
            s2 = fsk(bits, fs, baud, mark + df, space + df)
            s2 = np.concatenate([np.zeros(int(0.7 * fs), dtype=np.complex128), s2])
            if len(s2) < n:
                s2 = np.concatenate([s2, np.zeros(n - len(s2), dtype=np.complex128)])
            y = y + a2 * s2[:n] * np.exp(1j * 0.3)
        elif kind == "cw":
            y = y + a2 * morse("TEST " + rand_call(rng), fs, 28, (mark + space) / 2 + df, n, 0.4)
    # AWGN: SNR over 3 kHz
    ps = amp ** 2 / 2.0                      # power of the real tone
    snr = cfg["snr"]
    noise_var = ps / 10 ** (snr / 10) * (fs / 2) / 3000.0
    out = np.real(y) + rng_np.standard_normal(n) * np.sqrt(noise_var)
    peak = np.max(np.abs(out))
    if peak > 0.95:
        out *= 0.95 / peak
    return out, overs


SET = [
    ("clean_45-170", dict(snr=30)),
    ("awgn_+10dB", dict(snr=10)),
    ("awgn_+6dB", dict(snr=6)),
    ("awgn_+3dB", dict(snr=3)),
    ("awgn_0dB", dict(snr=0)),
    ("awgn_-3dB", dict(snr=-3)),
    ("awgn_-6dB", dict(snr=-6)),
    ("ccir-good_+10dB", dict(snr=10, delay_ms=0.5, spread=0.1)),
    ("ccir-moderate_+10dB", dict(snr=10, delay_ms=1.0, spread=0.5)),
    ("ccir-poor_+10dB", dict(snr=10, delay_ms=2.0, spread=1.0)),
    ("ccir-poor_+3dB", dict(snr=3, delay_ms=2.0, spread=1.0)),
    ("flutter_+10dB", dict(snr=10, delay_ms=0.5, spread=10.0)),
    ("qsb-rayleigh_+6dB", dict(snr=6, delay_ms=0.0, spread=0.2)),
    ("qrm-rtty_+250Hz_+10dB-stronger", dict(snr=10, qrm=("rtty", 250.0, 10.0))),
    ("qrm-rtty_+120Hz_same-level", dict(snr=10, qrm=("rtty", 120.0, 0.0))),
    ("qrm-cw_+60Hz", dict(snr=10, qrm=("cw", 60.0, 0.0))),
    ("drift_60Hz_+6dB", dict(snr=6, drift=60.0)),
    ("offtune_+40Hz_+6dB", dict(snr=6, offset=40.0)),
    ("50bd-170_+6dB", dict(snr=6, baud=50.0)),
    ("75bd-170_+6dB", dict(snr=6, baud=75.0)),
    ("45bd-850_+6dB", dict(snr=6, mark=1275.0, shift=850.0)),
    ("reversed_+6dB", dict(snr=6, reverse=True)),
]


# Set 2: weak signals — every fading and every QRM case at −6, −8, −10 dB.
SET2 = []
for _snr in (-6, -8, -10):
    _t = f"{_snr:+d}dB"
    SET2 += [
        (f"ccir-good_{_t}", dict(snr=_snr, delay_ms=0.5, spread=0.1)),
        (f"ccir-moderate_{_t}", dict(snr=_snr, delay_ms=1.0, spread=0.5)),
        (f"ccir-poor_{_t}", dict(snr=_snr, delay_ms=2.0, spread=1.0)),
        (f"flutter_{_t}", dict(snr=_snr, delay_ms=0.5, spread=10.0)),
        (f"qsb-rayleigh_{_t}", dict(snr=_snr, delay_ms=0.0, spread=0.2)),
        (f"qrm-rtty_+250Hz_+10dB-stronger_{_t}", dict(snr=_snr, qrm=("rtty", 250.0, 10.0))),
        (f"qrm-rtty_+120Hz_same-level_{_t}", dict(snr=_snr, qrm=("rtty", 120.0, 0.0))),
        (f"qrm-cw_+60Hz_{_t}", dict(snr=_snr, qrm=("cw", 60.0, 0.0))),
        (f"ccir-moderate+qrm-rtty-250_{_t}", dict(snr=_snr, delay_ms=1.0, spread=0.5, qrm=("rtty", 250.0, 6.0))),
    ]

SETS = {1: SET, 2: SET2}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("outdir")
    ap.add_argument("--fs", type=int, default=11025)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--set", type=int, default=1, choices=sorted(SETS))
    a = ap.parse_args()
    os.makedirs(a.outdir, exist_ok=True)
    rows = []
    for i, (name, cfg) in enumerate(SETS[a.set], 1):
        rng = random.Random(a.seed * 1000 + (a.set - 1) * 100 + i)
        rng_np = np.random.default_rng(a.seed * 1000 + (a.set - 1) * 100 + i)
        x, overs = render(cfg, a.fs, rng, rng_np)
        base = f"{i:02d}_{name}"
        pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
        with wave.open(os.path.join(a.outdir, base + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(a.fs)
            w.writeframes(pcm.tobytes())
        with open(os.path.join(a.outdir, base + ".txt"), "w") as f:
            f.write("\n".join(overs) + "\n")
        mark = cfg.get("mark", 2125.0)
        shift = cfg.get("shift", 170.0)
        rows.append(dict(file=base + ".wav", snr_db_3khz=cfg["snr"], baud=cfg.get("baud", 45.45),
                         mark_hz=mark, space_hz=mark + shift,
                         polarity="reversed" if cfg.get("reverse") else "normal",
                         fading=(f"{cfg['delay_ms']} ms / {cfg['spread']} Hz" if cfg.get("spread") is not None else "none"),
                         qrm=(f"{cfg['qrm'][0]} {cfg['qrm'][1]:+.0f} Hz {cfg['qrm'][2]:+.0f} dB" if cfg.get("qrm") else "none"),
                         offset_hz=cfg.get("offset", 0.0), drift_hz=cfg.get("drift", 0.0),
                         seconds=round(len(x) / a.fs, 1)))
        print(f"{base}: {len(x) / a.fs:.1f} s")
    with open(os.path.join(a.outdir, "manifest.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main()
