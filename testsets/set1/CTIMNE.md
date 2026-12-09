# Testovací sada RTTY 1 (22 nahrávek)

Slouží k porovnání dekodérů (RTTYX, MMTTY, GRITTY, 2Tone…) na stejném zvuku.
Každá nahrávka obsahuje 6 relací ve stylu závodu s náhodnými značkami
a pořadovými čísly, takže je dekodér nemůže uhodnout. Mezi relacemi jsou
2 s šumu, aby se každá relace musela zachytit znovu. Před každou relací
je 0,4 s marku a relace začíná i končí CR LF, jako běžné makro.

- `NN_název.wav`: 16 bit, mono, 11 025 Hz (přehrávač ji převzorkuje sám)
- `NN_název.txt`: referenční text, jedna relace na řádek
- výstupy starších verzí dekodéru tu nejsou, vytvoříte je `tools/decode_wav`
- `manifest.csv`: parametry každé nahrávky
- `tools/score.py`: vyhodnocení, `tools/gen_testset.py`: generátor (`--fs 48000` udělá 48 kHz, `--seed` jinou sadu)

**Ladění:** mark 2125 Hz, space 2295 Hz, 45,45 Bd, normální polarita.
Výjimky: 19 (50 Bd), 20 (75 Bd), 21 (mark 1275, space 2125, shift 850).
Nahrávka 22 vysílá obráceně při normálním nastavení přijímače, takže
testuje automatickou polaritu. Dekodér bez ní musí mít zapnuté Rev.
**SNR** je výkon signálu k šumu v pásmu 3 kHz (v pásmu 250 Hz je šum
o 10,8 dB nižší).

| č. | co testuje |
|----|------------|
| 01 | čistý signál, 30 dB |
| 02–07 | bílý šum: +10, +6, +3, 0, −3, −6 dB |
| 08–11 | únik CCIR (dvě cesty, Watterson): good 0,5 ms/0,1 Hz, moderate 1 ms/0,5 Hz, poor 2 ms/1 Hz při +10 a +3 dB |
| 12 | flutter, 0,5 ms/10 Hz (polární trasy) |
| 13 | pomalý Rayleighův QSB, 0,2 Hz |
| 14 | QRM: jiná RTTY stanice o 250 Hz výš a o 10 dB silnější |
| 15 | QRM: jiná RTTY stanice o 120 Hz výš, stejně silná |
| 16 | QRM: CW stanice 60 Hz od středu páru |
| 17 | drift 60 Hz během nahrávky |
| 18 | rozladění o +40 Hz (zkouška AFC) |
| 19–21 | 50 Bd, 75 Bd, shift 850 Hz |
| 22 | obrácená polarita |

## Jak porovnávat

1. Zvuk do dekodéru pusťte přes virtuální kabel (např. VB-Audio Cable):
   přehrávač hraje do „CABLE Input“ a dekodér poslouchá „CABLE Output“.
   Úroveň nastavte tak, aby nebyla přebuzená.
2. Pro každou nahrávku vymažte okno dekodéru, přehrajte celý soubor
   a text uložte jako `NN_název.<dekodér>.txt`, např.
   `05_awgn_0dB.gritty.txt` nebo `05_awgn_0dB.2tone.txt`.
3. Spusťte `python tools/score.py testsets/set1` a dostanete tabulku. U každého dekodéru je
   **CER** (podíl chybných znaků), **calls** (kolik značek přišlo přesně)
   a **nrs** (kolik pořadových čísel přišlo přesně).

U závodního provozu jsou nejdůležitější sloupce calls a nrs.
