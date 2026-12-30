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
    if (!strcmp(ser, "FORA")) { fprintf(stderr, "adb: device 'FORA' not found\n"); return 1; } int tv = !strncmp(ser, "TV", 2) || !strncmp(ser, "192.168.16.40", 13); le(); char *q = s; if (!strncmp(q, "shell ", 6)) q += 6;
#define TEM(x) (strstr(q, x) != 0)
    /* sem aparelho escolhido: procurar, parear e conectar. O relogio (RELOGIO) so aparece depois de conectado */
#define RELOGIO "192.168.16.20:41000"
    if (!*ser) {
        if (TEM("devices")) { printf("List of devices attached\n"); if (!*pega("celcai", "")) printf("CEL1 device product:e3q model:SM_S928B transport_id:1\n"); if (*pega("celcon", "")) printf("192.168.16.30:5000 device product:e3q model:SM_S928B transport_id:3\n"); if (*pega("celmdns", "")) printf("adb-SNCEL-abc (2)._adb-tls-connect._tcp device product:e3q model:SM_S928B transport_id:7\n"); if (*pega("tvcon", "")) printf("192.168.16.40:5555 device product:t model:TV transport_id:4\n"); if (*pega("relcon", "")) printf(RELOGIO " device product:x model:SM_L705F transport_id:2\n"); }
        else if (!strncmp(s, "pair ", 5)) { if (strstr(s, "123456")) { poe("par", "1"); puts("Successfully paired to 192.168.16.20:37001 [guid=adb-SNREL-x]"); } else puts("Failed: Wrong password or connection was dropped."); }
        else if (TEM("mdns services")) { puts("List of discovered mdns services"); if (*pega("par", "")) puts("adb-SNREL-abc\t_adb-tls-connect._tcp\t" RELOGIO); }
        else if (!strncmp(s, "connect 192.168.16.30", 21) && !*pega("celoff", "")) { poe("celcon", "1"); puts("connected to 192.168.16.30:5000"); }
        else if (!strncmp(s, "connect 192.168.16.40", 21)) { poe("tvcon", "1"); puts("connected to 192.168.16.40:5555"); }
        else if (!strncmp(s, "connect ", 8)) { if (strstr(s, RELOGIO) && *pega("par", "")) { poe("relcon", "1"); puts("connected to " RELOGIO); } else printf("failed to connect to '%s'\n", s + 8); }
        else if (!strncmp(s, "disconnect ", 11)) { if (strstr(s, "192.168.16.30")) poe("celcon", ""); else if (strstr(s, "adb-SNCEL")) poe("celmdns", *pega("teima", "") ? "1" : ""); else if (strstr(s, "192.168.16.40")) poe("tvcon", ""); else poe("relcon", ""); if (*pega("teima", "")) poe("teima", ""); puts("disconnected"); }
        return 0;
    }
    /* instalar APK: o nome do arquivo escolhe a resposta; "caiu" derruba o aparelho no meio */
    if ((!strcmp(ser, "CEL1") && *pega("celcai", "")) || (!strncmp(ser, "192.168.16.20", 13) && !*pega("relcon", ""))) { fprintf(stderr, "adb: device '%s' not found\n", ser); return 1; }
    if (!strcmp(s, "get-state")) { puts("device"); return 0; }
    /* que aparelho e: "forma" escolhe tablet, dobravel, TV Box com Android de tablet (caixa) ou TV Box com Android TV (caixatv) */
    if (strncmp(ser, "192.168.16.20", 13)) { const char *fo = pega("forma", ""); int cx = !strcmp(fo, "caixa"), cxtv = !strcmp(fo, "caixatv");
      if (TEM("build.characteristics")) { puts(tv || cxtv ? "tv,nosdcard" : cx || !strcmp(fo, "tabletcar") ? "tablet" : "nosdcard"); return 0; }
      if (TEM("list features")) { puts("feature:android.hardware.wifi"); if (tv || cxtv) puts("feature:android.software.leanback"); else if (!cx) puts("feature:android.hardware.touchscreen"); if (!strcmp(fo, "dobravel")) puts("feature:android.hardware.sensor.hinge_angle"); return 0; }
      if (TEM("ro.hdmi")) { puts(cx || cxtv ? "4" : tv ? "0" : ""); return 0; }
      if (TEM("wm size")) { puts(!strcmp(fo, "tablet") ? "Physical size: 1600x2560\nPhysical density: 320" : !strcmp(fo, "dobravel") ? "Physical size: 1968x2184\nPhysical density: 420" : cx ? "Physical size: 1920x1080\nPhysical density: 240" : "Physical size: 1440x3120\nPhysical density: 560\nOverride density: 480"); return 0; }
      if ((cx || cxtv) && !strcmp(q, "dumpsys battery")) { puts("Current Battery Service state:\n  AC powered: true\n  present: false\n  level: 100"); return 0; }
      if (*fo && TEM("ro.product.model")) { puts(cx || cxtv ? "H96 Max" : "SM-X716B"); return 0; }
      if (*fo && TEM("device_name")) { puts("Galaxy Tab S9"); return 0; }
      if (TEM("dumpsys thermalservice") && cx) return 0;
      if (TEM("/sys/class/thermal")) { puts("soc-thermal 86500\ngpu-thermal 61000\nquebrado -40"); return 0; } }
    if (TEM("versionName")) { char k[200] = "v_", *d = strstr(s, "package "); if (d) sscanf(d, "package %150s", k + 2); if (*pega(k, "")) printf("    versionName=%s\n", pega(k, "")); return 0; }
    if (TEM("monkey -p")) { puts(TEM("semtela") || (tv && !TEM("LEANBACK")) ? "** No activities found to run, monkey aborted." : "Events injected: 1"); return 0; }
    if (!strncmp(s, "install -r", 10)) {
        if (TEM("caiu") && !*pega("jacaiu", "")) { poe("jacaiu", "1"); poe("celcai", "1"); poe("relcon", ""); fprintf(stderr, "adb: failed to get feature set: device offline\n"); return 1; }
        if (TEM("assina") && !*pega("removido", "")) printf("Performing Streamed Install\nadb: failed to install %s: Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package com.teste.assina signatures do not match newer version; ignoring!]\n", s);
        else if (TEM("espaco")) puts("Performing Streamed Install\nadb: failed to install x.apk: Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]"); else if (TEM("sdk") || TEM("ruim")) puts("Failure [INSTALL_FAILED_OLDER_SDK: Requires newer sdk version #40 (current version is #36)]");
        else { poe(TEM("assina") ? "v_com.teste.assina" : TEM("outro") ? "v_com.teste.outro" : "v_com.teste.app", "1.4"); puts("Performing Streamed Install\nSuccess"); }
        return 0;
    }
    if (TEM("pm uninstall com.teste.assina")) { poe("removido", "1"); puts("Success"); return 0; }
    if (!strncmp(ser, "192.168.16.20", 13)) {
        if (!*pega("relcon", "")) { fprintf(stderr, "adb: device '%s' not found\n", ser); return 1; }
        if (TEM("characteristics")) puts("nosdcard,watch"); else if (TEM("ro.serialno")) puts("SNREL"); else if (TEM("ro.product.model")) puts("SM-L705F"); else if (TEM("marketname") || TEM("marketing_name")) puts(""); else if (TEM("version.release")) puts("16"); else if (TEM("security_patch")) puts("2026-11-01"); else if (TEM("list features")) puts("feature:android.hardware.type.watch");
        else if (TEM("/proc/uptime")) puts("200000.10 9.0"); else if (TEM("/proc/meminfo")) puts("MemTotal:        1980000 kB\nMemFree: 90000 kB\nMemAvailable:     655360 kB"); else if (TEM("df -k")) puts("Filesystem      1K-blocks      Used Available Use% Mounted on\n/dev/block/dm-9 25165824 6291456 18874368 26% /data");
        else if (TEM("dumpsys battery")) puts("Current Battery Service state:\n  level: 72\n  temperature: 308\n  health: 2\n  present: true");
        else if (TEM("diskstats")) puts("Package Names: [\"com.mapas.pulso\",\"com.musica.player\",\"com.mostrador.esporte\",\"com.android.systemui\"]\nApp Sizes: [90000000,50000000,22000000,99]\nApp Data Sizes: [10000000,10000000,1000000,1]");
        else if (TEM("usagestats")) puts("      package=com.mapas.pulso totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-12-25 08:00:00\"\n      package=com.musica.player totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-12-19 10:00:00\"\n      package=com.musica.player totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-11-02 10:00:00\"");
        else if (TEM("packages -3")) { puts("package:com.mapas.pulso\npackage:com.musica.player"); if (!*pega("semmostrador", "")) puts("package:com.mostrador.esporte"); }
        else if (TEM("uninstall com.mostrador")) { poe("semmostrador", "1"); puts("Success"); } else if (TEM("uninstall")) puts("Failure [DELETE_FAILED_INTERNAL_ERROR]"); else if (!strncmp(s, "install", 7)) puts(TEM("ruim") ? "Failure [INSTALL_FAILED_OLDER_SDK: x]" : "Performing Streamed Install\nSuccess");
        else if (!strncmp(s, "pull ", 5)) { FILE *f = fopen(strstr(s, ".png ") + 5, "wb"); if (f) { fputs("png", f); fclose(f); } } else if (!strcmp(s, "reboot")) poe("relcon", "");
        return 0;
    }
    if (!strcmp(q, "getprop")) { int ve = *pega("velho", ""); printf("[ro.product.manufacturer]: [%s]\n[ro.product.model]: [%s]\n[ro.build.version.release]: [%s]\n[ro.build.version.sdk]: [36]\n[ro.build.display.id]: [BP2A.1]\n[ro.soc.model]: [SM8650]\n[ro.build.version.security_patch]: [%s]\n", tv ? "Toshiba" : "samsung", tv ? "65M550" : "SM-S928B", tv ? "11" : "17", tv ? "2022-05-01" : pega("patch", ve ? "2026-03-01" : "2026-12-01")); return 0; }
    if (TEM("cycle_count")) { puts("312"); return 0; } if (TEM("+100M")) { puts("5120\t/sdcard/Movies/viagem longa.mp4\n230\t/sdcard/Download/jogo.apk"); return 0; } if (TEM("device_name")) { puts("Galaxy S24 Ultra"); return 0; }
    const char *cena = pega("cena", "1");
    if (TEM("rodin_bs.txt")) {
        if (TEM("Amount discharged")) puts(*cena == '3' ? "  Time on battery: 20m 3s 1ms (100.0%) realtime, 20m 3s 1ms (100.0%) uptime\n  Time on battery screen off: 5m 0s 0ms (25.0%) realtime, 1m 0s 0ms (5.0%) uptime\n  Screen on: 15m 3s 1ms (75.0%) 3x, Interactive: 15m 0s 0ms (75.0%)\n    Amount discharged while screen on: 2\n    Amount discharged while screen off: 0"
            : *cena == '2' ? "  Time on battery: 13h 0m 0s 0ms (100.0%) realtime, 9h 0m 0s 0ms (69.0%) uptime\n  Time on battery screen off: 9h 0m 0s 0ms (69.0%) realtime, 4h 0m 0s 0ms (30.0%) uptime\n  Screen on: 4h 0m 0s 0ms (31.0%) 80x, Interactive: 4h 0m 0s 0ms (31.0%)\n    Amount discharged while screen on: 38\n    Amount discharged while screen off: 18"
            : "  Time on battery: 14h 0m 12s 762ms (100.0%) realtime, 10h 4m 4s 762ms (70.0%) uptime\n  Time on battery screen off: 9h 50m 0s 0ms (70.0%) realtime, 5h 0m 0s 0ms (35.0%) uptime\n  Screen on: 4h 10m 12s 762ms (29.8%) 91x, Interactive: 4h 9m 0s 0ms (29.7%)\n    Amount discharged (lower bound): 62\n    Amount discharged while screen on: 45\n    Amount discharged while screen off: 17");
        else if (TEM("Estimated power use")) puts(*cena == '3' ? "  Estimated power use (mAh):\n    Capacity: 4855, Computed drain: 60, actual drain: 50-97" : "  Estimated power use (mAh):\n    Capacity: 4855, Computed drain: 2100, actual drain: 2050-2100\n    Global\n      screen: 690 apps: 690 duration: 4h 10m 12s 762ms\n      cpu: 700 apps: 650\n      bluetooth: 21.0 apps: 3.0\n      mobile_radio: 380 apps: 200\n      wifi: 42.0 apps: 30.0\n      ambient_display: 105 apps: 0 duration: 9h 0m\n      wakelock: 63.0 apps: 60.0\n    (on battery, screen on)\n      screen: 9999 apps: 1");
        else if (TEM("UID u0a")) puts(*cena == '3' ? "    Capacity: 4855, Computed drain: 60, actual drain: 50-97" : "    Capacity: 4855, Computed drain: 2100, actual drain: 2050-2100\n    UID u0a301: 260 fg: 12.5 bg: 231 ( cpu=100 )\n    UID u0a302: 140 fg: 10 bg: 126 cached: 4.0 ( cpu=40 )\n    UID u0a303: 300 fg: 20 bg: 280 ( cpu=100 )\n    UID u0a304: 500 fg: 480 bg: 20 ( screen=300 )");
        else if (TEM("Phone signal levels")) puts(*cena == '3' ? "  Phone signal levels:\n     great 20m 3s 1ms (100%) 1x" : "  Phone signal levels:\n     none 20m 0s 0ms (2.4%) 3x\n     poor 3h 0m 0s 0ms (21.4%) 40x\n     moderate 4h 0m 0s 0ms (28.6%) 60x\n     good 6h 40m 12s 762ms (47.6%) 50x");
        return 0;
    }
    if (TEM("dumpsys display")) { puts("fps=120.00001\nfps=60.000004\nfps=24.0"); return 0; }
    if (TEM("ro.serialno")) puts(tv ? "SNTV" : "SNCEL"); else if (TEM("ro.product.model")) puts(tv ? "65M550" : "SM-S928B"); else if (TEM("version.release")) puts(tv ? "11" : "16"); else if (TEM("security_patch")) puts(tv ? "2022-05-01" : "2026-12-01");
    else if (TEM("/proc/uptime")) puts(tv ? "1900800.11 100.0" : *pega("velho", "") ? "800000.55 100.0" : "90000.55 100.0"); else if (TEM("/proc/meminfo")) printf("MemTotal:       %s kB\nMemFree:          200000 kB\nMemAvailable:    %s kB\n", tv ? "1990000" : "11500000", tv ? (*pega("morto", "") ? "520000" : "210000") : "3250000");
    else if (TEM("df -k")) printf("Filesystem      1K-blocks      Used Available Use%% Mounted on\n/dev/block/dm-60 %s %s %s 85%% /data\n", tv ? "11000000" : "235000000", tv ? "9800000" : "195000000", *pega("limpo", "") ? (tv ? "1900000" : "42100000") : (tv ? "1100000" : "39900000"));
    else if (TEM("dumpsys battery") && !TEM("batterystats")) puts("Current Battery Service state:\n  AC powered: false\n  level: 71\n  temperature: 338\n  health: 2\n  status: 3\n  voltage: 4012\n  Charge counter: 3344000\n  technology: Li-ion\n  mSavedBatteryAsoc: 96");
    else if (TEM("batterystats")) puts("    Capacity: 4855, Computed drain: 2100, actual drain: 2050-2100\n    UID u0a301: 260 fg: 12.5 bg: 231 ( cpu=100 )\n    UID u0a302: 140 fg: 10 bg: 126 cached: 4.0 ( cpu=40 )\n    UID u0a303: 300 fg: 20 bg: 280 ( cpu=100 )\n    UID u0a304: 500 fg: 480 bg: 20 ( screen=300 )\n    UID u0a305: 90 ( cpu=90 )");
    else if (TEM("packages -U")) puts("package:com.facebook.katana uid:10301\npackage:com.shopee.br uid:10302\npackage:com.whatsapp uid:10303\npackage:com.google.android.youtube uid:10304");
    else if (TEM("diskstats")) puts("Latency: 1ms\nPackage Names: [\"com.jogo.velho\",\"com.loja.antiga\",\"com.nu.production\"]\nApp Sizes: [2000000000,300000000,90000000]\nApp Data Sizes: [900000000,20000000,1000]\nCache Sizes: [1200000000,900000000,150000000]");
    else if (TEM("packages -d")) { char *p = strstr(q, "-d ") + 3; sprintf(a, "desat %s", p); if (*pega(a, "")) printf("package:%s\n", p); }
    else if (TEM("packages -3")) puts("package:com.jogo.velho\npackage:com.loja.antiga\npackage:com.nu.production"); else if (TEM("default_input_method")) puts("com.samsung.android.honeyboard/.service.HoneyBoardService");
    else if (TEM("usagestats")) puts("      package=com.jogo.velho totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-05-01 10:00:00\"\n      package=com.loja.antiga totalTimeUsed=\"00:10\" lastTimeUsed=\"2026-08-01 10:00:00\"");
    else if (sscanf(q, "settings get %99s %99s", a, b) == 2) { char k[220]; sprintf(k, "%s %s", a, b); const char *p = "null"; if (!strcmp(b, "screen_off_timeout")) p = tv ? "2147483647" : "600000"; if (!strcmp(b, "wifi_scan_always_enabled")) p = "1"; if (!strcmp(b, "adaptive_battery_management_enabled")) p = "1"; if (strstr(b, "animation_scale")) p = "1.0"; if (!strcmp(b, "refresh_rate_mode")) p = "1"; if (!strcmp(b, "screen_brightness")) p = "209"; if (!strcmp(b, "screen_brightness_mode")) p = "0"; if (!strcmp(b, "aod_mode")) p = "1"; if (!strcmp(b, "aod_tap_to_show_mode")) p = "0"; puts(pega(k, p)); }
    else if (TEM("settings put")) { char k[220], x[80]; if (sscanf(q, "settings put %99s %99s %79s", a, b, x) == 3) { sprintf(k, "%s %s", a, b); if (strcmp(b, "wifi_scan_always_enabled")) poe(k, x); } }
    else if (TEM("settings delete")) { char k[220]; sscanf(q, "settings delete %99s %99s", a, b); sprintf(k, "%s %s", a, b); poe(k, "null"); puts("Deleted 1 rows"); }
    else if (TEM("appops get")) { sscanf(strstr(q, "--user 0 ") + 9, "%99s", a); sprintf(b, "op %s", a); const char *p = pega(b, ""); if (*p) printf("RUN_ANY_IN_BACKGROUND: %s\n", p); else puts("No operations.\nDefault mode: allow"); }
    else if (TEM("appops set")) { char x[80]; sscanf(strstr(q, "--user 0 ") + 9, "%99s RUN_ANY_IN_BACKGROUND %79s", a, x); sprintf(b, "op %s", a); poe(b, x); }
    else if (TEM("disable-user")) { sprintf(b, "desat %s", strstr(q, "--user 0 ") + 9); poe(b, "1"); puts("new state: disabled-user"); } else if (TEM("pm enable")) { sprintf(b, "desat %s", strstr(q, "--user 0 ") + 9); poe(b, ""); puts("new state: enabled"); }
    else if (TEM("trim-caches")) poe("limpo", "1"); else if (TEM("kill-all")) poe("morto", "1"); else if (TEM("wifi")) puts("RSSI: -52");
    return 0;
}
