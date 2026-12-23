# ROdin - muda ajustes da placa NVIDIA só no perfil de um jogo (NVAPI, a interface oficial que vem com o driver).
# Regras: só os cinco ajustes da lista, só em jogo que já tem perfil, nunca no ajuste geral do PC; confere antes, grava, lê de novo e, se não ficou certo, devolve o que era.
# Roda num processo separado. Entrada: .exe em base64 e pedido em base64 (JSON). Saída: uma linha JSON.
param([string]$Alvo, [string]$Pedido, [string]$Dll = '')
$ErrorActionPreference = 'Stop'
$codigo = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class RodinNvG {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryEx(string f, IntPtr r, uint fl);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr DQuery(uint id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D0();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DErr(int s, IntPtr txt);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DCria(out IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D1(IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DAcha(IntPtr s, IntPtr nome, out IntPtr p, IntPtr app);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DLe(IntPtr s, IntPtr p, uint id, IntPtr set);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DPoe(IntPtr s, IntPtr p, IntPtr set);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DTira(IntPtr s, IntPtr p, uint id);
    const int TXT = 4096, SET = 12320, APP = 20492;
    static DQuery q; static DErr err; static IntPtr ses, per, st; static string exe;
    static T F<T>(uint id) where T : class { IntPtr p = q(id); if (p == IntPtr.Zero) throw new Exception("este driver não tem a função 0x" + id.ToString("X8")); return (T)(object)Marshal.GetDelegateForFunctionPointer(p, typeof(T)); }
    static IntPtr Mem(int n) { IntPtr p = Marshal.AllocHGlobal(n); Marshal.Copy(new byte[n], 0, p, n); return p; }
    static string Erro(int s) { if (s == -137) return "o Windows não deu permissão (-137)"; IntPtr t = Mem(64); try { if (err != null) err(s, t); return (Marshal.PtrToStringAnsi(t) + " (" + s + ")").Trim(); } finally { Marshal.FreeHGlobal(t); } }
    static void V(int s, string o) { if (s != 0) throw new Exception(o + ": " + Erro(s)); }
    public static void Inicia(string dll, string alvo) {
        exe = alvo; IntPtr h = LoadLibraryEx(dll, IntPtr.Zero, 0x00000100 | 0x00000800); if (h == IntPtr.Zero) throw new Exception("o driver da NVIDIA não está instalado neste PC");
        IntPtr pq = GetProcAddress(h, "nvapi_QueryInterface"); if (pq == IntPtr.Zero) throw new Exception("driver da NVIDIA muito antigo");
        q = (DQuery)Marshal.GetDelegateForFunctionPointer(pq, typeof(DQuery)); try { err = F<DErr>(0x6c2d048c); } catch { }
        V(F<D0>(0x0150e828)(), "o driver respondeu"); st = Mem(SET);
    }
    // sessão nova: o que vier daqui está gravado de verdade
    public static void Abre() {
        Fecha(); V(F<DCria>(0x0694d52e)(out ses), "não abriu os perfis"); V(F<D1>(0x375dbd6b)(ses), "não leu os perfis");
        IntPtr nome = Mem(TXT), app = Mem(APP);
        try { byte[] b = Encoding.Unicode.GetBytes(exe.Replace('\\', '/')); if (b.Length > TXT - 2) throw new Exception("o caminho do jogo é longo demais"); Marshal.Copy(b, 0, nome, b.Length); Marshal.WriteInt32(app, APP | (4 << 16));
            int s = F<DAcha>(0xeee566b2)(ses, nome, out per, app); if (s == -166) throw new Exception("este jogo não tem perfil na NVIDIA"); V(s, "não achou o perfil"); }
        finally { Marshal.FreeHGlobal(nome); Marshal.FreeHGlobal(app); }
    }
    public static void Fecha() { if (ses != IntPtr.Zero) { try { F<D1>(0xdad9cff8)(ses); } catch { } ses = IntPtr.Zero; } }
    // achou;valor;local;predefinido (igual ao leitor)
    public static string Le(uint id) {
        Marshal.Copy(new byte[SET], 0, st, SET); Marshal.WriteInt32(st, SET | (1 << 16)); int s = F<DLe>(0x73bf8338)(ses, per, id, st);
        if (s == -160) return "0;0;3;1"; V(s, "não leu o ajuste"); if (Marshal.ReadInt32(st, 4104) != 0) throw new Exception("o ajuste não é um número neste driver");
        return "1;" + (uint)Marshal.ReadInt32(st, 8220) + ";" + Marshal.ReadInt32(st, 4108) + ";" + (Marshal.ReadInt32(st, 4112) != 0 ? 1 : 0);
    }
    public static void Poe(uint id, uint v) {
        Marshal.Copy(new byte[SET], 0, st, SET); Marshal.WriteInt32(st, SET | (1 << 16)); Marshal.WriteInt32(st, 4100, (int)id); Marshal.WriteInt32(st, 4104, 0); Marshal.WriteInt32(st, 8220, (int)v);
        V(F<DPoe>(0x577dd202)(ses, per, st), "o driver não aceitou o ajuste");
    }
    public static void Tira(uint id) { int s = F<DTira>(0xe4a26362)(ses, per, id); if (s != -160) V(s, "o driver não tirou o ajuste"); }
    public static void Salva() { V(F<D1>(0xfcbc7e14)(ses), "o driver não gravou"); }
}
'@
$o = @{ Ok = $false; Erro = ''; Volta = @(); Feito = $false }
function Faz($l) { foreach ($m in $l) { if ($null -eq $m.V) { [RodinNvG]::Tira([uint32]$m.I) } else { [RodinNvG]::Poe([uint32]$m.I, [uint32]$m.V) } } }
# próprio = gravado neste perfil pela pessoa (não veio pronto da NVIDIA)
function Test-Proprio([string]$s) { $p = $s -split ';'; $p[0] -eq '1' -and $p[2] -eq '0' -and $p[3] -eq '0' }
function Test-Ficou($l) { foreach ($m in $l) { $s = [RodinNvG]::Le([uint32]$m.I); $p = $s -split ';'; if ($null -eq $m.V) { if (Test-Proprio $s) { return $false } } elseif ($p[0] -ne '1' -or $p[2] -ne '0' -or [long]$p[1] -ne [long]$m.V) { return $false } }; $true }
try {
    $exe = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Alvo)); $x = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Pedido)) | ConvertFrom-Json; $ped = @($x.M)
    $pode = @{ 0x1057EB71L = 5L; 0x10835002L = 1023L; 0x00CE2691L = 0xffffffffL; 0x20C1221EL = 2L; 0x00A879CFL = 0xffffffffL }
    if (-not $ped.Count) { throw 'nada para mudar' }
    foreach ($m in $ped) { if (-not $pode.ContainsKey([long]$m.I)) { throw 'ajuste fora da lista do ROdin' }; if ($null -ne $m.V -and ([long]$m.V -lt 0 -or [long]$m.V -gt $pode[[long]$m.I])) { throw 'valor fora do que o ajuste aceita' } }
    if (-not $Dll) { $Dll = Join-Path ([Environment]::SystemDirectory) 'nvapi64.dll' }
    if (-not (Test-Path -LiteralPath $Dll)) { throw 'o driver da NVIDIA não está instalado neste PC' }
    Add-Type -TypeDefinition $codigo; [RodinNvG]::Inicia($Dll, $exe); [RodinNvG]::Abre()
    $volta = @(foreach ($m in $ped) { $s = [RodinNvG]::Le([uint32]$m.I); if ($m.Antes -and "$($m.Antes)" -ne $s) { throw 'os ajustes mudaram desde a leitura. Clique em Ler de novo' }; @{ I = [long]$m.I; V = $(if (Test-Proprio $s) { [long]($s -split ';')[1] } else { $null }) } })
    $erro = ''
    try { Faz $ped; [RodinNvG]::Salva(); $o.Feito = $true; [RodinNvG]::Abre(); if (-not (Test-Ficou $ped)) { $erro = 'o driver disse que gravou, mas o valor não ficou' } } catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $erro = $e.Message }
    if ($erro) {
        # só devolve se algo pode ter sido gravado; sem gravar, basta fechar a sessão
        if ($o.Feito) { try { [RodinNvG]::Abre(); if (-not (Test-Ficou $volta)) { Faz $volta; [RodinNvG]::Salva(); [RodinNvG]::Abre(); if (-not (Test-Ficou $volta)) { $erro += '. Não consegui devolver tudo: confira no NVIDIA App' } } } catch { $erro += '. Não consegui devolver tudo: confira no NVIDIA App' } }
        throw $erro
    }
    $o.Volta = $volta; $o.Ok = $true
} catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $o.Erro = $e.Message } finally { try { [RodinNvG]::Fecha() } catch {} }
$j = ConvertTo-Json -InputObject $o -Compress -Depth 5
[Console]::Out.WriteLine('RODINNV:' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)))
