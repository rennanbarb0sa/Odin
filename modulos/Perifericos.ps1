# =================================================================
#  PERIFÉRICOS DO ROdin
#  Sub-abas: Monitor, Mouse, Teclado, Som e headset, Controle e Webcam.
#  Cada uma tem um lado para testar e outro para configurar.
#  DPI, RGB, macros e equalizador ficam no programa da marca (o ROdin só detecta e abre).
# =================================================================

$PfCs = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
namespace PfNative {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int l, t, r, b; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct MONINFO { public int cb; public RECT mon; public RECT work; public int flags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dev; }

    // ---------------------------------------------------------------- Telas e modos de vídeo
    public static class Video {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DISPLAY_DEVICE {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public int StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra; public int dmFields;
            public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
            public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight; public int dmDisplayFlags; public int dmDisplayFrequency;
            public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType; public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevices(string dev, uint i, ref DISPLAY_DEVICE dd, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettingsEx(string dev, ref DEVMODE dm, IntPtr hwnd, uint flags, IntPtr lParam);
        static DEVMODE Novo() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }
        static DISPLAY_DEVICE NovoDD() { DISPLAY_DEVICE d = new DISPLAY_DEVICE(); d.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE)); return d; }
        // Cada tela ligada: { nome do dispositivo, nome do monitor, id do monitor, "1" se for a principal }
        public static List<string[]> Telas() {
            var r = new List<string[]>();
            for (uint i = 0; i < 32; i++) {
                var d = NovoDD(); if (!EnumDisplayDevices(null, i, ref d, 0)) break;
                if ((d.StateFlags & 1) == 0) continue;
                var m = NovoDD(); string nome = "", id = "";
                if (EnumDisplayDevices(d.DeviceName, 0, ref m, 1)) { nome = m.DeviceString; id = m.DeviceID; }
                r.Add(new string[] { d.DeviceName, nome, id, ((d.StateFlags & 4) != 0) ? "1" : "0" });
            }
            return r;
        }
        public static int[] Atual(string dev) { var d = Novo(); if (!EnumDisplaySettings(dev, -1, ref d)) return null; return new int[] { d.dmPelsWidth, d.dmPelsHeight, d.dmDisplayFrequency }; }
        public static List<int[]> Modos(string dev) {
            var r = new List<int[]>(); var d = Novo();
            for (int i = 0; i < 4000 && EnumDisplaySettings(dev, i, ref d); i++) { if (d.dmBitsPerPel < 32) continue; r.Add(new int[] { d.dmPelsWidth, d.dmPelsHeight, d.dmDisplayFrequency }); }
            return r;
        }
        // 0 = mudou; outro número = o Windows recusou
        public static int Mudar(string dev, int w, int h, int hz) {
            var d = Novo(); if (!EnumDisplaySettings(dev, -1, ref d)) return -100;
            d.dmPelsWidth = w; d.dmPelsHeight = h; d.dmDisplayFrequency = hz; d.dmFields = 0x80000 | 0x100000 | 0x400000;
            int t = ChangeDisplaySettingsEx(dev, ref d, IntPtr.Zero, 2, IntPtr.Zero); if (t != 0) return t;
            return ChangeDisplaySettingsEx(dev, ref d, IntPtr.Zero, 1, IntPtr.Zero);
        }
    }

    // ---------------------------------------------------------------- Brilho e contraste pelo cabo (DDC/CI)
    public static class Ddc {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct PHYS { public IntPtr h; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string d; }
        delegate bool EnumProc(IntPtr hMon, IntPtr hdc, ref RECT r, IntPtr data);
        [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr clip, EnumProc cb, IntPtr data);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr h, ref MONINFO mi);
        [DllImport("dxva2.dll")] static extern bool GetNumberOfPhysicalMonitorsFromHMONITOR(IntPtr h, out uint n);
        [DllImport("dxva2.dll")] static extern bool GetPhysicalMonitorsFromHMONITOR(IntPtr h, uint n, [Out] PHYS[] arr);
        [DllImport("dxva2.dll")] static extern bool DestroyPhysicalMonitors(uint n, PHYS[] arr);
        [DllImport("dxva2.dll")] static extern bool GetVCPFeatureAndVCPFeatureReply(IntPtr h, byte code, IntPtr type, out uint cur, out uint max);
        [DllImport("dxva2.dll")] static extern bool SetVCPFeature(IntPtr h, byte code, uint val);
        static IntPtr Achar(string dev) {
            IntPtr achou = IntPtr.Zero;
            EnumProc cb = delegate (IntPtr hm, IntPtr dc, ref RECT r, IntPtr d) {
                var mi = new MONINFO(); mi.cb = Marshal.SizeOf(typeof(MONINFO));
                if (GetMonitorInfo(hm, ref mi) && string.Equals(mi.dev, dev, StringComparison.OrdinalIgnoreCase)) { achou = hm; return false; }
                return true;
            };
            EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, cb, IntPtr.Zero);
            GC.KeepAlive(cb);
            return achou;
        }
        // código 0x10 = brilho, 0x12 = contraste. Devolve { atual, máximo } ou null
        public static int[] Ler(string dev, byte code) { return Usar(dev, code, -1); }
        public static bool Gravar(string dev, byte code, int v) { return Usar(dev, code, v) != null; }
        static int[] Usar(string dev, byte code, int novo) {
            IntPtr hm = Achar(dev); if (hm == IntPtr.Zero) return null;
            uint n; if (!GetNumberOfPhysicalMonitorsFromHMONITOR(hm, out n) || n == 0) return null;
            var arr = new PHYS[n]; if (!GetPhysicalMonitorsFromHMONITOR(hm, n, arr)) return null;
            try {
                if (novo >= 0) { return SetVCPFeature(arr[0].h, code, (uint)novo) ? new int[] { novo, 0 } : null; }
                uint c, m; if (GetVCPFeatureAndVCPFeatureReply(arr[0].h, code, IntPtr.Zero, out c, out m) && m > 0) return new int[] { (int)c, (int)m };
                return null;
            } finally { DestroyPhysicalMonitors(n, arr); }
        }
    }

    // ---------------------------------------------------------------- Mouse e teclado do Windows
    public static class Spi {
        [StructLayout(LayoutKind.Sequential)] struct PAR { public uint cb; public uint flags; }
        [StructLayout(LayoutKind.Sequential)] struct FILTRO { public uint cb; public uint flags; public uint wait; public uint delay; public uint repeat; public uint bounce; }
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint u, ref int v, uint f);
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint u, IntPtr v, uint f);
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint u, int[] v, uint f);
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint u, ref PAR v, uint f);
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint u, ref FILTRO v, uint f);
        [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
        [DllImport("user32.dll")] static extern uint GetDoubleClickTime();
        public static int Get(uint a) { int v = 0; SystemParametersInfo(a, 0, ref v, 0); return v; }
        public static bool SetU(uint a, int v) { return SystemParametersInfo(a, (uint)v, IntPtr.Zero, 3); }
        public static bool SetP(uint a, int v) { return SystemParametersInfo(a, 0, new IntPtr(v), 3); }
        public static bool Aceleracao() { int[] m = new int[3]; SystemParametersInfo(3, 0, m, 0); return m[2] != 0; }
        public static bool SetAceleracao(bool on) { int[] m = on ? new int[] { 6, 10, 1 } : new int[] { 0, 0, 0 }; return SystemParametersInfo(4, 0, m, 3); }
        public static bool Trocados() { return GetSystemMetrics(23) != 0; }
        public static int DuploClique() { return (int)GetDoubleClickTime(); }
        // Atalhos de acessibilidade (Shift 5 vezes, segurar Shift, segurar Num Lock)
        public static bool AtalhosLigados() {
            var s = new PAR(); s.cb = 8; SystemParametersInfo(0x3A, 8, ref s, 0);
            var f = new FILTRO(); f.cb = 24; SystemParametersInfo(0x32, 24, ref f, 0);
            var t = new PAR(); t.cb = 8; SystemParametersInfo(0x34, 8, ref t, 0);
            return ((s.flags & 4) != 0) || ((f.flags & 4) != 0) || ((t.flags & 4) != 0);
        }
        public static void Atalhos(bool on) {
            var s = new PAR(); s.cb = 8; SystemParametersInfo(0x3A, 8, ref s, 0); s.flags = on ? (s.flags | 4u) : (s.flags & ~4u); SystemParametersInfo(0x3B, 8, ref s, 3);
            var f = new FILTRO(); f.cb = 24; SystemParametersInfo(0x32, 24, ref f, 0); f.flags = on ? (f.flags | 4u) : (f.flags & ~4u); SystemParametersInfo(0x33, 24, ref f, 3);
            var t = new PAR(); t.cb = 8; SystemParametersInfo(0x34, 8, ref t, 0); t.flags = on ? (t.flags | 4u) : (t.flags & ~4u); SystemParametersInfo(0x35, 8, ref t, 3);
        }
    }

    // ---------------------------------------------------------------- Tecla Windows desligada em jogos de tela cheia
    public static class WinKey {
        delegate IntPtr Proc(int code, IntPtr w, IntPtr l);
        [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint msg; public IntPtr w; public IntPtr l; public uint time; public int x; public int y; }
        [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, Proc p, IntPtr mod, uint th);
        [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int c, IntPtr w, IntPtr l);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string n);
        [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
        [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
        [DllImport("user32.dll")] static extern bool PostThreadMessage(uint t, uint msg, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr h, ref MONINFO mi);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        static Proc proc = Gancho;
        static IntPtr hh = IntPtr.Zero; static uint tid; static Thread th;
        public static int Bloqueadas;
        public static bool Ligado { get { return th != null; } }
        static bool TelaCheia() {
            IntPtr f = GetForegroundWindow(); if (f == IntPtr.Zero) return false;
            var sb = new StringBuilder(64); GetClassName(f, sb, 64); string c = sb.ToString();
            if (c == "Progman" || c == "WorkerW" || c == "Shell_TrayWnd" || c == "Windows.UI.Core.CoreWindow") return false;
            RECT r; if (!GetWindowRect(f, out r)) return false;
            var mi = new MONINFO(); mi.cb = Marshal.SizeOf(typeof(MONINFO));
            if (!GetMonitorInfo(MonitorFromWindow(f, 2), ref mi)) return false;
            return r.l <= mi.mon.l && r.t <= mi.mon.t && r.r >= mi.mon.r && r.b >= mi.mon.b;
        }
        static IntPtr Gancho(int code, IntPtr w, IntPtr l) {
            if (code >= 0) {
                int vk = Marshal.ReadInt32(l);
                if ((vk == 0x5B || vk == 0x5C) && TelaCheia()) { if ((int)w == 0x100 || (int)w == 0x104) Bloqueadas++; return new IntPtr(1); }
            }
            return CallNextHookEx(hh, code, w, l);
        }
        // O gancho roda numa linha própria para nunca atrasar o teclado se a janela do ROdin estiver ocupada
        public static bool Ligar() {
            if (th != null) return true;
            var pronto = new ManualResetEvent(false);
            th = new Thread(delegate () {
                tid = GetCurrentThreadId();
                hh = SetWindowsHookEx(13, proc, GetModuleHandle(null), 0);
                pronto.Set();
                if (hh == IntPtr.Zero) return;
                MSG m; while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { }
                UnhookWindowsHookEx(hh); hh = IntPtr.Zero;
            });
            th.IsBackground = true; th.Start(); pronto.WaitOne(3000);
            if (hh == IntPtr.Zero) { th = null; return false; }
            return true;
        }
        public static void Desligar() { if (th != null) { PostThreadMessage(tid, 0x12, IntPtr.Zero, IntPtr.Zero); th = null; } }
    }

    // ---------------------------------------------------------------- Controle (Xbox e compatíveis, por XInput)
    public static class Pad {
        [StructLayout(LayoutKind.Sequential)] struct GAMEPAD { public ushort Buttons; public byte LT; public byte RT; public short LX, LY, RX, RY; }
        [StructLayout(LayoutKind.Sequential)] struct STATE { public uint Packet; public GAMEPAD G; }
        [StructLayout(LayoutKind.Sequential)] struct VIB { public ushort L; public ushort R; }
        [DllImport("xinput1_4.dll")] static extern int XInputGetState(int i, out STATE s);
        [DllImport("xinput1_4.dll")] static extern int XInputSetState(int i, ref VIB v);
        // { botões, gatilho esq., gatilho dir., LX, LY, RX, RY } ou null se não houver controle nessa posição
        public static int[] Ler(int i) { STATE s; if (XInputGetState(i, out s) != 0) return null; var g = s.G; return new int[] { g.Buttons, g.LT, g.RT, g.LX, g.LY, g.RX, g.RY }; }
        public static void Vibrar(int i, int l, int r) { var v = new VIB(); v.L = (ushort)l; v.R = (ushort)r; XInputSetState(i, ref v); }
    }

    // ---------------------------------------------------------------- Som: saídas, microfones, volume e medidor
    [StructLayout(LayoutKind.Sequential)] public struct PKEY { public Guid g; public int pid; }
    [StructLayout(LayoutKind.Sequential)] public struct PROPVAR { public ushort vt; public ushort r1, r2, r3; public IntPtr p; public IntPtr p2; }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator {
        [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IMMDeviceCollection c);
        [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice d);
        [PreserveSig] int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice d);
    }
    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceCollection { [PreserveSig] int GetCount(out int n); [PreserveSig] int Item(int i, out IMMDevice d); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice {
        [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o);
        [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore ps);
        [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
    }
    [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore { [PreserveSig] int GetCount(out int n); [PreserveSig] int GetAt(int i, out PKEY k); [PreserveSig] int GetValue(ref PKEY k, out PROPVAR v); }
    [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioEndpointVolume {
        [PreserveSig] int RegisterControlChangeNotify(IntPtr a);
        [PreserveSig] int UnregisterControlChangeNotify(IntPtr a);
        [PreserveSig] int GetChannelCount(out int n);
        [PreserveSig] int SetMasterVolumeLevel(float l, ref Guid g);
        [PreserveSig] int SetMasterVolumeLevelScalar(float l, ref Guid g);
        [PreserveSig] int GetMasterVolumeLevel(out float l);
        [PreserveSig] int GetMasterVolumeLevelScalar(out float l);
    }
    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioMeterInformation { [PreserveSig] int GetPeakValue(out float p); }
    [ComImport, Guid("F8679F50-850A-41CF-9C72-430F290290C8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPolicyConfig {
        [PreserveSig] int GetMixFormat(); [PreserveSig] int GetDeviceFormat(); [PreserveSig] int ResetDeviceFormat(); [PreserveSig] int SetDeviceFormat();
        [PreserveSig] int GetProcessingPeriod(); [PreserveSig] int SetProcessingPeriod(); [PreserveSig] int GetShareMode(); [PreserveSig] int SetShareMode();
        [PreserveSig] int GetPropertyValue(); [PreserveSig] int SetPropertyValue();
        [PreserveSig] int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
    }
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCo { }
    [ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")] class PolicyConfigCo { }

    public static class Som {
        static IMMDeviceEnumerator En() { return (IMMDeviceEnumerator)(new MMDeviceEnumeratorCo()); }
        static string Nome(IMMDevice d) {
            IPropertyStore ps; if (d.OpenPropertyStore(0, out ps) != 0) return "Dispositivo de áudio";
            var k = new PKEY(); k.g = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"); k.pid = 14;
            PROPVAR v; if (ps.GetValue(ref k, out v) != 0 || v.vt != 31) return "Dispositivo de áudio";
            return Marshal.PtrToStringUni(v.p);
        }
        // fluxo 0 = saída (fones, caixas), 1 = entrada (microfone). Cada item: { id, nome, "1" se for o padrão }
        public static List<string[]> Lista(int fluxo) {
            var r = new List<string[]>(); var en = En();
            string padrao = ""; IMMDevice dd; if (en.GetDefaultAudioEndpoint(fluxo, 0, out dd) == 0) dd.GetId(out padrao);
            IMMDeviceCollection c; if (en.EnumAudioEndpoints(fluxo, 1, out c) != 0) return r;
            int n; c.GetCount(out n);
            for (int i = 0; i < n; i++) { IMMDevice d; if (c.Item(i, out d) != 0) continue; string id; d.GetId(out id); r.Add(new string[] { id, Nome(d), id == padrao ? "1" : "0" }); }
            return r;
        }
        public static bool Padrao(string id) {
            var pc = (IPolicyConfig)(new PolicyConfigCo());
            int a = pc.SetDefaultEndpoint(id, 0); pc.SetDefaultEndpoint(id, 1); pc.SetDefaultEndpoint(id, 2);
            return a == 0;
        }
        static object Ativar(string id, Guid iid) { IMMDevice d; if (En().GetDevice(id, out d) != 0) return null; object o; if (d.Activate(ref iid, 23, IntPtr.Zero, out o) != 0) return null; return o; }
        static IAudioEndpointVolume Vol(string id) { return Ativar(id, new Guid("5CDF2C82-841E-4546-9722-0CF74078229A")) as IAudioEndpointVolume; }
        public static int Volume(string id) { var v = Vol(id); if (v == null) return -1; float f; if (v.GetMasterVolumeLevelScalar(out f) != 0) return -1; return (int)Math.Round(f * 100); }
        public static bool SetVolume(string id, int p) { var v = Vol(id); if (v == null) return false; Guid g = Guid.Empty; return v.SetMasterVolumeLevelScalar(Math.Max(0, Math.Min(100, p)) / 100f, ref g) == 0; }
        static IAudioMeterInformation med; static string medId;
        public static int Pico(string id) {
            if (med == null || medId != id) { med = Ativar(id, new Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064")) as IAudioMeterInformation; medId = id; }
            if (med == null) return -1; float f; if (med.GetPeakValue(out f) != 0) return -1; return (int)Math.Round(f * 100);
        }
    }
}
'@
$script:PfOk = $false
try { if (Get-Command Add-TypeCache -EA SilentlyContinue) { Add-TypeCache 'Perifericos' $PfCs } else { Add-Type -TypeDefinition $PfCs -Language CSharp -ErrorAction Stop }; $script:PfOk = $true } catch { $script:PfErro = $_.Exception.Message }

$script:PfCfgFile = Join-Path $(if ($script:OdinCfgDir) { $script:OdinCfgDir } else { Join-Path $env:APPDATA 'Odin' }) 'perifericos.json'
$script:PfAba = 'monitor'
$script:PfMons = @()
$script:PfCarregando = $false

# ---------------------------------------------------------------- Programas das marcas (DPI, RGB, macros, equalizador)
$script:PfMarcas = @(
    @{ Nome = 'Logitech G HUB'; Vid = @('046D'); Busca = 'G HUB|Logitech Gaming Software|Logi Options'; Site = 'https://www.logitechg.com/pt-br/innovation/g-hub.html' }
    @{ Nome = 'Razer Synapse'; Vid = @('1532'); Busca = 'Razer Synapse|Razer Central'; Site = 'https://www.razer.com/synapse-4' }
    @{ Nome = 'Corsair iCUE'; Vid = @('1B1C'); Busca = 'iCUE'; Site = 'https://www.corsair.com/br/pt/s/icue' }
    @{ Nome = 'SteelSeries GG'; Vid = @('1038'); Busca = 'SteelSeries GG|SteelSeries Engine'; Site = 'https://steelseries.com/gg' }
    @{ Nome = 'HyperX NGENUITY'; Vid = @('0951'); Busca = 'NGENUITY'; Site = 'https://hyperx.com/pages/ngenuity' }
    @{ Nome = 'ASUS Armoury Crate'; Vid = @('0B05'); Busca = 'Armoury Crate'; Site = 'https://rog.asus.com/armoury-crate/' }
)
$script:PfJobMarcas = {
    $vids = @{}
    try {
        foreach ($d in @(Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'HID\\VID_%' OR PNPDeviceID LIKE 'USB\\VID_%'" -EA Stop)) {
            if ("$($d.PNPDeviceID)" -match 'VID_([0-9A-F]{4})') { $vids[$matches[1]] = $true }
        }
    } catch {}
    $nomes = @()
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        $nomes += @(Get-ItemProperty $k -EA SilentlyContinue | Where-Object { $_.DisplayName } | ForEach-Object { "$($_.DisplayName)" })
    }
    $atalhos = @()
    foreach ($p in @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs")) {
        if (Test-Path $p) { $atalhos += @(Get-ChildItem $p -Recurse -Filter *.lnk -EA SilentlyContinue | ForEach-Object { @{ N = $_.BaseName; P = $_.FullName } }) }
    }
    $res = @()
    foreach ($m in $Arg) {
        $conectado = [bool](@($m.Vid | Where-Object { $vids.ContainsKey($_) }).Count)
        $inst = [bool](@($nomes | Where-Object { $_ -match $m.Busca }).Count)
        $lnk = @($atalhos | Where-Object { $_.N -match $m.Busca } | Select-Object -First 1)
        if ($conectado -or $inst) { $res += @{ Nome = $m.Nome; Site = $m.Site; Conectado = $conectado; Instalado = $inst; Atalho = $(if ($lnk.Count) { $lnk[0].P } else { $null }) } }
    }
    Send 'PfMarcas' @($res)
}

# ---------------------------------------------------------------- Leitura dos monitores (em segundo plano)
$script:PfJobMonitores = {
    $fab = @{ GSM = 'LG'; SAM = 'Samsung'; SEC = 'Samsung'; DEL = 'Dell'; AUS = 'ASUS'; ACR = 'Acer'; AOC = 'AOC'; BNQ = 'BenQ'; LEN = 'Lenovo'; HWP = 'HP'; HPN = 'HP'; PHL = 'Philips'
             MSI = 'MSI'; GBT = 'Gigabyte'; VSC = 'ViewSonic'; SNY = 'Sony'; TCL = 'TCL'; AUO = 'AU Optronics'; BOE = 'BOE'; CMN = 'Innolux'; LGD = 'LG Display'; SHP = 'Sharp'; IVM = 'Iiyama'; PCK = 'Pichau'; XMI = 'Xiaomi'; HKC = 'HKC' }
    $cabo = @{ 0 = 'VGA'; 4 = 'DVI'; 5 = 'HDMI'; 10 = 'DisplayPort'; 11 = 'DisplayPort (interno)'; 15 = 'Miracast (sem fio)'; 16 = 'USB-C / Thunderbolt' }
    $ids = @(); $bas = @(); $con = @()
    try { $ids = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -EA Stop) } catch {}
    try { $bas = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBasicDisplayParams -EA Stop) } catch {}
    try { $con = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorConnectionParams -EA Stop) } catch {}
    $txt = { param($a) ((@($a) | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ }) -join '').Trim() }
    $res = @(); $n = 0
    foreach ($t in [PfNative.Video]::Telas()) {
        $n++
        $o = @{ Dev = $t[0]; Nome = $(if ($t[1] -and $t[1] -notmatch '(?i)generic|genérico|padrão|plug and play') { $t[1] } else { "Monitor $n" }); Principal = ($t[3] -eq '1')
                Fabricante = ''; Ano = 0; Pol = 0; Cabo = ''; Interno = $false; Atual = [PfNative.Video]::Atual($t[0]); Modos = @() }
        $inst = $null
        if ($t[2] -match 'DISPLAY#([^#]+)#([^#]+)#') { $inst = "DISPLAY\$($matches[1])\$($matches[2])" }
        if ($inst) {
            $wid = $ids | Where-Object { $_.InstanceName -like "$inst*" } | Select-Object -First 1
            if ($wid) {
                $nm = & $txt $wid.UserFriendlyName; if ($nm) { $o.Nome = $nm }
                $mf = & $txt $wid.ManufacturerName; if ($mf) { $o.Fabricante = $(if ($fab[$mf]) { $fab[$mf] } else { $mf }) }
                $o.Ano = [int]$wid.YearOfManufacture
            }
            try {
                $sm = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorListedSupportedSourceModes -EA Stop | Where-Object { $_.InstanceName -like "$inst*" } | Select-Object -First 1
                $pm = @($sm.MonitorSourceModes)[[int]$sm.PreferredMonitorSourceModeIndex]
                if ($pm -and $pm.HorizontalActivePixels -gt 0) { $o.Nativa = @([int]$pm.HorizontalActivePixels, [int]$pm.VerticalActivePixels) }
            } catch {}
            $wb = $bas | Where-Object { $_.InstanceName -like "$inst*" } | Select-Object -First 1
            if ($wb -and $wb.MaxHorizontalImageSize -gt 0) { $o.Pol = [math]::Round([math]::Sqrt([math]::Pow($wb.MaxHorizontalImageSize, 2) + [math]::Pow($wb.MaxVerticalImageSize, 2)) / 2.54) }
            $wc = $con | Where-Object { $_.InstanceName -like "$inst*" } | Select-Object -First 1
            if ($wc) {
                $v = [int64]$wc.VideoOutputTechnology
                if ($v -eq 2147483648 -or $v -eq -2147483648 -or $v -eq 6 -or $v -eq 11 -or $v -eq 13) { $o.Interno = $true; $o.Cabo = 'tela do notebook' }
                elseif ($cabo.ContainsKey([int]$v)) { $o.Cabo = $cabo[[int]$v] }
            }
        }
        if ($o.Fabricante -and $o.Nome -notmatch [regex]::Escape($o.Fabricante)) { $o.Nome = "$($o.Fabricante) $($o.Nome)" }
        $o.Modos = @([PfNative.Video]::Modos($t[0]) | ForEach-Object { , @($_[0], $_[1], $_[2]) })
        $res += $o
    }
    Send 'PfMonitores' @($res)
}
$script:PfJobDdc = {
    $r = @{ Dev = $Arg.Dev; Brilho = $null; Contraste = $null; Wmi = $null }
    try { $r.Brilho = [PfNative.Ddc]::Ler($Arg.Dev, 0x10) } catch {}
    if ($r.Brilho) { try { $r.Contraste = [PfNative.Ddc]::Ler($Arg.Dev, 0x12) } catch {} }
    elseif ($Arg.Interno) { try { $b = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness -EA Stop | Select-Object -First 1; if ($b) { $r.Wmi = [int]$b.CurrentBrightness } } catch {} }
    Send 'PfDdc' $r
}

# ---------------------------------------------------------------- Tela da página
$script:PfXaml = @'
<ScrollViewer xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" VerticalScrollBarVisibility="Auto">
  <StackPanel Margin="28,24,16,12">
    <TextBlock Text="Periféricos" Style="{DynamicResource H1}"/>
    <TextBlock Text="Teste e configure monitor, mouse, teclado, headset, controle e webcam." Style="{DynamicResource Sub}" Margin="0,0,0,10"/>
    <WrapPanel x:Name="wpPfResumo" Margin="0,0,0,12"/>
    <Border HorizontalAlignment="Left" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="12" Padding="4" Margin="0,0,0,14">
      <StackPanel x:Name="spPfAbas" Orientation="Horizontal"/>
    </Border>
    <TextBlock x:Name="tPfErro" Visibility="Collapsed" Foreground="#FF99A4" TextWrapping="Wrap" Margin="0,0,0,12"/>

    <!-- ========================= MONITOR ========================= -->
    <StackPanel x:Name="gdPfMonitor">
      <Border x:Name="bdPfAviso" Visibility="Collapsed" Background="#2E2A1A" BorderBrush="#5A4A1F" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,12,12">
        <DockPanel>
          <Button x:Name="btnPfAviso" DockPanel.Dock="Right" Margin="0"/>
          <TextBlock Text="&#xE7BA;" FontFamily="{DynamicResource Icons}" FontSize="18" Foreground="#F5B83D" VerticalAlignment="Center" Margin="0,0,12,0"/>
          <TextBlock x:Name="tPfAviso" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,12,0"/>
        </DockPanel>
      </Border>
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Configurar" Style="{DynamicResource H2}"/>
            <DockPanel Margin="0,0,0,10"><ComboBox x:Name="cbPfMon" DockPanel.Dock="Right" Width="260"/><TextBlock Text="Monitor" VerticalAlignment="Center"/></DockPanel>
            <TextBlock x:Name="tPfMonInfo" Style="{DynamicResource Sub}" FontSize="12" Margin="0,-4,0,10"/>
            <DockPanel Margin="0,0,0,10"><ComboBox x:Name="cbPfRes" DockPanel.Dock="Right" Width="260"/><TextBlock Text="Resolução" VerticalAlignment="Center"/></DockPanel>
            <DockPanel Margin="0,0,0,10"><ComboBox x:Name="cbPfHz" DockPanel.Dock="Right" Width="260"/><TextBlock Text="Taxa de atualização" VerticalAlignment="Center"/></DockPanel>
            <Button x:Name="btnPfAplicar" Content="Aplicar" HorizontalAlignment="Right" IsEnabled="False"/>
            <Border Height="1" Background="#2E2E34" Margin="0,6,0,12"/>
            <DockPanel x:Name="dpPfBrilho" Margin="0,0,0,8">
              <TextBlock x:Name="tPfBrilhoV" DockPanel.Dock="Right" Width="44" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfBrilho" DockPanel.Dock="Right" Width="220" Minimum="0" Maximum="100" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Brilho" VerticalAlignment="Center"/>
            </DockPanel>
            <DockPanel x:Name="dpPfContraste" Margin="0,0,0,8">
              <TextBlock x:Name="tPfContrasteV" DockPanel.Dock="Right" Width="44" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfContraste" DockPanel.Dock="Right" Width="220" Minimum="0" Maximum="100" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Contraste" VerticalAlignment="Center"/>
            </DockPanel>
            <TextBlock x:Name="tPfDdc" Style="{DynamicResource Sub}" FontSize="12" Margin="0,0,0,10"/>
            <WrapPanel>
              <Button x:Name="btnPfTelaWin" Content="Escala e HDR no Windows" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnPfLuzNoturna" Content="Luz noturna" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnPfGuia" Content="Guia do monitor" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <Border Grid.Column="1" Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Testar" Style="{DynamicResource H2}"/>
            <TextBlock Text="Abre em tela cheia no monitor escolhido. Esc para sair." Style="{DynamicResource Sub}" FontSize="12" Margin="0,0,0,10"/>
            <UniformGrid x:Name="ugPfTestes" Columns="3"/>
          </StackPanel>
        </Border>
      </Grid>
    </StackPanel>

    <!-- ========================= MOUSE ========================= -->
    <Grid x:Name="gdPfMouse" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*" MinWidth="300"/></Grid.ColumnDefinitions>
      <Border Style="{DynamicResource Card}">
        <StackPanel>
          <TextBlock Text="Testar" Style="{DynamicResource H2}"/>
          <Border x:Name="bdPfMouse" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="12" Padding="14" Cursor="Hand">
            <StackPanel>
              <TextBlock Text="Clique aqui com cada botão e gire a rodinha." HorizontalAlignment="Center" Margin="0,0,0,12"/>
              <UniformGrid x:Name="ugPfMouse" Columns="4"/>
            </StackPanel>
          </Border>
          <TextBlock x:Name="tPfFantasma" Style="{DynamicResource Sub}" FontSize="12" Margin="0,8,0,0" Text="Cliques fantasmas: 0. Se aparecer clique a mais sem você clicar duas vezes, o botão está com defeito (duplo clique sozinho)."/>
          <WrapPanel Margin="0,10,0,0">
            <Button x:Name="btnPfPolling" Content="Medir polling rate"/>
            <Button x:Name="btnPfMouseZerar" Content="Zerar" Style="{DynamicResource Ghost}"/>
            <TextBlock x:Name="tPfPolling" FontSize="15" FontWeight="SemiBold" VerticalAlignment="Center" Margin="4,0,0,8"/>
          </WrapPanel>
        </StackPanel>
      </Border>
      <StackPanel Grid.Column="1">
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Configurar" Style="{DynamicResource H2}"/>
            <DockPanel Margin="0,0,0,10">
              <TextBlock x:Name="tPfVelV" DockPanel.Dock="Right" Width="36" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfVel" DockPanel.Dock="Right" Width="170" Minimum="1" Maximum="20" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Velocidade do ponteiro" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <CheckBox x:Name="chkPfAcel" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/>
              <StackPanel><TextBlock Text="Aceleração do ponteiro"/><TextBlock Text="Precisão aprimorada. Para jogos, quase sempre desligada." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <TextBlock x:Name="tPfRodaV" DockPanel.Dock="Right" Width="36" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfRoda" DockPanel.Dock="Right" Width="170" Minimum="1" Maximum="20" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Linhas por giro da rodinha" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <TextBlock x:Name="tPfDuploV" DockPanel.Dock="Right" Width="56" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfDuplo" DockPanel.Dock="Right" Width="150" Minimum="200" Maximum="900" IsSnapToTickEnabled="True" TickFrequency="50" VerticalAlignment="Center"/>
              <TextBlock Text="Tempo do duplo clique" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <CheckBox x:Name="chkPfTrocar" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/>
              <StackPanel><TextBlock Text="Trocar botão esquerdo e direito"/><TextBlock Text="Para quem usa o mouse com a mão esquerda." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel>
            </DockPanel>
            <Button x:Name="btnPfMouseWin" Content="Mais opções no Windows" Style="{DynamicResource Ghost}" HorizontalAlignment="Left"/>
          </StackPanel>
        </Border>
        <Border Style="{DynamicResource Card}"><StackPanel x:Name="spPfMarcaMouse"/></Border>
      </StackPanel>
    </Grid>

    <!-- ========================= TECLADO ========================= -->
    <StackPanel x:Name="gdPfTeclado" Visibility="Collapsed">
      <Border Style="{DynamicResource Card}">
        <StackPanel>
          <DockPanel Margin="0,0,0,8">
            <WrapPanel DockPanel.Dock="Right">
              <Button x:Name="btnPfKbdZerar" Content="Zerar" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
            <StackPanel>
              <TextBlock x:Name="tPfKbdTitulo" Text="Testar teclas" Style="{DynamicResource H2}" Margin="0"/>
              <TextBlock Text="Verde = funcionou · Azul = apertada agora. Deixe o Num Lock ligado para testar o teclado numérico." Style="{DynamicResource Sub}" FontSize="12"/>
            </StackPanel>
          </DockPanel>
          <Border x:Name="bdPfKbd" Focusable="True" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="2" CornerRadius="12" Padding="12" Cursor="Hand">
            <Grid>
              <Viewbox x:Name="vbPfKbd" Stretch="Uniform" MaxHeight="300"/>
              <Border x:Name="bdPfKbdFoco" Background="#CC1E1E22" CornerRadius="10">
                <TextBlock Text="Clique aqui e aperte as teclas" FontSize="18" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
          </Border>
          <DockPanel Margin="0,10,0,0">
            <TextBlock x:Name="tPfKbdJuntas" DockPanel.Dock="Right" Style="{DynamicResource Sub}" FontSize="12"/>
            <TextBlock x:Name="tPfKbdUltima" Style="{DynamicResource Sub}" FontSize="12"/>
          </DockPanel>
          <TextBlock x:Name="tPfKbdAviso" Visibility="Collapsed" Foreground="#F5B83D" TextWrapping="Wrap" Margin="0,8,0,0"/>
        </StackPanel>
      </Border>
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*" MinWidth="300"/></Grid.ColumnDefinitions>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Configurar" Style="{DynamicResource H2}"/>
            <DockPanel Margin="0,0,0,10">
              <TextBlock x:Name="tPfAtrasoV" DockPanel.Dock="Right" Width="64" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfAtraso" DockPanel.Dock="Right" Width="200" Minimum="0" Maximum="3" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Espera antes de repetir" VerticalAlignment="Center"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <TextBlock x:Name="tPfRepetV" DockPanel.Dock="Right" Width="64" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfRepet" DockPanel.Dock="Right" Width="200" Minimum="0" Maximum="31" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center"/>
              <TextBlock Text="Velocidade de repetição" VerticalAlignment="Center"/>
            </DockPanel>
            <TextBox x:Name="tbPfRepet" Margin="0,0,0,12" ToolTip="Segure uma tecla aqui para testar a repetição"/>
            <DockPanel Margin="0,0,0,10">
              <CheckBox x:Name="chkPfAtalhos" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/>
              <StackPanel><TextBlock Text="Desligar os atalhos de acessibilidade"/><TextBlock Text="Para de abrir as Teclas de Aderência ao apertar Shift 5 vezes (ou segurar Shift) no meio do jogo." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel>
            </DockPanel>
            <DockPanel Margin="0,0,0,10">
              <CheckBox x:Name="chkPfWin" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/>
              <StackPanel><TextBlock Text="Desligar a tecla Windows em jogos de tela cheia"/><TextBlock x:Name="tPfWin" Text="Funciona enquanto o ROdin estiver aberto (também na bandeja). Fora da tela cheia, a tecla funciona normal." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel>
            </DockPanel>
            <Button x:Name="btnPfIdioma" Content="Layout do teclado (ABNT2, US) no Windows" Style="{DynamicResource Ghost}" HorizontalAlignment="Left"/>
          </StackPanel>
        </Border>
        <Border Grid.Column="1" Style="{DynamicResource Card}"><StackPanel x:Name="spPfMarcaTeclado"/></Border>
      </Grid>
    </StackPanel>

    <!-- ========================= SOM E HEADSET ========================= -->
    <StackPanel x:Name="gdPfSom" Visibility="Collapsed">
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Saída (fone, headset ou caixas)" Style="{DynamicResource H2}"/>
            <ComboBox x:Name="cbPfSaida" Margin="0,0,0,10"/>
            <DockPanel Margin="0,0,0,12">
              <TextBlock x:Name="tPfVolSaidaV" DockPanel.Dock="Right" Width="44" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfVolSaida" Minimum="0" Maximum="100" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center" Margin="0,0,8,0"/>
            </DockPanel>
            <TextBlock Text="Testar os dois lados" Style="{DynamicResource Sub}" FontSize="12" Margin="0,0,0,4"/>
            <WrapPanel>
              <Button x:Name="btnPfSomEsq" Content="◀ Esquerdo" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnPfSomDir" Content="Direito ▶" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnPfSomAmbos" Content="Os dois" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <Border Grid.Column="1" Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Microfone" Style="{DynamicResource H2}"/>
            <ComboBox x:Name="cbPfMic" Margin="0,0,0,10"/>
            <DockPanel Margin="0,0,0,12">
              <TextBlock x:Name="tPfVolMicV" DockPanel.Dock="Right" Width="44" TextAlignment="Right" VerticalAlignment="Center"/>
              <Slider x:Name="slPfVolMic" Minimum="0" Maximum="100" IsSnapToTickEnabled="True" TickFrequency="1" VerticalAlignment="Center" Margin="0,0,8,0"/>
            </DockPanel>
            <TextBlock Text="Fale algo: a barra mostra se o microfone está captando." Style="{DynamicResource Sub}" FontSize="12" Margin="0,0,0,4"/>
            <ProgressBar x:Name="pbPfMic" Height="10" Maximum="100" Margin="0,0,0,10"/>
            <WrapPanel>
              <Button x:Name="btnPfMicOuvir" Content="Gravar 5 s e ouvir"/>
            </WrapPanel>
            <TextBlock x:Name="tPfMic" Style="{DynamicResource Sub}" FontSize="12"/>
          </StackPanel>
        </Border>
      </Grid>
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Mais ajustes" Style="{DynamicResource H2}"/>
            <TextBlock Text="Som espacial, realce do microfone e formato do áudio ficam nas propriedades de cada dispositivo." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <WrapPanel>
              <Button x:Name="btnPfSomPainel" Content="Painel de som clássico" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnPfSomConfig" Content="Configurações de som" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <Border Grid.Column="1" Style="{DynamicResource Card}"><StackPanel x:Name="spPfMarcaSom"/></Border>
      </Grid>
    </StackPanel>

    <!-- ========================= CONTROLE ========================= -->
    <Grid x:Name="gdPfControle" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*" MinWidth="300"/></Grid.ColumnDefinitions>
      <Border Style="{DynamicResource Card}">
        <StackPanel>
          <DockPanel Margin="0,0,0,8">
            <ComboBox x:Name="cbPfPad" DockPanel.Dock="Right" Width="150"/>
            <TextBlock Text="Testar" Style="{DynamicResource H2}" Margin="0"/>
          </DockPanel>
          <TextBlock x:Name="tPfPadStatus" Style="{DynamicResource Sub}" Margin="0,0,0,10"/>
          <Viewbox Stretch="Uniform" MaxHeight="300"><Canvas x:Name="cvPfPad" Width="560" Height="300"/></Viewbox>
          <TextBlock x:Name="tPfDrift" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,10,0,0"/>
        </StackPanel>
      </Border>
      <Border Grid.Column="1" Style="{DynamicResource Card}">
        <StackPanel>
          <TextBlock Text="Ferramentas" Style="{DynamicResource H2}"/>
          <WrapPanel>
            <Button x:Name="btnPfVibrar" Content="Testar vibração"/>
            <Button x:Name="btnPfJoy" Content="Teste de controles do Windows" Style="{DynamicResource Ghost}"/>
          </WrapPanel>
          <TextBlock Text="Controles de Xbox e compatíveis aparecem aqui direto. Controle de PlayStation aparece com o Steam ou o DS4Windows aberto; sem eles, use o teste de controles do Windows." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,8,0,0"/>
        </StackPanel>
      </Border>
    </Grid>

    <!-- ========================= WEBCAM ========================= -->
    <Grid x:Name="gdPfWebcam" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
      <Border Style="{DynamicResource Card}">
        <StackPanel>
          <TextBlock Text="Câmeras encontradas" Style="{DynamicResource H2}"/>
          <StackPanel x:Name="spPfCams"/>
          <WrapPanel Margin="0,8,0,0">
            <Button x:Name="btnPfCam" Content="Abrir câmera"/>
            <Button x:Name="btnPfCamPriv" Content="Permissões da câmera" Style="{DynamicResource Ghost}"/>
          </WrapPanel>
        </StackPanel>
      </Border>
      <Border Grid.Column="1" Style="{DynamicResource Card}">
        <StackPanel>
          <TextBlock Text="Câmera não aparece?" Style="{DynamicResource H2}"/>
          <TextBlock Style="{DynamicResource Sub}" FontSize="13" TextWrapping="Wrap" Text="1. Confira se a câmera não tem uma tampa ou botão de desligar (muitos notebooks têm uma tecla F com o desenho de câmera).&#x0a;2. Em Permissões da câmera, deixe o acesso ligado para os apps.&#x0a;3. Feche outros programas que usam a câmera (Teams, Discord, OBS): só um usa por vez.&#x0a;4. Se mesmo assim não aparecer, procure drivers na aba Drivers."/>
        </StackPanel>
      </Border>
    </Grid>
  </StackPanel>
</ScrollViewer>
'@

# ---------------------------------------------------------------- Ajudantes
function Load-PfCfg {
    $c = @{ WinKey = $false }
    try { if (Test-Path $script:PfCfgFile) { $j = Get-Content $script:PfCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { $c[$p.Name] = $p.Value } } } catch {}
    $script:PfCfg = $c
}
function Save-PfCfg { try { New-Item -ItemType Directory -Force -Path (Split-Path $script:PfCfgFile) | Out-Null; [pscustomobject]$script:PfCfg | ConvertTo-Json | Set-Content $script:PfCfgFile -Encoding UTF8 } catch {} }
function New-PfRun([string]$g, [string]$txt) {
    $tb = New-Object Windows.Controls.TextBlock
    if ($g) { $r1 = New-Object Windows.Documents.Run([string][char][Convert]::ToInt32($g, 16)); $r1.FontFamily = $script:PfWin.FindResource('Icons'); [void]$tb.Inlines.Add($r1); [void]$tb.Inlines.Add((New-Object Windows.Documents.Run('  '))) }
    [void]$tb.Inlines.Add((New-Object Windows.Documents.Run($txt))); $tb
}
function Set-PfAba([string]$a) {
    $script:PfAba = $a
    $mapa = @{ monitor = $gdPfMonitor; mouse = $gdPfMouse; teclado = $gdPfTeclado; som = $gdPfSom; controle = $gdPfControle; webcam = $gdPfWebcam }
    foreach ($k in $mapa.Keys) { $mapa[$k].Visibility = if ($k -eq $a) { 'Visible' } else { 'Collapsed' } }
    $spPfAbas.Children.Clear()
    foreach ($x in @(@('monitor', 'E7F4', 'Monitor'), @('mouse', 'E962', 'Mouse'), @('teclado', 'E765', 'Teclado'), @('som', 'E7F6', 'Som e headset'), @('controle', 'E7FC', 'Controle'), @('webcam', 'E960', 'Webcam'))) {
        $b = New-Object Windows.Controls.Button; $b.Tag = $x[0]; $b.Margin = '0'; $b.MinHeight = 38; $b.Padding = '16,6'
        $tb = New-PfRun $x[1] $x[2]; $b.Content = $tb
        if ($x[0] -eq $a) { $b.Style = $script:PfWin.FindResource('Ghost'); $b.FontWeight = 'SemiBold'; $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $tb.Inlines.FirstInline.Foreground = Brush $AccentHex }
        else { $b.Style = $script:PfWin.FindResource('IconBtn'); $b.FontFamily = $script:PfWin.FontFamily; $b.FontSize = 14; $b.Foreground = Brush '#B9B9C2' }
        $b.Add_Click({ param($s) Set-PfAba $s.Tag }); [void]$spPfAbas.Children.Add($b)
    }
    Stop-PfAtivo
    switch ($a) {
        'monitor'  { if (-not $script:PfMons.Count) { Start-Task 'Lendo os monitores' $script:PfJobMonitores } }
        'mouse'    { Load-PfMouse }
        'teclado'  { Load-PfTeclado; [void]$bdPfKbd.Focus() }
        'som'      { Load-PfSom; Start-PfMedidor }
        'controle' { Start-PfPad }
        'webcam'   { Load-PfCams }
    }
}
# Para tudo que roda sozinho (medidor do microfone, leitura do controle) ao sair da aba ou da página
function Stop-PfAtivo {
    if ($script:PfTimerMic) { $script:PfTimerMic.Stop(); try { [void][OdinNative.Audio]::Mci('close pfmedidor') } catch {} }
    if ($script:PfTimerPad) { $script:PfTimerPad.Stop() }
    try { $pbPfMic.Value = 0 } catch {}
}
function Show-PfMarcas($painel) {
    $painel.Children.Clear()
    $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Programa da marca'; $t.Style = $script:PfWin.FindResource('H2'); [void]$painel.Children.Add($t)
    $s = New-Object Windows.Controls.TextBlock; $s.Style = $script:PfWin.FindResource('Sub'); $s.FontSize = 12; $s.TextWrapping = 'Wrap'; $s.Margin = '0,0,0,8'
    $s.Text = 'DPI, luzes RGB, macros e equalizador ficam gravados no próprio aparelho, e só o programa do fabricante muda isso.'; [void]$painel.Children.Add($s)
    if ($null -eq $script:PfMarcasRes) { $c = New-Object Windows.Controls.TextBlock; $c.Text = 'Procurando...'; $c.Style = $script:PfWin.FindResource('Sub'); [void]$painel.Children.Add($c); return }
    if (-not @($script:PfMarcasRes).Count) { $c = New-Object Windows.Controls.TextBlock; $c.Text = 'Nenhum aparelho de marca com programa próprio foi encontrado.'; $c.Style = $script:PfWin.FindResource('Sub'); $c.TextWrapping = 'Wrap'; [void]$painel.Children.Add($c); return }
    foreach ($m in @($script:PfMarcasRes)) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,8'
        $b = New-Object Windows.Controls.Button; $b.Style = $script:PfWin.FindResource('Ghost'); $b.Margin = '8,0,0,0'; [Windows.Controls.DockPanel]::SetDock($b, 'Right')
        if ($m.Atalho) { $b.Content = 'Abrir'; $b.Tag = $m.Atalho } else { $b.Content = $(if ($m.Instalado) { 'Site' } else { 'Baixar' }); $b.Tag = $m.Site }
        $b.Add_Click({ param($o) try { Start-Process "$($o.Tag)" } catch { Log "Não foi possível abrir: $($o.Tag)" } })
        [void]$dp.Children.Add($b)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $m.Nome; $n.FontWeight = 'SemiBold'; [void]$sp.Children.Add($n)
        $d = New-Object Windows.Controls.TextBlock; $d.Style = $script:PfWin.FindResource('Sub'); $d.FontSize = 12
        $d.Text = if ($m.Instalado -and $m.Conectado) { 'Instalado · aparelho da marca conectado' } elseif ($m.Instalado) { 'Instalado' } else { 'Aparelho da marca conectado · programa não instalado' }
        [void]$sp.Children.Add($d); [void]$dp.Children.Add($sp); [void]$painel.Children.Add($dp)
    }
}
function Update-PfMarcas { foreach ($p in @($spPfMarcaMouse, $spPfMarcaTeclado, $spPfMarcaSom)) { Show-PfMarcas $p } }

# ---------------------------------------------------------------- MONITOR
function Get-PfMon { $i = $cbPfMon.SelectedIndex; if ($i -lt 0 -or $i -ge @($script:PfMons).Count) { return $null }; @($script:PfMons)[$i] }
function Fill-PfMonitores {
    $script:PfCarregando = $true
    $sel = $cbPfMon.SelectedIndex; $cbPfMon.Items.Clear()
    foreach ($m in @($script:PfMons)) { [void]$cbPfMon.Items.Add($m.Nome + $(if ($m.Principal -and @($script:PfMons).Count -gt 1) { ' (principal)' } else { '' })) }
    $cbPfMon.SelectedIndex = if ($sel -ge 0 -and $sel -lt $cbPfMon.Items.Count) { $sel } else { 0 }
    $script:PfCarregando = $false
    Show-PfMon
    # Aviso: algum monitor aceita mais Hz do que está usando
    $bdPfAviso.Visibility = 'Collapsed'; $script:PfAvisoAlvo = $null
    foreach ($m in @($script:PfMons)) {
        if (-not $m.Atual) { continue }
        $mx = (@($m.Modos | Where-Object { $_[0] -eq $m.Atual[0] -and $_[1] -eq $m.Atual[1] } | ForEach-Object { $_[2] }) | Measure-Object -Maximum).Maximum
        if ($mx -and $mx -gt $m.Atual[2] + 1) {
            $tPfAviso.Text = "O monitor $($m.Nome) aceita $mx Hz, mas está em $($m.Atual[2]) Hz. A imagem fica mais lisa no máximo."
            $btnPfAviso.Content = "Passar para $mx Hz"; $script:PfAvisoAlvo = @{ Mon = $m; Hz = [int]$mx }; $bdPfAviso.Visibility = 'Visible'; break
        }
    }
}
function Show-PfMon {
    $m = Get-PfMon; if (-not $m) { return }
    $script:PfCarregando = $true
    $info = @()
    if ($m.Pol) { $info += "$($m.Pol) polegadas" }
    if ($m.Cabo) { $info += "ligado por $($m.Cabo)" }
    if ($m.Ano -gt 1990) { $info += "fabricado em $($m.Ano)" }
    if ($m.Nativa) { $nat = @(, @($m.Nativa)) } else { $nat = @($m.Modos | Sort-Object { [int64]$_[0] * $_[1] } -Descending | Select-Object -First 1) }
    if ($nat.Count) { $info += "resolução nativa $($nat[0][0])×$($nat[0][1])" }
    $tPfMonInfo.Text = ($info -join ' · ')
    $cbPfRes.Items.Clear(); $script:PfResLista = @()
    $vistos = @{}
    foreach ($md in @($m.Modos | Sort-Object { [int64]$_[0] * $_[1] } -Descending)) {
        $k = "$($md[0])x$($md[1])"; if ($vistos[$k]) { continue }; $vistos[$k] = $true
        $script:PfResLista += , @($md[0], $md[1])
        $rot = "$($md[0]) × $($md[1])" + $(if ($nat.Count -and $md[0] -eq $nat[0][0] -and $md[1] -eq $nat[0][1]) { '  (recomendada)' } else { '' })
        [void]$cbPfRes.Items.Add($rot)
    }
    $idx = 0; for ($i = 0; $i -lt $script:PfResLista.Count; $i++) { if ($m.Atual -and $script:PfResLista[$i][0] -eq $m.Atual[0] -and $script:PfResLista[$i][1] -eq $m.Atual[1]) { $idx = $i } }
    $cbPfRes.SelectedIndex = $idx
    Fill-PfHz
    $script:PfCarregando = $false
    $btnPfAplicar.IsEnabled = $false
    $dpPfBrilho.Visibility = 'Collapsed'; $dpPfContraste.Visibility = 'Collapsed'; $tPfDdc.Text = 'Lendo brilho e contraste do monitor...'
    if ($script:PfOk) { Start-Task 'Lendo brilho do monitor' $script:PfJobDdc @{ Dev = $m.Dev; Interno = $m.Interno } }
}
function Fill-PfHz {
    $m = Get-PfMon; $i = $cbPfRes.SelectedIndex; if (-not $m -or $i -lt 0) { return }
    $r = $script:PfResLista[$i]
    $hzs = @($m.Modos | Where-Object { $_[0] -eq $r[0] -and $_[1] -eq $r[1] } | ForEach-Object { [int]$_[2] } | Sort-Object -Unique -Descending)
    $script:PfHzLista = $hzs; $cbPfHz.Items.Clear()
    foreach ($h in $hzs) { [void]$cbPfHz.Items.Add("$h Hz" + $(if ($h -eq $hzs[0] -and $hzs.Count -gt 1) { '  (máximo)' } else { '' })) }
    $j = 0; for ($k = 0; $k -lt $hzs.Count; $k++) { if ($m.Atual -and $hzs[$k] -eq $m.Atual[2] -and $r[0] -eq $m.Atual[0] -and $r[1] -eq $m.Atual[1]) { $j = $k } }
    $cbPfHz.SelectedIndex = $j
}
function Update-PfAplicar {
    if ($script:PfCarregando) { return }
    $m = Get-PfMon; $i = $cbPfRes.SelectedIndex; $j = $cbPfHz.SelectedIndex
    if (-not $m -or $i -lt 0 -or $j -lt 0 -or -not $m.Atual) { $btnPfAplicar.IsEnabled = $false; return }
    $r = $script:PfResLista[$i]; $h = $script:PfHzLista[$j]
    $btnPfAplicar.IsEnabled = -not ($r[0] -eq $m.Atual[0] -and $r[1] -eq $m.Atual[1] -and $h -eq $m.Atual[2])
}
# Muda o modo e pergunta se ficou bom; sem resposta em 15 s, volta sozinho (tela preta, por exemplo)
function Set-PfModo($m, [int]$w, [int]$h, [int]$hz) {
    $ant = $m.Atual
    $r = [PfNative.Video]::Mudar($m.Dev, $w, $h, $hz)
    if ($r -ne 0) { Log "O Windows não aceitou $w×$h a $hz Hz neste monitor (código $r)."; return }
    Log "Monitor $($m.Nome): $w×$h a $hz Hz."
    $dw = New-Object Windows.Window; $dw.Title = 'ROdin'; $dw.Width = 440; $dw.SizeToContent = 'Height'; $dw.ResizeMode = 'NoResize'; $dw.Topmost = $true
    $dw.WindowStartupLocation = 'CenterScreen'; $dw.Background = Brush $script:TemaBg; $dw.Foreground = Brush '#FFFFFF'
    $dw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI')
    $dw.Add_SourceInitialized({ param($o) try { [OdinNative.Win]::DarkTitle((New-Object System.Windows.Interop.WindowInteropHelper($o)).Handle) } catch {} })
    $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '22,18,22,18'
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'Manter esta configuração?'; $t1.FontSize = 18; $t1.FontWeight = 'SemiBold'; [void]$sp.Children.Add($t1)
    $t2 = New-Object Windows.Controls.TextBlock; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,6,0,14'; $t2.Foreground = Brush '#B9B9C2'; [void]$sp.Children.Add($t2)
    $wp = New-Object Windows.Controls.WrapPanel; $wp.HorizontalAlignment = 'Right'
    $bv = New-Object Windows.Controls.Button; $bv.Content = 'Voltar'; $bv.Style = $script:PfWin.FindResource('Ghost')
    $bm = New-Object Windows.Controls.Button; $bm.Content = 'Manter'
    [void]$wp.Children.Add($bv); [void]$wp.Children.Add($bm); [void]$sp.Children.Add($wp); $dw.Content = $sp
    $script:PfConf = @{ Janela = $dw; Seg = 15; Mon = $m; Ant = $ant; Texto = $t2; Manter = $false }
    $t2.Text = "Se a tela ficou preta ou estranha, espere: volta sozinha em 15 segundos."
    $script:PfConfTimer = New-Object Windows.Threading.DispatcherTimer; $script:PfConfTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:PfConfTimer.Add_Tick({
        $c = $script:PfConf; $c.Seg--
        $c.Texto.Text = "Se a tela ficou preta ou estranha, espere: volta sozinha em $($c.Seg) segundos."
        if ($c.Seg -le 0) { $c.Janela.Close() } })
    $bm.Add_Click({ $script:PfConf.Manter = $true; $script:PfConf.Janela.Close() })
    $bv.Add_Click({ $script:PfConf.Janela.Close() })
    $dw.Add_Closed({
        $script:PfConfTimer.Stop(); $c = $script:PfConf
        if (-not $c.Manter -and $c.Ant) { [void][PfNative.Video]::Mudar($c.Mon.Dev, $c.Ant[0], $c.Ant[1], $c.Ant[2]); Log 'Monitor voltou para a configuração anterior.' }
        Start-Task 'Lendo os monitores' $script:PfJobMonitores })
    $script:PfConfTimer.Start()
    [void]$dw.ShowDialog()
}
# Janela de teste em tela cheia, aberta no monitor escolhido
function New-PfTela([string]$dica) {
    $w = New-Object Windows.Window; $w.WindowStyle = 'None'; $w.ResizeMode = 'NoResize'; $w.Topmost = $true; $w.ShowInTaskbar = $false
    $w.Background = Brush '#000000'; $w.WindowStartupLocation = 'Manual'; $w.Cursor = [Windows.Input.Cursors]::None
    $m = Get-PfMon
    try {
        $sc = [System.Windows.Forms.Screen]::AllScreens | Where-Object { $m -and $_.DeviceName -eq $m.Dev } | Select-Object -First 1
        if (-not $sc) { $sc = [System.Windows.Forms.Screen]::PrimaryScreen }
        $esc = [Windows.Media.VisualTreeHelper]::GetDpi($script:PfWin).DpiScaleX
        $w.Left = $sc.Bounds.X / $esc + 10; $w.Top = $sc.Bounds.Y / $esc + 10; $w.Width = 400; $w.Height = 300
    } catch {}
    $g = New-Object Windows.Controls.Grid
    $w.Content = $g
    if ($dica) {
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#CC000000'; $bd.CornerRadius = 10; $bd.Padding = '16,10'; $bd.VerticalAlignment = 'Bottom'; $bd.HorizontalAlignment = 'Center'; $bd.Margin = '0,0,0,40'
        $bd.MaxWidth = 900; [Windows.Controls.Panel]::SetZIndex($bd, 99)
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $dica + '   ·   Esc para sair'; $tb.Foreground = Brush '#FFFFFF'; $tb.FontSize = 15; $tb.TextWrapping = 'Wrap'; $tb.TextAlignment = 'Center'; $bd.Child = $tb
        [void]$g.Children.Add($bd)
        $an = New-Object Windows.Media.Animation.DoubleAnimation(1, 0, [TimeSpan]::FromMilliseconds(800)); $an.BeginTime = [TimeSpan]::FromSeconds(4)
        $bd.BeginAnimation([Windows.UIElement]::OpacityProperty, $an)
    }
    $w.Add_Loaded({ param($o) $o.WindowState = 'Maximized'; [void]$o.Activate() })
    $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $s.Close() } })
    $w
}
function Start-PfTeste([string]$t) {
    switch ($t) {
        'pixels' {
            $w = New-PfTela 'Clique ou aperte espaço para trocar a cor. Procure pontinhos que não mudam de cor.'
            $w.Tag = 0; $script:PfCores = @('#000000', '#FFFFFF', '#FF0000', '#00FF00', '#0000FF', '#808080', '#00FFFF', '#FF00FF', '#FFFF00')
            $prox = { param($s) $s.Tag = ([int]$s.Tag + 1) % $script:PfCores.Count; $s.Background = Brush $script:PfCores[$s.Tag] }
            $w.Add_MouseDown($prox); $w.Add_KeyDown({ param($s, $e) if ($e.Key -ne 'Escape') { $s.Tag = ([int]$s.Tag + 1) % $script:PfCores.Count; $s.Background = Brush $script:PfCores[$s.Tag] } })
            $w.Show()
        }
        'luz' {
            $w = New-PfTela 'Apague a luz do quarto. Manchas claras nas bordas são vazamento de luz (um pouco é normal em telas IPS).'
            $w.Show()
        }
        'degrade' {
            $w = New-PfTela 'Cada faixa deve passar do escuro ao claro sem degraus marcados. Degraus fortes indicam pouca profundidade de cor.'
            $sp = New-Object Windows.Controls.Primitives.UniformGrid; $sp.Rows = 4
            foreach ($c in @('#FFFFFF', '#FF0000', '#00FF00', '#0000FF')) {
                $r = New-Object Windows.Shapes.Rectangle
                $r.Fill = New-Object Windows.Media.LinearGradientBrush(([Windows.Media.ColorConverter]::ConvertFromString('#000000')), ([Windows.Media.ColorConverter]::ConvertFromString($c)), 0)
                [void]$sp.Children.Add($r)
            }
            [void]$w.Content.Children.Insert(0, $sp); $w.Show()
        }
        'texto' { try { Start-Process 'cttune.exe' } catch { Log 'Não foi possível abrir o ajuste de ClearType.' } }
        default {
            # fluidez e rastro: quadrados andando em três velocidades
            $rastro = ($t -eq 'rastro')
            $w = New-PfTela $(if ($rastro) { 'Olhe a borda de trás dos quadrados: uma sombra ou "fantasma" atrás deles é o rastro. Monitores rápidos (1 ms) mostram menos.' } else { 'Os quadrados devem andar lisos, sem pulos. Se os quadros por segundo ficarem bem abaixo dos Hz, algo limita (Hz errado, cabo ou modo de energia).' })
            if ($rastro) { $w.Background = Brush '#7F7F7F' }
            $cv = New-Object Windows.Controls.Canvas; [void]$w.Content.Children.Insert(0, $cv)
            $fps = New-Object Windows.Controls.TextBlock; $fps.Foreground = Brush $(if ($rastro) { '#000000' } else { '#FFFFFF' }); $fps.FontSize = 20; $fps.FontWeight = 'SemiBold'; $fps.Margin = '30,24,0,0'
            [void]$w.Content.Children.Add($fps); $fps.HorizontalAlignment = 'Left'; $fps.VerticalAlignment = 'Top'
            $faixas = @()
            $i = 0
            foreach ($v in @(480, 960, 1440)) {
                $r = New-Object Windows.Controls.Border; $r.Width = 120; $r.Height = 120; $r.CornerRadius = 6
                $r.Background = Brush $(if ($rastro) { '#FFFFFF' } else { $AccentHex })
                $tx = New-Object Windows.Controls.TextBlock; $tx.Text = "$v px/s"; $tx.HorizontalAlignment = 'Center'; $tx.VerticalAlignment = 'Center'; $tx.FontWeight = 'Bold'; $tx.Foreground = Brush '#000000'; $r.Child = $tx
                [void]$cv.Children.Add($r); [Windows.Controls.Canvas]::SetTop($r, 140 + $i * 190); $faixas += @{ R = $r; V = $v }; $i++
            }
            $script:PfMov = @{ Cv = $cv; Faixas = $faixas; Rel = [Diagnostics.Stopwatch]::StartNew(); Quadros = 0; Ult = 0.0; Fps = $fps }
            $script:PfMovH = [EventHandler] {
                $m = $script:PfMov; if (-not $m) { return }
                $t = $m.Rel.Elapsed.TotalSeconds; $larg = $m.Cv.ActualWidth + 120
                foreach ($f in $m.Faixas) { [Windows.Controls.Canvas]::SetLeft($f.R, (($t * $f.V) % $larg) - 120) }
                $m.Quadros++
                if ($t - $m.Ult -ge 1) {
                    $hz = $null; $mm = Get-PfMon; if ($mm -and $mm.Atual) { $hz = $mm.Atual[2] }
                    $m.Fps.Text = "Quadros por segundo: $([int]($m.Quadros / ($t - $m.Ult)))" + $(if ($hz) { "   ·   monitor a $hz Hz" } else { '' })
                    $m.Quadros = 0; $m.Ult = $t
                }
            }
            [Windows.Media.CompositionTarget]::add_Rendering($script:PfMovH)
            $w.Add_Closed({ [Windows.Media.CompositionTarget]::remove_Rendering($script:PfMovH); $script:PfMov = $null })
            $w.Show()
        }
    }
}
function Build-PfTestes {
    $ugPfTestes.Children.Clear()
    foreach ($x in @(@('pixels', 'E7B3', 'Pixels mortos', 'cores sólidas'), @('fluidez', 'E916', 'Fluidez (Hz)', 'quadro pulando?'), @('rastro', 'E8B9', 'Rastro', 'ghosting'),
                     @('degrade', 'E790', 'Degradê', 'faixas de cor'), @('luz', 'E706', 'Vazamento de luz', 'tela preta'), @('texto', 'E8D2', 'Nitidez do texto', 'ClearType'))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $script:PfWin.FindResource('Ghost'); $b.Margin = '0,0,8,8'; $b.Padding = '8,12'; $b.Tag = $x[0]; $b.HorizontalContentAlignment = 'Center'
        $sp = New-Object Windows.Controls.StackPanel
        $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($x[1], 16); $g.FontFamily = $script:PfWin.FindResource('Icons'); $g.FontSize = 22; $g.Foreground = Brush $AccentHex; $g.HorizontalAlignment = 'Center'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $x[2]; $n.FontWeight = 'SemiBold'; $n.HorizontalAlignment = 'Center'; $n.Margin = '0,6,0,0'
        $d = New-Object Windows.Controls.TextBlock; $d.Text = $x[3]; $d.FontSize = 12; $d.Foreground = Brush '#9A9AA5'; $d.HorizontalAlignment = 'Center'
        [void]$sp.Children.Add($g); [void]$sp.Children.Add($n); [void]$sp.Children.Add($d); $b.Content = $sp
        $b.Add_Click({ param($s) Start-PfTeste $s.Tag }); [void]$ugPfTestes.Children.Add($b)
    }
}
function Set-PfBrilho([byte]$code, [int]$v) {
    $m = Get-PfMon; if (-not $m -or $script:PfCarregando) { return }
    if ($script:PfDdcModo -eq 'wmi') {
        try { $bm = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightnessMethods -EA Stop | Select-Object -First 1; [void](Invoke-CimMethod -InputObject $bm -MethodName WmiSetBrightness -Arguments @{ Timeout = [uint32]1; Brightness = [byte]$v }) } catch { Log "Não consegui mudar o brilho: $($_.Exception.Message)" }
        return
    }
    $max = if ($code -eq 0x10) { $script:PfBrilhoMax } else { $script:PfContrasteMax }
    $alvo = [int][math]::Round($v * $max / 100)
    if (-not [PfNative.Ddc]::Gravar($m.Dev, $code, $alvo)) { Log 'O monitor não aceitou a mudança. Confira se o DDC/CI está ligado no menu dele.' }
}

