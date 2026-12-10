# Testovací nahrávky RTTY

Dvě sady syntetických nahrávek s referenčním textem:

- `set1/`: 22 nahrávek, šum, únik CCIR, flutter, QRM, jiné rychlosti a shift.
- `set2/`: 27 nahrávek, těžší podmínky (slabší signály, kombinace úniku a QRM).

Popis jednotlivých nahrávek je v `CTIMNE.md` v každé složce, parametry v `manifest.csv`.
Generátor sad: `tools/gen_testset.py`.

## Výsledky macOS aplikace (2026-12-10)

- **Značky** a **čísla spojení:** kolik jich z referenčního textu dekodér přečetl bez jediné chyby.
- **CER:** chybovost znaků, tedy editační vzdálenost od reference dělená její délkou (průměr přes nahrávky).
  Nižší je lepší.
- Mark, space, rychlost a polarita jsou nastavené podle `manifest.csv`, AFC zapnuté, squelch SQ vypnutý.
- C (DeepRTTY) umí jen 45,45 Bd / 170 Hz, ostatní nahrávky proto u něj chybí.

### Závěr

**macOS verze dekóduje stejně dobře jako původní windowsová.** U všech hodnot, které autor zveřejnil, vychází
počet správně přečtených značek a čísel spojení shodně: u dekodérů A a B nahrávku po nahrávce, u dekodéru C
a kombinace „A nebo B“ v součtu. Přenos na Apple Silicon tedy kvalitu dekódování nezhoršil.

- **Nejlepší je C (DeepRTTY):** 99 % značek v sadě 1 a 66 % na slabých signálech v sadě 2.
- **A a B** čtou v sadě 1 87 % a 79 % značek (stejných nahrávek jako C), v sadě 2 jen 24 % a 24 %.
- Pro běžný provoz proto stojí za to brát text pro logger z C (výchozí nastavení). A a B jsou rychlejší
  (C má asi 1,5 s zpoždění) a jako jediné umí 50 a 75 Bd a shift 850 Hz.

**Meze srovnání:** autorova čísla pro A a B jsou z verze 0.4.0 a pro C z popisu novější verze; windowsový
program jsem vedle toho nespouštěl. Nahrávky jsou syntetické, na skutečném pásmu se aplikace zatím
nezkoušela. S MMTTY, GRITTY a 2Tone srovnání není, protože jejich výsledky k dispozici nejsou.

### Souhrn

**Sada 1, všech 22 nahrávek**

| Dekodér | Značky | Čísla spojení | Chybovost znaků (CER) |
|---|---|---|---|
| A: ML | 195 / 220 (89 %) | 80 / 88 (91 %) | 12,5 % |
| B: ATC + Bayes | 178 / 220 (81 %) | 81 / 88 (92 %) | 17,0 % |

**Sada 1, 19 nahrávek 45,45 Bd / 170 Hz (srovnání všech tří)**

| Dekodér | Značky | Čísla spojení | Chybovost znaků (CER) |
|---|---|---|---|
| A: ML | 166 / 190 (87 %) | 68 / 76 (89 %) | 12,9 % |
| B: ATC + Bayes | 151 / 190 (79 %) | 69 / 76 (91 %) | 17,6 % |
| C: DeepRTTY | 189 / 190 (99 %) | 76 / 76 (100 %) | 0,7 % |

**Sada 2, všech 27 nahrávek (slabé signály, −6 až −10 dB)**

| Dekodér | Značky | Čísla spojení | Chybovost znaků (CER) |
|---|---|---|---|
| A: ML | 64 / 270 (24 %) | 33 / 108 (31 %) | 49,0 % |
| B: ATC + Bayes | 64 / 270 (24 %) | 35 / 108 (32 %) | 46,0 % |
| C: DeepRTTY | 179 / 270 (66 %) | 75 / 108 (69 %) | 14,4 % |

## Srovnání s výsledky původní aplikace

Jan OK2ZAW zveřejnil výsledky svých dekodérů na stejných sadách v `set1/rttyx-score.txt`,
`set2/rttyx-score.txt` a v historii verzí IonoTTY (tehdy RTTYX). **Výsledky pro MMTTY, GRITTY ani 2Tone
v projektu nejsou**, `CTIMNE.md` jen popisuje, jak je na těchto sadách změřit.

