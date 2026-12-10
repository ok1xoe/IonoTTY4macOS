# IonoTTY pro macOS

Nativní aplikace pro příjem a vysílání RTTY (SwiftUI). Vychází z programu
[IonoTTY pro Windows](https://github.com/ok2zaw/IonoTTY), který napsal Jan OK2ZAW, a používá stejné dekodéry:
A (ML), B (ATC + Bayes) a C (neuronová síť DeepRTTY).

*A native macOS port of [ok2zaw/IonoTTY](https://github.com/ok2zaw/IonoTTY), an RTTY receiver and transmitter.*

**Stažení:** [Releases](https://github.com/ok1xoe/IonoTTY4macOS/releases) (macOS 14 nebo novější).

## Co umí

- příjem třemi dekodéry najednou, barva znaků podle jistoty,
- spektrum s vodopádem a XY scope, i v samostatném okně,
- vysílání AFSK do zvukové karty, zprávy na F1–F8,
- PTT přes CAT (`rigctld`), RTS/DTR nebo VOX,
- návrhy volacích značek (MASTER.SCP, cty.dat, LoTW, call history N1MM),
- dekódovaný text pro logger přes UDP ([protokol](apple/PROTOCOL-UDP.md)).

Zatím chybí TCI, FSK přes EasyFSK/TinyFSK, ikona, okno v MacContestLogger a aplikace pro iPad.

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

Komentáře v kódu, které odkazují na `win/…`, míří do
[původního repozitáře](https://github.com/ok2zaw/IonoTTY).

## Licence

GPL-3.0-or-later (`LICENSE`). IonoTTY: Jan OK2ZAW. Dekodéry pocházejí z projektu
[IonoSpotter](https://github.com/ok1hra/ionospotter) (Dan OK1HRA, GPL-3.0). Váhy sítě `deeprtty.bin` vytvořil e04
(licence MIT, `third_party/drtty/deeprtty.NOTICE`).
