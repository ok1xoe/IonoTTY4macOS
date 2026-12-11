<img src="screenshots/icon.png" alt="IonoTTY icon: the crossed ellipses of the XY tuning scope" width="128">

# IonoTTY for macOS

A native macOS application for receiving and transmitting RTTY. It listens to the radio's sound card, decodes the
signal with **three decoders at once** (one of them a neural network) and transmits AFSK. Made for contests and for
everyday operating.

It is a macOS port of [ok2zaw/IonoTTY](https://github.com/ok2zaw/IonoTTY).

**Download:** the signed and notarized DMG is in [Releases](https://github.com/ok1xoe/IonoTTY4macOS/releases) (macOS 14 or
newer, Apple Silicon and Intel). You can also [build it yourself](#building).

<img src="screenshots/compact.png" alt="Compact window: spectrum with waterfall, XY scope and the three decoders stacked" width="470">

## Where it comes from

- **[IonoTTY](https://github.com/ok2zaw/IonoTTY)** by Jan OK2ZAW: a Windows program with an MMTTY interface. The C
  core, the signal processing chain and the look of the window come from it.
- **[IonoSpotter](https://github.com/ok1hra/ionospotter)** by Dan OK1HRA: the decoders.
- **DeepRTTY** by e04: the neural network of decoder C.

The core (`core/`, `third_party/drtty/`) is taken over; the windows, audio, PTT and sound card transmit are written
anew for macOS. The Windows version is not part of this repository, you find it in the original project.

## Screenshots

**Separate windows** (⌘D): the decoders and, next to them, the spectrum with waterfall and the XY scope.

![The decoder window and next to it the window with spectrum and XY scope](screenshots/detached.png)

**Wide window** with the control and transmit bars, decoders side by side:

![Wide window with both bars](screenshots/wide.png)

**Settings** of the messages on F1–F8:

<img src="screenshots/settings.png" alt="Settings of the F1 to F8 messages" width="460">

## Features

| | |
|---|---|
| **Receive** | three decoders at once: **A** (ML, strong in noise and QRM), **B** (ATC + Bayes, strong in flutter), **C** (DeepRTTY, best on weak signals, 45.45 Bd / 170 Hz only) |
| **Text** | character colour shows the decoder's confidence, a blue `(CALL)` suggests a callsign, double-click picks a call |
| **Tuning** | spectrum with waterfall, XY scope, click to tune, AFC, Rev, UOS, squelch, 45.45–100 Bd, shift 170–850 Hz |
| **Transmit** | AFSK to a sound card, typing from the keyboard, messages on F1–F8, 180 s safety limit |
| **PTT** | CAT (`rigctld`), RTS/DTR of a serial port, VOX |
| **Callsigns** | MASTER.SCP, cty.dat, LoTW users, N1MM call history |
| **Logger** | decoded text over UDP ([protocol](apple/PROTOCOL-UDP.md)) |

## How well it decodes

Callsigns copied without an error on the test recordings:

| Set | A | B | C |
|---|---|---|---|
| 1 (19 recordings at 45.45 Bd / 170 Hz) | 87 % | 79 % | **99 %** |
| 2 (27 recordings, weak signals, −6 to −10 dB) | 24 % | 24 % | **66 %** |

The counts are the same as the author published for the Windows version. The conclusion, the comparison and the
tables per recording are in [WAV-test/README.md](WAV-test/README.md).

On 21 minutes of real contest audio every decoder copied the call of all 8 stations worked; C also got all 8
exchanges (fldigi 7, A and B 6, RYRY 5).

## Not there yet

TCI, FSK through EasyFSK/TinyFSK, a window in MacContestLogger and an iPad application. The
application has **not been tried on the air yet**, only on recordings and a virtual audio device.

## First setup (⌘,)

1. **Audio and PTT:** set both input and output to the radio's sound card (for example "USB AUDIO CODEC").
2. **PTT:** CAT (`rigctld`), RTS or DTR of a serial port, or VOX. CAT needs a running `rigctld` (port 4532 by default).
3. **Messages:** fill in your callsign (`{MYCALL}`).
4. In the main window, use the download button in the yellow bar to get MASTER.SCP and cty.dat.

Set the transmit level so that the radio shows no ALC.

## Keys

- F1–F8 messages (with `fn` on a MacBook keyboard), ⌘T TX/RX, Esc stops transmitting at once.
- ⌘1 control bar, ⌘2 transmit bar, ⌘3 spectrum.
- ⌘D (or the button in the corner of the spectrum) detaches the spectrum and XY scope into their own window.
- Click in the spectrum to tune the mark/space pair; double-click a callsign to put it into the CALL field and send
  it to the logger.
- The logger gets the text over UDP `127.0.0.1:52060`.

Transmission ends by itself after 180 s. If the application crashes while keying through `rigctld`, the radio stays
keyed until `rigctld` gets `T 0`.

## Building

Needs Xcode 16 or newer.

```sh
apple/bundle.sh                     # build/IonoTTY.app
apple/bundle.sh --universal --dmg   # build/IonoTTY-<version>-macos.dmg
swift test                          # tests of the application
cmake -S . -B build/c && cmake --build build/c && ctest --test-dir build/c   # tests of the C core
```

With an ad-hoc signature macOS asks for the microphone again after every new build;
`SIGN_IDENTITY="Apple Development: …" apple/bundle.sh` avoids that. Without a radio:
`build/IonoTTY.app/Contents/MacOS/IonoTTY --wav WAV-test/set1/05_awgn_0dB.wav`, or ⌘O in the application.

Releases: a tag `mac-vX.Y.Z` runs `.github/workflows/macos-release.yml`, which signs the DMG with a Developer ID,
notarizes it and publishes it as a GitHub release. The repository needs the secrets `MACOS_CERT_P12_BASE64`,
`MACOS_CERT_PASSWORD`, `APPLE_TEAM_ID`, `NOTARY_KEY_P8_BASE64`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID`.

## Layout

- `core/`: decoders, spectrum, callsign databases, transmitter (C, no dependencies)
- `third_party/drtty/`: DeepRTTY from IonoSpotter
- `apple/Sources/IonoTTYKit`: engine, audio, PTT, UDP; builds for iOS too
- `apple/Sources/IonoTTYApp`: the application's windows
- `tests/`, `tools/`, `WAV-test/`: tests, tools and test recordings
- `screenshots/`: pictures of this README

Comments in the code that refer to `win/…` point into the
[original repository](https://github.com/ok2zaw/IonoTTY).

## Licence

GPL-3.0-or-later (`LICENSE`). IonoTTY: Jan OK2ZAW. The decoders come from
[IonoSpotter](https://github.com/ok1hra/ionospotter) (Dan OK1HRA, GPL-3.0). The weights `deeprtty.bin` are by e04
(MIT licence, `third_party/drtty/deeprtty.NOTICE`).
