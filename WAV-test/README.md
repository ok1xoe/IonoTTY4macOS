# RTTY test recordings

Two sets of synthetic recordings with a reference text:

- `set1/`: 22 recordings, noise, CCIR fading, flutter, QRM, other speeds and shifts.
- `set2/`: 27 recordings, harder conditions (weaker signals, fading combined with QRM).

Each recording is described in `NOTES.md` of its folder, the parameters are in `manifest.csv`.
Generator of the sets: `tools/gen_testset.py`.

## Results of the macOS application (2026-12-11)

- **Callsigns** and **serial numbers:** how many of the reference text the decoder copied without any error.
- **CER:** character error rate, the edit distance from the reference divided by its length (mean over the
  recordings). Lower is better.
- Mark, space, speed and polarity set as in `manifest.csv`, AFC on, squelch SQ off.
- C (DeepRTTY) does 45.45 Bd / 170 Hz only, so the other recordings are missing for it.

### Conclusion

**The macOS version decodes as well as the original Windows one.** For every value the author published, the
number of callsigns and serial numbers copied is the same: for decoders A and B recording by recording, for
decoder C and "A or B" in total. Moving to Apple Silicon has not made the decoding worse.

- **C (DeepRTTY) is the best:** 99 % of the calls in set 1 and 66 % of the weak signals in set 2.
- **A and B** copy 87 % and 79 % of the calls in set 1 (the same recordings as C), but only 24 % and 24 % in set 2.
- So the logger is best fed from C (the default). A and B are quicker (C is about 1.5 s late) and the only
  ones for 50 and 75 Bd and 850 Hz shift.

**Limits of the comparison:** the author's figures for A and B are from version 0.4.0, for C from the
description of a later one; the Windows program was not run side by side. The test sets are synthetic. Real
traffic and the comparison with other programs (RYRY, which uses the MMTTY engine, and fldigi) are below.

### Summary

**Set 1, all 22 recordings**

| Decoder | Callsigns | Serial numbers | Character error rate (CER) |
|---|---|---|---|
| A: ML | 195 / 220 (89 %) | 80 / 88 (91 %) | 12.5 % |
| B: ATC + Bayes | 178 / 220 (81 %) | 81 / 88 (92 %) | 17.0 % |

**Set 1, the 19 recordings at 45.45 Bd / 170 Hz (all three compared)**

| Decoder | Callsigns | Serial numbers | Character error rate (CER) |
|---|---|---|---|
| A: ML | 166 / 190 (87 %) | 68 / 76 (89 %) | 12.9 % |
| B: ATC + Bayes | 151 / 190 (79 %) | 69 / 76 (91 %) | 17.6 % |
| C: DeepRTTY | 189 / 190 (99 %) | 76 / 76 (100 %) | 0.7 % |

**Set 2, all 27 recordings (weak signals, −6 to −10 dB)**

| Decoder | Callsigns | Serial numbers | Character error rate (CER) |
|---|---|---|---|
| A: ML | 64 / 270 (24 %) | 33 / 108 (31 %) | 49.0 % |
| B: ATC + Bayes | 64 / 270 (24 %) | 35 / 108 (32 %) | 46.0 % |
| C: DeepRTTY | 179 / 270 (66 %) | 75 / 108 (69 %) | 14.4 % |

## Comparison with the original application

Jan OK2ZAW published the results of his decoders on the same sets in `set1/rttyx-score.txt`,
`set2/rttyx-score.txt` and in the version history of IonoTTY (then RTTYX). The author gives no results of
other programs; for RYRY (the MMTTY engine) and fldigi see below.

### Decoders A and B

The author's values: version 0.4.0 (columns `rttyx04a` and `rttyx04b`).

| Set | Decoder | Calls author | Calls macOS | Numbers author | Numbers macOS | CER author | CER macOS | Recordings with the same number of calls |
|---|---|---|---|---|---|---|---|---|
| 1 | A | 195/220 | 195/220 | 80/88 | 80/88 | 13.0 % | 12.5 % | 22 of 22 |
| 1 | B | 178/220 | 178/220 | 81/88 | 81/88 | 17.5 % | 17.0 % | 22 of 22 |
| 2 | A | 64/270 | 64/270 | 33/108 | 33/108 | 49.8 % | 49.0 % | 27 of 27 |
| 2 | B | 64/270 | 64/270 | 35/108 | 35/108 | 45.5 % | 46.0 % | 27 of 27 |

