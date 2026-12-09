# Part 2: Install by copying ready-made files

Use this to install the windows on a PC without building them. No .NET SDK is needed.

## Files
| File | Where to get it | Copy to | Required |
|---|---|---|---|
| `DXLogExtDecoder.dll` | [`release/`](../release/) | `%APPDATA%\DXLog.net\CustomForms\` | for the IonoTTY window |
| `DXLogExtDecoder_gritty.dll` | [`release/`](../release/) | `%APPDATA%\DXLog.net\CustomForms\` | for the GRITTY window |
| `ExtDecoder.ini` | your other PC, `%APPDATA%\DXLog.net\` | `%APPDATA%\DXLog.net\` | optional (IonoTTY window settings) |
| `ExtDecoder_gritty.ini` | your other PC, `%APPDATA%\DXLog.net\` | `%APPDATA%\DXLog.net\` | optional (GRITTY window settings) |

Tip: type `%APPDATA%` into the Explorer address bar to open `C:\Users\<name>\AppData\Roaming`.

## Steps
1. **Close DXLog.**
2. Open `%APPDATA%\DXLog.net\`. Create the `CustomForms` subfolder if it does not exist.
3. Copy `DXLogExtDecoder.dll` and/or `DXLogExtDecoder_gritty.dll` into `%APPDATA%\DXLog.net\CustomForms\`.
4. Optionally copy the `.ini` files into `%APPDATA%\DXLog.net\` to carry over colors, fonts, ports and the MASTER.SCP path. Without them the windows start with default settings and create the files when you change something.
5. If the `.ini` points to a MASTER.SCP file (`scpfile=`), make sure the file exists at the same path, or select it again from the right-click menu.
6. If Windows blocks a downloaded DLL: right-click the file, choose **Properties**, and tick **Unblock**.
7. Start DXLog and open **Custom → Ext RTTY decoder (IonoTTY)** and/or **Custom → Ext RTTY decoder (GRITTY)**.

## Requirements
- Windows with **.NET Framework 4.8** (included in Windows 10/11, also needed by DXLog itself).
- **The same or a similar DXLog version** as the one the DLLs were built against. If a window fails to load after a DXLog update, rebuild it as described in [BUILD.md](BUILD.md).

## Troubleshooting
- **No Custom menu:** the DLL is not in `%APPDATA%\DXLog.net\CustomForms\`, or DXLog was not restarted.
- **The window shows an error when opened:** a different DXLog version. Rebuild the DLL.
- **IonoTTY window stays empty:** check the port in IonoTTY and in `ExtDecoder.ini` (default 52060), and the firewall.
- **GRITTY window shows "waiting for GRITTY":** GRITTY is not running, or it uses a different TCP port than `ExtDecoder_gritty.ini`.
