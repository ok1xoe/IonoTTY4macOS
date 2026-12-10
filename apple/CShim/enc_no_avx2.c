/* Apple builds: drtty_enc_avx2.c needs its own -mavx2 flags, which SwiftPM
 * cannot give one file. glue.c never offers AVX2 there, so these two are
 * only here for the linker. GPL-3.0-or-later. */
#ifdef __APPLE__
#include "drtty_encoder.h"
#include <stdlib.h>
void drtty_encode_avx2(const DrttyNet *n, const float *f, const float *p, unsigned t, float *l,
                       float *w) { (void)n; (void)f; (void)p; (void)t; (void)l; (void)w; abort(); }
void drtty_matmul_avx2(const float *x, unsigned m, unsigned k, const float *w, unsigned n,
                       const float *b, float *y) {
  (void)x; (void)m; (void)k; (void)w; (void)n; (void)b; (void)y; abort();
}
#endif
