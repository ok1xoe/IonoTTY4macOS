/* test_db.c — cty.dat parsing and the merged callsign list (0.10.0).
 * GPL-3.0-or-later. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../core/cty.h"
#include "../core/words.h"

static int fails;
#define CHECK(c) do { if (!(c)) { printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #c); fails++; } } while (0)

static const char *CTY =
  "Czech Republic:           15:  28:  EU:   50.00:   -16.00:    -1.0:  OK:\r\n"
  "    OK,OL;\r\n"
  "United States:            05:  08:  NA:   37.53:    91.67:     5.0:  K:\r\n"
  "    AA,K,N,W,=VERSION,=AA0O(5)[8],\r\n"
  "    K4(5)[8],=W1AW/7(3)[6];\r\n"
  "Fed. Rep. of Germany:     14:  28:  EU:   51.00:   -10.00:    -1.0:  DL:\r\n"
  "    DA,DL;\r\n"
  "ITU HQ:                   14:  28:  EU:   46.17:    -6.05:    -1.0:  *4U1I:\r\n"
  "    =4U1ITU;\r\n";

static void write_file(const char *path, const char *text) {
  FILE *f = fopen(path, "wb");
  if (!f) { perror(path); exit(1); }
  fputs(text, f);
  fclose(f);
}

int main(void) {
  Cty *c = cty_parse(CTY);
  CHECK(c && cty_entities(c) == 4);
  CtyInfo ci;
  CHECK(cty_lookup(c, "OK2ZAW", &ci) && !strcmp(ci.prefix, "OK") && ci.cq == 15);
  CHECK(cty_lookup(c, "K4ABC", &ci) && ci.cq == 5);            /* (5) override */
  CHECK(cty_lookup(c, "K1ABC", &ci) && ci.cq == 5 && ci.itu == 8);
  CHECK(cty_lookup(c, "W1AW/7", &ci) && ci.cq == 3);           /* exact call */
  CHECK(cty_lookup(c, "OK/DL1ABC", &ci) && !strcmp(ci.prefix, "OK"));
  CHECK(cty_lookup(c, "DL1ABC/P", &ci) && !strcmp(ci.prefix, "DL"));
  CHECK(cty_lookup(c, "W1ABC/4", &ci) && ci.cq == 5);          /* W4 */
  CHECK(!cty_lookup(c, "QK2ZAW", NULL));
  CHECK(cty_plausible(c, "OK2ZAW"));
  CHECK(cty_plausible(c, "4U1ITU"));
  CHECK(cty_plausible(c, "OL100X"));
  CHECK(!cty_plausible(c, "OK2"));         /* no suffix */
  CHECK(!cty_plausible(c, "QK2ZAW"));      /* no such prefix */
  CHECK(!cty_plausible(c, "OKZAW"));       /* no digit */
  CHECK(!cty_plausible(c, "599"));
  CHECK(!cty_plausible(c, "VERSION"));
  CHECK(!cty_plausible(c, "OK2ZAWXY"));    /* suffix too long */
  cty_free(c);

  const char *scp = "test_db.scp", *hist = "test_db_hist.txt", *lotw = "test_db_lotw.csv";
  write_file(scp, "# comment\nOK2ZAW\nK5VFY\nDL1ABC\n");
  write_file(hist, "# CQWWRTTY\n!!Order!!,Name,Call,CqZone\nJAN,OK2ZAW,15\nBOB;W1XYZ;5\nX,ok1hra,15\n");
  write_file(lotw, "OK1ABC,2026-11-01,10:00:00\nW9OLD,2019-01-01,10:00:00\nK5VFY,2026-12-01,01:02:03\n");
  ScpBuild *b = scpb_new();
  CHECK(scpb_add_scp(b, scp) == 3);
  CHECK(scpb_add_history(b, hist) == 3);
  CHECK(scpb_add_lotw(b, lotw, "2024-12-10") == 2);
  CHECK(scpb_add_scp(b, "no-such-file.scp") == -1);
  Scp *s = scpb_finish(b);
  CHECK(scp_count(s) == 6);
  CHECK(scp_has(s, "OK2ZAW") == (SCP_SRC_SCP | SCP_SRC_HIST));
  CHECK(scp_has(s, "K5VFY") == (SCP_SRC_SCP | SCP_SRC_LOTW));
  CHECK(scp_has(s, "OK1HRA") == SCP_SRC_HIST);
  CHECK(scp_has(s, "W1XYZ") == SCP_SRC_HIST);
  CHECK(scp_has(s, "OK1ABC") == SCP_SRC_LOTW);
  CHECK(!scp_has(s, "W9OLD"));
  CHECK(!scp_has(s, "JAN"));
  CHECK(scp_count_src(s, SCP_SRC_SCP) == 3 && scp_count_src(s, SCP_SRC_HIST) == 3 && scp_count_src(s, SCP_SRC_LOTW) == 2);
  scp_free(s);
  Scp *old = scp_load(scp);
  CHECK(old && scp_count(old) == 3 && scp_has(old, "DL1ABC") == SCP_SRC_SCP);
  scp_free(old);
  remove(scp); remove(hist); remove(lotw);
  printf(fails ? "%d failed\n" : "all passed\n", fails);
  return fails != 0;
}
