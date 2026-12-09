# IonoTTY by OK2ZAW (0.8.5): RTTY pro Windows s rozhraním MMTTY

IonoTTY bere zvuk ze zvukové karty nebo přes TCI, dekóduje RTTY a předává
text loggeru stejně jako **MMTTY v remote režimu**. Logger (N1MM Logger+,
DXLog a další programy, které umí MMTTY) ho proto může spustit místo
`MMTTY.EXE` (pro DXLog je nutné `ionotty.exe` přejmenovat na `mmtty.exe`), ovládat jeho parametry, přijímat dekódovaný text a **vysílat**:
FSK přes krabičku EasyFSK/TinyFSK, nebo AFSK přes TCI.

**Uživatelský návod:** [NAVOD.md](NAVOD.md) / [PDF](docs/IonoTTY-navod.pdf) (funkce, zapojení s N1MM,
DXLogem, TCI a EasyFSK, příklady komunikace, obrázky).

Dekodér je převzatý z projektu **IonoSpotter** (ok1hra/ionospotter,
`src/engine/decode_rtty.c`, GPL-3.0). Algoritmus i jeho konstanty zůstaly
stejné. Úpravy jsou tyto: odstranění závislostí GLib a FFTW, nastavitelná
rychlost, shift a šířka zachycení, a předávání CR/LF loggeru.

## Okno (od 0.7.0)

Hlavní okno je ve výchozím stavu kompaktní: menu, spektrum s XY a okna
dekodérů v pořadí **C, A, B**. Stav (COPY, SNR…) je v titulku okna.

- **Decode:** zapnutí a vypnutí dekodérů C (DeepRTTY), A a B; volba
  C: low CPU. Vypnutý dekodér zmizí i se svým oknem.
- **View:** vodopád, šířka spektra, Auto AGC, **Spectrum** (skrýt spektrum),
  **TX bar** (řádek vysílání: text, Send, Stop, stav) a **Controls bar**
  (řádek AFC, Rev, UOS, SQ, WF, SCP, -> logger, Get SCP, Logger, úroveň
  a stav). Bez Controls bar jsou tyto prvky v okně Settings.
- **Settings → Audio, TCI, TX…:** zvukovka, kanál, RX/TX, COM, TCI, AFSK,
  mark / shift / rychlost a HAM, a (když není Controls bar) AFC…Logger.
- Okno jde zmenšit až na 300 × 200 bodů. Když je úzké, okna dekodérů jsou
  pod sebou a spektrum se zmenší.
- Pro nové nastavení jde do loggeru okno C (*Logger: C*).

## Vysílání (od 0.5.0)

V menu **Settings → Audio, TCI, TX…** (od 0.5.2) se volí zvuková karta
a kanál, příjem (zvuková karta / TCI), vysílání (vypnuto / TCI / EasyFSK),
COM port krabičky, adresa TCI serveru (`localhost:40001`) a náběh a doběh
AFSK v ms. V prvním řádku hlavního okna je pole s textem a tlačítka
**Send** a **Stop** pro zkoušku bez loggeru. Vpravo je stav vysílání a spojení. Odvysílaný text se v okně A ukáže hnědě.

Logger vysílá stejně jako s MMTTY. `RXM_PTT` 2 zapne TX a `RXM_CHAR` předává
text. `RXM_PTT` 1 vrátí příjem po dovysílání textu, `RXM_PTT` 0 příjem hned
a text zahodí. IonoTTY hlásí `TXM_PTTEVENT` 1/0 až ve chvíli, kdy se TX
opravdu zapne nebo skončí. Zbývající text je v `txBuffCount` ve sdílené
paměti. Během vysílání se dekódování pozastaví.