### Dekodéry A a B

Hodnoty autora: verze 0.4.0 (sloupce `rttyx04a` a `rttyx04b`).

| Sada | Dekodér | Značky autor | Značky macOS | Čísla autor | Čísla macOS | CER autor | CER macOS | Nahrávek se stejným počtem značek |
|---|---|---|---|---|---|---|---|---|
| 1 | A | 195/220 | 195/220 | 80/88 | 80/88 | 13,0 % | 12,5 % | 22 z 22 |
| 1 | B | 178/220 | 178/220 | 81/88 | 81/88 | 17,5 % | 17,0 % | 22 z 22 |
| 2 | A | 64/270 | 64/270 | 33/108 | 33/108 | 49,8 % | 49,0 % | 27 z 27 |
| 2 | B | 64/270 | 64/270 | 35/108 | 35/108 | 45,5 % | 46,0 % | 27 z 27 |

Značky i čísla spojení vycházejí v součtu stejně. Malý rozdíl je jen v chybovosti znaků; od verze 0.4.0
se původní program dál vyvíjel (verze 0.10.0 je základem macOS aplikace).

### Dekodér C a kombinace dekodérů

| Ukazatel (značky) | Autor | macOS |
|---|---|---|
| C, sada 2 | 179/270 | 179/270 |
| A nebo B, sada 1 | 204/220 | 204/220 |
| A nebo B, sada 2 | 80/270 | 80/270 |
| A, B nebo C, sada 2 | neuvedeno | 180/270 |

„A nebo B“ znamená, že značku přečetl správně aspoň jeden z dekodérů.

### Jak se dekodéry vyvíjely (značky, podle autora)

| Verze | 0.1 | 0.2 | 0.3 | 0.4 A | 0.4 B | C (od 0.6) |
|---|---|---|---|---|---|---|
| Sada 1 | 158/220 | 166/220 | 195/220 | 195/220 | 178/220 | neuvedeno |
| Sada 2 | 31/270 | 58/270 | 64/270 | 64/270 | 64/270 | 179/270 |

## Značky s návrhy ze seznamu

Dekodéry A a B ukazují za slovem modrý návrh `(CALL)` ze seznamu značek. Tady se počítá i značka,
která je správně jen v návrhu. Seznam je `TEST.SCP` dané sady, který hledané značky obsahuje,
takže je to horní odhad proti skutečnému MASTER.SCP.

| Sada | A bez návrhů | A s návrhy | B bez návrhů | B s návrhy |
|---|---|---|---|---|
| 1 | 195 / 220 (89 %) | 196 / 220 (89 %) | 178 / 220 (81 %) | 179 / 220 (81 %) |
| 2 | 64 / 270 (24 %) | 74 / 270 (27 %) | 64 / 270 (24 %) | 70 / 270 (26 %) |

## Sada 1 po nahrávkách

V buňce: **značky · čísla · CER**.

