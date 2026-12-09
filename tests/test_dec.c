/* test_dec.c — offline gate: synthetic AFSK RTTY audio through the front
 * end and the decoder. GPL-3.0-or-later. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../core/front.h"
#include "../core/rtty_dec.h"

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static const char LT[] = "\0E\nA SIU\rDRJNFCKTZLWHYPQOBG\0MXV";
static const char FG[] = "\0" "3\n- \a87\r$4',!:(5\")2#6019?&\0./;";

static unsigned rng = 12345;
static double urand(void) { rng = rng * 1103515245u + 12345u; return ((rng >> 8) & 0xFFFFFF) / 16777216.0; }
static double gauss(void) {
  double u1 = urand() + 1e-12, u2 = urand();
  return sqrt(-2.0 * log(u1)) * cos(2.0 * M_PI * u2);
}

/* Baudot bit stream (1 = mark) for text, with LTRS/FIGS as needed. */
static int encode(const char *txt, unsigned char *bits, int max) {
  int n = 0, fig = -1;
  for (int i = 0; i < 20 && n < max; i++) bits[n++] = 1;   /* idle mark */
#define PUT(code) do { bits[n++] = 0; for (int b = 0; b < 5; b++) bits[n++] = ((code) >> b) & 1; bits[n++] = 1; bits[n++] = 1; } while (0)
  PUT(0x1F); fig = 0;
  for (const char *p = txt; *p && n < max - 40; p++) {
    int code = -1, want = -1;
    for (int c = 1; c < 32; c++) if (LT[c] == *p) { code = c; want = 0; break; }
    if (code < 0) for (int c = 1; c < 32; c++) if (FG[c] == *p) { code = c; want = 1; break; }
    if (code < 0) continue;
    if (*p == ' ' || *p == '\r' || *p == '\n') want = fig; /* both sets */
    if (want != fig) { PUT(want ? 0x1B : 0x1F); fig = want; }
    PUT(code);
    if (*p == ' ') fig = 0;   /* receiver unshifts on space (UOS) */
  }
  for (int i = 0; i < 30 && n < max; i++) bits[n++] = 1;
  return n;
}

typedef struct {
  const char *name;
  double fs, mark, shift, baud, snr_db, offset_hz;
  int afc, rev;
  const char *txt;
} Case;

static float *synth(const Case *c, const unsigned char *bits, int nbits, int *nout) {
  const double spb = c->fs / c->baud;
  const int lead = (int)(c->fs * 1.0);
  int n = lead + (int)(nbits * spb) + lead;
  float *x = calloc(n, sizeof(float));
  double ph = 0.0, t = lead;
  const double sig_amp = 0.3;
  /* noise power in 3 kHz bandwidth for the SNR */
  const double noise_rms = sig_amp / sqrt(2.0) / pow(10.0, c->snr_db / 20.0) * sqrt(c->fs / 2.0 / 3000.0);
  for (int i = 0; i < n; i++) x[i] = (float)(noise_rms * gauss());
  for (int b = 0; b < nbits; b++) {
    int mark = bits[b];
    if (c->rev) mark = !mark;
    const double f = (mark ? c->mark : c->mark + c->shift) + c->offset_hz;
    const double end = lead + (b + 1) * spb;
    for (; t < end; t += 1.0) {
      ph += 2.0 * M_PI * f / c->fs;
      x[(int)t] += (float)(sig_amp * sin(ph));
    }
  }
  *nout = n;
  return x;
}

static double match(const char *want, const char *got) {
  /* fraction of want's characters found in order (LCS / len) */
  int a = (int)strlen(want), b = (int)strlen(got);
  int *prev = calloc(b + 1, sizeof(int)), *cur = calloc(b + 1, sizeof(int));
  for (int i = 1; i <= a; i++) {
    for (int j = 1; j <= b; j++)
      cur[j] = want[i - 1] == got[j - 1] ? prev[j - 1] + 1 : (prev[j] > cur[j - 1] ? prev[j] : cur[j - 1]);
    int *t = prev; prev = cur; cur = t;
  }
  double r = a ? (double)prev[b] / a : 1.0;
  free(prev); free(cur);
  return r;
}

static int g_mode;   /* 0 = skimmer (0.1), 1 = MMTTY mode (0.2), 2 = 0.3 (A), 3 = 0.4 B */

static void mode_params(RttyParams *p, int afc) {
  if (g_mode == 1) { p->tuned = 1; p->afc = afc; p->sync = 1; p->sq_q = 4.0; }
  if (g_mode == 2) { p->tuned = 1; p->afc = afc; p->sync = 1; p->ml = 1; p->sq_llr = 5.0; p->sq_q = 2.5; }
  if (g_mode == 3) { p->tuned = 1; p->afc = afc; p->sync = 1; p->bayes = 1; p->sq_llr = 2.0; p->sq_q = 2.5; }
}