# ---------------------------------------------------------------- MOUSE
function Load-PfMouse {
    if (-not $script:PfOk) { return }
    $script:PfCarregando = $true
    try {
        $slPfVel.Value = [PfNative.Spi]::Get(0x70); $chkPfAcel.IsChecked = [PfNative.Spi]::Aceleracao()
        $l = [PfNative.Spi]::Get(0x68); $slPfRoda.Value = [math]::Max(1, [math]::Min(20, $l))
        $slPfDuplo.Value = [PfNative.Spi]::DuploClique(); $chkPfTrocar.IsChecked = [PfNative.Spi]::Trocados()
    } catch {}
    $tPfVelV.Text = "$([int]$slPfVel.Value)"; $tPfRodaV.Text = "$([int]$slPfRoda.Value)"; $tPfDuploV.Text = "$([int]$slPfDuplo.Value) ms"
    $script:PfCarregando = $false
}
function Build-PfMouseTiles {
    $ugPfMouse.Children.Clear(); $script:PfTiles = @{}
    foreach ($x in @(@('Left', 'Esquerdo'), @('Middle', 'Meio'), @('Right', 'Direito'), @('Up', 'Rodinha ↑'), @('XButton1', 'Lateral 1 (voltar)'), @('XButton2', 'Lateral 2 (avançar)'), @('Down', 'Rodinha ↓'), @('Duplo', 'Duplo clique'))) {
        $b = New-Object Windows.Controls.Border; $b.Background = Brush '#2A2A30'; $b.CornerRadius = 10; $b.Margin = '4'; $b.Padding = '8,10'; $b.BorderThickness = 1; $b.BorderBrush = Brush '#2A2A30'
        $sp = New-Object Windows.Controls.StackPanel
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $x[1]; $n.FontSize = 12; $n.HorizontalAlignment = 'Center'; $n.TextWrapping = 'Wrap'; $n.TextAlignment = 'Center'; $n.Foreground = Brush '#B9B9C2'
        $c = New-Object Windows.Controls.TextBlock; $c.Text = '0'; $c.FontSize = 22; $c.FontWeight = 'Bold'; $c.HorizontalAlignment = 'Center'
        [void]$sp.Children.Add($c); [void]$sp.Children.Add($n); $b.Child = $sp; [void]$ugPfMouse.Children.Add($b)
        $script:PfTiles[$x[0]] = @{ B = $b; C = $c; N = 0 }
    }
    $script:PfFantasmas = 0; $script:PfUltSolta = $null
    $tPfFantasma.Text = 'Cliques fantasmas: 0. Se aparecer clique a mais sem você clicar duas vezes, o botão está com defeito (duplo clique sozinho).'; $tPfFantasma.Foreground = Brush '#9A9AA5'
}
function Set-PfTile([string]$k, [bool]$on) {
    $t = $script:PfTiles[$k]; if (-not $t) { return }
    if ($on) { $t.N++; $t.C.Text = "$($t.N)"; $t.B.Background = Brush $AccentSel; $t.B.BorderBrush = Brush $AccentHex }
    else { $t.B.Background = Get-Tinta '#22C55E' 0x30; $t.B.BorderBrush = Get-Tinta '#22C55E' 0x80 }
}

