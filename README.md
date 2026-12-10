# IonoTTY pro macOS

Nativní macOS aplikace pro příjem a vysílání RTTY. Poslouchá zvukovou kartu rádia, dekóduje signál **třemi
dekodéry najednou** a vysílá AFSK. Hodí se do závodů i na běžný provoz.

*A native macOS (SwiftUI) port of [ok2zaw/IonoTTY](https://github.com/ok2zaw/IonoTTY), an RTTY receiver and
transmitter with three decoders, one of them a neural network. The user interface is in Czech.*

**Stažení:** [Releases](https://github.com/ok1xoe/IonoTTY4macOS/releases) (macOS 14 nebo novější). Zatím tam
žádné podepsané vydání není; aplikaci si můžete [sestavit](#sestavení).

<img src="screenshots/compact.png" alt="Kompaktní okno: spektrum s vodopádem, XY scope a tři dekodéry pod sebou" width="470">

## Z čeho vychází

- **[IonoTTY](https://github.com/ok2zaw/IonoTTY)** (Jan OK2ZAW): program pro Windows s rozhraním MMTTY. Odtud
  pochází jádro v jazyce C, řetězec zpracování signálu i podoba okna.
- **[IonoSpotter](https://github.com/ok1hra/ionospotter)** (Dan OK1HRA): dekodéry.
- **DeepRTTY** (e04): neuronová síť dekodéru C.

Jádro (`core/`, `third_party/drtty/`) je převzaté, okna, zvuk, PTT a vysílání do zvukové karty jsou nově napsané
pro macOS. Verze pro Windows v tomto repozitáři není, najdete ji v původním projektu.

## Snímky

**Rozdělená okna** (⌘D): dekodéry a vedle nich spektrum s vodopádem a XY scope.

![Okno s dekodéry a vedle něj samostatné okno se spektrem a XY scope](screenshots/detached.png)

**Široké okno** s ovládací a vysílací lištou, dekodéry vedle sebe:

![Široké okno s lištami](screenshots/wide.png)

**Nastavení** zpráv na klávesách F1–F8:

<img src="screenshots/settings.png" alt="Nastavení zpráv F1 až F8" width="460">

## Co umí

| | |
|---|---|
| **Příjem** | tři dekodéry najednou: **A** (ML, silný v šumu a QRM), **B** (ATC + Bayes, silný při flutteru), **C** (DeepRTTY, nejlepší na slabých signálech, jen 45,45 Bd / 170 Hz) |
| **Text** | barva znaků podle jistoty dekodéru, modrý návrh značky `(CALL)`, dvojklik vybere značku |
| **Ladění** | spektrum s vodopádem, XY scope, klik do spektra, AFC, Rev, UOS, squelch, 45,45–100 Bd, shift 170–850 Hz |
| **Vysílání** | AFSK do zvukové karty, psaní z klávesnice, zprávy F1–F8, pojistka 180 s |
| **PTT** | CAT (`rigctld`), RTS/DTR na sériovém portu, VOX |
| **Značky** | MASTER.SCP, cty.dat, uživatelé LoTW, call history N1MM |
| **Logger** | dekódovaný text přes UDP ([protokol](apple/PROTOCOL-UDP.md)) |

## Jak dobře dekóduje

Značky přečtené bez chyby na testovacích nahrávkách:

| Sada | A | B | C |
|---|---|---|---|
| 1 (19 nahrávek 45,45 Bd / 170 Hz) | 87 % | 79 % | **99 %** |
| 2 (slabé signály, −6 až −10 dB) | 24 % | 24 % | **66 %** |

Počty vycházejí shodně s výsledky, které autor zveřejnil pro windowsovou verzi. Závěr, srovnání a tabulky po
nahrávkách jsou ve [WAV-test/README.md](WAV-test/README.md).

## Co zatím chybí

TCI, FSK přes EasyFSK/TinyFSK, ikona, okno v MacContestLogger a aplikace pro iPad. Aplikace zatím **nebyla
vyzkoušená v provozu na rádiu**, jen na nahrávkách a virtuálním zvukovém zařízení.

## První nastavení (⌘,)

1. **Zvuk a PTT:** vstup i výstup nastavte na zvukovou kartu rádia (např. „USB AUDIO CODEC“).
2. **PTT:** `CAT (rigctld)`, sériová linka RTS/DTR, nebo VOX. Pro CAT musí běžet `rigctld` (výchozí port 4532).
3. **Zprávy:** vyplňte svou značku (`{MYCALL}`).
4. Hlavní okno: tlačítkem **Stáhnout** si vezměte MASTER.SCP a cty.dat.

Úroveň vysílání nastavte tak, aby rádio neukazovalo ALC.

## Ovládání

- F1–F8 zprávy (na klávesnici MacBooku s `fn`), ⌘T TX/RX, Esc okamžité přerušení.
- ⌘1 ovládací lišta, ⌘2 vysílací lišta, ⌘3 spektrum.
- ⌘D (nebo tlačítko v rohu spektra) odepne spektrum s XY scope do samostatného okna.
- Kliknutí do spektra naladí pár mark/space, dvojklik na značku ji vloží do pole CALL a pošle loggeru.
- Logger dostává text přes UDP `127.0.0.1:52060`.

Pojistka: vysílání se samo ukončí po 180 s. Když aplikace spadne při PTT přes `rigctld`, zůstane rádio
zaklíčované, dokud `rigctld` nedostane `T 0`.

## Sestavení

Potřebuje Xcode 16 nebo novější.

```sh
apple/bundle.sh                     # build/IonoTTY.app
apple/bundle.sh --universal --dmg   # build/IonoTTY-<verze>-macos.dmg
swift test                          # testy aplikace
cmake -S . -B build/c && cmake --build build/c && ctest --test-dir build/c   # testy C jádra
```

S ad-hoc podpisem se macOS po každém novém sestavení znovu zeptá na mikrofon;
`SIGN_IDENTITY="Apple Development: …" apple/bundle.sh` tomu zabrání. Bez rádia:
`build/IonoTTY.app/Contents/MacOS/IonoTTY --wav WAV-test/set1/05_awgn_0dB.wav`, nebo ⌘O v aplikaci.

Vydání ke stažení: tag `mac-vX.Y.Z` spustí `.github/workflows/macos-release.yml`, který DMG podepíše
(Developer ID), notarizuje a vystaví jako GitHub Release. Potřebuje v repozitáři tajné proměnné
`MACOS_CERT_P12_BASE64`, `MACOS_CERT_PASSWORD`, `APPLE_TEAM_ID`, `NOTARY_KEY_P8_BASE64`, `NOTARY_KEY_ID`
a `NOTARY_ISSUER_ID`.

## Struktura

- `core/`: dekodéry, spektrum, databáze značek, vysílač (C, bez závislostí)
- `third_party/drtty/`: DeepRTTY z IonoSpotteru
- `apple/Sources/IonoTTYKit`: engine, zvuk, PTT, UDP; sestaví se i pro iOS
- `apple/Sources/IonoTTYApp`: okna aplikace
- `tests/`, `tools/`, `WAV-test/`: testy, pomocné nástroje a zkušební nahrávky
- `screenshots/`: snímky do tohoto README

Komentáře v kódu, které odkazují na `win/…`, míří do
[původního repozitáře](https://github.com/ok2zaw/IonoTTY).

## Licence

GPL-3.0-or-later (`LICENSE`). IonoTTY: Jan OK2ZAW. Dekodéry pocházejí z projektu
[IonoSpotter](https://github.com/ok1hra/ionospotter) (Dan OK1HRA, GPL-3.0). Váhy sítě `deeprtty.bin` vytvořil e04
(licence MIT, `third_party/drtty/deeprtty.NOTICE`).
