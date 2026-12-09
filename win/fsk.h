/* fsk.h — EasyFSK / TinyFSK on a COM port (ok2zaw/EasyFSK-TinyFSK).
 *
 * The box takes ASCII at 9600 Bd 8-N-1, does Baudot, timing, FSK keying,
 * PTT and the PA sequencer itself:  '[' = TX now, text, ']' = back to RX
 * once the text is out, '\' = RX at once and drop the text, "~4"/"~5"/"~7"
 * = 45.45/50/75 Bd, "~0"/"~1" = polarity. It echoes every character it has
 * keyed and writes "cmd:" on a line of its own when PTT drops (and at
 * power-up). GPL-3.0-or-later.
 */
#ifndef FSK_H
#define FSK_H
#include <windows.h>

typedef struct Fsk Fsk;

/* Events, posted to hwnd as msg with wParam = FSK_EV_* (lParam = the
 * echoed character for FSK_EV_ECHO). */
enum { FSK_EV_ECHO = 1, FSK_EV_RX = 2, FSK_EV_OPEN = 3, FSK_EV_LOST = 4 };

/* Opens COMn (1..255) and starts its reader. NULL if the port can't open. */
Fsk  *fsk_open(int com, HWND hwnd, UINT msg);
void  fsk_close(Fsk *f);
int   fsk_write(Fsk *f, const char *s, int n);
int   fsk_ready(const Fsk *f);        /* "cmd:" seen since the port opened */
const char *fsk_banner(const Fsk *f); /* last non-echo line ("TinyFSK …") */

#endif