# ---------------------------------------------------------------- TECLADO
function Load-PfTeclado {
    if (-not $script:PfOk) { return }
    $script:PfCarregando = $true
    try {
        $slPfAtraso.Value = [PfNative.Spi]::Get(0x16); $slPfRepet.Value = [PfNative.Spi]::Get(0x0A)
        $chkPfAtalhos.IsChecked = -not [PfNative.Spi]::AtalhosLigados()
    } catch {}
    $chkPfWin.IsChecked = [bool]$script:PfCfg.WinKey
    Update-PfTecladoTextos
    $script:PfCarregando = $false
}
function Update-PfTecladoTextos {
    $tPfAtrasoV.Text = @('curta', 'média', 'longa', 'máxima')[[int]$slPfAtraso.Value]
    $tPfRepetV.Text = "$([int]([math]::Round(2.5 + [int]$slPfRepet.Value * (27.5 / 31)))) /s"
}
function Build-PfTeclado {
    $L = New-Object System.Collections.ArrayList
    $K = { param($lab, $key, $x, $y, $w = 1, $h = 1) [void]$L.Add(@($lab, $key, $x, $y, $w, $h)) }
    $y0 = 0; $y1 = 1.3; $y2 = 2.3; $y3 = 3.3; $y4 = 4.3; $y5 = 5.3
    & $K 'Esc' 'Escape' 0 $y0
    $fx = @(2, 3, 4, 5, 6.5, 7.5, 8.5, 9.5, 11, 12, 13, 14); for ($i = 0; $i -lt 12; $i++) { & $K "F$($i + 1)" "F$($i + 1)" $fx[$i] $y0 }
    & $K 'PrtSc' 'Snapshot' 15.5 $y0; & $K 'ScrLk' 'Scroll' 16.5 $y0; & $K 'Pause' 'Pause' 17.5 $y0
    & $K "'" 'Oem3' 0 $y1; for ($i = 1; $i -le 10; $i++) { $d = $i % 10; & $K "$d" "D$d" $i $y1 }; & $K '-' 'OemMinus' 11 $y1; & $K '=' 'OemPlus' 12 $y1; & $K '⌫' 'Back' 13 $y1 2
    & $K 'Ins' 'Insert' 15.5 $y1; & $K 'Home' 'Home' 16.5 $y1; & $K 'PgUp' 'PageUp' 17.5 $y1
    & $K 'Num' 'NumLock' 19 $y1; & $K '/' 'Divide' 20 $y1; & $K '*' 'Multiply' 21 $y1; & $K '-' 'Subtract' 22 $y1
    & $K 'Tab' 'Tab' 0 $y2 1.5; $q = 'QWERTYUIOP'; for ($i = 0; $i -lt 10; $i++) { & $K "$($q[$i])" "$($q[$i])" (1.5 + $i) $y2 }; & $K '´' 'Oem4' 11.5 $y2; & $K '[' 'Oem6' 12.5 $y2; & $K 'Enter' 'Return' 13.5 $y2 1.5 2
    & $K 'Del' 'Delete' 15.5 $y2; & $K 'End' 'End' 16.5 $y2; & $K 'PgDn' 'PageDown' 17.5 $y2
    & $K '7' 'NumPad7' 19 $y2; & $K '8' 'NumPad8' 20 $y2; & $K '9' 'NumPad9' 21 $y2; & $K '+' 'Add' 22 $y2 1 2
    & $K 'Caps' 'Capital' 0 $y3 1.5; $a = 'ASDFGHJKL'; for ($i = 0; $i -lt 9; $i++) { & $K "$($a[$i])" "$($a[$i])" (1.5 + $i) $y3 }; & $K 'Ç' 'Oem1' 10.5 $y3; & $K '~' 'Oem7' 11.5 $y3; & $K ']' 'Oem5' 12.5 $y3
    & $K '4' 'NumPad4' 19 $y3; & $K '5' 'NumPad5' 20 $y3; & $K '6' 'NumPad6' 21 $y3
    & $K 'Shift' 'LeftShift' 0 $y4 1.25; & $K '\' 'OemBackslash' 1.25 $y4; $z = 'ZXCVBNM'; for ($i = 0; $i -lt 7; $i++) { & $K "$($z[$i])" "$($z[$i])" (2.25 + $i) $y4 }
    & $K ',' 'OemComma' 9.25 $y4; & $K '.' 'OemPeriod' 10.25 $y4; & $K ';' 'OemQuestion' 11.25 $y4; & $K '/' 'AbntC1' 12.25 $y4; & $K 'Shift' 'RightShift' 13.25 $y4 1.75
    & $K '↑' 'Up' 16.5 $y4; & $K '1' 'NumPad1' 19 $y4; & $K '2' 'NumPad2' 20 $y4; & $K '3' 'NumPad3' 21 $y4; & $K 'Enter' 'NumEnter' 22 $y4 1 2
    & $K 'Ctrl' 'LeftCtrl' 0 $y5 1.25; & $K 'Win' 'LWin' 1.25 $y5 1.25; & $K 'Alt' 'LeftAlt' 2.5 $y5 1.25; & $K 'Espaço' 'Space' 3.75 $y5 6.25
    & $K 'AltGr' 'RightAlt' 10 $y5 1.25; & $K 'Win' 'RWin' 11.25 $y5 1.25; & $K 'Menu' 'Apps' 12.5 $y5 1.25; & $K 'Ctrl' 'RightCtrl' 13.75 $y5 1.25
    & $K '←' 'Left' 15.5 $y5; & $K '↓' 'Down' 16.5 $y5; & $K '→' 'Right' 17.5 $y5; & $K '0' 'NumPad0' 19 $y5 2; & $K ',' 'Decimal' 21 $y5

    $U = 40; $cv = New-Object Windows.Controls.Canvas; $cv.Width = 23 * $U; $cv.Height = 6.3 * $U
    $script:PfKeys = @{}; $script:PfKeyNome = @{}
    foreach ($k in $L) {
        $id = if ($k[1] -eq 'NumEnter') { -1 } else { [int][Windows.Input.Key]$k[1] }
        $b = New-Object Windows.Controls.Border; $b.Width = $k[4] * $U - 4; $b.Height = $k[5] * $U - 4; $b.CornerRadius = 5
        $b.Background = Brush '#2A2A30'; $b.BorderThickness = 1; $b.BorderBrush = Brush '#34343B'
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $k[0]; $t.FontSize = $(if ($k[0].Length -gt 3) { 10 } else { 12 }); $t.Foreground = Brush '#C8C8D0'; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'
        $b.Child = $t
        [Windows.Controls.Canvas]::SetLeft($b, $k[2] * $U); [Windows.Controls.Canvas]::SetTop($b, $k[3] * $U); [void]$cv.Children.Add($b)
        if (-not $script:PfKeys.ContainsKey($id)) { $script:PfKeys[$id] = New-Object System.Collections.ArrayList }
        [void]$script:PfKeys[$id].Add($b); $script:PfKeyNome[$id] = $k[0]
    }
    $vbPfKbd.Child = $cv
    Reset-PfTeclado
}
function Reset-PfTeclado {
    $script:PfOk1 = New-Object 'System.Collections.Generic.HashSet[int]'
    $script:PfJuntas = New-Object 'System.Collections.Generic.HashSet[int]'
    $script:PfJuntasMax = 0; $script:PfDesce = @{}; $script:PfSobe = @{}; $script:PfPresaAvisada = @{}
    foreach ($id in @($script:PfKeys.Keys)) { foreach ($b in $script:PfKeys[$id]) { $b.Background = Brush '#2A2A30'; $b.BorderBrush = Brush '#34343B'; $b.Child.Foreground = Brush '#C8C8D0' } }
    $tPfKbdTitulo.Text = "Testar teclas · 0 de $($script:PfKeys.Count) funcionaram"
    $tPfKbdUltima.Text = ''; $tPfKbdJuntas.Text = ''; $tPfKbdAviso.Visibility = 'Collapsed'
}
function Get-PfKeyId($e) {
    $k = if ($e.Key -eq 'System') { $e.SystemKey } elseif ($e.Key -eq 'ImeProcessed') { $e.ImeProcessedKey } else { $e.Key }
    $id = [int]$k
    if ($k -eq 'Return') {
        try { $p = [Windows.Input.KeyEventArgs].GetProperty('IsExtendedKey', [Reflection.BindingFlags]'NonPublic,Instance'); if ($p -and $p.GetValue($e)) { $id = -1 } } catch {}
    }
    @($id, "$k")
}
function Set-PfTecla([int]$id, [string]$nome, [bool]$desce) {
    $bs = $script:PfKeys[$id]
    $rot = if ($script:PfKeyNome.ContainsKey($id)) { $script:PfKeyNome[$id] } else { $nome }
    if ($desce) {
        [void]$script:PfJuntas.Add($id); if ($script:PfJuntas.Count -gt $script:PfJuntasMax) { $script:PfJuntasMax = $script:PfJuntas.Count }
        if ($bs) { foreach ($b in $bs) { $b.Background = Brush $AccentHex; $b.BorderBrush = Brush $AccentHex; $b.Child.Foreground = Brush '#0B1A22' } }
        if ($script:PfOk1.Add($id) -and $bs) { $tPfKbdTitulo.Text = "Testar teclas · $(@($script:PfOk1 | Where-Object { $script:PfKeys.ContainsKey($_) }).Count) de $($script:PfKeys.Count) funcionaram" }
        $tPfKbdUltima.Text = "Última tecla: $rot" + $(if (-not $bs) { ' (fora do desenho)' } else { '' })
    } else {
        [void]$script:PfJuntas.Remove($id)
        if ($bs) { foreach ($b in $bs) { $b.Background = Get-Tinta '#22C55E' 0x40; $b.BorderBrush = Get-Tinta '#22C55E' 0x90; $b.Child.Foreground = Brush '#86EFAC' } }
    }
    $tPfKbdJuntas.Text = "Apertadas juntas agora: $($script:PfJuntas.Count) · máximo: $($script:PfJuntasMax)"
}
function Show-PfKbdAviso([string]$msg) { $tPfKbdAviso.Text = $msg; $tPfKbdAviso.Visibility = 'Visible' }