The totals of calls and serial numbers are the same. Only the character error rate differs a little; the
original program developed further after 0.4.0 (version 0.10.0 is the base of the macOS application).

### Decoder C and the decoders combined

| Measure (calls) | Author | macOS |
|---|---|---|
| C, set 2 | 179/270 | 179/270 |
| A or B, set 1 | 204/220 | 204/220 |
| A or B, set 2 | 80/270 | 80/270 |
| A, B or C, set 2 | not given | 180/270 |

"A or B" means that at least one of the two copied the call.

### How the decoders developed (calls, as the author gives them)

| Version | 0.1 | 0.2 | 0.3 | 0.4 A | 0.4 B | C (since 0.6) |
|---|---|---|---|---|---|---|
| Set 1 | 158/220 | 166/220 | 195/220 | 195/220 | 178/220 | not given |
| Set 2 | 31/270 | 58/270 | 64/270 | 64/270 | 64/270 | 179/270 |

## Comparison with RYRY and fldigi

The same recordings decoded by [RYRY](https://ok1xoe.dev/ryry/) 1.0 (the MMTTY engine, `rtty-tool decode`,
AFC and unshift-on-space on, squelch off) and by [fldigi](http://www.w1hkj.com/) 4.2.11 (played in real time
through a virtual audio cable, AFC on, squelch off). Their copy is in `others/`.

**Set 1, the 19 recordings at 45.45 Bd / 170 Hz**

| Program, decoder | Callsigns | Serial numbers | Character error rate (CER) |
|---|---|---|---|
| IonoTTY A | 166 / 190 (87 %) | 68 / 76 (89 %) | 12.9 % |
| IonoTTY B | 151 / 190 (79 %) | 69 / 76 (91 %) | 17.6 % |
| IonoTTY C | 189 / 190 (99 %) | 76 / 76 (100 %) | 0.7 % |
| RYRY | 148 / 190 (78 %) | 59 / 76 (78 %) | 44.5 % |
| fldigi | 177 / 190 (93 %) | 71 / 76 (93 %) | 28.8 % |

**Set 2, all 27 recordings**

| Program, decoder | Callsigns | Serial numbers | Character error rate (CER) |
|---|---|---|---|
| IonoTTY A | 64 / 270 (24 %) | 33 / 108 (31 %) | 49.0 % |
| IonoTTY B | 64 / 270 (24 %) | 35 / 108 (32 %) | 46.0 % |
| IonoTTY C | 179 / 270 (66 %) | 75 / 108 (69 %) | 14.4 % |
| RYRY | 21 / 270 (8 %) | 12 / 108 (11 %) | 76.4 % |
| fldigi | 67 / 270 (25 %) | 33 / 108 (31 %) | 63.8 % |

## Real traffic from a contest

21 minutes of 20 m audio recorded by OK1K in the CQ WW RTTY contest on 27 September 2026 (two screen recordings of
the station, 3:25 and 18:15; their audio is in [`live/`](live), the logged QSOs in `live/qsos.csv`). Unlike the test sets there is no reference
text, so the measure is what the operator logged: **8 QSOs were made during the recordings**. They were transcribed
from the log window seen in the video and agree with the contest log.

The operator retuned while working, so the audio was retuned offline first: the strongest 170 Hz tone pair was
followed and moved to mark 2125 / space 2295 (`tools/retune.swift`). Every program got the same retuned audio and the same settings as above.

### The 8 logged QSOs

In a cell: how many times the decoder copied the callsign; **✓** if the right exchange (`599` and zone) stands next to
it.

