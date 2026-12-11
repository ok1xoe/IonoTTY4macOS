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
