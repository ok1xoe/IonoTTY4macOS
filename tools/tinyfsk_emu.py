"""TinyFSK (EasyFSK) emulator on a pty, for testing IonoTTY under Wine.
Links the pty to Wine's COMn and logs what it receives and keys."""
import os, sys, time, select, tty
com, log = sys.argv[1], sys.argv[2]
secs = float(sys.argv[3]) if len(sys.argv) > 3 else 60
m, s = os.openpty()
tty.setraw(m)
name = os.ttyname(s)
link = os.path.expanduser(f"~/.wine/dosdevices/{com}")
try: os.remove(link)
except FileNotFoundError: pass
os.symlink(name, link)
L = open(log, "w", buffering=1)
def w(b): os.write(m, b)
t0 = time.time()
def ts(): return f"{time.time()-t0:6.2f}"
time.sleep(0.3)
w(b"\nTinyFSK 2.2.0 - OK2ZAW mods.\nCurrent configuration:\n   Speed (baud):  45.45\n\ncmd:\n")
buf = []; ptt = False; end = False; cfg = False; next_t = 0; baud = 45.45; keyed = ""
while time.time() - t0 < secs:
    r, _, _ = select.select([m], [], [], 0.01)
    if r:
        try: data = os.read(m, 256)
        except OSError: break
        for c in data:
            ch = chr(c)
            L.write(f"{ts()} rx {ch!r}\n")
            if cfg:
                cfg = False
                if ch in "457": baud = {"4": 45.45, "5": 50.0, "7": 75.0}[ch]
                w(f"\nCurrent configuration:\n   Speed (baud):  {baud}\n".encode())
                L.write(f"{ts()} config {ch!r} baud {baud}\n")
            elif ch == "~": cfg = True
            elif ch == "[":
                if not ptt:
                    ptt = True; end = False; next_t = time.time() + 0.23
                    L.write(f"{ts()} PTT on\n")
                else: end = False
            elif ch == "]": end = True
            elif ch == "\\":
                buf = []
                if ptt:
                    ptt = False; L.write(f"{ts()} PTT off (abort)\n"); w(b"\ncmd:\n")
            else: buf.append(ch)
    if ptt and time.time() >= next_t:
        if buf:
            ch = buf.pop(0); keyed += ch; w(ch.encode())
            next_t = time.time() + 7.5 / baud
        elif end:
            time.sleep(0.105); ptt = False
            L.write(f"{ts()} PTT off, keyed {keyed!r}\n"); keyed = ""
            w(b"\ncmd:\n")
        else:
            next_t = time.time() + 7.5 / baud   # diddle
L.write(f"{ts()} done\n")
os.remove(link)