| UTC | Callsign | Exchange | IonoTTY A | IonoTTY B | IonoTTY C | RYRY | fldigi |
|---|---|---|---|---|---|---|---|
| 12:28 | AH2O | 599 05 NY | 8 ✓ | 7 ✓ | 12 ✓ | 1 | 11 ✓ |
| 12:37 | OT5Q | 599 14 | 5 ✓ | 5 ✓ | 5 ✓ | 5 ✓ | 5 ✓ |
| 12:40 | PD0WVB | 599 14 | 5 ✓ | 5 ✓ | 5 ✓ | 5 ✓ | 5 ✓ |
| 12:42 | D4LX | 599 35 | 2 | 1 | 4 ✓ | 2 | 2 ✓ |
| 12:43 | N2RC | 599 05 NY | 2 | 1 | 4 ✓ | 2 | 3 |
| 12:45 | F5PJG | 599 14 | 4 ✓ | 4 ✓ | 4 ✓ | 4 ✓ | 4 ✓ |
| 12:47 | RK9A | 599 17 | 3 ✓ | 3 ✓ | 5 ✓ | 4 ✓ | 5 ✓ |
| 12:52 | SF0A | 599 14 | 5 ✓ | 6 ✓ | 6 ✓ | 5 ✓ | 6 ✓ |
| | **callsigns** | | 8 / 8 | 8 / 8 | 8 / 8 | 8 / 8 | 8 / 8 |
| | **exchanges** | | 6 / 8 | 6 / 8 | **8 / 8** | 5 / 8 | 7 / 8 |
| | **copies of the call** | | 34 | 32 | **45** | 28 | 41 |

### All stations heard

