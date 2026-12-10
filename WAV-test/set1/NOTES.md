# RTTY test set 1 (22 recordings)

For comparing decoders (IonoTTY, MMTTY, GRITTY, 2Tone…) on the same audio.
Each recording holds 6 contest-style exchanges with random callsigns and
serial numbers, so a decoder cannot guess them. There are 2 s of noise
between the exchanges, so each one has to be acquired again. Each exchange
is preceded by 0.4 s of mark and starts and ends with CR LF, like a usual
macro.

- `NN_name.wav`: 16 bit, mono, 11025 Hz (a player resamples it itself)
- `NN_name.txt`: reference text, one exchange per line
- outputs of older decoder versions are not here, make them with `tools/decode_wav`
- `manifest.csv`: parameters of each recording
- `tools/score.py`: scoring, `tools/gen_testset.py`: generator (`--fs 48000` makes 48 kHz, `--seed` another set)

**Tuning:** mark 2125 Hz, space 2295 Hz, 45.45 Bd, normal polarity.
Exceptions: 19 (50 Bd), 20 (75 Bd), 21 (mark 1275, space 2125, shift 850).
Recording 22 is sent reversed at the receiver's normal setting, so it tests
automatic polarity. A decoder without it needs Rev switched on.
**SNR** is the signal power to the noise in a 3 kHz band (in a 250 Hz band
the noise is 10.8 dB lower).

| no. | what it tests |
|----|------------|
| 01 | clean signal, 30 dB |
| 02–07 | white noise: +10, +6, +3, 0, −3, −6 dB |
| 08–11 | CCIR fading (two paths, Watterson): good 0.5 ms/0.1 Hz, moderate 1 ms/0.5 Hz, poor 2 ms/1 Hz at +10 and +3 dB |
| 12 | flutter, 0.5 ms/10 Hz (polar paths) |
| 13 | slow Rayleigh QSB, 0.2 Hz |
| 14 | QRM: another RTTY station 250 Hz higher and 10 dB stronger |
| 15 | QRM: another RTTY station 120 Hz higher, equally strong |
| 16 | QRM: a CW station 60 Hz from the centre of the pair |
| 17 | 60 Hz drift during the recording |
| 18 | off tune by +40 Hz (AFC test) |
| 19–21 | 50 Bd, 75 Bd, shift 850 Hz |
| 22 | reversed polarity |

## How to compare other programs

1. Feed the decoder through a virtual cable (for example VB-Audio Cable):
   the player plays into "CABLE Input" and the decoder listens to "CABLE
   Output". Set the level so that nothing clips.
2. For each recording clear the decoder window, play the whole file and save
   the text as `NN_name.<decoder>.txt`, for example
   `05_awgn_0dB.gritty.txt` or `05_awgn_0dB.2tone.txt`.
3. Run `python3 tools/score.py WAV-test/set1` for a table with **CER** (share
   of wrong characters), **calls** (callsigns copied exactly) and **nrs**
   (serial numbers copied exactly) of each decoder.

In contest operating the calls and nrs columns matter most.
