# RTTY test set 2: weak signals with fading and interference (27 recordings)

The same format as set 1: 6 contest exchanges, random calls and numbers,
16 bit mono 11025 Hz, reference `NN_name.txt`, `manifest.csv`, `score.py`.
The tuning is the same everywhere: **mark 2125, space 2295, 45.45 Bd, normal
polarity.**

Nine situations, each at an SNR of **−6, −8 and −10 dB** (in a 3 kHz band):

| no. (−6 / −8 / −10 dB) | what it tests |
|----|------------|
| 01 / 10 / 19 | CCIR fading good, 0.5 ms / 0.1 Hz |
| 02 / 11 / 20 | CCIR fading moderate, 1 ms / 0.5 Hz |
| 03 / 12 / 21 | CCIR fading poor, 2 ms / 1 Hz |
| 04 / 13 / 22 | flutter, 0.5 ms / 10 Hz |
| 05 / 14 / 23 | slow Rayleigh QSB, 0.2 Hz |
| 06 / 15 / 24 | QRM: an RTTY station 250 Hz higher and 10 dB stronger |
| 07 / 16 / 25 | QRM: an RTTY station 120 Hz higher, equally strong |
| 08 / 17 / 26 | QRM: a CW station 60 Hz from the centre of the pair |
| 09 / 18 / 27 | CCIR fading moderate and RTTY QRM 250 Hz higher, 6 dB stronger |

Compare as with set 1: save each decoder's text as `NN_name.<decoder>.txt`
and run `python3 tools/score.py WAV-test/set2`. Outputs of older versions are
not here, make them with `tools/decode_wav`.

For an idea: −10 dB in a 3 kHz band is about +0.8 dB in a 250 Hz band, where
RTTY really lies. With fading this is at the limit of even the best decoders.

`python3 tools/gen_testset.py out --set 2` makes the set again (the same seed
gives the same files).