# ---------------------------------------------------------------- SOM E HEADSET
function Load-PfSom {
    if (-not $script:PfOk) { return }
    $script:PfCarregando = $true
    try {
        $script:PfSaidas = @([PfNative.Som]::Lista(0)); $script:PfMics = @([PfNative.Som]::Lista(1))
        $cbPfSaida.Items.Clear(); foreach ($d in $script:PfSaidas) { [void]$cbPfSaida.Items.Add($d[1]) }
        $cbPfMic.Items.Clear(); foreach ($d in $script:PfMics) { [void]$cbPfMic.Items.Add($d[1]) }
        for ($i = 0; $i -lt $script:PfSaidas.Count; $i++) { if ($script:PfSaidas[$i][2] -eq '1') { $cbPfSaida.SelectedIndex = $i } }
        for ($i = 0; $i -lt $script:PfMics.Count; $i++) { if ($script:PfMics[$i][2] -eq '1') { $cbPfMic.SelectedIndex = $i } }
        if (-not $script:PfSaidas.Count) { [void]$cbPfSaida.Items.Add('Nenhuma saída de som ligada'); $cbPfSaida.SelectedIndex = 0; $cbPfSaida.IsEnabled = $false } else { $cbPfSaida.IsEnabled = $true }
        if (-not $script:PfMics.Count) { [void]$cbPfMic.Items.Add('Nenhum microfone ligado'); $cbPfMic.SelectedIndex = 0; $cbPfMic.IsEnabled = $false } else { $cbPfMic.IsEnabled = $true }
        Update-PfVolumes
    } catch { Log "Não consegui ler os dispositivos de som: $($_.Exception.Message)" }
    $script:PfCarregando = $false
}
function Get-PfSaidaId { $i = $cbPfSaida.SelectedIndex; if ($i -ge 0 -and $i -lt @($script:PfSaidas).Count) { $script:PfSaidas[$i][0] } }
function Get-PfMicId { $i = $cbPfMic.SelectedIndex; if ($i -ge 0 -and $i -lt @($script:PfMics).Count) { $script:PfMics[$i][0] } }
function Update-PfVolumes {
    $a = $script:PfCarregando; $script:PfCarregando = $true
    $s = Get-PfSaidaId; if ($s) { $v = [PfNative.Som]::Volume($s); if ($v -ge 0) { $slPfVolSaida.Value = $v } }
    $m = Get-PfMicId; if ($m) { $v = [PfNative.Som]::Volume($m); if ($v -ge 0) { $slPfVolMic.Value = $v } }
    $tPfVolSaidaV.Text = "$([int]$slPfVolSaida.Value)%"; $tPfVolMicV.Text = "$([int]$slPfVolMic.Value)%"
    $script:PfCarregando = $a
}
function Start-PfMedidor {
    if (-not $script:PfOk) { return }
    # Mantém o microfone aberto (sem salvar nada) para o Windows medir o volume
    try { [void][OdinNative.Audio]::Mci('close pfmedidor'); if ([OdinNative.Audio]::Mci('open new type waveaudio alias pfmedidor') -eq 0) { [void][OdinNative.Audio]::Mci('record pfmedidor'); $script:PfMedIni = Get-Date } } catch {}
    if (-not $script:PfTimerMic) {
        $script:PfTimerMic = New-Object Windows.Threading.DispatcherTimer; $script:PfTimerMic.Interval = [TimeSpan]::FromMilliseconds(70)
        $script:PfTimerMic.Add_Tick({
            $id = Get-PfMicId; if (-not $id) { return }
            try { $p = [PfNative.Som]::Pico($id); if ($p -ge 0) { $pbPfMic.Value = [math]::Max($p, $pbPfMic.Value * 0.8) } } catch {}
            if ($script:PfMedIni -and ((Get-Date) - $script:PfMedIni).TotalSeconds -gt 60) { try { [void][OdinNative.Audio]::Mci('stop pfmedidor'); [void][OdinNative.Audio]::Mci('close pfmedidor'); [void][OdinNative.Audio]::Mci('open new type waveaudio alias pfmedidor'); [void][OdinNative.Audio]::Mci('record pfmedidor'); $script:PfMedIni = Get-Date } catch {} }
        })
    }
    $script:PfTimerMic.Start()
}
function Play-PfTom([int]$ch) { try { $script:PfSnd = New-Object System.Media.SoundPlayer (New-Object IO.MemoryStream (, [OdinNative.Audio]::Tone(440, 1.2, $ch))); $script:PfSnd.Play() } catch { Log "Não consegui tocar o som: $($_.Exception.Message)" } }

