# Testovací nahrávky RTTY

Dvě sady syntetických nahrávek s referenčním textem, na kterých se
porovnávaly dekodéry IonoTTY (A, B, C) s MMTTY, GRITTY a 2Tone.

- `set1/`: 22 nahrávek, šum, únik CCIR, flutter, QRM, jiné rychlosti a shift.
- `set2/`: těžší podmínky (slabší signály, kombinace úniku a QRM).

Popis jednotlivých nahrávek je v `CTIMNE.md` v každé složce, parametry
v `manifest.csv`. Vyhodnocení: `python3 tools/score.py`, generátor sady:
`tools/gen_testset.py`.
