# Test sender: simulates IonoTTY and sends text to the DXLog window (UDP 127.0.0.1:52060).
import socket, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
addr = ("127.0.0.1", 52060)
for line in ["HELLO|IonoTTY test\n", "TXT|CQ TEST OK2ZAW OK2ZAW TEST\\n\n", "TXT|9A5K 599 15 15\\n\n", "CALL|DL1ABC\n"]:
    s.sendto(line.encode("utf-8"), addr)
    time.sleep(1)