static int run(const Case *c, double need) {
  static unsigned char bits[200000];
  int nb = encode(c->txt, bits, (int)sizeof bits);
  int n;
  float *x = synth(c, bits, nb, &n);
  const double capture = c->afc ? 60.0 : 20.0;
  Front *f = front_new(c->fs, c->mark, c->mark + c->shift, front_min_rate(c->shift, capture));
  RttyParams p = { front_out_rate(f), c->baud, c->shift, capture, 1, 1, 0 };
  mode_params(&p, c->afc);
  RttyDec *d = rtty_new(&p);
  char *all = calloc(1, 65536);
  float iq[4096];
  char out[512];
  for (int i = 0; i < n; i += 512) {
    int m = n - i < 512 ? n - i : 512;
    int k = front_process(f, x + i, m, iq, 2048);
    if (rtty_process(d, iq, k, out, sizeof out) > 0) strcat(all, out);
  }
  /* compare without CR/LF */
  char clean[65536]; int q = 0;
  for (char *s = all; *s; s++) if (*s != '\r' && *s != '\n') clean[q++] = *s;
  clean[q] = 0;
  /* the decoder needs ~2 s to prove a signal; score the text's second half */
  const char *want = c->txt + strlen(c->txt) / 2;
  double m = match(want, clean);
  int ok = m >= need;
  printf("%-28s %s  match %5.1f %%  rate %.0f  got: %.60s%s\n", c->name, ok ? "PASS" : "FAIL",
         100.0 * m, front_out_rate(f), clean, strlen(clean) > 60 ? "…" : "");
  free(all); free(x); rtty_free(d); front_free(f);
  return ok;
}

int main(void) {
  const char *T =
      "CQ CQ TEST OK2ZAW OK2ZAW TEST "
      "599 001 OK2ZAW 599 14 TU "
      "CQ TEST OK2ZAW OK2ZAW K "
      "RYRYRYRY THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG 0123456789 "
      "CQ TEST OK2ZAW OK2ZAW TEST ";
  const Case cases[] = {
    { "11025 45.45/170 clean",    11025, 2125, 170, 45.45, 30,   0, 1, 0, T },
    { "11025 45.45/170 SNR 6 dB",  11025, 2125, 170, 45.45,  6,   0, 1, 0, T },
    { "11025 45.45/170 SNR 0 dB",  11025, 2125, 170, 45.45,  0,   0, 1, 0, T },
    { "48000 45.45/170 SNR 10",    48000, 2125, 170, 45.45, 10,   0, 1, 0, T },
    { "AFC on, +60 Hz off",        11025, 2125, 170, 45.45, 15,  60, 1, 0, T },
    { "AFC off, +8 Hz off",        11025, 2125, 170, 45.45, 15,   8, 0, 0, T },
    { "reversed polarity",         11025, 2125, 170, 45.45, 15,   0, 1, 1, T },
    { "mark above space (LSB)",    11025, 2295, -170, 45.45, 15,  0, 1, 0, T },
    { "50 Bd / 170",               11025, 1275, 170, 50.0,  15,   0, 1, 0, T },
    { "75 Bd / 170",               11025, 1275, 170, 75.0,  15,   0, 1, 0, T },
    { "45.45 / 425",               11025, 1275, 425, 45.45, 15,   0, 1, 0, T },
    { "45.45 / 850",               11025, 1000, 850, 45.45, 15,   0, 1, 0, T },
  };
  int fails = 0;
  for (g_mode = 0; g_mode < 4; g_mode++) {
  printf("--- %s ---\n", g_mode == 3 ? "0.4 B: tuned, soft sync, ATC, Bayes timing" : g_mode == 2 ? "0.3: tuned, soft sync, ML slicer, LLR squelch" :
                          g_mode ? "0.2: tuned, soft sync" : "skimmer (0.1)");
  for (size_t i = 0; i < sizeof cases / sizeof cases[0]; i++) {
    const double need = cases[i].snr_db <= 0 ? 0.80 : 0.97;
    fails += !run(&cases[i], need);
  }
  /* squelch: noise only and a lone carrier must print nothing */
  {
    const int n = 11025 * 20;
    float *x = calloc(n, sizeof(float));
    for (int pass = 0; pass < 2; pass++) {
      for (int i = 0; i < n; i++)
        x[i] = (float)(0.05 * gauss() + (pass ? 0.3 * sin(2 * M_PI * 2125 * i / 11025.0) : 0));
      Front *f = front_new(11025, 2125, 2295, front_min_rate(170, 120));
      RttyParams p = { front_out_rate(f), 45.45, 170, 60, 1, 1, 0 };
      mode_params(&p, 1);
      RttyDec *d = rtty_new(&p);
      float iq[4096]; char out[512]; int total = 0;
      for (int i = 0; i < n; i += 512) {
        int k = front_process(f, x + i, 512, iq, 2048);
        total += rtty_process(d, iq, k, out, sizeof out);
      }
      printf("%-28s %s  %d chars\n", pass ? "squelch: lone carrier" : "squelch: noise only",
             total == 0 ? "PASS" : "FAIL", total);
      fails += total != 0;
      rtty_free(d); front_free(f);
    }
    free(x);
  }
  }
  printf(fails ? "%d FAILED\n" : "all passed\n", fails);
  return fails != 0;
}
