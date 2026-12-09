# Testovací sada RTTY 2: slabé signály s únikem a rušením (27 nahrávek)

Je to stejný formát jako sada 1: 6 závodních relací, náhodné značky a čísla,
16 bit mono 11 025 Hz, referenční `NN_název.txt`, `manifest.csv`,
`score.py`. Ladění je všude stejné: **mark 2125, space 2295, 45,45 Bd,
normální polarita.**

Devět situací, každá při SNR **−6, −8 a −10 dB** (v pásmu 3 kHz):

| č. (−6 / −8 / −10 dB) | co testuje |
|----|------------|
| 01 / 10 / 19 | únik CCIR good, 0,5 ms / 0,1 Hz |
| 02 / 11 / 20 | únik CCIR moderate, 1 ms / 0,5 Hz |
| 03 / 12 / 21 | únik CCIR poor, 2 ms / 1 Hz |
| 04 / 13 / 22 | flutter, 0,5 ms / 10 Hz |
| 05 / 14 / 23 | pomalý Rayleighův QSB, 0,2 Hz |
| 06 / 15 / 24 | QRM: RTTY stanice o 250 Hz výš a o 10 dB silnější |
| 07 / 16 / 25 | QRM: RTTY stanice o 120 Hz výš, stejně silná |
| 08 / 17 / 26 | QRM: CW stanice 60 Hz od středu páru |
| 09 / 18 / 27 | únik CCIR moderate a k tomu RTTY QRM o 250 Hz výš, o 6 dB silnější |

Postup porovnání je stejný jako u sady 1: text z každého dekodéru ulož
jako `NN_název.<dekodér>.txt` a spusť `python tools/score.py testsets/set2`.
Výsledky starších verzí tu nejsou, vytvoříte je `tools/decode_wav`.

Pro představu: −10 dB v pásmu 3 kHz odpovídá asi +0,8 dB v pásmu 250 Hz,
kde RTTY skutečně leží. Při úniku je to už na hranici možností i těch
nejlepších dekodérů.

Sadu vytvoří znovu `python gen_testset.py výstup --set 2`
(stejný seed dá stejné soubory).