# ---------------------------------------------------------------- CONTROLE
$script:PfPadBotoes = @(
    @{ M = 0x1000; N = 'A'; X = 440; Y = 165; C = '#22C55E' }, @{ M = 0x2000; N = 'B'; X = 475; Y = 130; C = '#EF4444' }
    @{ M = 0x4000; N = 'X'; X = 405; Y = 130; C = '#3B82F6' }, @{ M = 0x8000; N = 'Y'; X = 440; Y = 95; C = '#EAB308' }
    @{ M = 0x0001; N = '↑'; X = 210; Y = 185; C = '#9A9AA5' }, @{ M = 0x0002; N = '↓'; X = 210; Y = 245; C = '#9A9AA5' }
    @{ M = 0x0004; N = '←'; X = 176; Y = 215; C = '#9A9AA5' }, @{ M = 0x0008; N = '→'; X = 244; Y = 215; C = '#9A9AA5' }
    @{ M = 0x0010; N = 'Start'; X = 315; Y = 120; C = '#9A9AA5' }, @{ M = 0x0020; N = 'Back'; X = 255; Y = 120; C = '#9A9AA5' }
    @{ M = 0x0100; N = 'LB'; X = 140; Y = 40; C = '#9A9AA5' }, @{ M = 0x0200; N = 'RB'; X = 440; Y = 40; C = '#9A9AA5' }
    @{ M = 0x0040; N = 'L3'; X = 60; Y = 140; C = '#9A9AA5' }, @{ M = 0x0080; N = 'R3'; X = 370; Y = 270; C = '#9A9AA5' }
)
function Build-PfPad {
    $cvPfPad.Children.Clear(); $script:PfPadUi = @{ Bot = @{} }
    $fundo = New-Object Windows.Shapes.Rectangle; $fundo.Width = 520; $fundo.Height = 250; $fundo.RadiusX = 90; $fundo.RadiusY = 90; $fundo.Fill = Brush '#1E1E22'; $fundo.Stroke = Brush '#2E2E34'
    [Windows.Controls.Canvas]::SetLeft($fundo, 20); [Windows.Controls.Canvas]::SetTop($fundo, 45); [void]$cvPfPad.Children.Add($fundo)
    foreach ($b in $script:PfPadBotoes) {
        $w = if ($b.N.Length -gt 2) { 54 } else { 34 }
        $bd = New-Object Windows.Controls.Border; $bd.Width = $w; $bd.Height = 30; $bd.CornerRadius = 15; $bd.Background = Brush '#2A2A30'; $bd.BorderBrush = Brush $b.C; $bd.BorderThickness = 1.5
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $b.N; $t.FontSize = 12; $t.FontWeight = 'SemiBold'; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; $bd.Child = $t
        [Windows.Controls.Canvas]::SetLeft($bd, $b.X - $w / 2); [Windows.Controls.Canvas]::SetTop($bd, $b.Y - 15); [void]$cvPfPad.Children.Add($bd)
        $script:PfPadUi.Bot[$b.M] = @{ B = $bd; C = $b.C }
    }
    foreach ($s in @(@('L', 140, 140), @('R', 370, 210))) {
        $aro = New-Object Windows.Shapes.Ellipse; $aro.Width = 80; $aro.Height = 80; $aro.Stroke = Brush '#4A4A52'; $aro.StrokeThickness = 2
        [Windows.Controls.Canvas]::SetLeft($aro, $s[1] - 40); [Windows.Controls.Canvas]::SetTop($aro, $s[2] - 40); [void]$cvPfPad.Children.Add($aro)
        $dz = New-Object Windows.Shapes.Ellipse; $dz.Width = 16; $dz.Height = 16; $dz.Stroke = Brush '#3A3A42'; $dz.StrokeDashArray = New-Object Windows.Media.DoubleCollection (, [double[]]@(2, 2))
        [Windows.Controls.Canvas]::SetLeft($dz, $s[1] - 8); [Windows.Controls.Canvas]::SetTop($dz, $s[2] - 8); [void]$cvPfPad.Children.Add($dz)
        $pt = New-Object Windows.Shapes.Ellipse; $pt.Width = 18; $pt.Height = 18; $pt.Fill = Brush $AccentHex
        [void]$cvPfPad.Children.Add($pt); $script:PfPadUi[$s[0]] = @{ P = $pt; X = $s[1]; Y = $s[2] }
    }
    foreach ($g in @(@('LT', 40), @('RT', 500))) {
        $fd = New-Object Windows.Shapes.Rectangle; $fd.Width = 20; $fd.Height = 70; $fd.RadiusX = 4; $fd.RadiusY = 4; $fd.Fill = Brush '#2A2A30'
        [Windows.Controls.Canvas]::SetLeft($fd, $g[1]); [Windows.Controls.Canvas]::SetTop($fd, 0); [void]$cvPfPad.Children.Add($fd)
        $br = New-Object Windows.Shapes.Rectangle; $br.Width = 20; $br.Height = 0; $br.RadiusX = 4; $br.RadiusY = 4; $br.Fill = Brush $AccentHex
        [Windows.Controls.Canvas]::SetLeft($br, $g[1]); [Windows.Controls.Canvas]::SetTop($br, 70); [void]$cvPfPad.Children.Add($br)
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $g[0]; $tx.FontSize = 11; $tx.Foreground = Brush '#9A9AA5'
        [Windows.Controls.Canvas]::SetLeft($tx, $g[1] + 26); [Windows.Controls.Canvas]::SetTop($tx, 4); [void]$cvPfPad.Children.Add($tx)
        $script:PfPadUi[$g[0]] = $br
    }
}
function Start-PfPad {
    if (-not $script:PfOk) { return }
    if (-not $script:PfPadUi) { Build-PfPad }
    if (-not $script:PfTimerPad) {
        $script:PfTimerPad = New-Object Windows.Threading.DispatcherTimer; $script:PfTimerPad.Interval = [TimeSpan]::FromMilliseconds(33)
        $script:PfTimerPad.Add_Tick({ Update-PfPad })
    }
    $script:PfDrift = @{ L = 0; R = 0; N = 0 }
    $script:PfTimerPad.Start()
}
function Update-PfPad {
    $i = [math]::Max(0, $cbPfPad.SelectedIndex)
    $s = $null; try { $s = [PfNative.Pad]::Ler($i) } catch { $tPfPadStatus.Text = 'O Windows não tem o leitor de controles (XInput).'; $script:PfTimerPad.Stop(); return }
    if (-not $s) {
        $outros = @(); for ($j = 0; $j -lt 4; $j++) { try { if ([PfNative.Pad]::Ler($j)) { $outros += ($j + 1) } } catch {} }
        $tPfPadStatus.Text = if ($outros.Count) { "Nada no controle $($i + 1). Encontrei: controle $($outros -join ', ')." } else { 'Nenhum controle encontrado. Ligue o controle (cabo, Bluetooth ou receptor) e aperte um botão.' }
        $tPfPadStatus.Foreground = Brush '#9A9AA5'; return
    }
    $tPfPadStatus.Text = "Controle $($i + 1) conectado. Aperte os botões e mexa os analógicos."; $tPfPadStatus.Foreground = Brush '#6CCB5F'
    foreach ($k in $script:PfPadUi.Bot.Keys) { $u = $script:PfPadUi.Bot[$k]; $u.B.Background = if (($s[0] -band $k) -ne 0) { Brush $u.C } else { Brush '#2A2A30' } }
    $script:PfPadUi.LT.Height = 70 * $s[1] / 255; [Windows.Controls.Canvas]::SetTop($script:PfPadUi.LT, 70 - 70 * $s[1] / 255)
    $script:PfPadUi.RT.Height = 70 * $s[2] / 255; [Windows.Controls.Canvas]::SetTop($script:PfPadUi.RT, 70 - 70 * $s[2] / 255)
    foreach ($a in @(@('L', $s[3], $s[4]), @('R', $s[5], $s[6]))) {
        $u = $script:PfPadUi[$a[0]]; $x = $a[1] / 32768.0; $y = $a[2] / 32768.0
        [Windows.Controls.Canvas]::SetLeft($u.P, $u.X + $x * 31 - 9); [Windows.Controls.Canvas]::SetTop($u.P, $u.Y - $y * 31 - 9)
        $script:PfDrift["$($a[0])Agora"] = [math]::Sqrt($x * $x + $y * $y)
    }
    # Drift: analógico solto que não volta ao centro
    $semToque = ($s[0] -eq 0 -and $s[1] -lt 10 -and $s[2] -lt 10)
    if ($semToque) {
        $l = $script:PfDrift.LAgora; $r = $script:PfDrift.RAgora
        $tPfDrift.Text = 'Analógicos em repouso: esquerdo {0:N0}% · direito {1:N0}% fora do centro. ' -f ($l * 100), ($r * 100)
        if ($l -gt 0.15 -or $r -gt 0.15) { $tPfDrift.Text += 'Acima de 15% com o analógico solto é sinal de drift (o boneco anda sozinho).'; $tPfDrift.Foreground = Brush '#F5B83D' }
        else { $tPfDrift.Text += 'Normal.'; $tPfDrift.Foreground = Brush '#9A9AA5' }
    }
}

