# ROdin - lê os ajustes da placa NVIDIA que valem para um jogo (NVAPI, a interface oficial que vem com o driver).
# SÓ LEITURA: nenhuma função que grava no driver é carregada aqui. Roda num processo separado; se o driver travar, o ROdin continua.
# Entrada: caminho do .exe em base64. Saída: uma linha JSON. Estruturas e códigos: github.com/NVIDIA/nvapi (MIT).
param([string]$Alvo, [string]$Dll = '')
$ErrorActionPreference = 'Stop'
$codigo = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
public static class RodinNv {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryEx(string f, IntPtr r, uint fl);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr DQuery(uint id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D0();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DErr(int s, IntPtr txt);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DCria(out IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D1(IntPtr s);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DPerfil(IntPtr s, out IntPtr p);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DAcha(IntPtr s, IntPtr nome, out IntPtr p, IntPtr app);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DInfo(IntPtr s, IntPtr p, IntPtr info);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int DLe(IntPtr s, IntPtr p, uint id, IntPtr set);
    const int TXT = 4096, SET = 12320, APP = 20492, PER = 4116;   // tamanhos das estruturas da NVAPI (NVDRS_SETTING_V1, APPLICATION_V4, PROFILE_V1)
    static DQuery q; static DErr err;
    static T F<T>(uint id) where T : class { IntPtr p = q(id); if (p == IntPtr.Zero) throw new Exception("este driver não tem a função 0x" + id.ToString("X8")); return (T)(object)Marshal.GetDelegateForFunctionPointer(p, typeof(T)); }
    static IntPtr Mem(int n) { IntPtr p = Marshal.AllocHGlobal(n); Marshal.Copy(new byte[n], 0, p, n); return p; }
    static string Erro(int s) { IntPtr t = Mem(64); try { if (err != null) err(s, t); return (Marshal.PtrToStringAnsi(t) + " (" + s + ")").Trim(); } finally { Marshal.FreeHGlobal(t); } }
    public static string Perfil = ""; public static bool Conhecido = false;
    // cada linha: id;achou;valor;local;predefinido
    public static List<string> Ler(string dll, string exe, uint[] ids) {
        List<string> r = new List<string>();
        IntPtr h = LoadLibraryEx(dll, IntPtr.Zero, 0x00000100 | 0x00000800); if (h == IntPtr.Zero) throw new Exception("o driver da NVIDIA não está instalado neste PC");
        IntPtr pq = GetProcAddress(h, "nvapi_QueryInterface"); if (pq == IntPtr.Zero) throw new Exception("driver da NVIDIA muito antigo");
        q = (DQuery)Marshal.GetDelegateForFunctionPointer(pq, typeof(DQuery));
        try { err = F<DErr>(0x6c2d048c); } catch { }
        int s = F<D0>(0x0150e828)(); if (s != 0) throw new Exception("o driver respondeu: " + Erro(s));
        IntPtr ses = IntPtr.Zero, nome = IntPtr.Zero, app = IntPtr.Zero, info = IntPtr.Zero, st = IntPtr.Zero;
        try {
            s = F<DCria>(0x0694d52e)(out ses); if (s != 0) throw new Exception("não abriu os perfis: " + Erro(s));
            s = F<D1>(0x375dbd6b)(ses); if (s != 0) throw new Exception("não leu os perfis: " + Erro(s));
            nome = Mem(TXT); byte[] b = Encoding.Unicode.GetBytes(exe.Replace('\\', '/')); if (b.Length > TXT - 2) throw new Exception("o caminho do jogo é longo demais"); Marshal.Copy(b, 0, nome, b.Length);
            app = Mem(APP); Marshal.WriteInt32(app, APP | (4 << 16)); IntPtr per = IntPtr.Zero;
            s = F<DAcha>(0xeee566b2)(ses, nome, out per, app); Conhecido = s == 0;
            if (s == -166) { s = F<DPerfil>(0x617bff9f)(ses, out per); if (s != 0 || per == IntPtr.Zero) s = F<DPerfil>(0xda8466a0)(ses, out per); }   // jogo sem perfil: vale o ajuste geral
            if (s != 0) throw new Exception("não achou o perfil: " + Erro(s));
            info = Mem(PER); Marshal.WriteInt32(info, PER | (1 << 16)); if (F<DInfo>(0x61cd6fd6)(ses, per, info) == 0) Perfil = Marshal.PtrToStringUni(new IntPtr(info.ToInt64() + 4));
            DLe le = F<DLe>(0x73bf8338); st = Mem(SET);
            foreach (uint id in ids) {
                Marshal.Copy(new byte[SET], 0, st, SET); Marshal.WriteInt32(st, SET | (1 << 16)); s = le(ses, per, id, st);
                if (s == -160) { r.Add(id + ";0;0;3;1"); continue; }
                if (s != 0) { r.Add(id + ";-1;0;0;0"); continue; }
                if (Marshal.ReadInt32(st, 4104) != 0) { r.Add(id + ";-1;0;0;0"); continue; }   // só os de número (DWORD)
                r.Add(id + ";1;" + (uint)Marshal.ReadInt32(st, 8220) + ";" + Marshal.ReadInt32(st, 4108) + ";" + (Marshal.ReadInt32(st, 4112) != 0 ? 1 : 0));
            }
        } finally {
            if (ses != IntPtr.Zero) try { F<D1>(0xdad9cff8)(ses); } catch { }
            try { F<D0>(0xd22bdd7e)(); } catch { }
            foreach (IntPtr p in new IntPtr[] { nome, app, info, st }) if (p != IntPtr.Zero) Marshal.FreeHGlobal(p);
        }
        return r;
    }
}
'@
$o = @{ Ok = $false; Erro = ''; Perfil = ''; Conhecido = $false; V = @() }
try {
    $exe = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Alvo))
    if (-not $Dll) { $Dll = Join-Path ([Environment]::SystemDirectory) 'nvapi64.dll' }
    if (-not (Test-Path -LiteralPath $Dll)) { throw 'o driver da NVIDIA não está instalado neste PC' }
    Add-Type -TypeDefinition $codigo
    $ids = [uint32[]](0x1057EB71L, 0x10835002L, 0x00CE2691L, 0x20C1221EL, 0x00A879CFL, 0x007BA09EL, 0x10A879CFL, 0x10E41E01L, 0x10E41DF3L)
    $o.V = @([RodinNv]::Ler($Dll, $exe, $ids)); $o.Perfil = [RodinNv]::Perfil; $o.Conhecido = [RodinNv]::Conhecido; $o.Ok = $true
} catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $o.Erro = $e.Message }
# só ASCII na saída, para o acento não depender da página de código do console
$j = ConvertTo-Json -InputObject $o -Compress -Depth 4
[Console]::Out.WriteLine('RODINNV:' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)))