- **EasyFSK/TinyFSK** (firmware ok2zaw/EasyFSK-TinyFSK): IonoTTY posílá na
  COM port `[` + text + `]` a při přerušení `\`. Krabička sama dělá Baudot,
  časování, FSK, PTT a PA sekvencer. Ozvěna znaků z krabičky ukazuje, co už
  odešlo, a řádek `cmd:` konec vysílání. Rychlost z loggeru se krabičce pošle
  (`~4`/`~5`/`~7`) jen když se změní, protože ji ukládá do EEPROM.
  Port nesmí používat logger pro CAT ani PTT.
- **TCI** (ExpertSDR2/3 a další): jedno síťové spojení. Příjem: IonoTTY si
  řekne o zvuk 12 kS/s (`AUDIO_START:0`) a dekóduje ho místo zvukové karty.
  Vysílání: `TRX:0,true,tci;`, pak na každý rámec `TxChrono` odpoví
  `TxAudioStream` s AFSK (spojitá fáze, mark/space podle nastavení, Rev
  prohodí tóny). Po dovysílání `TRX:0,false;`. Mód rádia (DIGU/DIGL)
  a výkon nastavujete v ExpertSDR. TX a RX přes TCI jdou použít i zvlášť
  (např. příjem ze zvukové karty a vysílání přes TCI).
- **TCI log** (od 0.7.1): v Settings vedle adresy TCI serveru je tlačítko
  „TCI log >>“, které rozbalí výpis: pokusy o spojení a jejich chyby
  (odmítnuto, timeout, špatné jméno), odpověď na WebSocket handshake, příkazy
  od serveru (`<`) a k serveru (`>`) a každých 5 s souhrn zvuku (počet rámců,
  vzorkovací kmitočet, formát, kanály, špička v dBFS). Upozorní i na to, když
  nepřijde `ready;` nebo žádný RX zvuk. Tlačítka Reconnect, Copy (do schránky)
  a Clear.
- Text se vysílá podle pravidel TinyFSK: velká písmena, LTRS/FIGS podle
  potřeby, FIGS se opakuje po mezeře (kompatibilní s MMTTY), 1,5 stop bitu.
  Znaky, které ITA2 nemá, se vynechají.

## Co umí

- **Tři dekodéry současně, každý ve svém okně** (A a B od 0.4.0, C od 0.6.0):
  - **A (ML):** rozhoduje podle SNR každého tónu zvlášť. Je silný v šumu,
    v QRM a při pomalém úniku.
  - **B (ATC + Bayes):** používá ATC podobně jako MMTTY a časování znaku
    průměruje přes všechny pravděpodobné polohy. Je silný ve flutteru
    a při vícecestném šíření.
  - **C (DeepRTTY):** neuronová síť od e04 ([e04/DeepRTTY](https://github.com/e04/DeepRTTY),
    MIT) tak, jak ji v C provozuje IonoSpotter. Zvuk se posune tak, aby střed
    páru byl na 800 Hz při 3200 S/s, a každých 0,5 s jde přes síť okno
    posledních 6 s (od 0.6.1; dřív 12 s po 4 s). Překryvy oken slučuje merger
    z IonoSpotteru. Text přichází asi 1,5 s pozadu, síť bere kolem 8 % jednoho
    jádra s AVX2. **View → Decoder C: low CPU** dává okna 8 s po 2 s: asi
    4 s zpoždění a 2 % CPU. Přesnost je na testovacích nahrávkách ve všech
    variantách stejná. Umí jen 45,45 Bd se shiftem 170 Hz. Rev se
    řeší zrcadlením spektra. Na testovacích nahrávkách čte zdaleka nejlíp:
    set 2 (−6 až −10 dB) 179/270 značek proti 64 u A i B. Vypíná se v menu
    **View → Decoder C** (pak zmizí i jeho okno). Barva znaku je jistota sítě.
    Návrhy z MASTER.SCP C nedělá.

  Loggeru jde text z okna podle volby *Logger*: *A* (výchozí), *B*, *C*,
  nebo **A+C** / **B+C** (od 0.6.1): text z A (B) jde živě a přepis z C
  chodí jako samostatný řádek. Vloží se jen mezi slova živého okna
  (po mezeře nebo konci řádku, nebo když živé okno 1 s mlčí). Řádek z C
  se pošle na konci řádku v RTTY textu, po 1,2 s ticha v C, nebo po
  60 znacích (celá slova).
- Velikost písma každého okna mění tlačítka **A−** a **A+** vedle Clear
  (od 0.6.1, uloží se).

- Vstup ze zvukové karty (WASAPI přes miniaudio) při 11 025 S/s, stejně jako MMTTY.
  Kanál lze zvolit: L+R, levý, nebo pravý (pro SO2R, také přes `RXM_SOUNDSOURCE`).
- Libovolný mark a space (i mark nad space), rychlosti 45,45, 50, 75 a 100 Bd
  a shifty 170, 200, 425 a 850 Hz.
- AFC: zachytí signál ±60 Hz od nastavené frekvence (bez AFC ±20 Hz).
- Automatickou polaritu (normální/Rev) a UOS (unshift on space).
- Vrstvený squelch: na šum, osamocenou nosnou ani CW netiskne nic.
  Navíc funguje SQ a úroveň squelche podle MMTTY.
- Spektrum v okně (klik na signál nastaví střed páru): vyhlazené, s výplní,
  mřížkou po 10 dB nad šumem a s vyznačenými pásmy mark (M) a space (S).
  **View → Waterfall** (nebo zaškrtávátko **WF**) přidá pod spektrum
  **vodopád**. **View → Span** nastaví šířku zobrazení: celé pásmo 0–3000 Hz,
  nebo 250, 350, 400, 500, 600, 700 či 1000 Hz se středem mezi mark a space.
  Při užší šířce (od 0.5.5) běží vlastní „zoom“ FFT jen přes zvolené pásmo:
  signál se posune na střed páru, odfiltruje, decimuje a rozloží jemněji
  (1,3 až 2,7 Hz na bin místo 5,4 Hz). Okno FFT je přitom delší
  (0,4–0,8 s), takže vodopád je jemnější ve frekvenci a o něco línější
  v čase. `arrayFFT` pro logger se počítá dál z celého pásma.
  **View → Auto AGC** (od 0.5.3, výchozí zapnuto) volí měřítko spektra
  podle toho, co je právě vidět: šum je jeden dílek nad spodkem a nejsilnější
  špička se vejde do zbytku, s krokem 1, 2, 3, 5, 10 nebo 20 dB na dílek.
  Když je v pásmu jen šum nebo slabý signál, měřítko se zúží (typicky na
  2 dB/dílek) a slabá stopa vyleze. Silný signál měřítko hned roztáhne,
  zpátky se zužuje pomalu. Aktuální krok je vpravo nahoře ve spektru.
  Bez AGC je to pevně 10 dB/dílek. Vodopád barví od šumu nejméně 12 dB.
  Volby se uloží do ionotty.ini (`waterfall`, `span`, `spectrum_agc`).
  Totéž spektrum jde do sdílené paměti `arrayFFT`, kde si ho logger kreslí sám.
- **XY ladicí okénko** vpravo od spektra (od 0.5.1), jako v MMTTY: X je výstup
  úzkého filtru na mark, Y na space. Naladěný signál kreslí kříž „+“
  s rameny až ke kružnici. Rozladění ramena zkracuje (o 25 Hz zhruba na
  polovinu), protože měřítko se bere ze širokého filtru přes celý pár.
- Volbu `--wav soubor.wav`, která místo zvukovky přehraje nahrávku v reálném čase
  (16bit PCM, mono i stereo, libovolný vzorkovací kmitočet).

## Rozhraní MMTTY

Rozhraní je implementované podle zdrojáků MMTTY 1.70 (`Main.h`, `Main.cpp`,
github.com/n5ac/mmtty) a dokumentace „MMTTY Engine“ (hamsoft.ca):

- Registrovaná zpráva `"MMTTY"`. Příkazy přicházejí jako `wParam` a fungují
  přes `PostMessage` na okno i přes `PostThreadMessage`.
- Přepínače `-r -u -s -t` (remote), `-m` (skryté okno), `-h<hex HWND>`,
  `-C<název sdílené paměti>` a `-T<sekundy>` (timeout handshake).
  Ostatní (`-f -d -p -n -a -Z`) se přijmou a ignorují.
- Handshake: `TXM_THREAD`, `TXM_HANDLE` a `TXM_START` se opakují každých 0,5 s,
  dokud logger nepošle `RXM_HANDLE`. Bez odpovědi se program po 10 s ukončí,
  stejně jako MMTTY.
- Program zpracovává `RXM_HANDLE, REQHANDLE, EXIT, PTT, WINPOS, WIDTH,
  REQPARA, SETBAUD, SETMARK, SETSPACE, SETSWITCH (AFC, SQ, Rev, UOS), SETHAM,
  SHOWSETUP, SETVIEW, SETSQLVL, SHOW, SETFIG, SETRESO, SETLPF, UPDATECOM,
  SUSPEND, NOTCH, SETDEFFREQ, SETLENGTH, ENBSHARED, SOUNDSOURCE`.
  Hodnoty, které tento dekodér nevyužívá (filtry MMTTY, view), si pamatuje
  a vrací je loggeru beze změny.
- Odesílá `TXM_CHAR` (každý znak, včetně CR/LF), `TXM_LEVEL` (každých 100 ms,
  squelch << 16 | úroveň 0..1023), `TXM_BAUD, MARK, SPACE, SWITCH, VIEW,
  RESO, LPF, NOTCH, DEFSHIFT, HEIGHT, FIGEVENT` a `TXM_PTTEVENT`.
- Sdílenou paměť `COMARRAY` (název `MMTTY`, vytváří ji logger) plní takto:
  `arrayFFT` (bin i = i·smpFreq/2048 Hz, škála 0 až ~256 jako v MMTTY),
  `smpFreq`, `smpDemFreq`, `verMMTTY = "Ver1.70"` a `flagOverflow`.
- Když logger skončí bez `RXM_EXIT`, program to pozná a ukončí se taky.

## Nastavení v loggeru

Doporučený postup: dejte `ionotty.exe` do vlastní složky, např.
`C:\IonoTTY\`. Pokud logger vyžaduje přesně jméno `MMTTY.EXE`, soubor
přejmenujte. Nastavení se vždy ukládá do `ionotty.ini` vedle EXE, takže se
nepomíchá s nastavením skutečného MMTTY.

**N1MM Logger+:** v *Config > Configure Ports, Mode Control, Winkey, etc.*
na záložce *Digital Modes* nastavte cestu k MMTTY na `C:\IonoTTY\ionotty.exe`
(nebo `MMTTY.EXE`). Pak otevřete *Window > Digital Interface* a zvolte
*Interface > MMTTY*. Zvukovou kartu vyberete v okně IonoTTY. Pokud je skryté,
otevře se přes nastavení MMTTY v Digital Interface.

**DXLog:** v *Options > RTTY Configuration* vyberte jako dekodér MMTTY
a zadejte cestu k EXE.

> **Důležité:** pokud chcete v DXLogu používat IonoTTY místo MMTTY jako
> hlavní dekodér, musíte `ionotty.exe` přejmenovat na **`mmtty.exe`**
> a v DXLogu zadat cestu k tomuto souboru. Nastavení zůstává
> v `ionotty.ini` vedle EXE, název EXE na něj nemá vliv.

Okno dekodéru otevřete z menu *Windows*. Při SO2R
pusťte dvě kopie z různých složek, jednu s kanálem Left a druhou s Right.

> Přesné názvy položek menu se mezi verzemi loggerů liší. Výše uvedené je
> podle jejich dokumentace a zatím to nebylo vyzkoušeno na živé instalaci.

## Test bez loggeru

Vysílání se dá vyzkoušet tlačítkem **Send**. Emulovaný logger
`testhost.exe` umí poslat text i přerušení:
`TESTHOST_TX="CQ TEST OK2ZAW K" TESTHOST_TX_AT=4 testhost.exe ionotty.exe 20`.
V `tools/` jsou emulátory krabičky (`tinyfsk_emu.py`, na pty pro Wine)
a TCI serveru (`tci_emu.py`, nahraje vysílaný zvuk do WAV).

`testhost.exe` se chová jako logger. Vytvoří sdílenou paměť, spustí
engine, provede handshake, nastaví parametry, sbírá `TXM_*` a spektrum
a nakonec pošle `RXM_EXIT`:

```
testhost.exe ionotty.exe 40 --wav test-6dB.wav
testhost.exe ionotty.exe 40 --broadcast --wav test-6dB.wav   (bez -h, handshake přes HWND_BROADCAST)
```

Na konci vypíše přijatý text a `PASS` nebo `FAIL`.

## DXLog: okno „Ext RTTY decoder“ (UDP, od 0.8.0)

IonoTTY posílá dekódovaný text i do vlastního okna DXLogu (Custom Form DLL
„Ext RTTY decoder“). Jde to nezávisle na rozhraní MMTTY. IonoTTY jen
odesílá UDP, nic neposlouchá a na nic nečeká.

- **Settings → DXLog UDP:** zaškrtávátko „Send text“ (výchozí zapnuto),
  cílová IP (výchozí `127.0.0.1`) a port (výchozí `52060`, rozsah 1025–65535).
  Ukládá se do `ionotty.ini` jako `dxlog_udp`, `dxlog_udp_host` a
  `dxlog_udp_port`. Neplatná hodnota se vrátí na předchozí.
- **Zprávy** (ASCII, jedna na řádek `PŘÍKAZ|data\n`, v datagramu jich může
  být víc, nejvýš 1400 B):
  - `HELLO|IonoTTY 0.8.0` při startu a při zapnutí,
  - `TXT|…` průběžný text, nový řádek uvnitř jako dva znaky `\n`,
  - `CALL|značka` po dvojkliku na značku v kterémkoli okně dekodéru,
  - `CLR|` po smazání okna, jehož text jde do loggeru (Clear nad ním nebo
    View → Clear text).
- **Který text:** stejný jako do loggeru přes MMTTY, tedy podle volby
  „Logger: A/B/C/A+C/B+C“, včetně řádků C mezi slovy u A+C/B+C.
- **Dávkování (0.8.1):** text se odešle po mezeře nebo konci řádku, 150 ms
  od prvního čekajícího znaku (samostatný časovač), nebo když čeká 200
  znaků. Mezery se neořezávají, prázdná dávka se neposílá. Odesílá samostatné vlákno, fronta má
  100 zpráv a při přetečení zahazuje nejstarší. Chyby socketu (DXLog neběží)
  se jen jednou zapíšou do logu v Settings („TCI log >>“, řádky `DXLog UDP:`),
  nic se neopakuje.
- `win/dxlog.c` / `win/dxlog.h`.

### Ruční test

1. **Bez DXLogu:** spusť
   `python -c "import socket;s=socket.socket(2,2);s.bind(('127.0.0.1',52060));[print(s.recv(2000)) for _ in iter(int,1)]"`,
   pak IonoTTY. Musí přijít `HELLO|IonoTTY 0.8.0` a s dekódovaným textem
   dávky `TXT|…` zhruba po 150 ms. Dvojklik na značku v okně pošle
   `CALL|…` a Clear pošle `CLR|`. U „Logger: A+C“ jsou nové řádky jako `\n`.
2. **S DXLogem:** Custom → Ext RTTY decoder. Text se musí objevit do půl
   sekundy a klik na značku ji přenese do logovacího řádku.
3. **DXLog za běhu zavřít:** IonoTTY běží a dekóduje dál, v logu v Settings
   je nanejvýš jeden řádek `DXLog UDP: sendto chyba …`.
4. **Jiný port:** změň port v Settings IonoTTY i v
   `%appdata%\DXLog.net\ExtDecoder.ini` (`port=NNNNN`), restartuj okno
   v DXLogu a ověř, že text chodí.

## Překlad

Windows, Visual Studio 2022 nebo VS Code s CMake:

```
cmake -S . -B build
cmake --build build --config Release
```

Z Linuxu křížově přes MinGW-w64 (takhle vznikl přiložený EXE):

```
cmake -S . -B build-win -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc -DCMAKE_BUILD_TYPE=Release
cmake --build build-win
```

Testy dekodéru (běží všude, bez zvukovky):

```
cmake -S . -B build && cmake --build build && ctest --test-dir build
```

Dekodér C (`third_party/drtty`) se překládá jen GCC/Clang (MinGW, Linux):
váhy se do EXE vkládají přes `.incbin`. Ve Visual Studiu se vypne sám.
`decode_wav` ho spustí s `IONOTTY_DEC=C`.

Testy pokrývají 12 případů: 11 025 i 48 000 S/s, SNR 30/6/0 dB, AFC
s odskokem +60 Hz, reverzní polaritu, mark nad space, 50 a 75 Bd,
shifty 425 a 850 Hz. K nim jsou dva testy squelche (šum, nosná).

## Struktura

- `core/rtty_dec.c`: dekodér (z IonoSpotteru), čisté C bez závislostí
- `core/front.c`: zvuk → komplexní signál v základním pásmu (směšování na střed páru, FIR, decimace)
- `core/spectrum.c`: FFT 2048 pro okno a `arrayFFT`
- `core/words.c`: spojování opakovaných slov a návrhy z MASTER.SCP podle bitových vah
- `core/tx.c`: text → Baudot (pravidla TinyFSK) a AFSK modulátor
- `win/fsk.c`: EasyFSK/TinyFSK na COM portu
- `win/tci.c`: TCI klient (WebSocket, zvuk RX/TX)
- `win/dxlog.c`: text do DXLogu přes UDP
- `win/main.c`: aplikace pro Windows, rozhraní MMTTY a zvuk
- `win/mmtty_proto.h`: zprávy a `COMARRAY` podle MMTTY 1.70
- `win/testhost.c`: náhrada loggeru pro testy
- `tests/test_dec.c`, `tests/test_tx.c`, `tools/mkwav.c`: offline testy a generátor testovacích nahrávek
- `core/deep.c`: dekodér C, zvuk → okna pro DeepRTTY a zpět na znaky
- `third_party/drtty/`: DeepRTTY z IonoSpotteru beze změny (front end, síť,
  merger; `SOURCE` = commit), `compat/` malá náhrada GLib, `glue.c` váhy a SHA-256
- `third_party/miniaudio.h`: zvuk (public domain / MIT-0)

## Licence

GPL-3.0-or-later (`LICENSE`), stejně jako IonoSpotter, ze kterého pochází
dekodér. Rozložení `COMARRAY` a čísla zpráv pocházejí z MMTTY (LGPL).
miniaudio je public domain / MIT-0. Kód DeepRTTY v `third_party/drtty` je
z IonoSpotteru (GPL-3.0-or-later). Váhy sítě (`deeprtty.bin`) jsou od e04 pod
licencí MIT, viz `third_party/drtty/deeprtty.NOTICE` (přiložen i u EXE).

## Změny

- **0.8.5:** vlastní okno About s klikacími odkazy (web a e-mail).
- **0.8.4:** nový text v Help → About.
- **0.8.3:** název „IonoTTY by OK2ZAW“ v titulku okna, Settings a About.
- **0.8.2:** Logger A+C / B+C: text C jde ven po slovech, ne až po celém
  řádku nebo 60 znacích. Když živý dekodér přes 1 s mlčí, text C plyne
  rovnou bez zalamování. V logu v Settings je varování, když dekodér C na
  tomto PC nestíhá.
- **0.8.1:** DXLog UDP: dávka odchází i po každé mezeře, časovač 150 ms běží
  od prvního znaku v dávce.
- **0.8.0:** dekódovaný text do okna „Ext RTTY decoder“ v DXLogu přes UDP
  (`HELLO`/`TXT`/`CALL`/`CLR`, výchozí 127.0.0.1:52060), nastavení v Settings,
  dvojklik na značku = `CALL`.
- **0.7.1:** oprava TCI: formát float32 má v TCI hodnotu 3 (4 je float64).
  IonoTTY dřív bralo RX zvuk jen s hodnotou 4, takže zvuk ze skutečného
  ExpertSDR zahazovalo, a TX zvuk posílalo označený jako 4. Nově přijímá
  int16/int24/int32/float32/float64 i mono. Spojení má timeout 3 s.
  V Settings rozbalovací TCI log (Reconnect, Copy, Clear).
- **0.7.0:** kompaktní okno: TX bar a Controls bar jen přes View,
  mark/shift/rychlost v Settings, menu Decode (C, A, B), pořadí oken C, A, B,
  okno zmenšitelné na 300 × 200, stav v titulku.
- **0.6.1:** C rychleji (okna 6 s po 0,5 s, ~1,5 s zpoždění, stejná
  přesnost), View → Decoder C: low CPU, Logger: A+C a B+C, velikost písma
  oken (A−/A+).
- **0.6.0:** třetí dekodér C (DeepRTTY z IonoSpotteru), třetí okno,
  Logger: A/B/C, View → Decoder C.
- **0.5.5:** zoom FFT pro užší Span: spektrum i vodopád s 2–4× jemnějším
  rozlišením (`core/zoomfft.c`).
- **0.5.4:** tlačítko Clear nad každým oknem dekodéru (maže jen to okno;
  Clear nahoře a View → Clear text mažou obě).
- **0.5.3:** Auto AGC spektra (1–20 dB/dílek podle šumu a signálu),
  vodopád s pevnějším barevným rozsahem.
- **0.5.2:** menu (File, View, Settings, Help); nastavení zvuku, TCI a TX
  v samostatném okně; vodopád pod spektrem; volitelná šířka zobrazení
  centrovaná na RTTY pár.
- **0.5.1:** nové spektrum (vyhlazení, výplň, dB mřížka, pásma M/S),
  volitelný vodopád (WF) a XY ladicí okénko jako v MMTTY.
- **0.5.0:** vysílání. EasyFSK/TinyFSK přes COM port, AFSK přes TCI, příjem
  přes TCI, ovládání z loggeru přes `RXM_PTT`/`RXM_CHAR` jako u MMTTY. Nové
  `core/tx.c` (Baudot podle pravidel TinyFSK, AFSK modulátor), `win/fsk.c`
  a `win/tci.c`. Testy: `test_tx` (vlastní vysílání dekódované vlastním
  přijímačem při 11 025, 12 000 a 48 000 S/s, i při 0 dB). Emulovaná
  krabička a emulovaný TCI server pod Wine: vysílání, konec i přerušení prošly.
  Vysílaný zvuk z TCI se dekóduje zpět správně.
  **Zatím neověřeno na skutečném rádiu, krabičce ani loggeru.**

- **0.4.1:** program se jmenuje **IonoTTY** (dříve RTTYX). EXE je `ionotty.exe`, nastavení `ionotty.ini`;
  při prvním spuštění se převezme staré `rttyx.ini`. Proměnné `decode_wav` se jmenují `IONOTTY_*`.

- **0.4.0:**
  - **Dva dekodéry vedle sebe** (okna A a B, viz výše). Každé okno má vlastní
    barvy jistoty i vlastní návrhy (CALL). Volba *Logger: A/B* určuje, které
    okno dostává logger.
  - **Přísnější návrhy z SCP.** Návrh smí změnit jen 1 znak, a to jen znak
    přijatý slabě. Slovo musí mít aspoň 4 znaky. Slovo přijaté dvakrát
    stejně se bere jako správné.
    - Když je správná značka v databázi: 11 správných návrhů a 1 chybný
      (v 0.3 to bylo 16 a 3).
    - Když v databázi chybí: 3 chybné návrhy místo 17. Tohle je běžný případ
      v provozu, proto 0.3 často nabízela úplně jinou značku.
  - **Výsledky na testovacích sadách (značky):**
    - Sada 1: A 195, B 178, alespoň v jednom okně 204 z 220.
    - Sada 2: A 64 (CER 50 %), B 64 (CER 45,5 %), alespoň v jednom okně 80 z 270.
    - Flutter +10 dB: A 3 z 10, B 8 z 10.
  - `decode_wav`: proměnná `IONOTTY_DEC=B` dekóduje jako okno B.

- **0.3.0:**
  - **Barva znaku podle jistoty:** černá = jistý, oranžová = slušný, červená = slabý, šedá = spíš odhad.
    Jistota znaku je nejslabší ze 7 bitových rozhodnutí.
  - **Rozhodování podle SNR každého tónu** (věrohodnostní poměr Rice/Rayleigh místo ATC). Když tón zeslábne, váží se méně, místo aby se zesílil na plnou úroveň.
  - **Squelch podle jistoty bitů** posledních znaků a odstupu páru od šumu.
  - **Návrhy značek z MASTER.SCP** (soubor vedle EXE, tlačítko *Get SCP* ho stáhne
    ze supercheckpartial.com): značka se porovná s databází podle váhy bitů, ne podle písmen.
    Bity opakované značky („K5VFY … K5VFY“) se před porovnáním sečtou. Návrh se v okně
    zobrazí jako modré **(CALL)** za slovem. Text, který dostává logger, se nikdy nepřepisuje.
    Volba *-> logger* (výchozí vypnuto) pošle loggeru i „ (CALL)“.
  - **Výsledky:** sada 1 166 → 195 značek z 220, sada 2 58 → 64 z 270 (CER 54 → 50 %).
    S databází, která testované značky obsahuje: 16 správných návrhů a 3 chybné. Na sadě 2 by to
    bylo zhruba 78 značek.

- **0.2.0:** dekodér v režimu MMTTY:
  - **Naladěný režim:** pár se nehledá, leží tam, kam ho naladil logger nebo operátor (AFC ho dolaďuje v rozsahu ±60 Hz).
  - **Měkká synchronizace znaků:** začátek každého znaku se hledá jako nejlepší shoda okének start bitu, 5 datových bitů a stop bitu, a z předchozího znaku se předpovídá další (setrvačník). Dřív se čekalo na první hranu, kterou v šumu snadno rozhodí jeden špatný vzorek.
  - **Squelch:** hlídá kvalitu páru proti šumu a zároveň přítomnost tónu.
  - **Výsledky:** na testovací sadě 1 přibylo zachycených značek ze 158 na 166 z 220. Na sadě 2 (únik a rušení při −6 až −10 dB) se jejich počet zvýšil z 31 na 58 z 270 a CER kleslo ze 65 % na 54 %.
  - `decode_wav` dekóduje stejně. S `IONOTTY_OPTS=""` použije původní dekodér 0.1.

- **0.1.1:** AFC zachytává ±60 Hz místo ±120 Hz. Při ±120 Hz se dekodér
  chytal stejně silné RTTY stanice vzdálené 120 Hz (testovací sada, nahrávka 15:
  CER 124 % → 12 %). Přibyly nástroje `decode_wav` (dekódování WAV bez
  Windows), `gen_testset.py` a `score.py`.
