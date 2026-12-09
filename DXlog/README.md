# DXLog.net decoder windows for IonoTTY and GRITTY

Two Custom Forms (plug-in windows) for the [DXLog.net](https://dxlog.net) contest logger. They show decoded RTTY text from an external decoder. Click a callsign or a number to put it into the DXLog entry line.

| Window (menu **Custom**) | Source | DLL | Settings file |
|---|---|---|---|
| Ext RTTY decoder (IonoTTY) | IonoTTY over UDP `127.0.0.1:52060` | `DXLogExtDecoder.dll` | `ExtDecoder.ini` |
| Ext RTTY decoder (GRITTY) | GRITTY over TCP `127.0.0.1:7500` | `DXLogExtDecoder_gritty.dll` | `ExtDecoder_gritty.ini` |

Both windows can be open at the same time.

## Features
- **Click a callsign:** clears the entry line (Alt+W) and types the callsign.
- **Click a number** (e.g. 015): replaces the field that currently has the cursor in DXLog.
- **Ctrl+click any word:** replaces the current field with it (name, state, zone…).
- **Callsign highlighting:** new call, already in the log, or not in MASTER.SCP (possible decoding error).
- **Right-click menu:** background color, text color, font and size, highlight colors, MASTER.SCP file, clear window. Ctrl+mouse wheel changes the font size.
- **Auto-scroll** with a blank line below the newest text. The window stays put while you scroll back to read older text.
- **GRITTY only:** late character corrections from GRITTY are applied live, and uncertain characters are shown in gray.

## Installation
There are two ways to install:
1. **[Build with the BAT file](docs/BUILD.md):** compile the DLLs yourself on the DXLog PC.
2. **[Copy ready-made files](docs/INSTALL.md):** copy the prebuilt DLLs from the [`release`](release/) folder.

## Folder layout
```
DXlog/
  IonoTTY/   source, project and build.bat for the IonoTTY window
  Gritty/    source, project and build_gritty.bat for the GRITTY window
  release/   prebuilt DLLs (and optional .ini examples)
  docs/      BUILD.md, INSTALL.md, PROTOCOL.md
```

## Known limitation
DXLog has no documented API for writing into the entry line, so the windows send keystrokes (SendKeys): Alt+W, then the callsign, or Home + Shift+End, then the text. Always click the callsign first and the number second, because Alt+W clears the whole line.
