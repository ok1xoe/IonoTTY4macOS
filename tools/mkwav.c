/* mkwav.c — write a synthetic AFSK RTTY test recording (16-bit WAV).
 * usage: mkwav out.wav [snr_db] [mark] [shift] [baud] [rate] "text"
 * GPL-3.0-or-later. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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


static void w32(FILE *f, unsigned v) { fputc(v & 255, f); fputc((v >> 8) & 255, f); fputc((v >> 16) & 255, f); fputc(v >> 24, f); }
static void w16(FILE *f, unsigned v) { fputc(v & 255, f); fputc((v >> 8) & 255, f); }

int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "usage: mkwav out.wav [snr_db] [mark] [shift] [baud] [rate] [text]\n"); return 2; }
  Case c = { "wav", 11025, 2125, 170, 45.45, 10, 0, 1, 0,
             "CQ CQ TEST OK2ZAW OK2ZAW TEST 599 001 OK2ZAW 599 14 TU CQ TEST OK2ZAW OK2ZAW K "
             "RYRYRY THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG 0123456789 "
             "CQ TEST OK2ZAW OK2ZAW TEST " };
  if (argc > 2) c.snr_db = atof(argv[2]);
  if (argc > 3) c.mark = atof(argv[3]);
  if (argc > 4) c.shift = atof(argv[4]);
  if (argc > 5) c.baud = atof(argv[5]);
  if (argc > 6) c.fs = atof(argv[6]);
  if (argc > 7) c.txt = argv[7];
  static unsigned char bits[400000];
  int nb = encode(c.txt, bits, (int)sizeof bits), n;
  float *x = synth(&c, bits, nb, &n);
  FILE *f = fopen(argv[1], "wb");
  if (!f) { perror(argv[1]); return 1; }
  fwrite("RIFF", 1, 4, f); w32(f, 36 + 2 * n); fwrite("WAVEfmt ", 1, 8, f);
  w32(f, 16); w16(f, 1); w16(f, 1); w32(f, (unsigned)c.fs); w32(f, (unsigned)c.fs * 2); w16(f, 2); w16(f, 16);
  fwrite("data", 1, 4, f); w32(f, 2 * n);
  for (int i = 0; i < n; i++) {
    double v = x[i] * 32767.0;
    if (v > 32767) v = 32767; if (v < -32768) v = -32768;
    w16(f, (unsigned)(short)lrint(v));
  }
  fclose(f);
  printf("%s: %.1f s, %d Hz, SNR %.0f dB\n", argv[1], n / c.fs, (int)c.fs, c.snr_db);
  return 0;
}
