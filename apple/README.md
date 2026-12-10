# IonoTTY pro macOS

Nativní aplikace (SwiftUI) nad stejným C jádrem (`core/`, `third_party/drtty`), jaké má verze pro Windows.

## Sestavení a spuštění

```sh
apple/bundle.sh          # vytvoří build/IonoTTY.app
open build/IonoTTY.app
swift test               # testy
apple/bundle.sh --universal --dmg   # build/IonoTTY-<verze>-macos.dmg
```

Vydání ke stažení: tag `mac-vX.Y.Z` spustí `.github/workflows/macos-release.yml`, který DMG podepíše (Developer ID),
notarizuje a vystaví jako GitHub Release. Potřebuje v repozitáři stejných šest tajných proměnných jako
MacContestLogger.

Potřebuje Xcode 16 nebo novější, macOS 14 nebo novější. S ad-hoc podpisem se macOS po každém novém sestavení znovu
zeptá na mikrofon; `SIGN_IDENTITY="Apple Development: …" apple/bundle.sh` tomu zabrání.

Bez rádia: `build/IonoTTY.app/Contents/MacOS/IonoTTY --wav WAV-test/set1/05_awgn_0dB.wav`, nebo ⌘O v aplikaci.

## První nastavení (⌘,)

1. **Zvuk a PTT:** vstup i výstup nastavte na zvukovou kartu rádia (např. „USB AUDIO CODEC“).
2. **PTT:** `CAT (rigctld)`, sériová linka RTS/DTR, nebo VOX. Pro CAT musí běžet `rigctld` (výchozí port 4532).
3. **Zprávy:** vyplňte svou značku (`{MYCALL}`).
4. Hlavní okno: tlačítkem **Stáhnout** si vezměte MASTER.SCP a cty.dat.

Úroveň vysílání nastavte tak, aby rádio neukazovalo ALC.

## Ovládání

- F1–F8 zprávy (na klávesnici MacBooku s `fn`), ⌘T TX/RX, Esc okamžité přerušení.
- ⌘D (nebo tlačítko v rohu spektra) odepne spektrum s XY scope do samostatného okna.
- Kliknutí do spektra naladí pár mark/space, dvojklik na značku ji vloží do pole CALL a pošle loggeru.
- Logger dostává text přes UDP `127.0.0.1:52060` protokolem z [DXlog/docs/PROTOCOL.md](../DXlog/docs/PROTOCOL.md).

Pojistka: vysílání se samo ukončí po 180 s. Když aplikace spadne při PTT přes `rigctld`, zůstane rádio
zaklíčované, dokud `rigctld` nedostane `T 0`.

## Zatím chybí

TCI, FSK přes EasyFSK/TinyFSK, ikona, okno v MCL, aplikace pro iPad.

## Struktura

- `Sources/IonoTTYKit`: dekódovací engine, vysílač, zvuk, PTT, databáze, UDP; sestaví se i pro iOS
- `Sources/IonoTTYApp`: okna aplikace
- `CShim`: hlavička modulu pro C jádro a náhrada AVX2 enkodéru
- `../Package.swift`: SwiftPM balík