| Nahrávka | Podmínky | A | B | C |
|---|---|---|---|---|
| 01 | +30 dB | 10/10 · 4/4 · 11 % | 9/10 · 4/4 · 19 % | 10/10 · 4/4 · 0 % |
| 02 | +10 dB | 10/10 · 4/4 · 7 % | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 03 | +6 dB | 10/10 · 4/4 · 8 % | 10/10 · 4/4 · 13 % | 10/10 · 4/4 · 0 % |
| 04 | +3 dB | 10/10 · 4/4 · 13 % | 8/10 · 4/4 · 19 % | 10/10 · 4/4 · 0 % |
| 05 | +0 dB | 9/10 · 4/4 · 16 % | 8/10 · 4/4 · 15 % | 10/10 · 4/4 · 0 % |
| 06 | -3 dB | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 07 | -6 dB | 8/10 · 4/4 · 16 % | 9/10 · 4/4 · 13 % | 10/10 · 4/4 · 0 % |
| 08 | +10 dB, únik 0.5 ms / 0.1 Hz | 9/10 · 4/4 · 8 % | 7/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 09 | +10 dB, únik 1.0 ms / 0.5 Hz | 10/10 · 2/4 · 12 % | 7/10 · 2/4 · 26 % | 10/10 · 4/4 · 0 % |
| 10 | +10 dB, únik 2.0 ms / 1.0 Hz | 7/10 · 3/4 · 10 % | 7/10 · 2/4 · 16 % | 10/10 · 4/4 · 0 % |
| 11 | +3 dB, únik 2.0 ms / 1.0 Hz | 4/10 · 3/4 · 15 % | 3/10 · 3/4 · 25 % | 10/10 · 4/4 · 0 % |
| 12 | +10 dB, únik 0.5 ms / 10.0 Hz | 3/10 · 0/4 · 41 % | 8/10 · 4/4 · 21 % | 9/10 · 4/4 · 1 % |
| 13 | +6 dB, únik 0.0 ms / 0.2 Hz | 8/10 · 4/4 · 11 % | 9/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |
| 14 | +10 dB, QRM RTTY +250 Hz +10 dB | 9/10 · 4/4 · 18 % | 6/10 · 4/4 · 31 % | 10/10 · 4/4 · 0 % |
| 15 | +10 dB, QRM RTTY +120 Hz +0 dB | 10/10 · 4/4 · 4 % | 7/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 16 | +10 dB, QRM CW +60 Hz +0 dB | 9/10 · 4/4 · 10 % | 7/10 · 2/4 · 17 % | 10/10 · 4/4 · 13 % |
| 17 | +6 dB, drift 60 Hz | 10/10 · 4/4 · 10 % | 10/10 · 4/4 · 17 % | 10/10 · 4/4 · 0 % |
| 18 | +6 dB, rozladění +40 Hz | 10/10 · 4/4 · 11 % | 8/10 · 4/4 · 16 % | 10/10 · 4/4 · 0 % |
| 19 | +6 dB, 50 Bd | 10/10 · 4/4 · 9 % | 9/10 · 4/4 · 14 % | — |
| 20 | +6 dB, 75 Bd | 9/10 · 4/4 · 12 % | 9/10 · 4/4 · 15 % | — |
| 21 | +6 dB, shift 850 Hz | 10/10 · 4/4 · 8 % | 9/10 · 4/4 · 12 % | — |
| 22 | +6 dB, obrácená polarita | 10/10 · 4/4 · 10 % | 8/10 · 4/4 · 14 % | 10/10 · 4/4 · 0 % |

## Sada 2 po nahrávkách

V buňce: **značky · čísla · CER**.