13 callsigns from MASTER.SCP were copied by at least two of the three programs (the 8 above, 4 more stations and the
operator's own call). Every decoder copied all 13 at least once; they differ in how often.

| | IonoTTY A | IonoTTY B | IonoTTY C | RYRY | fldigi |
|---|---|---|---|---|---|
| Copies of these 13 calls | 178 | 172 | **193** | 172 | 189 |
| Characters printed | 2540 | 2549 | 2612 | 3400 | 3782 |

The last row shows noise: RYRY and fldigi printed 30 to 50 % more characters from the same audio, mostly random text
between the transmissions (squelch off in all of them).

### Real traffic against the synthetic sets

- **On the air the differences are small.** The worked stations were mostly strong and all five decoders copied the
  call of every one. They differ in the number of clean repeats and in the exchanges: RYRY missed three of the eight
  (AH2O, D4LX, N2RC), A and B two (D4LX, N2RC), fldigi one (N2RC), C none.
- **The order is the same as on the synthetic sets:** IonoTTY C first, fldigi second; behind them A, B and RYRY.
- **The sets show what happens when it gets hard.** At −6 to −10 dB (set 2) C copies 66 % of the calls, A, B and
  fldigi about a quarter and RYRY under a tenth. The real recordings contain little such signal.
- **The error rate of RYRY and fldigi on the sets is high mainly because of the noise text** between the exchanges;
  compare callsigns and serial numbers rather than CER. For RYRY, switching AFC off or using another demodulator did
  not help.

**Limits:** 8 QSOs are a small sample. The operator made them with fldigi running, so stations that fldigi could read
are favoured. The offline retuning knows what comes next and is steadier than a hand on the dial. The audio is AAC
from a screen recording. The exchange mark is searched within 250 characters of the callsign.

## Callsigns with the suggestions from a list

Decoders A and B show a blue suggestion `(CALL)` from a callsign list behind a word. Here a call that is
right only in the suggestion counts too. The list is the set's `TEST.SCP`, which holds the calls sought,
so this is an upper estimate compared with the real MASTER.SCP.

| Set | A without | A with suggestions | B without | B with suggestions |
|---|---|---|---|---|
| 1 | 195 / 220 (89 %) | 196 / 220 (89 %) | 178 / 220 (81 %) | 179 / 220 (81 %) |
| 2 | 64 / 270 (24 %) | 74 / 270 (27 %) | 64 / 270 (24 %) | 70 / 270 (26 %) |

## Set 1 per recording

In a cell: **callsigns · serial numbers · CER**.

| Recording | Conditions | A | B | C |
|---|---|---|---|---|
| 01 | +30 dB | 10/10 · 4/4 · 11 % | 9/10 · 4/4 · 19 % | 10/10 · 4/4 · 0 % |
| 02 | +10 dB | 10/10 · 4/4 · 7 % | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 03 | +6 dB | 10/10 · 4/4 · 8 % | 10/10 · 4/4 · 13 % | 10/10 · 4/4 · 0 % |
| 04 | +3 dB | 10/10 · 4/4 · 13 % | 8/10 · 4/4 · 19 % | 10/10 · 4/4 · 0 % |
| 05 | +0 dB | 9/10 · 4/4 · 16 % | 8/10 · 4/4 · 15 % | 10/10 · 4/4 · 0 % |
| 06 | -3 dB | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 07 | -6 dB | 8/10 · 4/4 · 16 % | 9/10 · 4/4 · 13 % | 10/10 · 4/4 · 0 % |
| 08 | +10 dB, fading 0.5 ms / 0.1 Hz | 9/10 · 4/4 · 8 % | 7/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 09 | +10 dB, fading 1.0 ms / 0.5 Hz | 10/10 · 2/4 · 12 % | 7/10 · 2/4 · 26 % | 10/10 · 4/4 · 0 % |
| 10 | +10 dB, fading 2.0 ms / 1.0 Hz | 7/10 · 3/4 · 10 % | 7/10 · 2/4 · 16 % | 10/10 · 4/4 · 0 % |
| 11 | +3 dB, fading 2.0 ms / 1.0 Hz | 4/10 · 3/4 · 15 % | 3/10 · 3/4 · 25 % | 10/10 · 4/4 · 0 % |
| 12 | +10 dB, fading 0.5 ms / 10.0 Hz | 3/10 · 0/4 · 41 % | 8/10 · 4/4 · 21 % | 9/10 · 4/4 · 1 % |
| 13 | +6 dB, fading 0.0 ms / 0.2 Hz | 8/10 · 4/4 · 11 % | 9/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 14 | +10 dB, QRM RTTY +250 Hz +10 dB | 9/10 · 4/4 · 18 % | 6/10 · 4/4 · 31 % | 10/10 · 4/4 · 0 % |
| 15 | +10 dB, QRM RTTY +120 Hz +0 dB | 10/10 · 4/4 · 4 % | 7/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 16 | +10 dB, QRM CW +60 Hz +0 dB | 9/10 · 4/4 · 10 % | 7/10 · 2/4 · 17 % | 10/10 · 4/4 · 13 % |
| 17 | +6 dB, drift 60 Hz | 10/10 · 4/4 · 10 % | 10/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 18 | +6 dB, off tune +40 Hz | 10/10 · 4/4 · 11 % | 8/10 · 4/4 · 16 % | 10/10 · 4/4 · 0 % |
| 19 | +6 dB, 50 Bd | 10/10 · 4/4 · 9 % | 9/10 · 4/4 · 14 % | — |
| 20 | +6 dB, 75 Bd | 9/10 · 4/4 · 12 % | 9/10 · 4/4 · 15 % | — |
| 21 | +6 dB, shift 850 Hz | 10/10 · 4/4 · 8 % | 9/10 · 4/4 · 12 % | — |
| 22 | +6 dB, reversed polarity | 10/10 · 4/4 · 10 % | 8/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |

## Set 2 per recording

In a cell: **callsigns · serial numbers · CER**.

| Recording | Conditions | A | B | C |
|---|---|---|---|---|
| 01 | -6 dB, fading 0.5 ms / 0.1 Hz | 7/10 · 3/4 · 19 % | 9/10 · 4/4 · 12 % | 10/10 · 4/4 · 0 % |
| 02 | -6 dB, fading 1.0 ms / 0.5 Hz | 5/10 · 2/4 · 31 % | 3/10 · 2/4 · 38 % | 8/10 · 3/4 · 7 % |
| 03 | -6 dB, fading 2.0 ms / 1.0 Hz | 3/10 · 1/4 · 38 % | 2/10 · 1/4 · 47 % | 9/10 · 3/4 · 7 % |
| 04 | -6 dB, fading 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 64 % | 0/10 · 0/4 · 67 % | 3/10 · 2/4 · 18 % |
| 05 | -6 dB, fading 0.0 ms / 0.2 Hz | 5/10 · 2/4 · 40 % | 3/10 · 2/4 · 34 % | 10/10 · 2/4 · 8 % |
| 06 | -6 dB, QRM RTTY +250 Hz +10 dB | 2/10 · 3/4 · 42 % | 5/10 · 2/4 · 40 % | 10/10 · 4/4 · 0 % |
| 07 | -6 dB, QRM RTTY +120 Hz +0 dB | 7/10 · 4/4 · 20 % | 7/10 · 3/4 · 22 % | 10/10 · 4/4 · 0 % |
| 08 | -6 dB, QRM CW +60 Hz +0 dB | 3/10 · 3/4 · 45 % | 2/10 · 2/4 · 36 % | 8/10 · 4/4 · 21 % |
| 09 | -6 dB, fading 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 45 % | 3/10 · 3/4 · 35 % | 8/10 · 4/4 · 10 % |
| 10 | -8 dB, fading 0.5 ms / 0.1 Hz | 5/10 · 0/4 · 37 % | 4/10 · 0/4 · 31 % | 9/10 · 1/4 · 9 % |
| 11 | -8 dB, fading 1.0 ms / 0.5 Hz | 2/10 · 1/4 · 40 % | 2/10 · 3/4 · 41 % | 5/10 · 4/4 · 14 % |
| 12 | -8 dB, fading 2.0 ms / 1.0 Hz | 1/10 · 1/4 · 43 % | 1/10 · 1/4 · 50 % | 7/10 · 2/4 · 8 % |
| 13 | -8 dB, fading 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 73 % | 1/10 · 0/4 · 54 % | 5/10 · 0/4 · 19 % |
| 14 | -8 dB, fading 0.0 ms / 0.2 Hz | 2/10 · 2/4 · 56 % | 2/10 · 2/4 · 53 % | 5/10 · 4/4 · 27 % |
| 15 | -8 dB, QRM RTTY +250 Hz +10 dB | 2/10 · 0/4 · 50 % | 1/10 · 2/4 · 28 % | 10/10 · 4/4 · 0 % |
| 16 | -8 dB, QRM RTTY +120 Hz +0 dB | 4/10 · 3/4 · 33 % | 3/10 · 3/4 · 29 % | 10/10 · 4/4 · 0 % |
| 17 | -8 dB, QRM CW +60 Hz +0 dB | 4/10 · 1/4 · 38 % | 4/10 · 1/4 · 29 % | 6/10 · 4/4 · 21 % |
| 18 | -8 dB, fading 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 59 % | 1/10 · 0/4 · 55 % | 5/10 · 3/4 · 24 % |
| 19 | -10 dB, fading 0.5 ms / 0.1 Hz | 2/10 · 3/4 · 48 % | 2/10 · 3/4 · 40 % | 9/10 · 4/4 · 7 % |
| 20 | -10 dB, fading 1.0 ms / 0.5 Hz | 2/10 · 0/4 · 59 % | 0/10 · 0/4 · 69 % | 2/10 · 0/4 · 38 % |
| 21 | -10 dB, fading 2.0 ms / 1.0 Hz | 2/10 · 0/4 · 56 % | 2/10 · 0/4 · 60 % | 4/10 · 1/4 · 25 % |
| 22 | -10 dB, fading 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 84 % | 0/10 · 0/4 · 76 % | 0/10 · 1/4 · 34 % |
| 23 | -10 dB, fading 0.0 ms / 0.2 Hz | 1/10 · 0/4 · 73 % | 2/10 · 0/4 · 64 % | 4/10 · 2/4 · 29 % |
| 24 | -10 dB, QRM RTTY +250 Hz +10 dB | 0/10 · 0/4 · 64 % | 1/10 · 0/4 · 48 % | 9/10 · 4/4 · 1 % |
| 25 | -10 dB, QRM RTTY +120 Hz +0 dB | 2/10 · 1/4 · 43 % | 2/10 · 0/4 · 57 % | 7/10 · 3/4 · 4 % |
| 26 | -10 dB, QRM CW +60 Hz +0 dB | 0/10 · 0/4 · 64 % | 2/10 · 0/4 · 54 % | 5/10 · 3/4 · 24 % |
| 27 | -10 dB, fading 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 62 % | 0/10 · 1/4 · 71 % | 1/10 · 1/4 · 33 % |

## Measuring again

```sh
IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets
python3 tools/bench.py /tmp/bench     # rewrites this file
```
