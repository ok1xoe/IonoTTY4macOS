/* words.h — word-level help for the operator on top of rtty_dec's soft
 * characters:
 *   - a repeated word (calls and serials go twice: "K5VFY K5VFY",
 *     "516 516") is read again from both copies' bits summed;
 *   - a call-like word is matched against a callsign list (MASTER.SCP) by
 *     the likelihood of its bits, not by its letters.
 * The result is a suggestion shown beside the word, never a rewrite of the
 * text itself.
 * GPL-3.0-or-later. */
#ifndef RTTY_WORDS_H
#define RTTY_WORDS_H

#include "rtty_dec.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct Scp Scp;
/* Load a MASTER.SCP-style list (one call a line, '#' comments). NULL on
 * failure. */
Scp  *scp_load(const char *path);
Scp  *scp_from_list(const char *const *calls, int n);
int   scp_count(const Scp *s);
int   scp_has(const Scp *s, const char *call);
void  scp_free(Scp *s);

typedef struct Words Words;

typedef struct {
  double max_cost;    /* a suggestion may disagree with at most this much
                       * bit evidence (sum of |LLR| of the bits it flips)   */
  double margin;      /* … and must beat the next candidate by this much    */
  int    repeat;      /* combine repeated words' bits before the list match */
  int    repeat_suggest; /* also suggest a repeat's reading on its own (off:
                       * on the test sets it was right as often as wrong)  */
  int    max_diff;       /* most characters a suggestion may change (0 = any) */
  int    min_len;        /* shortest word looked up                          */
  double max_char_cost;  /* most bit evidence against any one changed char   */
} WordsParams;

Words *words_new(const WordsParams *p, const Scp *scp /* may be NULL */);
void   words_free(Words *w);

/* Feed one character. When it ends a word (space, CR, LF) and there is a
 * suggestion for that word, it is written to sugg (NUL-terminated, at most
 * cap-1 chars) and 1 is returned; why gets 'S' (SCP), 'R' (repeat) or 'B'
 * (both agree). */
int    words_feed(Words *w, const RttyChar *c, char *sugg, int cap, char *why);

#ifdef __cplusplus
}
#endif
#endif
