/* The C core of IonoTTY as one module for Swift. GPL-3.0-or-later. */
#ifndef CIONOTTY_H
#define CIONOTTY_H
#include <stddef.h>
#include "../../../core/front.h"
#include "../../../core/rtty_dec.h"
#include "../../../core/spectrum.h"
#include "../../../core/zoomfft.h"
#include "../../../core/words.h"
#include "../../../core/cty.h"
#include "../../../core/tx.h"
#include "../../../core/deep.h"
/* third_party/drtty/glue.c: the weights of decoder C (kept by reference) */
void ionotty_drtty_set_weights(const void *p, size_t n);
#endif
