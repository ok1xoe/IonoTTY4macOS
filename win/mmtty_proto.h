/* mmtty_proto.h — the MMTTY remote ("engine") interface, as MMTTY 1.70's
 * Main.h defines it (github.com/n5ac/mmtty, LGPL): the registered window
 * message "MMTTY", wParam = command, and the shared memory "MMTTY".
 * GPL-3.0-or-later. */
#ifndef MMTTY_PROTO_H
#define MMTTY_PROTO_H

#include <windows.h>

enum {
  RXM_HANDLE = 0x0000,  /* APP → MMTTY */
  RXM_REQHANDLE,
  RXM_EXIT,
  RXM_PTT,
  RXM_CHAR,

  RXM_WINPOS,           /* 5 */
  RXM_WIDTH,
  RXM_REQPARA,
  RXM_SETBAUD,
  RXM_SETMARK,

  RXM_SETSPACE,         /* 10 */
  RXM_SETSWITCH,
  RXM_SETHAM,
  RXM_SHOWSETUP,
  RXM_SETVIEW,

  RXM_SETSQLVL,         /* 15 */
  RXM_SHOW,
  RXM_SETFIG,
  RXM_SETRESO,
  RXM_SETLPF,

  RXM_SETTXDELAY,       /* 20 */
  RXM_UPDATECOM,
  RXM_SUSPEND,
  RXM_NOTCH,
  RXM_PROFILE,

  RXM_TIMER,            /* 25 */
  RXM_ENBFOCUS,
  RXM_SETDEFFREQ,
  RXM_SETLENGTH,
  RXM_ENBSHARED,

  RXM_PTTFSK,           /* 30 */
  RXM_SOUNDSOURCE,      /* 31 */

  TXM_HANDLE = 0x8000,  /* MMTTY → APP */
  TXM_REQHANDLE,
  TXM_START,
  TXM_CHAR,
  TXM_PTTEVENT,

  TXM_HEIGHT,           /* documented as TXM_WIDTH */
  TXM_BAUD,
  TXM_MARK,
  TXM_SPACE,
  TXM_SWITCH,

  TXM_VIEW,
  TXM_LEVEL,
  TXM_FIGEVENT,
  TXM_RESO,
  TXM_LPF,

  TXM_THREAD,
  TXM_PROFILE,
  TXM_NOTCH,
  TXM_DEFSHIFT,
  TXM_RADIOFREQ,

  TXM_SHOWSETUP,
  TXM_SHOWPROFILE,
};

#define XYCOLLECT 512
#define SQSCALE   1024

#pragma pack(push, 1)
typedef struct {
  LONG smpFreq;         /* MMTTY → APP */
  CHAR title[128];      /* APP → MMTTY */
  CHAR comName[16];     /* APP → MMTTY */
  LONG smpFFT;          /* APP → MMTTY: 0 = 11025 base, 1 = 8000 base */

  LONG flagFFT;
  LONG arrayFFT[2048];
  LONG flagXY;
  LONG arrayX[XYCOLLECT];
  LONG arrayY[XYCOLLECT];

  CHAR verMMTTY[16];
  CHAR comRadio[16];
  LONG flagLostSound;
  LONG flagOverflow;
  LONG errorClock;      /* ppm */
  LONG smpDemFreq;
  LONG txBuffCount;
  CHAR ProfileName[16][64];
} COMARRAY;
#pragma pack(pop)

/* RXM_SETSWITCH / TXM_SWITCH bits */
#define SW_DEMTYPE  0x0003
#define SW_AFC      0x0004
#define SW_NET      0x0008
#define SW_ATC      0x0010
#define SW_BPF      0x0020
#define SW_LMS      0x0040
#define SW_SQ       0x0080
#define SW_REV      0x0100
#define SW_UOS      0x0200

#endif