# ---------------------------------------------------------------- WEBCAM
function Load-PfCams {
    $spPfCams.Children.Clear()
    $cams = @(); try { $cams = @(Get-PnpDevice -PresentOnly -EA Stop | Where-Object { $_.Class -in @('Camera', 'Image') }) } catch {}
    if (-not $cams.Count) { $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Nenhuma câmera encontrada.'; $t.Style = $script:PfWin.FindResource('Sub'); [void]$spPfCams.Children.Add($t); return }
    foreach ($c in $cams) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,8'
        $st = New-Object Windows.Controls.TextBlock; $ok = ($c.Status -eq 'OK'); $st.Text = if ($ok) { 'Funcionando' } else { 'Com problema' }; $st.Foreground = Brush $(if ($ok) { '#6CCB5F' } else { '#F5B83D' }); [Windows.Controls.DockPanel]::SetDock($st, 'Right'); [void]$dp.Children.Add($st)
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $c.FriendlyName; $n.TextWrapping = 'Wrap'; [void]$dp.Children.Add($n)
        [void]$spPfCams.Children.Add($dp)
    }
}

# ---------------------------------------------------------------- Início
function Init-Perifericos {
    param($Janela, $Container)
    $script:PfWin = $Janela
    Load-PfCfg
    $x = $script:PfXaml
    if (Get-Command Convert-TemaXaml -EA SilentlyContinue) { $x = Convert-TemaXaml $x }
    $root = [Windows.Markup.XamlReader]::Parse($x)
    foreach ($n in ([regex]::Matches($x, 'x:Name="([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)) { $el = $root.FindName($n); if ($el) { Set-Variable -Name $n -Value $el -Scope Script } }
    $root.Name = 'pPerifericos'; $root.Visibility = 'Collapsed'
    [void]$Container.Children.Add($root); $script:PfPage = $root
    if (-not $script:PfOk) { $tPfErro.Text = "Parte dos testes não carregou: $($script:PfErro)"; $tPfErro.Visibility = 'Visible' }

    $Handlers['PfResumo'] = { param($v)
        $wpPfResumo.Children.Clear()
        foreach ($d in @($v)) {
            $b = New-Object Windows.Controls.Button; $b.Style = $script:PfWin.FindResource('Ghost'); $b.Tag = $d.A; $b.Margin = '0,0,8,8'; $b.MinHeight = 32; $b.Padding = '12,4'; $b.FontSize = 12
            $tem = [bool]$d.L; $txt = if ($tem) { "$($d.L)" } else { 'não detectado' }; if ($txt.Length -gt 34) { $txt = $txt.Substring(0, 33) + '…' }
            $tb = New-PfRun $d.G "  $txt"; if (-not $tem) { $b.Opacity = 0.55 }; $b.Content = $tb; $b.ToolTip = "$($d.L)"
            $b.Add_Click({ param($s) Set-PfAba ([string]$s.Tag) }); [void]$wpPfResumo.Children.Add($b) }
    }
    $Handlers['PfMonitores'] = { param($v) $script:PfMons = @($v); Fill-PfMonitores }
    $Handlers['PfDdc'] = { param($v)
        $m = Get-PfMon; if (-not $m -or $m.Dev -ne $v.Dev) { return }
        $script:PfCarregando = $true; $script:PfDdcModo = $null
        if ($v.Brilho) {
            $script:PfDdcModo = 'ddc'; $script:PfBrilhoMax = [math]::Max(1, $v.Brilho[1]); $slPfBrilho.Value = [math]::Round(100 * $v.Brilho[0] / $script:PfBrilhoMax); $dpPfBrilho.Visibility = 'Visible'
            if ($v.Contraste) { $script:PfContrasteMax = [math]::Max(1, $v.Contraste[1]); $slPfContraste.Value = [math]::Round(100 * $v.Contraste[0] / $script:PfContrasteMax); $dpPfContraste.Visibility = 'Visible' }
            $tPfDdc.Text = 'Muda direto no monitor, como pelos botões dele.'
        } elseif ($null -ne $v.Wmi) { $script:PfDdcModo = 'wmi'; $slPfBrilho.Value = $v.Wmi; $dpPfBrilho.Visibility = 'Visible'; $tPfDdc.Text = 'Brilho da tela do notebook.' }
        else { $tPfDdc.Text = 'Este monitor não aceita mudar brilho pelo computador. Se ele tiver a opção DDC/CI no menu (botões do monitor), ligue e abra esta aba de novo.' }
        $tPfBrilhoV.Text = "$([int]$slPfBrilho.Value)%"; $tPfContrasteV.Text = "$([int]$slPfContraste.Value)%"
        $script:PfCarregando = $false }
    $Handlers['PfMarcas'] = { param($v) $script:PfMarcasRes = @($v); Update-PfMarcas }

    Build-PfTestes; Build-PfMouseTiles; Build-PfTeclado
    foreach ($i in 1..4) { [void]$cbPfPad.Items.Add("Controle $i") }; $cbPfPad.SelectedIndex = 0
    Update-PfMarcas

    # Monitor
    $cbPfMon.Add_SelectionChanged({ if (-not $script:PfCarregando) { Show-PfMon } })
    $cbPfRes.Add_SelectionChanged({ if (-not $script:PfCarregando) { $script:PfCarregando = $true; Fill-PfHz; $script:PfCarregando = $false; Update-PfAplicar } })
    $cbPfHz.Add_SelectionChanged({ Update-PfAplicar })
    $btnPfAplicar.Add_Click({
        $m = Get-PfMon; $r = $script:PfResLista[$cbPfRes.SelectedIndex]; $h = $script:PfHzLista[$cbPfHz.SelectedIndex]
        if ($m -and $r -and $h) { Set-PfModo $m $r[0] $r[1] $h } })
    $btnPfAviso.Add_Click({ $a = $script:PfAvisoAlvo; if ($a) { Set-PfModo $a.Mon $a.Mon.Atual[0] $a.Mon.Atual[1] $a.Hz } })
    $slPfBrilho.Add_ValueChanged({ $tPfBrilhoV.Text = "$([int]$slPfBrilho.Value)%" })
    $slPfContraste.Add_ValueChanged({ $tPfContrasteV.Text = "$([int]$slPfContraste.Value)%" })
    $slPfBrilho.Add_PreviewMouseLeftButtonUp({ Set-PfBrilho 0x10 ([int]$slPfBrilho.Value) })
    $slPfContraste.Add_PreviewMouseLeftButtonUp({ Set-PfBrilho 0x12 ([int]$slPfContraste.Value) })
    $slPfBrilho.Add_KeyUp({ Set-PfBrilho 0x10 ([int]$slPfBrilho.Value) })
    $slPfContraste.Add_KeyUp({ Set-PfBrilho 0x12 ([int]$slPfContraste.Value) })
    $btnPfTelaWin.Add_Click({ Start-Process 'ms-settings:display' })
    $btnPfLuzNoturna.Add_Click({ Start-Process 'ms-settings:nightlight' })
    $btnPfGuia.Add_Click({ try { Show-GuiaMonitor } catch { Start-Process 'ms-settings:display-advanced' } })

    # Mouse
    $bdPfMouse.Add_PreviewMouseDown({ param($s, $e)
        $k = "$($e.ChangedButton)"
        if ($k -eq 'Left') {
            if ($script:PfUltSolta -and ((Get-Date) - $script:PfUltSolta).TotalMilliseconds -lt 60) {
                $script:PfFantasmas++; $tPfFantasma.Text = "Cliques fantasmas: $($script:PfFantasmas). O botão esquerdo registrou dois cliques quase juntos: sinal de defeito no botão (duplo clique sozinho)."; $tPfFantasma.Foreground = Brush '#F5B83D'
            }
            if ($e.ClickCount -eq 2) { Set-PfTile 'Duplo' $true; Set-PfTile 'Duplo' $false }
        }
        Set-PfTile $k $true; $e.Handled = $true })
    $bdPfMouse.Add_PreviewMouseUp({ param($s, $e) $k = "$($e.ChangedButton)"; if ($k -eq 'Left') { $script:PfUltSolta = Get-Date }; Set-PfTile $k $false; $e.Handled = $true })
    $bdPfMouse.Add_PreviewMouseWheel({ param($s, $e) $k = if ($e.Delta -gt 0) { 'Up' } else { 'Down' }; Set-PfTile $k $true; Set-PfTile $k $false; $e.Handled = $true })
    $bdPfMouse.Add_ContextMenuOpening({ param($s, $e) $e.Handled = $true })
    $btnPfMouseZerar.Add_Click({ Build-PfMouseTiles; $tPfPolling.Text = '' })
    $btnPfPolling.Add_Click({
        if (-not $script:PfRawOk) {
            try {
                $h = (New-Object System.Windows.Interop.WindowInteropHelper($script:PfWin)).Handle
                [void][OdinNative.RawMouse]::Register($h)
                $script:PfRawHook = [OdinNative.RawMouse].GetMethod('Hook').CreateDelegate([System.Windows.Interop.HwndSourceHook])
                [System.Windows.Interop.HwndSource]::FromHwnd($h).AddHook($script:PfRawHook); $script:PfRawOk = $true
            } catch { $tPfPolling.Text = 'Medição indisponível neste PC.'; return }
        }
        $script:PfPoll = @{ Max = 0; N = 0; Ult = [OdinNative.RawMouse]::Count }
        $tPfPolling.Text = 'Mexa o mouse rápido em círculos...'
        $script:PfPollTimer = New-Object Windows.Threading.DispatcherTimer; $script:PfPollTimer.Interval = [TimeSpan]::FromMilliseconds(500)
        $script:PfPollTimer.Add_Tick({
            $p = $script:PfPoll; $c = [OdinNative.RawMouse]::Count; $taxa = ($c - $p.Ult) * 2; $p.Ult = $c
            if ($taxa -gt $p.Max) { $p.Max = $taxa }; $p.N++
            if ($p.N -ge 10) {
                $script:PfPollTimer.Stop()
                $std = @(125, 250, 500, 1000, 2000, 4000, 8000) | Sort-Object { [math]::Abs($_ - $p.Max) } | Select-Object -First 1
                $tPfPolling.Text = if ($p.Max -lt 60) { 'Não detectei movimento. Tente de novo.' } else { "≈ $std Hz (medido: $($p.Max)/s)" }
            } else { $tPfPolling.Text = "Medindo... $($p.Max)/s" } })
        $script:PfPollTimer.Start() })
    $slPfVel.Add_ValueChanged({ $tPfVelV.Text = "$([int]$slPfVel.Value)"; if (-not $script:PfCarregando) { [void][PfNative.Spi]::SetP(0x71, [int]$slPfVel.Value) } })
    $chkPfAcel.Add_Click({ [void][PfNative.Spi]::SetAceleracao([bool]$chkPfAcel.IsChecked); Log $(if ($chkPfAcel.IsChecked) { 'Aceleração do ponteiro ligada.' } else { 'Aceleração do ponteiro desligada.' }) })
    $slPfRoda.Add_ValueChanged({ $tPfRodaV.Text = "$([int]$slPfRoda.Value)"; if (-not $script:PfCarregando) { [void][PfNative.Spi]::SetU(0x69, [int]$slPfRoda.Value) } })
    $slPfDuplo.Add_ValueChanged({ $tPfDuploV.Text = "$([int]$slPfDuplo.Value) ms"; if (-not $script:PfCarregando) { [void][PfNative.Spi]::SetU(0x20, [int]$slPfDuplo.Value) } })
    $chkPfTrocar.Add_Click({ [void][PfNative.Spi]::SetU(0x21, $(if ($chkPfTrocar.IsChecked) { 1 } else { 0 })); Log $(if ($chkPfTrocar.IsChecked) { 'Botões do mouse trocados (canhoto).' } else { 'Botões do mouse no padrão.' }) })
    $btnPfMouseWin.Add_Click({ Start-Process 'ms-settings:mousetouchpad' })

    # Teclado (o quadro pega o foco no clique e não deixa a página roubar de volta)
    $bdPfKbd.FocusVisualStyle = $null
    $bdPfKbd.Add_PreviewMouseLeftButtonDown({ param($s, $e) [void]$bdPfKbd.Focus(); [void][Windows.Input.Keyboard]::Focus($bdPfKbd); $e.Handled = $true })
    $bdPfKbd.Add_GotKeyboardFocus({ $bdPfKbd.BorderBrush = Brush $AccentHex; $bdPfKbdFoco.Visibility = 'Collapsed' })
    $bdPfKbd.Add_LostKeyboardFocus({ $bdPfKbd.BorderBrush = Brush '#2E2E34'; $bdPfKbdFoco.Visibility = 'Visible'; if ($script:PfJuntas) { $script:PfJuntas.Clear() } })
    $bdPfKbd.Add_PreviewKeyDown({ param($s, $e)
        $r = Get-PfKeyId $e; $id = $r[0]; $agora = Get-Date
        if ($e.IsRepeat) {
            if ($script:PfDesce[$id] -and -not $script:PfPresaAvisada[$id] -and ($agora - $script:PfDesce[$id]).TotalSeconds -gt 4) {
                $script:PfPresaAvisada[$id] = $true; Show-PfKbdAviso "A tecla $(if ($script:PfKeyNome[$id]) { $script:PfKeyNome[$id] } else { $r[1] }) está apertada há mais de 4 segundos. Se você não está segurando, ela pode estar presa."
            }
        } else {
            if ($script:PfSobe[$id] -and ($agora - $script:PfSobe[$id]).TotalMilliseconds -lt 35) {
                Show-PfKbdAviso "A tecla $(if ($script:PfKeyNome[$id]) { $script:PfKeyNome[$id] } else { $r[1] }) registrou dois toques quase juntos. Se você apertou só uma vez, ela está repetindo sozinha (defeito no switch)."
            }
            $script:PfDesce[$id] = $agora; Set-PfTecla $id $r[1] $true
        }
        $e.Handled = $true })
    $bdPfKbd.Add_PreviewKeyUp({ param($s, $e)
        $r = Get-PfKeyId $e; $id = $r[0]
        if ($r[1] -eq 'Snapshot') { Set-PfTecla $id $r[1] $true }
        $script:PfSobe[$id] = Get-Date; $script:PfDesce.Remove($id); $script:PfPresaAvisada.Remove($id)
        Set-PfTecla $id $r[1] $false; $e.Handled = $true })
    $btnPfKbdZerar.Add_Click({ Reset-PfTeclado; [void]$bdPfKbd.Focus() })
    $slPfAtraso.Add_ValueChanged({ Update-PfTecladoTextos; if (-not $script:PfCarregando) { [void][PfNative.Spi]::SetU(0x17, [int]$slPfAtraso.Value) } })
    $slPfRepet.Add_ValueChanged({ Update-PfTecladoTextos; if (-not $script:PfCarregando) { [void][PfNative.Spi]::SetU(0x0B, [int]$slPfRepet.Value) } })
    $chkPfAtalhos.Add_Click({ [PfNative.Spi]::Atalhos(-not [bool]$chkPfAtalhos.IsChecked); Log $(if ($chkPfAtalhos.IsChecked) { 'Atalhos de acessibilidade do teclado desligados.' } else { 'Atalhos de acessibilidade do teclado ligados de novo.' }) })
    $chkPfWin.Add_Click({
        $on = [bool]$chkPfWin.IsChecked
        if ($on) { if (-not [PfNative.WinKey]::Ligar()) { $chkPfWin.IsChecked = $false; Log 'Não consegui ligar o bloqueio da tecla Windows.'; return } } else { [PfNative.WinKey]::Desligar() }
        $script:PfCfg.WinKey = $on; Save-PfCfg
        Log $(if ($on) { 'Tecla Windows desligada em jogos de tela cheia.' } else { 'Tecla Windows funcionando sempre.' }) })
    $btnPfIdioma.Add_Click({ Start-Process 'ms-settings:regionlanguage' })

    # Som
    $cbPfSaida.Add_SelectionChanged({
        if ($script:PfCarregando) { return }; $id = Get-PfSaidaId; if (-not $id) { return }
        if ([PfNative.Som]::Padrao($id)) { Log "Saída de som: $($cbPfSaida.SelectedItem)" } else { Log 'O Windows não aceitou trocar a saída de som.' }
        Update-PfVolumes })
    $cbPfMic.Add_SelectionChanged({
        if ($script:PfCarregando) { return }; $id = Get-PfMicId; if (-not $id) { return }
        if ([PfNative.Som]::Padrao($id)) { Log "Microfone: $($cbPfMic.SelectedItem)" } else { Log 'O Windows não aceitou trocar o microfone.' }
        Update-PfVolumes; Start-PfMedidor })
    $slPfVolSaida.Add_ValueChanged({ $tPfVolSaidaV.Text = "$([int]$slPfVolSaida.Value)%"; if (-not $script:PfCarregando) { $id = Get-PfSaidaId; if ($id) { [void][PfNative.Som]::SetVolume($id, [int]$slPfVolSaida.Value) } } })
    $slPfVolMic.Add_ValueChanged({ $tPfVolMicV.Text = "$([int]$slPfVolMic.Value)%"; if (-not $script:PfCarregando) { $id = Get-PfMicId; if ($id) { [void][PfNative.Som]::SetVolume($id, [int]$slPfVolMic.Value) } } })
    $btnPfSomEsq.Add_Click({ Play-PfTom 0 }); $btnPfSomDir.Add_Click({ Play-PfTom 1 }); $btnPfSomAmbos.Add_Click({ Play-PfTom 2 })
    $btnPfSomPainel.Add_Click({ Start-Process 'mmsys.cpl' })
    $btnPfSomConfig.Add_Click({ Start-Process 'ms-settings:sound' })
    $Handlers['PfMic'] = { param($v) $tPfMic.Text = $v; if ($v -like 'Pronto*' -or $v -like 'Nenhum*') { $btnPfMicOuvir.IsEnabled = $true; if ($script:PfAba -eq 'som') { Start-PfMedidor } } }
    $btnPfMicOuvir.Add_Click({
        $btnPfMicOuvir.IsEnabled = $false; Stop-PfAtivo; $tPfMic.Text = 'Gravando 5 segundos... fale algo!'
        Start-Task 'Teste do microfone' {
            $f = Join-Path $Arg 'teste-microfone.wav'
            [void][OdinNative.Audio]::Mci('close odinrec')
            if ([OdinNative.Audio]::Mci('open new type waveaudio alias odinrec') -ne 0) { Send 'PfMic' 'Nenhum microfone encontrado.'; return }
            [void][OdinNative.Audio]::Mci('set odinrec bitspersample 16 channels 1 samplespersec 44100')
            [void][OdinNative.Audio]::Mci('record odinrec'); Start-Sleep 5
            [void][OdinNative.Audio]::Mci('stop odinrec'); [void][OdinNative.Audio]::Mci("save odinrec `"$f`""); [void][OdinNative.Audio]::Mci('close odinrec')
            Send 'PfMic' 'Tocando a gravação...'
            (New-Object System.Media.SoundPlayer $f).PlaySync()
            Send 'PfMic' 'Pronto. Se não ouviu nada, confira o microfone escolhido e o volume dele.'
        } $DataDir })

    # Controle e webcam
    $cbPfPad.Add_SelectionChanged({ if ($script:PfDrift) { $script:PfDrift = @{ L = 0; R = 0; N = 0 } } })
    $btnPfVibrar.Add_Click({
        $i = [math]::Max(0, $cbPfPad.SelectedIndex)
        try { [PfNative.Pad]::Vibrar($i, 40000, 40000) } catch { return }
        $script:PfVibTimer = New-Object Windows.Threading.DispatcherTimer; $script:PfVibTimer.Interval = [TimeSpan]::FromMilliseconds(900); $script:PfVibTimer.Tag = $i
        $script:PfVibTimer.Add_Tick({ $script:PfVibTimer.Stop(); try { [PfNative.Pad]::Vibrar([int]$script:PfVibTimer.Tag, 0, 0) } catch {} })
        $script:PfVibTimer.Start() })
    $btnPfJoy.Add_Click({ Start-Process 'joy.cpl' })
    $btnPfCam.Add_Click({ Start-Process 'microsoft.windows.camera:' })
    $btnPfCamPriv.Add_Click({ Start-Process 'ms-settings:privacy-webcam' })

    if ($script:PfOk -and $script:PfCfg.WinKey) { try { [void][PfNative.WinKey]::Ligar() } catch {} }
    $root
}
# Chamado pela navegação do ROdin ao abrir a página
function Show-PfPagina {
    if (-not $script:PfResumoPedido) { $script:PfResumoPedido = $true
        Start-Task 'Aparelhos conectados' {
            function N($c, [string]$f) { @(Get-CimInstance $c -EA SilentlyContinue | ForEach-Object { "$($_.$f)" } | Where-Object { $_ -and $_ -notmatch '^(Generic|Gen.rico|Dispositivo|HID-compliant|Compat.vel com HID)' } | Select-Object -Unique) }
            $mon = @(); try { $mon = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -EA Stop | ForEach-Object { (-join ($_.UserFriendlyName | Where-Object { $_ } | ForEach-Object { [char]$_ })).Trim() } | Where-Object { $_ }) } catch {}
            $cam = @(Get-PnpDevice -PresentOnly -EA SilentlyContinue | Where-Object { $_.Class -in 'Camera', 'Image' -and $_.Status -eq 'OK' } | ForEach-Object { $_.FriendlyName } | Select-Object -Unique)
            $pad = @(Get-PnpDevice -PresentOnly -EA SilentlyContinue | Where-Object { $_.Status -eq 'OK' -and $_.FriendlyName -match 'Xbox|Controller|Gamepad|DualSense|DualShock|Wireless Controller' } | ForEach-Object { $_.FriendlyName } | Select-Object -Unique)
            $som = N 'Win32_SoundDevice' 'Name'
            Send 'PfResumo' @(@{ A = 'monitor'; G = 'E7F4'; L = $(if ($mon.Count) { $mon -join ', ' } else { "$(@(Get-CimInstance Win32_DesktopMonitor -EA SilentlyContinue).Count) monitor(es)" }) },
                @{ A = 'mouse'; G = 'E962'; L = $(($m = N 'Win32_PointingDevice' 'Name') | Select-Object -First 1); N = @($m).Count },
                @{ A = 'teclado'; G = 'E765'; L = $(($k = N 'Win32_Keyboard' 'Description') | Select-Object -First 1); N = @($k).Count },
                @{ A = 'som'; G = 'E7F6'; L = ($som | Select-Object -First 1); N = @($som).Count },
                @{ A = 'controle'; G = 'E7FC'; L = ($pad | Select-Object -First 1); N = $pad.Count },
                @{ A = 'webcam'; G = 'E722'; L = ($cam | Select-Object -First 1); N = $cam.Count })
        } }
    if (-not $script:PfMarcasPedido) { $script:PfMarcasPedido = $true; Start-Task 'Procurando programas das marcas' $script:PfJobMarcas $script:PfMarcas }
    Set-PfAba $script:PfAba
}
