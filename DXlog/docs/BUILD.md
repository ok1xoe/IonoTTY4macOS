# Part 1: Build with the BAT file

Do this on the **Windows PC (or Windows VM) where DXLog.net is installed**. Visual Studio is not needed.

## Requirements
- DXLog.net installed in `C:\Program Files (x86)\DXLog.net` (or `C:\Program Files\DXLog.net`)
- [.NET SDK 8](https://dotnet.microsoft.com/download) (x64)
- Internet access on the first build (NuGet downloads the .NET Framework 4.8 reference assemblies)

## Steps
1. Download or clone this repository and open the `DXlog` folder.
2. **Close DXLog.**
3. For the IonoTTY window: double-click `IonoTTY\build.bat`.
   For the GRITTY window: double-click `Gritty\build_gritty.bat`.
   Each script:
   - finds DXLog in Program Files,
   - builds the DLL (x86, .NET Framework 4.8) against your DXLog installation,
   - copies it to `%APPDATA%\DXLog.net\CustomForms\`.
   If DXLog is installed elsewhere, edit the `set DXLOG=...` line in the BAT file.
4. Start DXLog. A **Custom** menu appears between *Windows* and *Help*. Open **Ext RTTY decoder (IonoTTY)** and/or **Ext RTTY decoder (GRITTY)**.

## Connecting the decoders
- **IonoTTY:** set the target to `127.0.0.1`, port `52060`. To use another port, put `port=NNNNN` into `%APPDATA%\DXLog.net\ExtDecoder.ini` and set the same port in IonoTTY.
- **GRITTY:** start GRITTY on the same PC. The window connects to TCP `127.0.0.1:7500` and reconnects every 3 s if GRITTY is not running. The window title shows *connected* or *waiting for GRITTY*. If GRITTY uses another port, set `port=` (and `host=`) in `%APPDATA%\DXLog.net\ExtDecoder_gritty.ini`.

## Testing without IonoTTY
`python IonoTTY\test_sender.py` sends sample text and a callsign to the IonoTTY window.

## After a DXLog update
If a window stops loading after a major DXLog update, run the BAT file again to rebuild the DLL against the new DXLog version.