| Nahrávka | Podmínky | A | B | C |
|---|---|---|---|---|
| 01 | -6 dB, únik 0.5 ms / 0.1 Hz | 7/10 · 3/4 · 19 % | 9/10 · 4/4 · 12 % | 10/10 · 4/4 · 0 % |
| 02 | -6 dB, únik 1.0 ms / 0.5 Hz | 5/10 · 2/4 · 31 % | 3/10 · 2/4 · 38 % | 8/10 · 3/4 · 7 % |
| 03 | -6 dB, únik 2.0 ms / 1.0 Hz | 3/10 · 1/4 · 38 % | 2/10 · 1/4 · 47 % | 9/10 · 3/4 · 7 % |
| 04 | -6 dB, únik 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 64 % | 0/10 · 0/4 · 67 % | 3/10 · 2/4 · 18 % |
| 05 | -6 dB, únik 0.0 ms / 0.2 Hz | 5/10 · 2/4 · 40 % | 3/10 · 2/4 · 34 % | 10/10 · 2/4 · 8 % |
| 06 | -6 dB, QRM RTTY +250 Hz +10 dB | 2/10 · 3/4 · 42 % | 5/10 · 2/4 · 40 % | 10/10 · 4/4 · 0 % |
| 07 | -6 dB, QRM RTTY +120 Hz +0 dB | 7/10 · 4/4 · 20 % | 7/10 · 3/4 · 22 % | 10/10 · 4/4 · 0 % |
| 08 | -6 dB, QRM CW +60 Hz +0 dB | 3/10 · 3/4 · 45 % | 2/10 · 2/4 · 36 % | 8/10 · 4/4 · 21 % |
| 09 | -6 dB, únik 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 45 % | 3/10 · 3/4 · 35 % | 8/10 · 4/4 · 10 % |
| 10 | -8 dB, únik 0.5 ms / 0.1 Hz | 5/10 · 0/4 · 37 % | 4/10 · 0/4 · 31 % | 9/10 · 1/4 · 9 % |
| 11 | -8 dB, únik 1.0 ms / 0.5 Hz | 2/10 · 1/4 · 40 % | 2/10 · 3/4 · 41 % | 5/10 · 4/4 · 14 % |
| 12 | -8 dB, únik 2.0 ms / 1.0 Hz | 1/10 · 1/4 · 43 % | 1/10 · 1/4 · 50 % | 7/10 · 2/4 · 8 % |
| 13 | -8 dB, únik 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 73 % | 1/10 · 0/4 · 54 % | 5/10 · 0/4 · 19 % |
| 14 | -8 dB, únik 0.0 ms / 0.2 Hz | 2/10 · 2/4 · 56 % | 2/10 · 2/4 · 53 % | 5/10 · 4/4 · 27 % |
| 15 | -8 dB, QRM RTTY +250 Hz +10 dB | 2/10 · 0/4 · 50 % | 1/10 · 2/4 · 28 % | 10/10 · 4/4 · 0 % |
| 16 | -8 dB, QRM RTTY +120 Hz +0 dB | 4/10 · 3/4 · 33 % | 3/10 · 3/4 · 29 % | 10/10 · 4/4 · 0 % |
| 17 | -8 dB, QRM CW +60 Hz +0 dB | 4/10 · 1/4 · 38 % | 4/10 · 1/4 · 29 % | 6/10 · 4/4 · 21 % |
| 18 | -8 dB, únik 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 59 % | 1/10 · 0/4 · 55 % | 5/10 · 3/4 · 24 % |
| 19 | -10 dB, únik 0.5 ms / 0.1 Hz | 2/10 · 3/4 · 48 % | 2/10 · 3/4 · 40 % | 9/10 · 4/4 · 7 % |
| 20 | -10 dB, únik 1.0 ms / 0.5 Hz | 2/10 · 0/4 · 59 % | 0/10 · 0/4 · 69 % | 2/10 · 0/4 · 38 % |
| 21 | -10 dB, únik 2.0 ms / 1.0 Hz | 2/10 · 0/4 · 56 % | 2/10 · 0/4 · 60 % | 4/10 · 1/4 · 25 % |
| 22 | -10 dB, únik 0.5 ms / 10.0 Hz | 0/10 · 0/4 · 84 % | 0/10 · 0/4 · 76 % | 0/10 · 1/4 · 34 % |
| 23 | -10 dB, únik 0.0 ms / 0.2 Hz | 1/10 · 0/4 · 73 % | 2/10 · 0/4 · 64 % | 4/10 · 2/4 · 29 % |
| 24 | -10 dB, QRM RTTY +250 Hz +10 dB | 0/10 · 0/4 · 64 % | 1/10 · 0/4 · 48 % | 9/10 · 4/4 · 1 % |
| 25 | -10 dB, QRM RTTY +120 Hz +0 dB | 2/10 · 1/4 · 43 % | 2/10 · 0/4 · 57 % | 7/10 · 3/4 · 4 % |
| 26 | -10 dB, QRM CW +60 Hz +0 dB | 0/10 · 0/4 · 64 % | 2/10 · 0/4 · 54 % | 5/10 · 3/4 · 24 % |
| 27 | -10 dB, únik 1.0 ms / 0.5 Hz, QRM RTTY +250 Hz +6 dB | 1/10 · 1/4 · 62 % | 0/10 · 1/4 · 71 % | 1/10 · 1/4 · 33 % |

## Jak měření zopakovat

```sh
IONOTTY_BENCH=/tmp/bench swift test -c release --filter benchmarkTestSets
python3 tools/bench.py /tmp/bench     # přepíše tento soubor
```
