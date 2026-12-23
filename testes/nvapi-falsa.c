/* Driver de mentira para o teste: responde como o nvapi64.dll, com as estruturas da documentacao oficial (github.com/NVIDIA/nvapi).
   Recusa qualquer estrutura com tamanho ou versao errada, do mesmo jeito que o driver de verdade. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
typedef uint32_t U; typedef uint16_t Txt[2048];
typedef struct { U len; uint8_t d[4096]; } Bin;
#pragma pack(push, 4)
typedef struct { U version; Txt name; U id; U type; U loc; U curPre; U preOk; union { U u; Bin b; Txt t; uint64_t q; } pre; union { U u; Bin b; Txt t; uint64_t q; } cur; } Setting;
#pragma pack(pop)
typedef struct { U version; U pre; Txt app, amigavel, launcher, arquivo; U bits; Txt cmd; } App;
typedef struct { U version; Txt nome; U gpu; U pre; U apps; U sets; } Perfil;
#define VER(T, n) (U)(sizeof(T) | ((n) << 16))
static int aberto = 0;
/* mudancas gravadas: ficam no arquivo de NVFALSA, para valer entre um processo e outro. m: 1 = valor proprio, 2 = tirado */
static struct { U id, m, v; } mud[16]; static int nm = 0; static void *ult = 0;
static void lemud(void) { nm = 0; char *f = getenv("NVFALSA"); FILE *a = f ? fopen(f, "r") : 0; if (!a) return; while (nm < 16 && fscanf(a, "%u %u %u", &mud[nm].id, &mud[nm].m, &mud[nm].v) == 3) nm++; fclose(a); }
static void guarda(U id, U m, U v) { int i = 0; while (i < nm && mud[i].id != id) i++; if (i == nm) nm++; mud[i].id = id; mud[i].m = m; mud[i].v = v; }
static int ini(void) { return 0; }
static int fim(void) { return 0; }
static int erro(int s, char *t) { strcpy(t, "NVAPI_FALSA"); return 0; }
static int cria(void **s) { *s = (void *)0x51; return 0; }
static int destroi(void *s) { return s == (void *)0x51 ? 0 : -1; }
static int carrega(void *s) { aberto = s == (void *)0x51; lemud(); return aberto ? 0 : -1; }
static int acha(void *s, uint16_t *n, void **p, App *a) {
    if (!aberto || a->version != VER(App, 4)) return -9;
    for (int i = 0; n[i]; i++) if (n[i] == '\\') return -5;            /* o driver espera barras normais */
    if (wcsstr((wchar_t *)n, L"/cod.exe")) { ult = *p = (void *)0x10; return 0; }
    if (wcsstr((wchar_t *)n, L"/recusa.exe")) { ult = *p = (void *)0x12; return 0; }
    if (wcsstr((wchar_t *)n, L"/mente.exe")) { ult = *p = (void *)0x13; return 0; }
    if (wcsstr((wchar_t *)n, L"/estranho.exe")) { *p = (void *)0x11; return 0; }
    if (wcsstr((wchar_t *)n, L"/trava.exe")) for (;;) ;
    if (wcsstr((wchar_t *)n, L"/cai.exe")) *(volatile int *)0 = 1;
    return -166;
}
static int geral(void *s, void **p) { *p = (void *)0x20; return 0; }
static int info(void *s, void *p, Perfil *i) { if (i->version != VER(Perfil, 1)) return -9; wcscpy((wchar_t *)i->nome, p == (void *)0x20 ? L"Base Profile" : L"Call of Duty: a\u00e7\u00e3o"); return 0; }
static int le(void *s, void *p, U id, Setting *x) {
    if (x->version != VER(Setting, 1)) return -9;
    x->id = id; x->type = 0; x->loc = 3; x->curPre = 1;
#define R(v, l, c) { x->cur.u = (v); x->loc = (l); x->curPre = (c); return 0; }
    if (p == (void *)0x11) { if (id == 0x1057EB71) R(77, 0, 0); if (id == 0x00CE2691) { x->type = 2; return 0; } if (id == 0x10835002) return -1; return -160; }
    if (p == (void *)0x20) { if (id == 0x00A879CF) R(0x47814940, 2, 0); if (id == 0x10835002) R(141, 1, 0); return -160; }
    for (int i = 0; i < nm; i++) if (mud[i].id == id) { if (mud[i].m == 1) R(mud[i].v, 0, 0); if (id == 0x1057EB71) R(5, 1, 0); if (id != 0x00CE2691) return -160; }
    switch (id) {
    case 0x1057EB71: R(1, 0, 0);            /* energia maxima, mudada so neste jogo */
    case 0x00CE2691: R(0xfffffff6, 0, 1);   /* veio pronta da NVIDIA para este jogo */
    case 0x00A879CF: R(0x08416747, 2, 0);   /* V-Sync desligado no ajuste geral */
    case 0x007BA09E: R(1, 0, 0);
    case 0x10E41E01: R(1, 0, 0);
    case 0x10E41DF3: R(11, 0, 0);
    }
    return -160;
}
static int poe(void *s, void *p, Setting *x) { if (x->version != VER(Setting, 1)) return -9; if (p == (void *)0x20) return -1; if (x->type != 0) return -5; guarda(x->id, 1, x->cur.u); return 0; }
static int tira(void *s, void *p, U id) { if (p == (void *)0x20) return -1; guarda(id, 2, 0); return 0; }
static int salva(void *s) { if (ult == (void *)0x12) return -137; if (ult == (void *)0x13) return 0; char *f = getenv("NVFALSA"); FILE *a = f ? fopen(f, "w") : 0; if (!a) return -1; for (int i = 0; i < nm; i++) fprintf(a, "%u %u %u\n", mud[i].id, mud[i].m, mud[i].v); fclose(a); return 0; }
__declspec(dllexport) void *__cdecl nvapi_QueryInterface(U id) {
    switch (id) {
    case 0x0150e828: return ini; case 0xd22bdd7e: return fim; case 0x6c2d048c: return erro; case 0x0694d52e: return cria; case 0xdad9cff8: return destroi; case 0x375dbd6b: return carrega;
    case 0xeee566b2: return acha; case 0x617bff9f: return geral; case 0xda8466a0: return geral; case 0x61cd6fd6: return info; case 0x73bf8338: return le;
    case 0x577dd202: return poe; case 0xe4a26362: return tira; case 0xfcbc7e14: return salva;
    }
    return 0;
}
