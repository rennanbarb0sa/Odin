/* adb de mentira para o teste da analise: responde como um celular (CEL1) ou uma TV (TV1) e guarda o que foi mudado no arquivo de ADBFALSO */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static char ch[64][200], va[64][80]; static int n = 0;
static void le(void) { FILE *f = fopen(getenv("ADBFALSO") ? getenv("ADBFALSO") : "adbfalso.txt", "r"); char l[400]; if (!f) return; while (n < 64 && fgets(l, 400, f)) { char *t = strchr(l, '\t'); if (!t) continue; *t = 0; l[199] = 0; strcpy(ch[n], l); t[strcspn(t + 1, "\r\n") + 1] = 0; strncpy(va[n], t + 1, 79); n++; } fclose(f); }
static void grava(void) { FILE *f = fopen(getenv("ADBFALSO") ? getenv("ADBFALSO") : "adbfalso.txt", "w"); for (int i = 0; f && i < n; i++) fprintf(f, "%s\t%s\n", ch[i], va[i]); if (f) fclose(f); }
static const char *pega(const char *k, const char *p) { for (int i = 0; i < n; i++) if (!strcmp(ch[i], k)) return va[i]; return p; }
static void poe(const char *k, const char *v) { int i = 0; while (i < n && strcmp(ch[i], k)) i++; if (i == n) n++; strncpy(ch[i], k, 199); strncpy(va[i], v, 79); grava(); }
int main(int c, char **v) {
    char s[4000] = "", a[200], b[200], ser[80] = ""; int i = 1; if (c > 2 && !strcmp(v[1], "-s")) { strncpy(ser, v[2], 79); i = 3; } for (; i < c; i++) { strcat(s, v[i]); strcat(s, " "); } if (*s) s[strlen(s) - 1] = 0;
    if (!strcmp(ser, "FORA")) { fprintf(stderr, "adb: device 'FORA' not found\n"); return 1; } int tv = !strncmp(ser, "TV", 2); le(); char *q = s; if (!strncmp(q, "shell ", 6)) q += 6;
#define TEM(x) (strstr(q, x) != 0)
    if (TEM("ro.serialno")) puts(tv ? "SNTV" : "SNCEL"); else if (TEM("ro.product.model")) puts(tv ? "65M550" : "SM-S928B"); else if (TEM("version.release")) puts(tv ? "11" : "16"); else if (TEM("security_patch")) puts(tv ? "2022-05-01" : "2026-12-01");
    else if (TEM("/proc/uptime")) puts(tv ? "1900800.11 100.0" : "90000.55 100.0"); else if (TEM("/proc/meminfo")) printf("MemTotal:       %s kB\nMemFree:          200000 kB\nMemAvailable:    %s kB\n", tv ? "1990000" : "11500000", tv ? (*pega("morto", "") ? "520000" : "210000") : "3250000");
    else if (TEM("df -k")) printf("Filesystem      1K-blocks      Used Available Use%% Mounted on\n/dev/block/dm-60 %s %s %s 85%% /data\n", tv ? "11000000" : "235000000", tv ? "9800000" : "195000000", *pega("limpo", "") ? (tv ? "1900000" : "42100000") : (tv ? "1100000" : "39900000"));
    else if (TEM("dumpsys battery") && !TEM("batterystats")) puts("Current Battery Service state:\n  AC powered: false\n  level: 71\n  temperature: 338\n  health: 2\n  technology: Li-ion\n  mSavedBatteryAsoc: 96");
    else if (TEM("batterystats")) puts("    Capacity: 4855, Computed drain: 2100, actual drain: 2050-2100\n    UID u0a301: 260 fg: 12.5 bg: 231 ( cpu=100 )\n    UID u0a302: 140 fg: 10 bg: 126 cached: 4.0 ( cpu=40 )\n    UID u0a303: 300 fg: 20 bg: 280 ( cpu=100 )\n    UID u0a304: 500 fg: 480 bg: 20 ( screen=300 )\n    UID u0a305: 90 ( cpu=90 )");
    else if (TEM("packages -U")) puts("package:com.facebook.katana uid:10301\npackage:com.shopee.br uid:10302\npackage:com.whatsapp uid:10303\npackage:com.google.android.youtube uid:10304");
    else if (TEM("diskstats")) puts("Latency: 1ms\nPackage Names: [\"com.jogo.velho\",\"com.loja.antiga\",\"com.nu.production\"]\nApp Sizes: [2000000000,300000000,90000000]\nApp Data Sizes: [900000000,20000000,1000]\nCache Sizes: [1200000000,900000000,150000000]");
    else if (TEM("packages -d")) { char *p = strstr(q, "-d ") + 3; sprintf(a, "desat %s", p); if (*pega(a, "")) printf("package:%s\n", p); }
    else if (TEM("packages -3")) puts("package:com.jogo.velho\npackage:com.loja.antiga\npackage:com.nu.production"); else if (TEM("default_input_method")) puts("com.samsung.android.honeyboard/.service.HoneyBoardService");
    else if (TEM("usagestats")) puts("      package=com.jogo.velho totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-05-01 10:00:00\"\n      package=com.loja.antiga totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-08-01 10:00:00\"");
    else if (sscanf(q, "settings get %99s %99s", a, b) == 2) { char k[220]; sprintf(k, "%s %s", a, b); const char *p = "null"; if (!strcmp(b, "screen_off_timeout")) p = tv ? "2147483647" : "600000"; if (!strcmp(b, "wifi_scan_always_enabled")) p = "1"; if (!strcmp(b, "adaptive_battery_management_enabled")) p = "1"; if (strstr(b, "animation_scale")) p = "1.0"; puts(pega(k, p)); }
    else if (TEM("settings put")) { char k[220], x[80]; if (sscanf(q, "settings put %99s %99s %79s", a, b, x) == 3) { sprintf(k, "%s %s", a, b); if (strcmp(b, "wifi_scan_always_enabled")) poe(k, x); } }
    else if (TEM("settings delete")) { char k[220]; sscanf(q, "settings delete %99s %99s", a, b); sprintf(k, "%s %s", a, b); poe(k, "null"); puts("Deleted 1 rows"); }
    else if (TEM("appops get")) { sscanf(strstr(q, "--user 0 ") + 9, "%99s", a); sprintf(b, "op %s", a); const char *p = pega(b, ""); if (*p) printf("RUN_ANY_IN_BACKGROUND: %s\n", p); else puts("No operations.\nDefault mode: allow"); }
    else if (TEM("appops set")) { char x[80]; sscanf(strstr(q, "--user 0 ") + 9, "%99s RUN_ANY_IN_BACKGROUND %79s", a, x); sprintf(b, "op %s", a); poe(b, x); }
    else if (TEM("disable-user")) { sprintf(b, "desat %s", strstr(q, "--user 0 ") + 9); poe(b, "1"); puts("new state: disabled-user"); } else if (TEM("pm enable")) { sprintf(b, "desat %s", strstr(q, "--user 0 ") + 9); poe(b, ""); puts("new state: enabled"); }
    else if (TEM("trim-caches")) poe("limpo", "1"); else if (TEM("kill-all")) poe("morto", "1"); else if (TEM("wifi")) puts("RSSI: -52");
    return 0;
}
