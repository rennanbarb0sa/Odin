<#
    Odin - central gratuita do seu PC, do celular Android e da TV
    Monitoramento, limpeza, otimização para jogos, programas, rede, Android e Android TV.
    Inspirado no HUB Pro (Mestres da Informática).
    Requisitos: Windows 10 (1809+) ou 11, 64 bits. Abra pelo "Iniciar Odin.bat".
    Licença: MIT.
#>

param([switch]$Monitor, [switch]$Manutencao, [switch]$Bandeja, [switch]$Visivel)

$OdinVersion = '1.0.0'
# Repositório do GitHub usado para atualizações e para "Reportar problema" (formato: usuario/repositorio)
$OdinRepo = 'rennanbarb0sa/Odin'

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------- Admin
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -and -not ($Monitor -or $Manutencao)) {
    $extra = if ($Bandeja) { ' -Bandeja' } else { '' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"$extra"
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

$NativeCs = @'
using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Net;

namespace OdinNative
{
    public static class Mem
    {
        [StructLayout(LayoutKind.Sequential, Pack = 4)]
        struct TP { public int Count; public long Luid; public int Attr; }
        [DllImport("ntdll.dll")] static extern int NtSetSystemInformation(int cls, ref int info, int len);
        [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr h, uint acc, out IntPtr tok);
        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
        [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr tok, bool dis, ref TP n, int len, IntPtr p, IntPtr r);
        [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);

        static void Enable(string name)
        {
            IntPtr t;
            if (!OpenProcessToken(GetCurrentProcess(), 0x28, out t)) return;
            TP tp = new TP(); tp.Count = 1; tp.Attr = 2;
            long luid;
            LookupPrivilegeValue(null, name, out luid);
            tp.Luid = luid;
            AdjustTokenPrivileges(t, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
            CloseHandle(t);
        }
        // Retorna 0 em caso de sucesso (NTSTATUS)
        public static int PurgeStandby()
        {
            Enable("SeProfileSingleProcessPrivilege");
            int cmd = 4; // MemoryPurgeStandbyList
            return NtSetSystemInformation(80, ref cmd, 4);
        }
    }

    public static class Bench
    {
        static bool IsPrime(int n)
        {
            if (n < 2) return false;
            if ((n & 1) == 0) return n == 2;
            for (int i = 3; (long)i * i <= n; i += 2) if (n % i == 0) return false;
            return true;
        }
        static long Work(int ms)
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            long ops = 0; int n = 1000000; long found = 0;
            while (sw.ElapsedMilliseconds < ms)
            {
                for (int k = 0; k < 1000; k++) { if (IsPrime(n)) found++; n++; if (n > 3000000) n = 1000000; }
                ops += 1000;
            }
            if (found < 0) ops = 0;
            return ops;
        }
        public static double Single(int ms) { return Work(ms) / (ms / 1000.0); }
        public static double Multi(int ms)
        {
            int c = Environment.ProcessorCount;
            long[] r = new long[c];
            Thread[] ts = new Thread[c];
            for (int i = 0; i < c; i++)
            {
                int idx = i;
                ts[i] = new Thread(() => { r[idx] = Work(ms); });
                ts[i].Start();
            }
            long total = 0;
            for (int i = 0; i < c; i++) { ts[i].Join(); total += r[i]; }
            return total / (ms / 1000.0);
        }
        // GB/s de cópia de memória
        public static double Ram(int ms)
        {
            byte[] a = new byte[256 << 20], b = new byte[256 << 20];
            for (int i = 0; i < a.Length; i += 4096) a[i] = (byte)i;
            Buffer.BlockCopy(a, 0, b, 0, a.Length);
            var sw = System.Diagnostics.Stopwatch.StartNew();
            double bytes = 0;
            while (sw.ElapsedMilliseconds < ms) { Buffer.BlockCopy(a, 0, b, 0, a.Length); bytes += a.Length; }
            return bytes / sw.Elapsed.TotalSeconds / 1e9;
        }
    }

    public static class Files
    {
        static bool IsLink(string d)
        {
            try { return (new DirectoryInfo(d).Attributes & FileAttributes.ReparsePoint) != 0; } catch { return true; }
        }
        public static long DirSize(string p)
        {
            long s = 0;
            var st = new Stack<string>(); st.Push(p);
            while (st.Count > 0)
            {
                string d = st.Pop();
                try { foreach (var f in Directory.GetFiles(d)) { try { s += new FileInfo(f).Length; } catch { } } } catch { }
                try { foreach (var sd in Directory.GetDirectories(d)) { if (!IsLink(sd)) st.Push(sd); } } catch { }
            }
            return s;
        }
        public static List<string> AllFiles(string root, long minSize)
        {
            var r = new List<string>();
            var st = new Stack<string>(); st.Push(root);
            while (st.Count > 0)
            {
                string d = st.Pop();
                try { foreach (var f in Directory.GetFiles(d)) { try { if (new FileInfo(f).Length >= minSize) r.Add(f); } catch { } } } catch { }
                try { foreach (var sd in Directory.GetDirectories(d)) { if (!IsLink(sd)) st.Push(sd); } } catch { }
            }
            return r;
        }
        public static string Hash(string f, bool partial)
        {
            using (var md5 = MD5.Create())
            using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, 1 << 20))
            {
                byte[] h;
                if (partial) { var buf = new byte[65536]; int n = fs.Read(buf, 0, buf.Length); h = md5.ComputeHash(buf, 0, n); }
                else h = md5.ComputeHash(fs);
                return BitConverter.ToString(h);
            }
        }
        public static List<List<string>> Duplicates(string root, long min)
        {
            var bySize = new Dictionary<long, List<string>>();
            foreach (var f1 in AllFiles(root, min))
            {
                long len;
                try { len = new FileInfo(f1).Length; } catch { continue; }
                List<string> g1;
                if (!bySize.TryGetValue(len, out g1)) { g1 = new List<string>(); bySize[len] = g1; }
                g1.Add(f1);
            }
            var res = new List<List<string>>();
            foreach (var kv in bySize)
            {
                if (kv.Value.Count < 2) continue;
                var byPart = new Dictionary<string, List<string>>();
                foreach (var f2 in kv.Value)
                {
                    string h2;
                    try { h2 = Hash(f2, true); } catch { continue; }
                    List<string> g2;
                    if (!byPart.TryGetValue(h2, out g2)) { g2 = new List<string>(); byPart[h2] = g2; }
                    g2.Add(f2);
                }
                foreach (var pg in byPart.Values)
                {
                    if (pg.Count < 2) continue;
                    if (kv.Key <= 65536) { res.Add(pg); continue; }
                    var byFull = new Dictionary<string, List<string>>();
                    foreach (var f3 in pg)
                    {
                        string h3;
                        try { h3 = Hash(f3, false); } catch { continue; }
                        List<string> g3;
                        if (!byFull.TryGetValue(h3, out g3)) { g3 = new List<string>(); byFull[h3] = g3; }
                        g3.Add(f3);
                    }
                    foreach (var fg in byFull.Values) if (fg.Count > 1) res.Add(fg);
                }
            }
            return res;
        }
    }

    public static class Win
    {
        [StructLayout(LayoutKind.Sequential)] struct MARGINS { public int l, r, t, b; }
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);
        [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref MARGINS m);
        public static void DarkTitle(IntPtr h) { int v = 1; DwmSetWindowAttribute(h, 20, ref v, 4); }
        public static int Mica(IntPtr h)
        {
            MARGINS m = new MARGINS(); m.l = -1; m.r = -1; m.t = -1; m.b = -1;
            DwmExtendFrameIntoClientArea(h, ref m);
            int v = 2; return DwmSetWindowAttribute(h, 38, ref v, 4);
        }
        [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
        [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
        public static void ClickThrough(IntPtr h)
        {
            int ex = GetWindowLong(h, -20);
            SetWindowLong(h, -20, ex | 0x20 | 0x80000 | 0x80 | 0x08000000);
        }
    }

    public static class RawMouse
    {
        [StructLayout(LayoutKind.Sequential)]
        struct RID { public ushort Page; public ushort Usage; public uint Flags; public IntPtr Target; }
        [DllImport("user32.dll", SetLastError = true)] static extern bool RegisterRawInputDevices(RID[] d, uint n, uint size);
        public static long Count;
        public static bool Register(IntPtr hwnd)
        {
            var r = new RID[1];
            r[0].Page = 1; r[0].Usage = 2; r[0].Flags = 0x100; r[0].Target = hwnd;
            return RegisterRawInputDevices(r, 1, (uint)Marshal.SizeOf(typeof(RID)));
        }
        public static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled)
        {
            if (msg == 0x00FF) Interlocked.Increment(ref Count);
            return IntPtr.Zero;
        }
    }

    public static class Drop
    {
        [DllImport("shell32.dll")] static extern void DragAcceptFiles(IntPtr h, bool a);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern uint DragQueryFile(IntPtr hDrop, uint i, StringBuilder f, uint n);
        [DllImport("shell32.dll")] static extern void DragFinish(IntPtr h);
        [DllImport("user32.dll")] static extern bool ChangeWindowMessageFilterEx(IntPtr h, uint msg, uint action, IntPtr p);
        static List<string> pending = new List<string>();
        public static void Enable(IntPtr h)
        {
            ChangeWindowMessageFilterEx(h, 0x233, 1, IntPtr.Zero);
            ChangeWindowMessageFilterEx(h, 0x4A, 1, IntPtr.Zero);
            ChangeWindowMessageFilterEx(h, 0x49, 1, IntPtr.Zero);
            DragAcceptFiles(h, true);
        }
        public static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled)
        {
            if (msg == 0x233)
            {
                uint n = DragQueryFile(w, 0xFFFFFFFF, null, 0);
                for (uint i = 0; i < n; i++)
                {
                    var sb = new StringBuilder(1024);
                    DragQueryFile(w, i, sb, 1024);
                    lock (pending) pending.Add(sb.ToString());
                }
                DragFinish(w);
                handled = true;
            }
            return IntPtr.Zero;
        }
        public static string[] Take() { lock (pending) { var a = pending.ToArray(); pending.Clear(); return a; } }
    }


    public static class Speed
    {
        // Estado lido pela interface (também preenchido pelo modo Ookla)
        public static volatile int Phase;          // 0 parado, 1 ping, 2 download, 3 upload, 4 concluído, 5 erro
        public static double CurMbps, DownMbps, UpMbps, PingIdle, PingDown, PingUp, Jitter, Progress;
        public static string Error = "";
        public static int Streams;
        static long bytes;
        static volatile bool running;
        static List<double> loaded = new List<double>();

        public static string Base = "https://speed.cloudflare.com";

        static HttpWebRequest Req(string url, string method)
        {
            var r = (HttpWebRequest)WebRequest.Create(url);
            r.Method = method; r.Timeout = 15000; r.ReadWriteTimeout = 15000; r.KeepAlive = true;
            r.Proxy = WebRequest.DefaultWebProxy; r.UserAgent = "Odin-SpeedTest/1.0";
            return r;
        }
        static double Latency()
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            var r = Req(Base + "/__down?bytes=0&r=" + Guid.NewGuid().ToString("N"), "GET");
            using (var resp = (HttpWebResponse)r.GetResponse()) { }
            double ms = sw.Elapsed.TotalMilliseconds;
            return ms;
        }
        public static string Meta()
        {
            var r = Req(Base + "/meta", "GET");
            using (var resp = (HttpWebResponse)r.GetResponse())
            using (var sr = new StreamReader(resp.GetResponseStream())) return sr.ReadToEnd();
        }
        public static void Start(int seconds)
        {
            if (running) return;
            running = true;
            var t = new Thread(() => Run(seconds)); t.IsBackground = true; t.Start();
        }
        public static void Stop() { running = false; }

        static double Measure(int seconds, bool upload, int streams)
        {
            bytes = 0; CurMbps = 0; Streams = streams;
            var sw = System.Diagnostics.Stopwatch.StartNew();
            var workers = new List<Thread>();
            byte[] payload = new byte[4 << 20];
            new Random().NextBytes(payload);
            for (int i = 0; i < streams; i++)
            {
                var w = new Thread(() =>
                {
                    var buf = new byte[1 << 16];
                    while (running && sw.Elapsed.TotalSeconds < seconds)
                    {
                        try
                        {
                            if (!upload)
                            {
                                var r = Req(Base + "/__down?bytes=50000000&r=" + Guid.NewGuid().ToString("N"), "GET");
                                using (var resp = r.GetResponse())
                                using (var st = resp.GetResponseStream())
                                {
                                    int n;
                                    while (running && sw.Elapsed.TotalSeconds < seconds && (n = st.Read(buf, 0, buf.Length)) > 0) Interlocked.Add(ref bytes, n);
                                    if (sw.Elapsed.TotalSeconds >= seconds) r.Abort();
                                }
                            }
                            else
                            {
                                var r = Req(Base + "/__up?r=" + Guid.NewGuid().ToString("N"), "POST");
                                r.ContentType = "application/octet-stream"; r.ContentLength = payload.Length; r.AllowWriteStreamBuffering = false;
                                using (var st = r.GetRequestStream())
                                {
                                    for (int off = 0; off < payload.Length && running && sw.Elapsed.TotalSeconds < seconds; off += 65536)
                                    {
                                        int len = Math.Min(65536, payload.Length - off);
                                        st.Write(payload, off, len); Interlocked.Add(ref bytes, len);
                                    }
                                }
                                if (sw.Elapsed.TotalSeconds >= seconds) { r.Abort(); break; }
                                using (var resp = r.GetResponse()) { }
                            }
                        }
                        catch { if (!running) break; Thread.Sleep(100); }
                    }
                });
                w.IsBackground = true; w.Start(); workers.Add(w);
            }
            // Latência com carga (em paralelo)
            var lat = new List<double>();
            var lt = new Thread(() =>
            {
                while (running && sw.Elapsed.TotalSeconds < seconds)
                {
                    try { double l = Latency(); lock (lat) lat.Add(l); } catch { }
                    Thread.Sleep(400);
                }
            });
            lt.IsBackground = true; lt.Start();
            // Amostragem: velocidade instantânea (janela de 1 s) e média após o aquecimento
            var hist = new List<KeyValuePair<double, long>>();
            double warm = seconds * 0.25; long warmBytes = -1; double warmT = 0;
            while (running && sw.Elapsed.TotalSeconds < seconds)
            {
                Thread.Sleep(150);
                double t = sw.Elapsed.TotalSeconds; long b = Interlocked.Read(ref bytes);
                hist.Add(new KeyValuePair<double, long>(t, b));
                while (hist.Count > 1 && t - hist[0].Key > 1.0) hist.RemoveAt(0);
                double dt = t - hist[0].Key;
                if (dt > 0.2) CurMbps = (b - hist[0].Value) * 8 / dt / 1e6;
                if (warmBytes < 0 && t >= warm) { warmBytes = b; warmT = t; }
                Progress = Math.Min(1.0, t / seconds);
            }
            double total = sw.Elapsed.TotalSeconds; long end = Interlocked.Read(ref bytes);
            foreach (var w in workers) w.Join(3000);
            lt.Join(2000);
            lock (lat) { loaded = new List<double>(lat); }
            if (warmBytes < 0) { warmBytes = 0; warmT = 0; }
            return (end - warmBytes) * 8 / Math.Max(0.5, total - warmT) / 1e6;
        }
        static double Median(List<double> l) { if (l.Count == 0) return 0; var c = new List<double>(l); c.Sort(); return c[c.Count / 2]; }

        static void Run(int seconds)
        {
            try
            {
                ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
                ServicePointManager.DefaultConnectionLimit = 64;
                ServicePointManager.Expect100Continue = false;
                Error = ""; DownMbps = 0; UpMbps = 0; PingIdle = 0; PingDown = 0; PingUp = 0; Jitter = 0; CurMbps = 0; Progress = 0;
                Phase = 1;
                Latency(); // aquece a conexão (DNS + TLS)
                var p = new List<double>();
                for (int i = 0; i < 12 && running; i++) { try { p.Add(Latency()); } catch { } Thread.Sleep(80); }
                if (p.Count == 0) throw new Exception("Sem resposta do servidor de teste.");
                var srt = new List<double>(p); srt.Sort();
                PingIdle = srt[0];
                double j = 0; for (int i = 1; i < p.Count; i++) j += Math.Abs(p[i] - p[i - 1]);
                Jitter = p.Count > 1 ? j / (p.Count - 1) : 0;
                Phase = 2;
                DownMbps = Measure(seconds, false, 8); PingDown = Median(loaded); CurMbps = DownMbps;
                Thread.Sleep(400);
                Phase = 3;
                UpMbps = Measure(seconds, true, 6); PingUp = Median(loaded); CurMbps = UpMbps;
                Phase = running ? 4 : 0;
            }
            catch (Exception ex) { Error = ex.Message; Phase = 5; }
            finally { running = false; }
        }
    }

    public static class Audio
    {
        [DllImport("winmm.dll", CharSet = CharSet.Unicode)] static extern int mciSendString(string cmd, StringBuilder ret, int len, IntPtr cb);
        public static int Mci(string c) { return mciSendString(c, null, 0, IntPtr.Zero); }
        // canal: 0 = esquerdo, 1 = direito, 2 = ambos
        public static byte[] Tone(int freq, double secs, int channel)
        {
            int rate = 44100; int n = (int)(rate * secs); int dataLen = n * 4;
            var ms = new MemoryStream(); var bw = new BinaryWriter(ms);
            bw.Write(Encoding.ASCII.GetBytes("RIFF")); bw.Write(36 + dataLen); bw.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
            bw.Write(16); bw.Write((short)1); bw.Write((short)2); bw.Write(rate); bw.Write(rate * 4); bw.Write((short)4); bw.Write((short)16);
            bw.Write(Encoding.ASCII.GetBytes("data")); bw.Write(dataLen);
            for (int i = 0; i < n; i++)
            {
                double env = Math.Min(1.0, Math.Min(i, n - i) / 2000.0);
                short v = (short)(Math.Sin(2 * Math.PI * freq * i / rate) * 12000 * env);
                bw.Write(channel != 1 ? v : (short)0);
                bw.Write(channel != 0 ? v : (short)0);
            }
            bw.Flush();
            return ms.ToArray();
        }
    }
}

'@
$NativeErr = $null
try { Add-Type -TypeDefinition $NativeCs -Language CSharp -IgnoreWarnings -ErrorAction Stop } catch { $NativeErr = $_.Exception.Message }

# Esconde a janela do console
try {
    Add-Type -Name Win -Namespace Native -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
'@
    if (-not $Visivel) { [void][Native.Win]::ShowWindow([Native.Win]::GetConsoleWindow(), 0) }
} catch {}

$DataDir = Join-Path $env:ProgramData 'Odin'
$OldDir = Join-Path $env:ProgramData 'HubRennan'
if ((Test-Path $OldDir) -and -not (Test-Path $DataDir)) { Rename-Item $OldDir 'Odin' -EA SilentlyContinue }  # mantém backups da versão anterior
if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
$BackupFile = Join-Path $DataDir 'desfazer.json'
$HistFile   = Join-Path $DataDir 'historico.json'
$LogFile    = Join-Path $DataDir 'log.txt'

# ---------------------------------------------------------------- Infra de tarefas em segundo plano
$LogQ = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
$ResQ = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
$Sync = [hashtable]::Synchronized(@{ Run = $true; Stats = $null; Adb = $null; Serial = $null })
$script:Jobs = New-Object System.Collections.ArrayList

$Prelude = @'
$ProgressPreference = 'SilentlyContinue'
function Log([string]$m) { $LogQ.Enqueue(("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m)) }
function Send($k, $v) { $ResQ.Enqueue(@{ K = $k; V = $v }) }
function Fmt([double]$b) {
    if ($b -ge 1TB) { '{0:N2} TB' -f ($b / 1TB) }
    elseif ($b -ge 1GB) { '{0:N2} GB' -f ($b / 1GB) }
    elseif ($b -ge 1MB) { '{0:N1} MB' -f ($b / 1MB) }
    else { '{0:N0} KB' -f ($b / 1KB) }
}
function A {
    $sr = $Sync.Serial; if ($Ser) { $sr = $Ser }
    $a = @('-s', $sr) + $args
    $old = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    try { (& $Sync.Adb @a 2>&1 | Out-String) } finally { try { [Console]::OutputEncoding = $old } catch {} }
}
'@
. ([scriptblock]::Create($Prelude))

# ---------------------------------------------------------------- Modos automáticos (sem janela)
function HLog([string]$m) { try { Add-Content -Path $LogFile -Value ("[{0}] {1}" -f (Get-Date -Format 'dd/MM HH:mm:ss'), $m) -Encoding UTF8 } catch {} }
if ($Monitor) {
    if ($NativeErr) { HLog "Monitor do provedor: $NativeErr"; exit }
    [OdinNative.Speed]::Start(8); $t0 = Get-Date
    while ([OdinNative.Speed]::Phase -lt 4 -and ((Get-Date) - $t0).TotalSeconds -lt 150) { Start-Sleep -Milliseconds 500 }
    $S = [OdinNative.Speed]
    if ($S::Phase -eq 4) {
        $f = Join-Path $DataDir 'velocidade.json'
        $h = @(); if (Test-Path $f) { try { $h = @(Get-Content $f -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
        $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Ts = (Get-Date).ToString('o'); Down = [math]::Round($S::DownMbps, 1); Up = [math]::Round($S::UpMbps, 1); Ping = [math]::Round($S::PingIdle); Srv = 'Cloudflare (automático)' }
        ConvertTo-Json -InputObject @($h | Select-Object -Last 2000) | Set-Content $f -Encoding UTF8
        HLog ("Monitor do provedor: download {0:N1} / upload {1:N1} Mbps, ping {2:N0} ms" -f $S::DownMbps, $S::UpMbps, $S::PingIdle)
    } else { HLog "Monitor do provedor: falhou ($($S::Error))" }
    exit
}
if ($Manutencao) {
    function Say($m) { HLog "Manutenção: $m"; if ($Visivel) { Write-Host $m -ForegroundColor Cyan } }
    Say 'iniciada'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue
        New-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description ("Odin - manutenção {0:dd/MM/yyyy}" -f (Get-Date)) -RestorePointType MODIFY_SETTINGS -EA Stop; Say 'ponto de restauração criado'
    } catch { Say "ponto de restauração não criado: $($_.Exception.Message)" }
    $antes = (Get-PSDrive C).Free
    foreach ($p in @($env:TEMP, "$env:SystemRoot\Temp", "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db", "$env:LOCALAPPDATA\CrashDumps")) { Get-ChildItem -Path $p -Force -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue }
    Say ("limpeza: {0} liberados" -f (Fmt ([math]::Max(0, (Get-PSDrive C).Free - $antes))))
    if (Get-Command winget -EA SilentlyContinue) {
        Say 'atualizando os programas (winget)...'
        if ($Visivel) { winget upgrade --all --accept-package-agreements --accept-source-agreements -h } else { winget upgrade --all --accept-package-agreements --accept-source-agreements -h | Out-Null }
    }
    Say 'concluída'
    exit
}

function Start-Task([string]$Nome, [scriptblock]$Code, $Arg = $null, [string]$Ser = $null) {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('Ser', $Ser)
    $rs.SessionStateProxy.SetVariable('LogQ', $LogQ)
    $rs.SessionStateProxy.SetVariable('ResQ', $ResQ)
    $rs.SessionStateProxy.SetVariable('Sync', $Sync)
    $rs.SessionStateProxy.SetVariable('Arg', $Arg)
    $rs.SessionStateProxy.SetVariable('TaskName', $Nome)
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    $body = $Prelude + "`nLog ('Iniciando: ' + `$TaskName)`ntry {`n" + $Code.ToString() + "`n} catch { Log ('Erro: ' + `$_.Exception.Message) }`nLog ('Concluído: ' + `$TaskName)"
    [void]$ps.AddScript($body)
    $h = $ps.BeginInvoke()
    [void]$script:Jobs.Add(@{ PS = $ps; H = $h; RS = $rs })
}

function Start-Console([string]$Title, [string]$Cmd) {
    $full = "`$Host.UI.RawUI.WindowTitle = '$Title'; $Cmd; Write-Host ''; Write-Host 'Concluído. Pressione Enter para fechar.' -ForegroundColor Green; [void](Read-Host)"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($full))
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc"
    Log "Abrindo janela: $Title"
}

function Confirm([string]$msg) {
    [System.Windows.MessageBox]::Show($msg, 'Odin', 'YesNo', 'Question') -eq 'Yes'
}

function Brush([string]$hex) { if ($script:ColorMap -and $script:ColorMap.ContainsKey($hex)) { $hex = $script:ColorMap[$hex] }; (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) }

# ---------------------------------------------------------------- Cor de destaque do Windows
$AccentHex = '#60CDFF'
try {
    $av = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name AccentColor -EA Stop).AccentColor
    $bt = [BitConverter]::GetBytes([int]$av)
    $rgb = @($bt[0], $bt[1], $bt[2]) | ForEach-Object { [int]($_ + (255 - $_) * 0.45) }
    $AccentHex = '#{0:X2}{1:X2}{2:X2}' -f $rgb[0], $rgb[1], $rgb[2]
} catch {}
$ac = [Windows.Media.ColorConverter]::ConvertFromString($AccentHex)
$AccentFg = if ((0.299 * $ac.R + 0.587 * $ac.G + 0.114 * $ac.B) / 255 -gt 0.55) { '#000000' } else { '#FFFFFF' }
$AccentDim = '#59{0:X2}{1:X2}{2:X2}' -f $ac.R, $ac.G, $ac.B
$script:ColorMap = @{ '#4F8CFF' = $AccentHex; '#3DDC84' = '#6CCB5F'; '#F5B83D' = '#FCE100'; '#FF5C5C' = '#FF99A4'; '#9AA1AE' = '#C5C5C5' }

# ---------------------------------------------------------------- Interface (XAML)
$xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Odin" Width="1300" Height="860" MinWidth="1020" MinHeight="660"
        Background="#202020" Foreground="#FFFFFF" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="14"
        WindowStartupLocation="CenterScreen">
  <Window.Resources>
    <FontFamily x:Key="Icons">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <!-- Botões -->
    <Style TargetType="Button">
      <Setter Property="Background" Value="__ACC__"/>
      <Setter Property="Foreground" Value="__ACCFG__"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="14,6"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="MinHeight" Value="32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.9"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.72"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Ghost" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#14FFFFFF"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#17FFFFFF"/>
    </Style>
    <Style x:Key="Danger" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#C42B1C"/><Setter Property="Foreground" Value="#FFFFFF"/>
    </Style>
    <Style x:Key="IconBtn" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/><Setter Property="FontSize" Value="16"/>
      <Setter Property="Padding" Value="10,6"/><Setter Property="Margin" Value="0"/>
    </Style>
    <!-- Cartões e textos -->
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#0DFFFFFF"/>
      <Setter Property="BorderBrush" Value="#12FFFFFF"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="8"/>
      <Setter Property="Padding" Value="18,16"/>
      <Setter Property="Margin" Value="0,0,12,12"/>
    </Style>
    <Style x:Key="H1" TargetType="TextBlock"><Setter Property="FontSize" Value="28"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Margin" Value="0,0,0,2"/><Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/></Style>
    <Style x:Key="H2" TargetType="TextBlock"><Setter Property="FontSize" Value="16"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Margin" Value="0,0,0,10"/></Style>
    <Style x:Key="Sub" TargetType="TextBlock"><Setter Property="Foreground" Value="#C5C5C5"/><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="LineHeight" Value="19"/></Style>
    <Style x:Key="Big" TargetType="TextBlock"><Setter Property="FontSize" Value="28"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
    <!-- CheckBox estilo Windows 11 -->
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Margin" Value="0,5,18,5"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="box" Width="20" Height="20" CornerRadius="4" BorderThickness="1" BorderBrush="#8AFFFFFF" Background="#0AFFFFFF" VerticalAlignment="Center">
                <TextBlock x:Name="chk" Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="12" Foreground="__ACCFG__" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter Margin="9,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="box" Property="BorderBrush" Value="#C8FFFFFF"/></Trigger>
              <Trigger Property="IsChecked" Value="True"><Setter TargetName="box" Property="Background" Value="__ACC__"/><Setter TargetName="box" Property="BorderBrush" Value="__ACC__"/><Setter TargetName="chk" Property="Visibility" Value="Visible"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- TextBox -->
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#0FFFFFFF"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#17FFFFFF"/>
      <Setter Property="BorderThickness" Value="1"/><Setter Property="CaretBrush" Value="#FFFFFF"/><Setter Property="Padding" Value="8,6"/><Setter Property="SelectionBrush" Value="__ACC__"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4">
              <Grid>
                <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
                <Border x:Name="line" Height="1" VerticalAlignment="Bottom" Background="#8AFFFFFF" CornerRadius="0,0,4,4"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#15FFFFFF"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="line" Property="Background" Value="__ACC__"/><Setter TargetName="line" Property="Height" Value="2"/><Setter TargetName="b" Property="Background" Value="#4D000000"/></Trigger>
              <Trigger Property="IsReadOnly" Value="True"><Setter TargetName="line" Property="Visibility" Value="Collapsed"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- ComboBox -->
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Padding" Value="10,7"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBoxItem">
            <Border x:Name="bd" Background="Transparent" CornerRadius="4" Padding="{TemplateBinding Padding}" Margin="0,1">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="bd" Property="Background" Value="#1AFFFFFF"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Height" Value="32"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border x:Name="b" Background="#0FFFFFFF" BorderBrush="#17FFFFFF" BorderThickness="1" CornerRadius="4">
                      <TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="10" Foreground="#C5C5C5" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,11,0"/>
                    </Border>
                    <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#17FFFFFF"/></Trigger></ControlTemplate.Triggers>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" Margin="11,0,30,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
              <Popup IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                <Border Background="#2C2C2C" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="8" Padding="4" Margin="0,4,0,0" MaxHeight="320"
                        MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}">
                  <ScrollViewer VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- ProgressBar fina -->
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="4"/><Setter Property="Background" Value="#1FFFFFFF"/><Setter Property="Foreground" Value="__ACC__"/>
      <Setter Property="BorderThickness" Value="0"/><Setter Property="Maximum" Value="100"/><Setter Property="Margin" Value="0,10,0,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" Background="{TemplateBinding Background}" CornerRadius="2"/>
              <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" CornerRadius="2" HorizontalAlignment="Left"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Barras de rolagem finas -->
    <ControlTemplate x:Key="VScroll" TargetType="ScrollBar">
      <Track x:Name="PART_Track" IsDirectionReversed="True">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#5CFFFFFF" CornerRadius="3" Margin="2,2"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
      </Track>
    </ControlTemplate>
    <ControlTemplate x:Key="HScroll" TargetType="ScrollBar">
      <Track x:Name="PART_Track" IsDirectionReversed="False">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#5CFFFFFF" CornerRadius="3" Margin="2,2"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
      </Track>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Width" Value="10"/><Setter Property="MinWidth" Value="10"/><Setter Property="Template" Value="{StaticResource VScroll}"/>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/><Setter Property="MinWidth" Value="0"/><Setter Property="Height" Value="10"/><Setter Property="MinHeight" Value="10"/><Setter Property="Template" Value="{StaticResource HScroll}"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <!-- Listas -->
    <Style TargetType="ListView"><Setter Property="Background" Value="#26000000"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#12FFFFFF"/><Setter Property="BorderThickness" Value="1"/></Style>
    <Style TargetType="GridViewColumnHeader">
      <Setter Property="Foreground" Value="#C5C5C5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="GridViewColumnHeader">
            <Border Background="#0AFFFFFF" BorderBrush="#12FFFFFF" BorderThickness="0,0,1,1" Padding="10,7"><ContentPresenter/></Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListViewItem">
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListViewItem">
            <Border x:Name="bd" Background="Transparent" Padding="0,4" CornerRadius="4" Margin="2,1">
              <GridViewRowPresenter Columns="{TemplateBinding GridView.ColumnCollection}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="__ACCDIM__"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Menu lateral -->
    <Style x:Key="NavItem" TargetType="ListBoxItem">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="bd" Background="Transparent" CornerRadius="4" Margin="6,1" Height="36">
              <Grid>
                <Border x:Name="pill" Width="3" Height="16" CornerRadius="2" Background="__ACC__" HorizontalAlignment="Left" Visibility="Collapsed"/>
                <ContentPresenter VerticalAlignment="Center" Margin="12,0,8,0"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="#14FFFFFF"/><Setter TargetName="pill" Property="Visibility" Value="Visible"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="NavHeader" TargetType="ListBoxItem">
      <Setter Property="IsEnabled" Value="False"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem"><ContentPresenter Margin="18,14,8,4"/></ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#2C2C2C"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#26FFFFFF"/><Setter Property="Padding" Value="8,5"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition x:Name="colNav" Width="264"/><ColumnDefinition/></Grid.ColumnDefinitions>

    <!-- Menu lateral -->
    <DockPanel>
      <Grid DockPanel.Dock="Top" Margin="6,10,10,8">
        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Button x:Name="btnMenu" Style="{StaticResource IconBtn}" Content="&#xE700;" ToolTip="Recolher / expandir menu" VerticalAlignment="Center"/>
        <StackPanel x:Name="spBrand" Grid.Column="1" Orientation="Horizontal" Margin="6,0,0,0" VerticalAlignment="Center">
          <Image x:Name="imgLogo" Width="30" Height="30" Margin="0,0,10,0"/>
          <StackPanel VerticalAlignment="Center">
            <TextBlock Text="Odin" FontSize="18" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
            <TextBlock Text="PC · celular · TV" FontSize="11" Foreground="#C5C5C5"/>
          </StackPanel>
        </StackPanel>
      </Grid>
      <StackPanel x:Name="spFooter" DockPanel.Dock="Bottom" Margin="14,6,12,12">
        <Button x:Name="btnAtalho" Content="Criar atalho na Área de Trabalho" Style="{StaticResource Ghost}" FontSize="12" HorizontalAlignment="Stretch" Margin="0,0,0,6"/>
        <CheckBox x:Name="chkMica" Content="Efeito transparente (Mica)" FontSize="12" Margin="0,2,0,6"/>
        <TextBlock x:Name="lblAdmin" FontSize="10" Foreground="#9D9D9D" TextWrapping="Wrap"/>
      </StackPanel>
      <ListBox x:Name="Nav" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
    </DockPanel>

    <Grid Grid.Column="1">
      <Grid.RowDefinitions><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Border Background="#08FFFFFF" BorderBrush="#12FFFFFF" BorderThickness="1,1,0,0" CornerRadius="8,0,0,0">
      <DockPanel>
      <Border x:Name="bdUpdate" DockPanel.Dock="Top" Visibility="Collapsed" Background="#1F60CDFF" BorderBrush="#5960CDFF" BorderThickness="1" CornerRadius="6" Margin="28,14,28,0" Padding="14,8">
        <DockPanel>
          <Button x:Name="btnUpdFechar" DockPanel.Dock="Right" Style="{StaticResource IconBtn}" Content="&#xE711;" FontSize="11"/>
          <Button x:Name="btnUpdNotes" DockPanel.Dock="Right" Content="Ver novidades" Style="{StaticResource Ghost}" Margin="8,0,4,0"/>
          <Button x:Name="btnUpdBanner" DockPanel.Dock="Right" Content="Atualizar agora" Margin="8,0,0,0"/>
          <TextBlock x:Name="tUpdBanner" VerticalAlignment="Center" TextWrapping="Wrap"><Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run x:Name="rUpdBanner" Text="  Nova versão do Odin disponível."/></TextBlock>
        </DockPanel>
      </Border>
      <Grid x:Name="Pages">

        <!-- ===================== PAINEL ===================== -->
        <ScrollViewer x:Name="pPainel" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,0,18">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="btnOverlayP" Content="Overlay" Style="{StaticResource Ghost}"/>
                <Button x:Name="btnAnalisar" Content="Analisar saúde"/>
              </StackPanel>
              <StackPanel>
                <TextBlock Text="Painel" Style="{StaticResource H1}"/>
                <TextBlock x:Name="tPcName" Text="Monitoramento em tempo real" Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <UniformGrid x:Name="ugGauges" Columns="4"/>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="5*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <WrapPanel DockPanel.Dock="Right">
                      <TextBlock Text="● CPU" Foreground="__ACC__" Margin="0,0,14,0"/>
                      <TextBlock Text="● GPU" Foreground="#6CCB5F" Margin="0,0,14,0"/>
                      <TextBlock Text="● Temperatura" Foreground="#FF99A4"/>
                    </WrapPanel>
                    <TextBlock Text="Últimos 2 minutos" Style="{StaticResource H2}"/>
                  </DockPanel>
                  <Canvas x:Name="cvLive" Height="150" ClipToBounds="True"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Saúde do PC" Style="{StaticResource H2}"/>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock x:Name="tScore" Text="--" FontSize="46" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI" Margin="0,0,14,0"/>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="tScoreLbl" Text="nota de 0 a 100" Style="{StaticResource Sub}"/>
                      <TextBlock x:Name="tHist" Text="Nenhuma análise ainda." FontSize="11" Foreground="#9D9D9D" FontFamily="Consolas"/>
                    </StackPanel>
                  </StackPanel>
                  <TextBlock x:Name="tIssues" Text="Clique em Analisar saúde para verificar disco, drivers, segurança e memória." Style="{StaticResource Sub}" Margin="0,10,0,0"/>
                </StackPanel>
              </Border>
            </Grid>
            <UniformGrid Columns="4">
              <Border Style="{StaticResource Card}"><StackPanel>
                <TextBlock Style="{StaticResource Sub}"><Run Text="&#xEDA2;" FontFamily="{StaticResource Icons}"/><Run Text="  Disco C:"/></TextBlock>
                <TextBlock x:Name="tDisk" Text="--" Style="{StaticResource Big}"/>
                <ProgressBar x:Name="bDisk"/><TextBlock x:Name="tDiskInfo" Style="{StaticResource Sub}" FontSize="12"/></StackPanel></Border>
              <Border Style="{StaticResource Card}"><StackPanel>
                <TextBlock Style="{StaticResource Sub}"><Run Text="&#xE839;" FontFamily="{StaticResource Icons}"/><Run Text="  Rede"/></TextBlock>
                <TextBlock x:Name="tNet" Text="--" FontSize="22" FontWeight="SemiBold" Margin="0,4,0,0"/>
                <TextBlock x:Name="tNetInfo" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/></StackPanel></Border>
              <Border Style="{StaticResource Card}"><StackPanel>
                <TextBlock Style="{StaticResource Sub}"><Run Text="&#xE823;" FontFamily="{StaticResource Icons}"/><Run Text="  Ligado há"/></TextBlock>
                <TextBlock x:Name="tUptime" Text="--" FontSize="22" FontWeight="SemiBold" Margin="0,4,0,0"/>
                <TextBlock x:Name="tUptimeInfo" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/></StackPanel></Border>
              <Border Style="{StaticResource Card}"><StackPanel>
                <TextBlock Style="{StaticResource Sub}"><Run Text="&#xE9F5;" FontFamily="{StaticResource Icons}"/><Run Text="  Processos"/></TextBlock>
                <TextBlock x:Name="tProc" Text="--" FontSize="22" FontWeight="SemiBold" Margin="0,4,0,0"/>
                <TextBlock x:Name="tProcInfo" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/></StackPanel></Border>
            </UniformGrid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Programas que mais usam memória agora" Style="{StaticResource H2}"/>
                <TextBlock x:Name="tTop" Foreground="#C5C5C5" FontFamily="Consolas"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== MEU PC ===================== -->
        <ScrollViewer x:Name="pMeuPC" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Meu PC" Style="{StaticResource H1}"/>
            <TextBlock Text="Hardware, Windows e dicas de desempenho (somente leitura)." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnInfo" Content="Ler informações"/>
              <Button x:Name="btnRelatorio" Content="Salvar relatório na Área de Trabalho" Style="{StaticResource Ghost}"/>
            </StackPanel>
            <Border Style="{StaticResource Card}">
              <TextBox x:Name="txtInfo" IsReadOnly="True" FontFamily="Consolas" Background="Transparent" BorderThickness="0" TextWrapping="Wrap" MinHeight="260" Text="Clique em Ler informações."/>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Saúde dos discos (S.M.A.R.T.)" Style="{StaticResource H2}"/>
                <ListView x:Name="lvDisks" Height="150">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Disco" Width="260" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tipo" Width="90" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Saúde" Width="90" DisplayMemberBinding="{Binding Saude}"/>
                    <GridViewColumn Header="Temp." Width="70" DisplayMemberBinding="{Binding Temp}"/>
                    <GridViewColumn Header="Desgaste" Width="80" DisplayMemberBinding="{Binding Desgaste}"/>
                    <GridViewColumn Header="Horas ligado" Width="100" DisplayMemberBinding="{Binding Horas}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== LIMPEZA ===================== -->
        <ScrollViewer x:Name="pLimpeza" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Limpeza" Style="{StaticResource H1}"/>
            <TextBlock Text="Remove arquivos temporários, caches e restos de atualização. Feche os jogos e navegadores antes." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <WrapPanel>
                  <CheckBox x:Name="cTemp" Content="Temporários do usuário" IsChecked="True"/>
                  <CheckBox x:Name="cWinTemp" Content="Temporários do Windows" IsChecked="True"/>
                  <CheckBox x:Name="cWU" Content="Cache do Windows Update" IsChecked="True"/>
                  <CheckBox x:Name="cRecycle" Content="Lixeira" IsChecked="True"/>
                  <CheckBox x:Name="cThumb" Content="Cache de miniaturas" IsChecked="True"/>
                  <CheckBox x:Name="cCrash" Content="Relatórios de erro e dumps" IsChecked="True"/>
                  <CheckBox x:Name="cShader" Content="Cache de shaders (DirectX/NVIDIA/AMD)"/>
                  <CheckBox x:Name="cBrowser" Content="Cache dos navegadores (Chrome/Edge/Firefox)"/>
                </WrapPanel>
                <TextBlock Text="Obs.: limpar o cache de shaders pode deixar o primeiro carregamento dos jogos mais lento (o MW4 recompila os shaders)." Style="{StaticResource Sub}" FontSize="11" Margin="0,6,0,12"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnAnalisarLimpeza" Content="Analisar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnLimpar" Content="Limpar selecionados"/>
                  <Button x:Name="btnDismClean" Content="Limpeza profunda do Windows (DISM)" Style="{StaticResource Ghost}"/>
                </StackPanel>
                <TextBlock x:Name="tLimpezaRes" FontSize="16" FontWeight="SemiBold" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== OTIMIZAR ===================== -->
        <ScrollViewer x:Name="pOtimizar" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Otimizar (Gamer)" Style="{StaticResource H1}"/>
            <TextBlock Text="Cada ajuste mostra o nível de risco e pode ser desfeito. O valor original fica salvo na Central Desfazer." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnAplicarRec" Content="Aplicar recomendados"/>
              <Button x:Name="btnDesfazerTudo" Content="Desfazer tudo" Style="{StaticResource Danger}"/>
            </StackPanel>
            <StackPanel x:Name="spTweaks" Margin="0,8,0,0"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== INICIALIZAÇÃO ===================== -->
        <ScrollViewer x:Name="pInicializacao" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Inicialização" Style="{StaticResource H1}"/>
            <TextBlock Text="Programas que abrem junto com o Windows. Desativar não desinstala nada." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock x:Name="tBoot" Text="Tempo do último boot: --" Style="{StaticResource H2}"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnStartupRefresh" Content="Atualizar lista" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnStartupOff" Content="Desativar selecionados"/>
                  <Button x:Name="btnStartupOn" Content="Ativar selecionados" Style="{StaticResource Ghost}"/>
                </StackPanel>
                <ListView x:Name="lvStartup" Height="420" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Status" Width="90" DisplayMemberBinding="{Binding Status}"/>
                    <GridViewColumn Header="Nome" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Local" Width="130" DisplayMemberBinding="{Binding Local}"/>
                    <GridViewColumn Header="Comando" Width="460" DisplayMemberBinding="{Binding Comando}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== PROGRAMAS ===================== -->
        <ScrollViewer x:Name="pProgramas" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Programas" Style="{StaticResource H1}"/>
            <TextBlock Text="Instale e atualize programas pelo winget, de fontes oficiais. Ideal para pós-formatação. O Microsoft 365 instala o Office oficial e pede para entrar com a conta Microsoft que tem a assinatura (ou a licença do Office)." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnInstalar" Content="Instalar selecionados"/>
              <Button x:Name="btnVerAtualizacoes" Content="Ver atualizações disponíveis" Style="{StaticResource Ghost}"/>
              <Button x:Name="btnAtualizarTodos" Content="Atualizar todos os programas" Style="{StaticResource Ghost}"/>
            </StackPanel>
            <WrapPanel Margin="0,4,0,0">
              <TextBlock Text="Kits prontos:" VerticalAlignment="Center" Margin="0,0,10,8" Style="{StaticResource Sub}"/>
              <Button x:Name="btnKitGamer" Style="{StaticResource Ghost}"><TextBlock><Run Text="&#xE7FC;" FontFamily="{StaticResource Icons}"/><Run Text="  Kit Gamer"/></TextBlock></Button>
              <Button x:Name="btnKitPos" Style="{StaticResource Ghost}"><TextBlock><Run Text="&#xE777;" FontFamily="{StaticResource Icons}"/><Run Text="  Kit Pós-formatação"/></TextBlock></Button>
              <Button x:Name="btnKitStream" Style="{StaticResource Ghost}"><TextBlock><Run Text="&#xE714;" FontFamily="{StaticResource Icons}"/><Run Text="  Kit Streamer"/></TextBlock></Button>
              <Button x:Name="btnKitLimpar" Content="Limpar seleção" Style="{StaticResource Ghost}"/>
              <Button x:Name="btnChecarInst" Content="Verificar instalados" Style="{StaticResource Ghost}"/>
              <TextBlock x:Name="tInstStatus" VerticalAlignment="Center" Margin="4,0,0,8" Style="{StaticResource Sub}" FontSize="12"/>
            </WrapPanel>
            <WrapPanel x:Name="wpApps" Margin="0,8,0,0"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DESINSTALADOR ===================== -->
        <ScrollViewer x:Name="pDesinstalar" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Desinstalador" Style="{StaticResource H1}"/>
            <TextBlock Text="Desinstale vários programas de uma vez e remova apps pré-instalados do Windows." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <TextBlock Text="Buscar:" VerticalAlignment="Center" Margin="0,0,8,0"/>
                  <Button x:Name="btnDesinstalar" DockPanel.Dock="Right" Content="Desinstalar selecionados" Style="{StaticResource Danger}" Margin="8,0,0,0"/>
                  <Button x:Name="btnRecarregarProg" DockPanel.Dock="Right" Content="Recarregar" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtBusca"/>
                </DockPanel>
                <ListView x:Name="lvProgs" Height="330" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="" Width="38"><GridViewColumn.CellTemplate><DataTemplate><Image Source="{Binding Icone}" Width="20" Height="20" RenderOptions.BitmapScalingMode="HighQuality"/></DataTemplate></GridViewColumn.CellTemplate></GridViewColumn>
                    <GridViewColumn Header="Nome" Width="360" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Editor" Width="220" DisplayMemberBinding="{Binding Editor}"/>
                    <GridViewColumn Header="Versão" Width="120" DisplayMemberBinding="{Binding Versao}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps pré-instalados (bloatware)" Style="{StaticResource H2}"/>
                <TextBlock Text="Só aparecem os que estão instalados. Todos podem ser reinstalados depois pela Microsoft Store." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnCarregarBloat" Content="Procurar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnRemoverBloat" Content="Remover selecionados" Style="{StaticResource Danger}"/>
                </StackPanel>
                <ListView x:Name="lvBloat" Height="220" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="300" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Pacote" Width="420" DisplayMemberBinding="{Binding Pacote}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== REPARO ===================== -->
        <ScrollViewer x:Name="pReparo" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Reparo e segurança" Style="{StaticResource H1}"/>
            <TextBlock Text="Ferramentas oficiais do Windows. Cada uma abre em uma janela própria para você acompanhar." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Reparar o Windows" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <Button x:Name="btnReparoCompleto" Content="Reparo completo (DISM + SFC)"/>
                  <Button x:Name="btnSfc" Content="Verificar arquivos (SFC)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDism" Content="Reparar imagem (DISM)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnChkdsk" Content="Verificar disco C: (chkdsk)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnIcones" Content="Reconstruir cache de ícones" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnResetWU" Content="Reparar Windows Update" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Pontos de restauração" Style="{StaticResource H2}"/>
                <TextBlock Text="Crie um antes de mexer em drivers ou aplicar vários ajustes." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnCriarPonto" Content="Criar ponto agora"/>
                  <Button x:Name="btnListarPontos" Content="Listar pontos" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnRestaurar" Content="Abrir Restauração do Sistema" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <ListView x:Name="lvPontos" Height="150">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Nº" Width="60" DisplayMemberBinding="{Binding Num}"/>
                    <GridViewColumn Header="Data" Width="170" DisplayMemberBinding="{Binding Data}"/>
                    <GridViewColumn Header="Descrição" Width="460" DisplayMemberBinding="{Binding Desc}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== REDE E DRIVERS ===================== -->
        <ScrollViewer x:Name="pRede" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Rede e drivers" Style="{StaticResource H1}"/>
            <TextBlock Text="Teste a velocidade da internet e descubra se um problema está no cabo/Wi-Fi, no roteador ou no provedor." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="370"/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Grid Width="360" Height="320" HorizontalAlignment="Left">
                  <Canvas x:Name="cvSpeed" Width="360" Height="320" Visibility="Collapsed"/>
                  <StackPanel x:Name="spSpeedVal" VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,18" Visibility="Collapsed">
                    <TextBlock x:Name="tSpeedVal" Text="0.00" FontSize="42" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="tSpeedUnit" Text="Mbps" Foreground="#C5C5C5" HorizontalAlignment="Center"/>
                  </StackPanel>
                  <Button x:Name="btnSpeed" Content="INICIAR" Width="150" Height="150" HorizontalAlignment="Center" VerticalAlignment="Center" Cursor="Hand">
                    <Button.Template>
                      <ControlTemplate TargetType="Button">
                        <Grid>
                          <Ellipse x:Name="e" Stroke="__ACC__" StrokeThickness="3" Fill="#0DFFFFFF"/>
                          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.FontSize="22" TextElement.FontWeight="SemiBold" TextElement.Foreground="White"/>
                        </Grid>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="e" Property="Fill" Value="#26FFFFFF"/><Setter TargetName="e" Property="StrokeThickness" Value="5"/></Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Button.Template>
                  </Button>
                </Grid>
                <StackPanel Grid.Column="1" Margin="16,4,0,0">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock><Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run Text="  DOWNLOAD " FontWeight="SemiBold"/><Run Text="Mbps" Foreground="#C5C5C5"/></TextBlock>
                      <TextBlock x:Name="tSpDown" Text="—" FontSize="46" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                    </StackPanel>
                    <StackPanel Grid.Column="1">
                      <TextBlock><Run Text="&#xE898;" FontFamily="{StaticResource Icons}" Foreground="#D58CFF"/><Run Text="  UPLOAD " FontWeight="SemiBold"/><Run Text="Mbps" Foreground="#C5C5C5"/></TextBlock>
                      <TextBlock x:Name="tSpUp" Text="—" FontSize="46" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                    </StackPanel>
                  </Grid>
                  <TextBlock Margin="0,6,0,0" FontSize="15">
                    <Run Text="Ping ms   " Foreground="#C5C5C5"/>
                    <Run Text="&#xE9D9;" FontFamily="{StaticResource Icons}" Foreground="#FCE100"/><Run x:Name="rPingIdle" Text=" —     "/>
                    <Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run x:Name="rPingDl" Text=" —     "/>
                    <Run Text="&#xE898;" FontFamily="{StaticResource Icons}" Foreground="#D58CFF"/><Run x:Name="rPingUl" Text=" —"/>
                  </TextBlock>
                  <TextBlock x:Name="tSpJitter" Text="Ping parado · durante o download · durante o upload" FontSize="11" Foreground="#9D9D9D" Margin="0,2,0,12"/>
                  <UniformGrid x:Name="ugQual" Columns="4" Margin="0,0,0,10"/>
                  <Border Height="1" Background="#17FFFFFF" Margin="0,4,0,10"/>
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <Grid.RowDefinitions><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                    <TextBlock Text="&#xE77B;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,10" VerticalAlignment="Top"/>
                    <StackPanel Grid.Column="1" Margin="0,0,12,10"><TextBlock x:Name="tSpIsp" Text="Provedor"/><TextBlock x:Name="tSpIp" Text="—" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <TextBlock Grid.Column="2" Text="&#xE968;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,10" VerticalAlignment="Top"/>
                    <StackPanel Grid.Column="3" Margin="0,0,0,10"><TextBlock x:Name="tSpServer" Text="Servidor"/><TextBlock x:Name="tSpCity" Text="—" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <TextBlock Grid.Row="1" Text="&#xE8AB;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,0" VerticalAlignment="Top"/>
                    <StackPanel Grid.Row="1" Grid.Column="1"><TextBlock Text="Conexões"/><TextBlock x:Name="tSpConn" Text="Múltiplas" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <StackPanel Grid.Row="1" Grid.Column="3">
                      <ComboBox x:Name="cbSpeedSrv" Width="250" HorizontalAlignment="Left" Margin="0,0,0,6">
                        <ComboBoxItem IsSelected="True">Cloudflare (sem instalar nada)</ComboBoxItem>
                        <ComboBoxItem>Speedtest Ookla (servidor da sua cidade)</ComboBoxItem>
                      </ComboBox>
                      <Button x:Name="btnSpeedCli" Content="Instalar Speedtest CLI" Style="{StaticResource Ghost}" HorizontalAlignment="Left" FontSize="12" Visibility="Collapsed"/>
                    </StackPanel>
                  </Grid>
                  <TextBlock x:Name="tSpNote" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/>
                  <TextBlock x:Name="tSpHist" FontFamily="Consolas" FontSize="11" Foreground="#9D9D9D" Margin="0,8,0,0"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Monitor do provedor" Style="{StaticResource H2}"/>
                <TextBlock Text="Testa a internet sozinho a cada hora (mesmo com o Odin fechado) e monta um relatório para cobrar o provedor. Referência da Anatel para banda larga fixa: média mensal de pelo menos 80% do contratado e nunca abaixo de 40% em cada medição." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <CheckBox x:Name="chkMonitor" Content="Testar automaticamente a cada hora" VerticalAlignment="Center"/>
                  <TextBlock Text="Velocidade contratada:" VerticalAlignment="Center" Margin="8,0,6,8"/>
                  <TextBox x:Name="txtContratado" Width="70" Margin="0,0,4,8"/>
                  <TextBlock Text="Mbps" VerticalAlignment="Center" Margin="0,0,14,8"/>
                  <Button x:Name="btnRelProv" Content="Gerar relatório"/>
                </WrapPanel>
                <Border Background="#26000000" CornerRadius="8" Height="190" Padding="8" Margin="0,4,0,6">
                  <Canvas x:Name="cvMonitor" ClipToBounds="True"/>
                </Border>
                <TextBlock x:Name="tMonitor" FontFamily="Consolas" FontSize="12" Foreground="#C5C5C5" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Diagnóstico da conexão" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <Button x:Name="btnTesteRede" Content="Testar conexão"/>
                  <Button x:Name="btnResetRede" Content="Reparar rede (winsock/IP/DNS)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDnsCf" Content="Usar DNS Cloudflare (1.1.1.1)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDnsAuto" Content="Voltar DNS automático" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tRedeRes" FontFamily="Consolas" Style="{StaticResource Sub}" Foreground="#FFFFFF"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Drivers" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <Button x:Name="btnDrvScan" Content="Procurar dispositivos com problema"/>
                  <Button x:Name="btnDrvWU" Content="Drivers pelo Windows Update" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDrvGpu" Content="Site do driver da placa de vídeo" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDrvBackup" Content="Backup de todos os drivers" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnNvCheck" Content="Verificar driver NVIDIA novo"/>
                  <Button x:Name="btnNvAbrir" Content="Página do driver" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tNv" Style="{StaticResource Sub}" FontSize="13" Margin="0,0,0,8"/>
                <ListView x:Name="lvDrivers" Height="180">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Dispositivo" Width="340" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Classe" Width="140" DisplayMemberBinding="{Binding Classe}"/>
                    <GridViewColumn Header="Problema" Width="300" DisplayMemberBinding="{Binding Problema}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== ANDROID ===================== -->
        <ScrollViewer x:Name="pAndroid" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Odin Mobile" Style="{StaticResource H1}"/>
            <TextBlock Text="Diagnóstico, bateria, limpeza, bloatware e otimização pelo ADB. No celular: Opções do desenvolvedor &gt; Depuração USB ligada, conecte o cabo e toque em Permitir." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Conexão" Style="{StaticResource H2}"/>
                <TextBlock x:Name="tAdbStatus" Text="ADB: verificando..." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnAdbBaixar" Content="Baixar ADB (Google)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAdbProcurar" Content="Procurar celulares"/>
                  <ComboBox x:Name="cbDev" Width="320" Margin="0,0,8,8" VerticalContentAlignment="Center"/>
                </WrapPanel>
                <TextBlock Text="Sem cabo (Android 11+): Depuração por Wi-Fi &gt; Parear com código. Digite IP:porta e o código." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,6"/>
                <WrapPanel>
                  <TextBlock Text="IP:porta" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <TextBox x:Name="txtWifiIp" Width="170" Margin="0,0,8,8"/>
                  <TextBlock Text="Código" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <TextBox x:Name="txtWifiCode" Width="90" Margin="0,0,8,8"/>
                  <Button x:Name="btnPair" Content="Parear" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnConnect" Content="Conectar" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" HorizontalAlignment="Right">
                      <TextBlock x:Name="tAndScore" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center"/>
                      <TextBlock Text="nota de saúde" Style="{StaticResource Sub}" HorizontalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel>
                      <TextBlock Text="Diagnóstico" Style="{StaticResource H2}"/>
                      <Button x:Name="btnAndDiag" Content="Fazer diagnóstico" HorizontalAlignment="Left"/>
                    </StackPanel>
                  </DockPanel>
                  <TextBox x:Name="txtAndInfo" IsReadOnly="True" FontFamily="Consolas" Background="Transparent" BorderThickness="0" TextWrapping="Wrap" MinHeight="300" Margin="0,8,0,0" Text="Conecte o celular e clique em Fazer diagnóstico."/>
                </StackPanel>
              </Border>
              <StackPanel Grid.Column="1">
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Limpeza" Style="{StaticResource H2}"/>
                    <CheckBox x:Name="aCache" Content="Cache de todos os apps" IsChecked="True"/>
                    <CheckBox x:Name="aThumbs" Content="Miniaturas da galeria (.thumbnails)" IsChecked="True"/>
                    <CheckBox x:Name="aDataCache" Content="Caches em Android/data" IsChecked="True"/>
                    <CheckBox x:Name="aApk" Content="Instaladores .apk em Download"/>
                    <WrapPanel Margin="0,8,0,0">
                      <Button x:Name="btnAndLimpar" Content="Limpar"/>
                      <Button x:Name="btnAndGrandes" Content="Achar arquivos grandes" Style="{StaticResource Ghost}"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Otimizar e ferramentas" Style="{StaticResource H2}"/>
                    <WrapPanel>
                      <Button x:Name="btnAnim05" Content="Animações 0,5x (mais rápido)"/>
                      <Button x:Name="btnAnim1" Content="Animações normais" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnDexopt" Content="Otimizar apps (compilar)" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnKillBg" Content="Fechar apps em 2º plano" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnShot" Content="Print da tela" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnScrcpy" Content="Espelhar tela (scrcpy)" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnAndReboot" Content="Reiniciar celular" Style="{StaticResource Ghost}"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
              </StackPanel>
            </Grid>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Backup de fotos e WhatsApp" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="mFotos" Content="Fotos e vídeos da câmera (DCIM/Camera)" IsChecked="True"/>
                  <CheckBox x:Name="mPrints" Content="Capturas de tela" IsChecked="True"/>
                  <CheckBox x:Name="mWhats" Content="Mídias do WhatsApp (fotos, vídeos, áudios, documentos)" IsChecked="True"/>
                  <TextBlock Text="Copia só o que ainda não está no PC. As conversas do WhatsApp ficam no backup do Google Drive do próprio app." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,8"/>
                  <Button x:Name="btnMobBackup" Content="Copiar para o PC" HorizontalAlignment="Left"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Instalar APK" Style="{StaticResource H2}"/>
                  <Border Background="#26000000" BorderBrush="#17FFFFFF" BorderThickness="2" CornerRadius="8" Height="84" Margin="0,0,0,8">
                    <TextBlock Text="Arraste arquivos .apk para a janela do Odin&#x0a;(com esta aba aberta)" TextAlignment="Center" VerticalAlignment="Center" HorizontalAlignment="Center" Style="{StaticResource Sub}"/>
                  </Border>
                  <Button x:Name="btnApk" Content="Escolher APK" HorizontalAlignment="Left"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Arquivos do celular" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,6">
                  <Button x:Name="btnMfPush" DockPanel.Dock="Right" Content="Enviar do PC" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfPull" DockPanel.Dock="Right" Content="Copiar para o PC" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfLoad" DockPanel.Dock="Right" Content="Abrir" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfUp" DockPanel.Dock="Right" Content="↑ Subir" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtMfPath" Text="/sdcard/"/>
                </DockPanel>
                <TextBlock Text="Clique duas vezes numa pasta para entrar. Arraste arquivos do PC para a janela (com esta aba aberta) para enviar para a pasta atual." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvMf" Height="260" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="" Width="34" DisplayMemberBinding="{Binding Ic}"/>
                    <GridViewColumn Header="Nome" Width="380" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tamanho" Width="100" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Modificado" Width="140" DisplayMemberBinding="{Binding Data}"/>
                  </GridView></ListView.View>
                </ListView>
                <Border Height="1" Background="#17FFFFFF" Margin="0,12,0,10"/>
                <TextBlock Text="Backup dos apps (APK)" Style="{StaticResource H2}"/>
                <TextBlock Text="Salva os instaladores de todos os apps que você instalou, para reinstalar depois de formatar ou trocar de celular. Os dados de dentro dos apps não vão junto." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnApkBackup" Content="Fazer backup dos apps"/>
                  <Button x:Name="btnApkRestore" Content="Restaurar apps de um backup" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps e bloatware do celular" Style="{StaticResource H2}"/>
                <TextBlock Text="Apps do sistema são removidos só para o seu usuário (--user 0): nada é apagado da ROM e dá para restaurar a qualquer momento." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnAndApps" Content="Carregar apps" Style="{StaticResource Ghost}"/>
                  <ComboBox x:Name="cbAndFiltro" Width="230" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Bloatware sugerido</ComboBoxItem>
                    <ComboBoxItem>Apps que eu instalei</ComboBoxItem>
                    <ComboBoxItem>Todos os apps do sistema</ComboBoxItem>
                    <ComboBoxItem>Removidos / desativados</ComboBoxItem>
                    <ComboBoxItem>Menos usados (apps instalados)</ComboBoxItem>
                  </ComboBox>
                  <TextBox x:Name="txtAndBusca" Width="200" Margin="0,0,8,8"/>
                  <Button x:Name="btnAndRemover" Content="Remover" Style="{StaticResource Danger}"/>
                  <Button x:Name="btnAndDesativar" Content="Desativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAndRestaurar" Content="Restaurar / reativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAndAntigos" Content="Marcar sem uso há 90+ dias" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tAndUso" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvAnd" Height="340" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Pacote" Width="300" DisplayMemberBinding="{Binding Pacote}"/>
                    <GridViewColumn Header="Último uso" Width="130" DisplayMemberBinding="{Binding Uso}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Tipo" Width="110" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Estado" Width="100" DisplayMemberBinding="{Binding Estado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
        <!-- ===================== MODO PARTIDA ===================== -->
        <ScrollViewer x:Name="pPartida" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Modo Partida" Style="{StaticResource H1}"/>
            <TextBlock Text="Um clique antes de jogar: fecha o que pesa, deixa o PC no máximo e restaura tudo quando você terminar." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <TextBlock x:Name="tPartidaStatus" DockPanel.Dock="Right" Text="● Desligado" Foreground="#C5C5C5" FontSize="15" FontWeight="SemiBold" VerticalAlignment="Center"/>
                <StackPanel Orientation="Horizontal">
                  <Button x:Name="btnPartidaOn" Content="▶  Iniciar Modo Partida" FontSize="15" Padding="22,11"/>
                  <Button x:Name="btnPartidaOff" Content="Encerrar e restaurar" Style="{StaticResource Ghost}" FontSize="15" Padding="22,11"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Fechar estes programas" Style="{StaticResource H2}"/>
                  <TextBlock Text="Os marcados ficam salvos para a próxima partida." Style="{StaticResource Sub}" FontSize="11" Margin="0,0,0,8"/>
                  <Button x:Name="btnPartidaLista" Content="Atualizar lista" Style="{StaticResource Ghost}" HorizontalAlignment="Left"/>
                  <WrapPanel x:Name="wpPartidaProcs"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Ao iniciar" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="oPower" Content="Plano de energia Desempenho Máximo" IsChecked="True"/>
                  <CheckBox x:Name="oRam" Content="Liberar memória em espera (standby)" IsChecked="True"/>
                  <CheckBox x:Name="oOverlay" Content="Mostrar overlay (CPU, GPU, temperatura, ping)" IsChecked="True"/>
                  <CheckBox x:Name="oRec" Content="Gravar o desempenho da sessão" IsChecked="True"/>
                  <CheckBox x:Name="oReabrir" Content="Reabrir os programas fechados ao encerrar" IsChecked="True"/>
                  <CheckBox x:Name="oLaunch" Content="Abrir o jogo (caminho .exe ou link steam://)"/>
                  <TextBox x:Name="txtGamePath" Margin="22,2,0,6"/>
                  <CheckBox x:Name="oPrio" Content="Prioridade alta para o processo do jogo"/>
                  <StackPanel Orientation="Horizontal" Margin="22,2,0,0">
                    <TextBlock Text="Processo:" VerticalAlignment="Center" Margin="0,0,6,0" Style="{StaticResource Sub}"/>
                    <TextBox x:Name="txtGameProc" Width="150" ToolTip="Nome do processo do jogo sem .exe (veja no Gerenciador de Tarefas > Detalhes). Ex.: cod"/>
                  </StackPanel>
                  <TextBlock Text="Se o anti-cheat bloquear a mudança de prioridade, o Odin apenas ignora." Style="{StaticResource Sub}" FontSize="11" Margin="22,4,0,0"/>
                  <CheckBox x:Name="oAuto" Content="Ativar sozinho quando o jogo (processo acima) abrir" Margin="0,10,0,4"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Overlay" Style="{StaticResource H2}"/>
                <TextBlock Text="Fica por cima do jogo em modo Janela sem bordas. Em Tela cheia exclusiva o Windows esconde overlays externos: use o da NVIDIA (Alt+R), que também mostra o FPS." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnOverlay" Content="Mostrar / esconder overlay"/>
                  <ComboBox x:Name="cbOvPos" Width="210" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Canto superior esquerdo</ComboBoxItem>
                    <ComboBoxItem>Canto superior direito</ComboBoxItem>
                    <ComboBoxItem>Canto inferior esquerdo</ComboBoxItem>
                    <ComboBoxItem>Canto inferior direito</ComboBoxItem>
                  </ComboBox>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DESEMPENHO ===================== -->
        <ScrollViewer x:Name="pDesempenho" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Desempenho" Style="{StaticResource H1}"/>
            <TextBlock Text="Grave suas sessões de jogo, compare benchmarks e veja a latência até os servidores." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Sessões gravadas" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <Button x:Name="btnRec" Content="●  Gravar agora"/>
                  <Button x:Name="btnRecStop" Content="Parar e salvar" Style="{StaticResource Ghost}"/>
                  <ComboBox x:Name="cbSessoes" Width="280" Margin="0,0,8,8" VerticalContentAlignment="Center"/>
                  <Button x:Name="btnSessaoPasta" Content="Abrir pasta" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tRecStatus" Style="{StaticResource Sub}"/>
                <Border Background="#26000000" CornerRadius="8" Margin="0,8,0,6" Height="240" Padding="6">
                  <Canvas x:Name="cvChart" ClipToBounds="True"/>
                </Border>
                <WrapPanel Margin="0,0,0,6">
                  <TextBlock Text="■ CPU %" Foreground="__ACC__" Margin="0,0,16,0"/>
                  <TextBlock Text="■ GPU %" Foreground="#6CCB5F" Margin="0,0,16,0"/>
                  <TextBlock Text="■ Temp. GPU °C" Foreground="#FF99A4" Margin="0,0,16,0"/>
                  <TextBlock Text="■ Temp. CPU °C" Foreground="#FCE100" Margin="0,0,16,0"/>
                  <TextBlock Text="■ Ping ms (escala 0-200)" Foreground="#B57BFF"/>
                </WrapPanel>
                <TextBlock x:Name="tSessaoRes" FontFamily="Consolas" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Benchmark" Style="{StaticResource H2}"/>
                  <TextBlock Text="CPU (1 núcleo e todos), memória e SSD. Use para comparar antes e depois de otimizar. Leva cerca de 1 minuto; feche os jogos." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                  <Button x:Name="btnBench" Content="Rodar benchmark" HorizontalAlignment="Left"/>
                  <TextBlock x:Name="tBench" FontFamily="Consolas" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Latência para servidores de jogos" Style="{StaticResource H2}"/>
                  <TextBlock Text="Partidas no Brasil costumam usar servidores em São Paulo. É medido por conexão às regiões de nuvem onde ficam muitos servidores de jogos: serve de referência, não é o ping exato da partida." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                  <Button x:Name="btnPingJogos" Content="Medir latência" HorizontalAlignment="Left"/>
                  <TextBlock x:Name="tPingJogos" FontFamily="Consolas" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>
            </Grid>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== ARQUIVOS ===================== -->
        <ScrollViewer x:Name="pArquivos" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Arquivos" Style="{StaticResource H1}"/>
            <TextBlock Text="Descubra o que está ocupando espaço e encontre arquivos duplicados." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Mapa do disco" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnMapaUp" DockPanel.Dock="Right" Content="↑ Subir" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <Button x:Name="btnMapa" DockPanel.Dock="Right" Content="Analisar" Margin="8,0,0,0"/>
                  <Button x:Name="btnMapaPasta" DockPanel.Dock="Right" Content="Escolher pasta" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtMapa" Text="C:\"/>
                </DockPanel>
                <TextBlock x:Name="tMapa" Style="{StaticResource Sub}" Text="Clique duas vezes numa pasta para entrar nela." Margin="0,0,0,6"/>
                <ListView x:Name="lvMapa" Height="300">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Nome" Width="320" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tamanho" Width="100" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="%" Width="60" DisplayMemberBinding="{Binding Pct}"/>
                    <GridViewColumn Header="Uso" Width="300" DisplayMemberBinding="{Binding Barra}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Arquivos duplicados" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnDup" DockPanel.Dock="Right" Content="Procurar" Margin="8,0,0,0"/>
                  <Button x:Name="btnDupPasta" DockPanel.Dock="Right" Content="Escolher pasta" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtDup"/>
                </DockPanel>
                <WrapPanel>
                  <TextBlock Text="Tamanho mínimo:" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <ComboBox x:Name="cbDupMin" Width="110" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem Tag="102400">100 KB</ComboBoxItem>
                    <ComboBoxItem Tag="1048576" IsSelected="True">1 MB</ComboBoxItem>
                    <ComboBoxItem Tag="10485760">10 MB</ComboBoxItem>
                    <ComboBoxItem Tag="104857600">100 MB</ComboBoxItem>
                  </ComboBox>
                  <Button x:Name="btnDupAuto" Content="Marcar cópias (mantém a mais antiga)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDupDel" Content="Enviar selecionados para a Lixeira" Style="{StaticResource Danger}"/>
                </WrapPanel>
                <TextBlock x:Name="tDup" Style="{StaticResource Sub}" Margin="0,0,0,6"/>
                <ListView x:Name="lvDup" Height="300" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Grupo" Width="60" DisplayMemberBinding="{Binding Grupo}"/>
                    <GridViewColumn Header="Arquivo" Width="520" DisplayMemberBinding="{Binding Arquivo}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Modificado" Width="130" DisplayMemberBinding="{Binding Modificado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== BACKUP ===================== -->
        <ScrollViewer x:Name="pBackup" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Backup e formatação" Style="{StaticResource H1}"/>
            <TextBlock Text="Antes de formatar, salve drivers, redes Wi-Fi e a lista de programas num pendrive. Depois da formatação, restaure tudo daqui." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="1. Fazer backup" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnBkPasta" DockPanel.Dock="Right" Content="Escolher pasta/pendrive" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtBk"/>
                </DockPanel>
                <WrapPanel>
                  <CheckBox x:Name="bkDrivers" Content="Drivers" IsChecked="True"/>
                  <CheckBox x:Name="bkWifi" Content="Redes Wi-Fi (com senhas)" IsChecked="True"/>
                  <CheckBox x:Name="bkApps" Content="Lista de programas (para reinstalar)" IsChecked="True"/>
                  <CheckBox x:Name="bkPessoal" Content="Área de Trabalho, Documentos, Imagens, Vídeos e Downloads"/>
                </WrapPanel>
                <TextBlock Text="O backup das redes Wi-Fi guarda as senhas em texto: mantenha o pendrive com você." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,10"/>
                <Button x:Name="btnBackupPC" Content="Fazer backup" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="2. Restaurar depois de formatar" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnRsPasta" DockPanel.Dock="Right" Content="Escolher pasta do backup" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtRs"/>
                </DockPanel>
                <TextBlock Text="Escolha a pasta Odin-Backup-... criada no passo 1. Reinstala Wi-Fi, drivers e os programas disponíveis no winget. Seus arquivos pessoais ficam na subpasta Pessoal para você copiar de volta." Style="{StaticResource Sub}" Margin="0,0,0,10"/>
                <Button x:Name="btnRestaurarPC" Content="Restaurar Wi-Fi, drivers e programas" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== PERIFÉRICOS ===================== -->
        <ScrollViewer x:Name="pPerifericos" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Periféricos" Style="{StaticResource H1}"/>
            <TextBlock Text="Teste teclado, mouse, tela, som, microfone e webcam." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Teclado" Style="{StaticResource H2}"/>
                  <Border x:Name="bdKbd" Focusable="True" Background="#26000000" BorderBrush="#17FFFFFF" BorderThickness="2" CornerRadius="8" Height="110" Padding="12" Cursor="Hand">
                    <TextBlock x:Name="tKbd" Text="Clique aqui e aperte as teclas uma por uma." FontSize="18" TextWrapping="Wrap" VerticalAlignment="Center" HorizontalAlignment="Center"/>
                  </Border>
                  <TextBlock x:Name="tKbdList" Style="{StaticResource Sub}" FontSize="11" Margin="0,8,0,8"/>
                  <Button x:Name="btnKbdReset" Content="Zerar" Style="{StaticResource Ghost}" HorizontalAlignment="Left"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Mouse" Style="{StaticResource H2}"/>
                  <Border x:Name="bdMouse" Background="#26000000" BorderBrush="#17FFFFFF" BorderThickness="2" CornerRadius="8" Height="110" Padding="12">
                    <TextBlock x:Name="tMouse" Text="Clique aqui com cada botão (esquerdo, direito, meio e laterais) e gire a rodinha." TextWrapping="Wrap" VerticalAlignment="Center" HorizontalAlignment="Center"/>
                  </Border>
                  <WrapPanel Margin="0,8,0,0">
                    <Button x:Name="btnPolling" Content="Medir polling rate"/>
                    <TextBlock x:Name="tPolling" FontSize="16" FontWeight="SemiBold" VerticalAlignment="Center" Margin="4,0,0,8"/>
                  </WrapPanel>
                </StackPanel>
              </Border>
            </Grid>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Tela e webcam" Style="{StaticResource H2}"/>
                  <TextBlock Text="Tela cheia com cores sólidas para achar pixels mortos ou travados. Clique para trocar a cor; Esc para sair." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                  <WrapPanel>
                    <Button x:Name="btnPixels" Content="Testar pixels"/>
                    <Button x:Name="btnCam" Content="Abrir câmera (webcam)" Style="{StaticResource Ghost}"/>
                  </WrapPanel>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Som e microfone" Style="{StaticResource H2}"/>
                  <WrapPanel>
                    <Button x:Name="btnSomEsq" Content="◀ Esquerdo" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnSomDir" Content="Direito ▶" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnSomAmbos" Content="Os dois" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnMic" Content="Gravar 5 s do microfone e ouvir"/>
                    <Button x:Name="btnSomConfig" Content="Configurações de som" Style="{StaticResource Ghost}"/>
                  </WrapPanel>
                  <TextBlock x:Name="tMic" Style="{StaticResource Sub}"/>
                </StackPanel>
              </Border>
            </Grid>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== ODIN TV ===================== -->
        <ScrollViewer x:Name="pTv" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Odin TV" Style="{StaticResource H1}"/>
            <TextBlock Text="Diagnóstico, limpeza e debloat da sua Android TV / Google TV pela rede. Na TV: Configurações &gt; Sistema &gt; Sobre &gt; clique 7x em Build; depois Opções do desenvolvedor &gt; Depuração USB/ADB ligada." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Conexão" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <TextBlock Text="IP da TV" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <TextBox x:Name="txtTvIp" Width="170" Margin="0,0,8,8" ToolTip="Ex.: 192.168.1.50 (veja em Configurações > Rede da TV)"/>
                  <Button x:Name="btnTvConnect" Content="Conectar"/>
                  <TextBlock x:Name="tTvStatus" Text="Desconectada" VerticalAlignment="Center" Margin="4,0,0,8" Style="{StaticResource Sub}"/>
                </WrapPanel>
                <TextBlock Text="Na primeira vez, aceite o aviso &quot;Permitir depuração&quot; que aparece na TV. O ADB é o mesmo da aba Odin Mobile." Style="{StaticResource Sub}" FontSize="11"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Controle remoto" Style="{StaticResource H2}"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <Border x:Name="bdRemote" Focusable="True" Background="#26000000" BorderBrush="#17FFFFFF" BorderThickness="2" CornerRadius="90" Width="180" Height="180" Margin="0,0,24,0" Cursor="Hand">
                    <Grid x:Name="gRemote" Margin="10">
                      <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                      <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                      <Button Grid.Column="1" Tag="19" Content="&#xE70E;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="1" Tag="21" Content="&#xE76B;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="1" Grid.Column="1" Tag="23" Content="OK" FontFamily="Segoe UI" FontWeight="SemiBold" Width="48" Height="48" Margin="0" Padding="0"/>
                      <Button Grid.Row="1" Grid.Column="2" Tag="22" Content="&#xE76C;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="2" Grid.Column="1" Tag="20" Content="&#xE70D;" Style="{StaticResource IconBtn}"/>
                    </Grid>
                  </Border>
                  <StackPanel Grid.Column="1">
                    <WrapPanel x:Name="wpRemote">
                      <Button Tag="4" Content="Voltar" Style="{StaticResource Ghost}"/>
                      <Button Tag="3" Content="Início" Style="{StaticResource Ghost}"/>
                      <Button Tag="82" Content="Menu" Style="{StaticResource Ghost}"/>
                      <Button Tag="176" Content="Configurações" Style="{StaticResource Ghost}"/>
                      <Button Tag="85" Content="▶ / ❚❚" Style="{StaticResource Ghost}"/>
                      <Button Tag="25" Content="Vol −" Style="{StaticResource Ghost}"/>
                      <Button Tag="24" Content="Vol +" Style="{StaticResource Ghost}"/>
                      <Button Tag="164" Content="Mudo" Style="{StaticResource Ghost}"/>
                      <Button Tag="26" Content="Ligar / desligar" Style="{StaticResource Danger}"/>
                    </WrapPanel>
                    <DockPanel Margin="0,6,0,0">
                      <Button x:Name="btnRcSend" DockPanel.Dock="Right" Content="Digitar na TV" Margin="8,0,0,0"/>
                      <TextBox x:Name="txtRcText"/>
                    </DockPanel>
                    <TextBlock Text="Dica: clique no círculo e use as setas, Enter, Backspace (voltar), espaço (play/pause) e + / − (volume) do teclado." Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/>
                  </StackPanel>
                </Grid>
              </StackPanel>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" HorizontalAlignment="Right">
                      <TextBlock x:Name="tTvScore" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center"/>
                      <TextBlock Text="nota de saúde" Style="{StaticResource Sub}" HorizontalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel>
                      <TextBlock Text="Diagnóstico" Style="{StaticResource H2}"/>
                      <Button x:Name="btnTvDiag" Content="Fazer diagnóstico" HorizontalAlignment="Left"/>
                    </StackPanel>
                  </DockPanel>
                  <TextBox x:Name="txtTvInfo" IsReadOnly="True" FontFamily="Consolas" Background="Transparent" BorderThickness="0" TextWrapping="Wrap" MinHeight="260" Margin="0,8,0,0" Text="Conecte a TV e clique em Fazer diagnóstico."/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Limpeza e desempenho" Style="{StaticResource H2}"/>
                  <WrapPanel>
                    <Button x:Name="btnTvLimpar" Content="Limpar cache dos apps"/>
                    <Button x:Name="btnTvRam" Content="Liberar RAM"/>
                    <Button x:Name="btnTvAnim05" Content="Animações 0,5x" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvAnimOff" Content="Sem animações" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvAnim1" Content="Animações normais" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvApk" Content="Instalar APK" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvShot" Content="Print da tela" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvReboot" Content="Reiniciar TV" Style="{StaticResource Ghost}"/>
                  </WrapPanel>
                  <TextBlock Text="Dica: na TV, Sem animações + remover o bloatware é o que mais deixa o menu rápido." Style="{StaticResource Sub}" FontSize="11" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Instalar apps na TV" Style="{StaticResource H2}"/>
                <TextBlock Text="Escolha um app e o Odin abre a página dele na Play Store da TV: é só confirmar com o controle. Para um arquivo .apk do PC, use Instalar APK (ou arraste para a janela)." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnTvLoja" Content="Abrir na Play Store da TV"/>
                  <Button x:Name="btnTvApk2" Content="Instalar APK do PC" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvAbrir" Content="Abrir o app na TV" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <ListView x:Name="lvTvLoja" Height="250">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="200" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Para que serve" Width="460" DisplayMemberBinding="{Binding Desc}"/>
                    <GridViewColumn Header="Na TV" Width="110" DisplayMemberBinding="{Binding Status}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps e bloatware da TV" Style="{StaticResource H2}"/>
                <TextBlock Text="Remoção só para o usuário (--user 0): nada é apagado da ROM e dá para restaurar. Em apps do sistema da TV, remova só o que você conhece." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnTvApps" Content="Carregar apps" Style="{StaticResource Ghost}"/>
                  <ComboBox x:Name="cbTvFiltro" Width="230" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Bloatware sugerido</ComboBoxItem>
                    <ComboBoxItem>Apps que eu instalei</ComboBoxItem>
                    <ComboBoxItem>Todos os apps do sistema</ComboBoxItem>
                    <ComboBoxItem>Removidos / desativados</ComboBoxItem>
                    <ComboBoxItem>Menos usados (apps instalados)</ComboBoxItem>
                  </ComboBox>
                  <TextBox x:Name="txtTvBusca" Width="200" Margin="0,0,8,8"/>
                  <Button x:Name="btnTvRemover" Content="Remover" Style="{StaticResource Danger}"/>
                  <Button x:Name="btnTvDesativar" Content="Desativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvRestaurar" Content="Restaurar / reativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvAntigos" Content="Marcar sem uso há 90+ dias" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tTvUso" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvTv" Height="340" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Pacote" Width="300" DisplayMemberBinding="{Binding Pacote}"/>
                    <GridViewColumn Header="Último uso" Width="130" DisplayMemberBinding="{Binding Uso}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Tipo" Width="110" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Estado" Width="100" DisplayMemberBinding="{Binding Estado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
        <!-- ===================== CONFIGURAÇÕES ===================== -->
        <ScrollViewer x:Name="pConfig" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Configurações" Style="{StaticResource H1}"/>
            <TextBlock Text="Automação, alertas e comportamento do Odin." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Inicialização e bandeja" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="chkIniciarWin" Content="Iniciar o Odin junto com o Windows (na bandeja)"/>
                  <CheckBox x:Name="chkBandeja" Content="Ao fechar, continuar rodando na bandeja"/>
                  <TextBlock Text="Na bandeja (perto do relógio) o Odin mostra CPU, GPU e temperatura ao passar o mouse, e o menu tem atalho para o Modo Partida." Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Alertas" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="chkAlertaTemp" Content="Avisar quando a temperatura passar do limite"/>
                  <WrapPanel Margin="28,2,0,6">
                    <TextBlock Text="GPU" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="txtLimGpu" Width="54" Margin="0,0,4,0"/><TextBlock Text="°C" VerticalAlignment="Center" Margin="0,0,18,0"/>
                    <TextBlock Text="CPU" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="txtLimCpu" Width="54" Margin="0,0,4,0"/><TextBlock Text="°C" VerticalAlignment="Center"/>
                  </WrapPanel>
                  <CheckBox x:Name="chkDriverNv" Content="Verificar driver novo da NVIDIA uma vez por dia"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Manutenção automática semanal" Style="{StaticResource H2}"/>
                <TextBlock Text="Cria um ponto de restauração, limpa os temporários e atualiza os programas pelo winget, sem você precisar abrir o Odin." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <CheckBox x:Name="chkManut" Content="Ativar toda" VerticalAlignment="Center"/>
                  <ComboBox x:Name="cbManutDia" Width="140" Margin="0,0,8,8">
                    <ComboBoxItem Tag="Sunday" IsSelected="True">Domingo</ComboBoxItem><ComboBoxItem Tag="Monday">Segunda</ComboBoxItem><ComboBoxItem Tag="Tuesday">Terça</ComboBoxItem>
                    <ComboBoxItem Tag="Wednesday">Quarta</ComboBoxItem><ComboBoxItem Tag="Thursday">Quinta</ComboBoxItem><ComboBoxItem Tag="Friday">Sexta</ComboBoxItem><ComboBoxItem Tag="Saturday">Sábado</ComboBoxItem>
                  </ComboBox>
                  <TextBlock Text="às" VerticalAlignment="Center" Margin="0,0,8,8"/>
                  <TextBox x:Name="txtManutHora" Width="70" Margin="0,0,12,8" Text="10:00"/>
                  <Button x:Name="btnManutSalvar" Content="Salvar agendamento"/>
                  <Button x:Name="btnManutAgora" Content="Rodar agora" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tManut" Style="{StaticResource Sub}" FontSize="12"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Sobre" Style="{StaticResource H2}"/>
                <TextBlock x:Name="tSobre" Style="{StaticResource Sub}"/>
                <CheckBox x:Name="chkUpd" Content="Procurar atualizações automaticamente (uma vez por dia)" Margin="0,10,0,4"/>
                <TextBlock x:Name="tUpd" Style="{StaticResource Sub}" FontSize="12"/>
                <WrapPanel Margin="0,10,0,0">
                  <Button x:Name="btnUpd" Content="Procurar atualizações"/>
                  <Button x:Name="btnUpdNow" Content="Instalar atualização" Visibility="Collapsed"/>
                  <Button x:Name="btnReport" Content="Reportar problema" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAbrirDados" Content="Abrir pasta de dados" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAbrirLog" Content="Abrir log" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
      </Grid>
      </DockPanel>
      </Border>

      <!-- Barra de atividade -->
      <Border Grid.Row="1" Background="#0AFFFFFF" BorderBrush="#12FFFFFF" BorderThickness="1,1,0,0">
        <DockPanel Margin="18,6,12,6">
          <DockPanel DockPanel.Dock="Top">
            <Button x:Name="btnLog" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Content="Atividade  ▴" Margin="8,0,0,0" MinHeight="28" Padding="10,3" FontSize="12"/>
            <TextBlock x:Name="pbBusy" DockPanel.Dock="Left" Text="&#xE895;" FontFamily="{StaticResource Icons}" Foreground="__ACC__" VerticalAlignment="Center" Margin="0,0,10,0" Visibility="Hidden" RenderTransformOrigin="0.5,0.5">
              <TextBlock.RenderTransform><RotateTransform/></TextBlock.RenderTransform>
              <TextBlock.Triggers>
                <EventTrigger RoutedEvent="Loaded">
                  <BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1.2" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard>
                </EventTrigger>
              </TextBlock.Triggers>
            </TextBlock>
            <TextBlock x:Name="tLastLog" Foreground="#C5C5C5" FontSize="12" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <TextBox x:Name="txtLog" Visibility="Collapsed" Height="160" Margin="0,8,0,2" IsReadOnly="True" FontFamily="Consolas" FontSize="12" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap" Background="#26000000" BorderThickness="0"/>
        </DockPanel>
      </Border>
    </Grid>

    <!-- Boas-vindas -->
    <Grid x:Name="ovWelcome" Grid.ColumnSpan="2" Background="#D9101010" Visibility="Collapsed">
      <Border Background="#2B2B2B" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="12" Width="640" Padding="32,28" VerticalAlignment="Center" HorizontalAlignment="Center">
        <StackPanel>
          <StackPanel Orientation="Horizontal" Margin="0,0,0,14">
            <Image x:Name="imgWelcome" Width="58" Height="58" Margin="0,0,16,0"/>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Text="Bem-vindo ao Odin" FontSize="26" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
              <TextBlock Text="Central gratuita do seu PC, celular e TV" Foreground="#C5C5C5"/>
            </StackPanel>
          </StackPanel>
          <TextBlock TextWrapping="Wrap" Foreground="#C5C5C5" Margin="0,0,0,16" Text="Monitora o PC em tempo real, limpa, otimiza para jogos, instala programas, testa a internet e cuida do seu celular Android e da sua TV. Os ajustes no Windows podem ser desfeitos pela Central Desfazer."/>
          <TextBlock Text="Para começar" FontWeight="SemiBold" Margin="0,0,0,6"/>
          <CheckBox x:Name="wPonto" Content="Criar um ponto de restauração agora (recomendado)" IsChecked="True"/>
          <CheckBox x:Name="wIniciar" Content="Iniciar o Odin junto com o Windows (na bandeja)"/>
          <CheckBox x:Name="wAlertas" Content="Avisar quando a temperatura do PC passar do limite" IsChecked="True"/>
          <CheckBox x:Name="wUpdate" Content="Procurar atualizações do Odin automaticamente" IsChecked="True"/>
          <TextBlock Text="Use por sua conta: o Odin altera configurações do Windows. O ponto de restauração permite voltar tudo se algo der errado." FontSize="12" Foreground="#9D9D9D" TextWrapping="Wrap" Margin="0,14,0,18"/>
          <Button x:Name="btnWelcome" Content="Começar" HorizontalAlignment="Right" Padding="30,8" Margin="0"/>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$xamlText = $xamlText.Replace('__ACCDIM__', $AccentDim).Replace('__ACCFG__', $AccentFg).Replace('__ACC__', $AccentHex)
[xml]$xaml = $xamlText

$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
foreach ($n in ([regex]::Matches($xaml.OuterXml, 'x:Name="([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)) {
    $el = $win.FindName($n)
    if ($el) { Set-Variable -Name $n -Value $el -Scope Script }
}
$lblAdmin.Text = "Executando como administrador`nDados: $DataDir"

# Navegação
$Nav.Add_SelectionChanged({
    if (-not $Nav.SelectedItem) { return }
    $tag = $Nav.SelectedItem.Tag; if (-not $tag) { return }
    foreach ($c in $Pages.Children) {
        if ($c.Name -eq $tag) {
            $c.Visibility = 'Visible'
            $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(0, 1, [TimeSpan]::FromMilliseconds(180))))
        } else { $c.Visibility = 'Collapsed' }
    }
    switch ($tag) {
        'pInicializacao' { if (-not $lvStartup.ItemsSource) { Load-Startup } }
        'pDesinstalar'   { if (-not $script:AllProgs) { Load-Progs } }
        'pProgramas'     { if (-not $script:InstChecked) { $script:InstChecked = $true; Check-Instalados } }
        'pOtimizar'      { Refresh-Tweaks }
        'pPartida'       { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs } }
        'pDesempenho'    { if (-not $cbSessoes.Items.Count) { Load-Sessoes } }
        'pRede'          { Draw-Monitor }
    }
})

# ================================================================= PAINEL
$sampler = {
    $nvsmi = $null
    foreach ($c in @("$env:SystemRoot\System32\nvidia-smi.exe", "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe")) { if (Test-Path $c) { $nvsmi = $c; break } }
    $acpiOk = $true
    $pg = New-Object Net.NetworkInformation.Ping
    $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $gpuName = (Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual' } | Select-Object -First 1).Name
    while ($Sync.Run) {
        try {
            $s = @{ CpuName = $cpuName; GpuName = $gpuName }
            $s.Cpu = [int](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
            $os = Get-CimInstance Win32_OperatingSystem
            $s.RamTotal = [double]$os.TotalVisibleMemorySize * 1KB
            $s.RamUsed  = $s.RamTotal - ([double]$os.FreePhysicalMemory * 1KB)
            $s.Uptime   = (Get-Date) - $os.LastBootUpTime
            $s.Procs    = (Get-Process).Count
            try {
                $eng = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object { $_.Name -like '*engtype_3D' }
                $s.Gpu = [math]::Min(100, [int](($eng | Measure-Object UtilizationPercentage -Sum).Sum))
            } catch { $s.Gpu = $null }
            $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
            $s.DiskTotal = [double]$d.Size; $s.DiskFree = [double]$d.FreeSpace
            $n = Get-CimInstance Win32_PerfFormattedData_Tcpip_NetworkInterface
            $s.NetDown = [double](($n | Measure-Object BytesReceivedPersec -Sum).Sum)
            $s.NetUp   = [double](($n | Measure-Object BytesSentPersec -Sum).Sum)
            $s.GpuTemp = $null
            if ($nvsmi) {
                $o = & $nvsmi --query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>$null
                if ($o) { $p = ($o | Select-Object -First 1) -split ',\s*'; $s.GpuTemp = [int]$p[0]; $s.Gpu = [int]$p[1]; $s.VramUsed = [double]$p[2] * 1MB; $s.VramTotal = [double]$p[3] * 1MB }
            }
            $s.CpuTemp = $null
            if ($acpiOk) {
                try {
                    $t = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Select-Object -First 1
                    if ($t) { $s.CpuTemp = [math]::Round($t.CurrentTemperature / 10 - 273.15) } else { $acpiOk = $false }
                } catch { $acpiOk = $false }
            }
            try { $r = $pg.Send('1.1.1.1', 1000); $s.Ping = if ($r.Status -eq 'Success') { [int]$r.RoundtripTime } else { $null } } catch { $s.Ping = $null }
            $s.Top = (Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 6 | ForEach-Object { '{0,-28} {1,10}' -f $_.ProcessName, (Fmt $_.WorkingSet64) }) -join "`n"
            $Sync.Stats = $s
        } catch {}
        Start-Sleep -Milliseconds 1500
    }
}

function Update-Painel {
    $s = $Sync.Stats
    if (-not $s -or $pPainel.Visibility -ne 'Visible') { return }
    $rp = [int](100 * $s.RamUsed / $s.RamTotal)
    $lv = { param($v, $w, $c) if ($v -ge $c) { 'crit' } elseif ($v -ge $w) { 'warn' } else { 'ok' } }
    $cpuShort = ("$($s.CpuName)" -replace '\s*\d+-Core Processor', '' -replace '\(R\)|\(TM\)|CPU', '' -replace '\s+', ' ').Trim()
    Set-Gauge 'Cpu' ($s.Cpu / 100) "$($s.Cpu)%" 'em uso' $cpuShort (& $lv $s.Cpu 70 90)
    $gi = ("$($s.GpuName)" -replace 'NVIDIA GeForce |AMD Radeon |\(R\)', '').Trim()
    if ($s.VramTotal) { $gi += "`nVRAM $(Fmt $s.VramUsed) / $(Fmt $s.VramTotal)" }
    if ($null -ne $s.Gpu) { Set-Gauge 'Gpu' ($s.Gpu / 100) "$($s.Gpu)%" 'em uso' $gi (& $lv $s.Gpu 85 97) } else { Set-Gauge 'Gpu' 0 'N/D' '' $gi 'ok' }
    Set-Gauge 'Ram' ($rp / 100) "$rp%" 'em uso' "$(Fmt $s.RamUsed) de $(Fmt $s.RamTotal)" (& $lv $rp 75 90)
    $t = if ($s.GpuTemp) { $s.GpuTemp } elseif ($s.CpuTemp) { $s.CpuTemp } else { $null }
    if ($t) {
        $ti = @(); if ($s.GpuTemp) { $ti += "GPU $($s.GpuTemp)°C" }; if ($s.CpuTemp) { $ti += "CPU ~$($s.CpuTemp)°C" }
        Set-Gauge 'Temp' ($t / 100) "$t°" $(if ($s.GpuTemp) { 'GPU' } else { 'CPU' }) ($ti -join '  ·  ') (& $lv $t 75 85)
    } else { Set-Gauge 'Temp' 0 'N/D' '' 'Sensores indisponíveis: use o HWiNFO (aba Programas).' 'ok' }
    if ($s.DiskTotal) { $dp = [int](100 * ($s.DiskTotal - $s.DiskFree) / $s.DiskTotal); $tDisk.Text = "$dp%"; $bDisk.Value = $dp; $tDiskInfo.Text = "$(Fmt $s.DiskFree) livres de $(Fmt $s.DiskTotal)"; $bDisk.Foreground = if ($dp -ge 90) { Brush '#FF99A4' } elseif ($dp -ge 80) { Brush '#FCE100' } else { Brush '#4F8CFF' } }
    $tNet.Text = "↓ $(Fmt $s.NetDown)/s"; $tNetInfo.Text = "↑ $(Fmt $s.NetUp)/s"
    $u = $s.Uptime; $tUptime.Text = '{0}d {1}h {2}min' -f $u.Days, $u.Hours, $u.Minutes
    $tUptimeInfo.Text = if ($u.TotalDays -gt 7) { 'Reinicie o PC: muito tempo ligado.' } else { 'Tudo certo' }
    $tProc.Text = "$($s.Procs)"; $tProcInfo.Text = 'em execução'
    $tTop.Text = $s.Top
}

function Show-Hist {
    try {
        if (Test-Path $HistFile) {
            $h = @(Get-Content $HistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ })
            $tHist.Text = ($h | Select-Object -Last 3 | ForEach-Object { '{0}  →  {1}' -f $_.Data, $_.Nota }) -join "`n"
        }
    } catch {}
}

$jobScore = {
    $S = @{ v = 100 }; $iss = New-Object System.Collections.ArrayList
    function Pen($p, $t) { $S.v -= $p; [void]$iss.Add("• $t (-$p)") }
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $free = 100 * $d.FreeSpace / $d.Size
    if ($free -lt 10) { Pen 20 ("Disco C: quase cheio ({0:N0}% livre)" -f $free) } elseif ($free -lt 20) { Pen 10 ("Disco C: com pouco espaço ({0:N0}% livre)" -f $free) }
    $tmp = 0; foreach ($p in @($env:TEMP, "$env:SystemRoot\Temp")) { $tmp += (Get-ChildItem $p -Recurse -Force -File -EA SilentlyContinue | Measure-Object Length -Sum).Sum }
    if ($tmp -gt 2GB) { Pen 10 "Temporários ocupando $(Fmt $tmp) — use a Limpeza" } elseif ($tmp -gt 500MB) { Pen 5 "Temporários ocupando $(Fmt $tmp)" }
    $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 22 })
    if ($bad.Count) { Pen ([math]::Min(20, 5 * $bad.Count)) "$($bad.Count) dispositivo(s) com problema de driver" }
    foreach ($pd in Get-PhysicalDisk) { if ($pd.HealthStatus -ne 'Healthy') { Pen 30 "Disco $($pd.FriendlyName) com saúde: $($pd.HealthStatus) — faça backup!" } }
    $os = Get-CimInstance Win32_OperatingSystem
    if (((Get-Date) - $os.LastBootUpTime).TotalDays -gt 7) { Pen 5 'PC ligado há mais de 7 dias sem reiniciar' }
    if ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')) { Pen 5 'Reinicialização pendente de atualização' }
    $av = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -EA SilentlyContinue)
    if (-not $av.Count) { Pen 15 'Nenhum antivírus detectado' }
    else { try { $mp = Get-MpComputerStatus -EA Stop; if (-not $mp.RealTimeProtectionEnabled -and $av.Count -le 1) { Pen 15 'Proteção em tempo real do Defender desligada' } } catch {} }
    $mem = @(Get-CimInstance Win32_PhysicalMemory)
    $slow = $mem | Where-Object { $_.ConfiguredClockSpeed -and $_.Speed -and $_.ConfiguredClockSpeed -lt $_.Speed }
    if ($slow) { Pen 5 "RAM rodando abaixo da velocidade nominal ($($mem[0].ConfiguredClockSpeed) de $($mem[0].Speed) MT/s) — ative XMP/EXPO na BIOS" }
    if ($mem.Count -eq 1) { Pen 5 'Só 1 pente de RAM: sem dual channel (perde FPS em jogos)' }
    $plan = (powercfg /getactivescheme) -join ' '
    if ($plan -match '381b4222-f694-41f0-9685-ff5bb260df2e|a1841308-3541-4fab-bc81-f71556f20b4a') { Pen 3 'Plano de energia Equilibrado/Economia — veja Otimizar' }
    $dvr = (Get-ItemProperty 'HKCU:\System\GameConfigStore' -EA SilentlyContinue).GameDVR_Enabled
    if ($dvr -ne 0) { Pen 3 'Gravação em segundo plano (Game DVR) ligada — veja Otimizar' }
    $st = 0
    foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') {
        if (Test-Path $k) { $st += @((Get-Item $k).GetValueNames() | Where-Object { $_ }).Count }
    }
    if ($st -gt 10) { Pen 5 "$st programas na inicialização — veja Inicialização" }
    try {
        $dc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -EA Stop | Select-Object -First 1).DesignedCapacity
        $fc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -EA Stop | Select-Object -First 1).FullChargedCapacity
        if ($dc -and $fc -and (100 * $fc / $dc) -lt 60) { Pen 10 ("Bateria do notebook com {0:N0}% da capacidade original" -f (100 * $fc / $dc)) }
    } catch {}
    $score = [math]::Max(0, $S.v)
    if (-not $iss.Count) { [void]$iss.Add('• Tudo certo! Nenhum problema encontrado.') }
    Send 'Score' @{ Score = $score; Issues = ($iss -join "`n") }
}

$btnAnalisar.Add_Click({ $tScore.Text = '...'; Start-Task 'Análise de saúde do PC' $jobScore })

# ================================================================= MEU PC
$jobInfo = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    $tips = New-Object System.Collections.ArrayList
    $os = Get-CimInstance Win32_OperatingSystem
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $cs = Get-CimInstance Win32_ComputerSystem
    L "== WINDOWS =="
    L ("{0} {1} (build {2}.{3})" -f $os.Caption, $cv.DisplayVersion, $cv.CurrentBuild, $cv.UBR)
    L ("Instalado em: {0:dd/MM/yyyy}   Computador: {1}   Usuário: {2}" -f $os.InstallDate, $env:COMPUTERNAME, $env:USERNAME)
    try {
        $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -EA Stop | Select-Object -First 1
        L ("Ativação: {0}" -f $(if ($lic.LicenseStatus -eq 1) { 'Ativado' } else { 'NÃO ativado' }))
    } catch {}
    L ""
    $bb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS
    L "== PLACA-MÃE =="
    L ("{0} {1}   BIOS {2} ({3:dd/MM/yyyy})" -f $bb.Manufacturer, $bb.Product, $bios.SMBIOSBIOSVersion, $bios.ReleaseDate)
    L ""
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    L "== PROCESSADOR =="
    L ("{0}`n{1} núcleos / {2} threads   até {3} MHz" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors, $cpu.MaxClockSpeed)
    L ""
    $mem = @(Get-CimInstance Win32_PhysicalMemory)
    L ("== MEMÓRIA RAM == {0}" -f (Fmt $cs.TotalPhysicalMemory))
    foreach ($m in $mem) { L ("  {0}: {1}  {2} MT/s (rodando a {3})  {4} {5}" -f $m.DeviceLocator, (Fmt $m.Capacity), $m.Speed, $m.ConfiguredClockSpeed, $m.Manufacturer, "$($m.PartNumber)".Trim()) }
    if ($mem | Where-Object { $_.ConfiguredClockSpeed -and $_.ConfiguredClockSpeed -lt $_.Speed }) { [void]$tips.Add('A RAM está abaixo da velocidade nominal: ative o perfil XMP/EXPO na BIOS (ganho real de FPS em CPUs AMD).') }
    if ($mem.Count -eq 1) { [void]$tips.Add('Só um pente de RAM: com dois iguais você ganha dual channel e mais FPS.') }
    L ""
    L "== PLACA DE VÍDEO =="
    foreach ($g in Get-CimInstance Win32_VideoController) {
        L ("{0}   driver {1} ({2:dd/MM/yyyy})" -f $g.Name, $g.DriverVersion, $g.DriverDate)
        if ($g.CurrentHorizontalResolution) {
            L ("  Tela: {0}x{1} @ {2} Hz" -f $g.CurrentHorizontalResolution, $g.CurrentVerticalResolution, $g.CurrentRefreshRate)
            if ($g.CurrentRefreshRate -le 60) { [void]$tips.Add("Monitor a $($g.CurrentRefreshRate) Hz: se o seu monitor suporta mais (144/165 Hz), ajuste em Configurações > Vídeo > Vídeo avançado.") }
        }
    }
    Get-ChildItem 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -EA SilentlyContinue | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -EA SilentlyContinue
        if ($p.'HardwareInformation.qwMemorySize') { L ("  VRAM {0}: {1}" -f $p.DriverDesc, (Fmt $p.'HardwareInformation.qwMemorySize')) }
    }
    L ""
    L "== DISCOS =="
    foreach ($ld in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { L ("  {0} {1} livres de {2}" -f $ld.DeviceID, (Fmt $ld.FreeSpace), (Fmt $ld.Size)) }
    L ""
    L "== REDE =="
    foreach ($a in Get-NetAdapter -Physical -EA SilentlyContinue | Where-Object Status -eq 'Up') { L ("  {0} ({1})  {2}" -f $a.Name, $a.InterfaceDescription, $a.LinkSpeed) }
    if (Get-NetAdapter -Physical -EA SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.MediaType -match '802.11|Wireless' }) { [void]$tips.Add('Você está no Wi-Fi: para jogar online, cabo de rede dá ping mais estável.') }
    L ""
    L "== AJUSTES DE JOGO =="
    L ("  Plano de energia: {0}" -f (((powercfg /getactivescheme) -join ' ') -replace '^.*?\(|\)\s*$', ''))
    $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -EA SilentlyContinue).HwSchMode
    L ("  Agendamento de GPU por hardware: {0}" -f $(if ($hags -eq 2) { 'ligado' } else { 'desligado' }))
    $gm = (Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -EA SilentlyContinue).AutoGameModeEnabled
    L ("  Modo de Jogo: {0}" -f $(if ($gm -eq 0) { 'desligado' } else { 'ligado' }))
    L ""
    $bat = Get-CimInstance Win32_Battery -EA SilentlyContinue | Select-Object -First 1
    if ($bat) {
        L "== BATERIA (notebook) =="
        try {
            $dc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -EA Stop | Select-Object -First 1).DesignedCapacity
            $fc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -EA Stop | Select-Object -First 1).FullChargedCapacity
            if ($dc -and $fc) { $hp = [math]::Round(100 * $fc / $dc); L ("  Saúde: {0}% (carga total hoje {1:N0} mWh de {2:N0} mWh de fábrica)" -f $hp, $fc, $dc); if ($hp -lt 70) { [void]$tips.Add("A bateria está com $hp% da capacidade original: perto da hora de trocar.") } }
            $cy = (Get-CimInstance -Namespace root/wmi -ClassName BatteryCycleCount -EA SilentlyContinue | Select-Object -First 1).CycleCount; if ($cy) { L "  Ciclos de carga: $cy" }
        } catch {}
        L ("  Carga agora: {0}%  ·  {1}" -f $bat.EstimatedChargeRemaining, $(if ($bat.BatteryStatus -eq 2) { 'na tomada' } else { 'na bateria' }))
        L ""
    }
    L "== DICAS =="
    if ($tips.Count) { foreach ($t in $tips) { L "  • $t" } } else { L "  • Nenhuma dica no momento." }
    Send 'Info' $sb.ToString()

    $disks = foreach ($pd in Get-PhysicalDisk) {
        $rc = $pd | Get-StorageReliabilityCounter -EA SilentlyContinue
        [pscustomobject]@{
            Nome = $pd.FriendlyName; Tipo = "$($pd.MediaType) $($pd.BusType)"; Tamanho = (Fmt $pd.Size)
            Saude = $(switch ("$($pd.HealthStatus)") { 'Healthy' { 'Saudável' } 'Warning' { 'ATENÇÃO' } 'Unhealthy' { 'RUIM' } default { "$($pd.HealthStatus)" } })
            Temp = $(if ($rc.Temperature) { "$($rc.Temperature)°C" } else { '-' })
            Desgaste = $(if ($null -ne $rc.Wear) { "$($rc.Wear)%" } else { '-' })
            Horas = $(if ($rc.PowerOnHours) { "$($rc.PowerOnHours) h" } else { '-' })
        }
    }
    Send 'Disks' @($disks)
}
$btnInfo.Add_Click({ $txtInfo.Text = 'Lendo...'; Start-Task 'Informações do PC' $jobInfo })
$btnRelatorio.Add_Click({
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Relatorio-PC-{0:yyyyMMdd-HHmm}.txt" -f (Get-Date))
    $txt = $txtInfo.Text + "`r`n`r`n== SAÚDE DOS DISCOS ==`r`n" + (($lvDisks.ItemsSource | Format-Table -AutoSize | Out-String))
    Set-Content -Path $f -Value $txt -Encoding UTF8
    Log "Relatório salvo em $f"; Start-Process notepad.exe $f
})

# ================================================================= LIMPEZA
function Get-CleanCats {
    $L = $env:LOCALAPPDATA
    $all = @(
        @{ Id = 'temp';    Box = $cTemp;    Nome = 'Temporários do usuário';  Paths = @($env:TEMP) }
        @{ Id = 'wintemp'; Box = $cWinTemp; Nome = 'Temporários do Windows';  Paths = @("$env:SystemRoot\Temp") }
        @{ Id = 'wu';      Box = $cWU;      Nome = 'Cache do Windows Update'; Paths = @("$env:SystemRoot\SoftwareDistribution\Download") }
        @{ Id = 'lixeira'; Box = $cRecycle; Nome = 'Lixeira';                 Paths = @('C:\$Recycle.Bin') }
        @{ Id = 'thumb';   Box = $cThumb;   Nome = 'Cache de miniaturas';     Paths = @("$L\Microsoft\Windows\Explorer\thumbcache_*.db", "$L\Microsoft\Windows\Explorer\iconcache_*.db") }
        @{ Id = 'crash';   Box = $cCrash;   Nome = 'Relatórios de erro e dumps'; Paths = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$L\CrashDumps", "$env:SystemRoot\Minidump") }
        @{ Id = 'shader';  Box = $cShader;  Nome = 'Cache de shaders';        Paths = @("$L\D3DSCache", "$L\NVIDIA\DXCache", "$L\NVIDIA\GLCache", "$L\AMD\DxCache", "$L\AMD\DxcCache", "$L\AMD\VkCache") }
        @{ Id = 'browser'; Box = $cBrowser; Nome = 'Cache dos navegadores';   Paths = @("$L\Google\Chrome\User Data\*\Cache", "$L\Google\Chrome\User Data\*\Code Cache", "$L\Microsoft\Edge\User Data\*\Cache", "$L\Microsoft\Edge\User Data\*\Code Cache", "$L\Mozilla\Firefox\Profiles\*\cache2") }
    )
    @($all | Where-Object { $_.Box.IsChecked } | ForEach-Object { @{ Id = $_.Id; Nome = $_.Nome; Paths = $_.Paths } })
}
$jobLimpeza = {
    $total = 0
    function Size($paths) { $s = 0; foreach ($p in $paths) { $s += (Get-ChildItem -Path $p -Recurse -Force -File -EA SilentlyContinue | Measure-Object Length -Sum).Sum }; [double]$s }
    foreach ($c in $Arg.Cats) {
        $antes = Size $c.Paths
        if ($Arg.Modo -eq 'analisar') { Log ("  {0}: {1}" -f $c.Nome, (Fmt $antes)); $total += $antes; continue }
        if ($c.Id -eq 'wu') { Stop-Service wuauserv, bits -Force -EA SilentlyContinue }
        if ($c.Id -eq 'lixeira') { Clear-RecycleBin -Force -EA SilentlyContinue }
        else { foreach ($p in $c.Paths) { Get-ChildItem -Path $p -Force -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue } }
        if ($c.Id -eq 'wu') { Start-Service wuauserv, bits -EA SilentlyContinue; try { Delete-DeliveryOptimizationCache -Force -EA Stop } catch {} }
        $lib = [math]::Max(0, $antes - (Size $c.Paths)); $total += $lib
        Log ("  {0}: {1} liberados" -f $c.Nome, (Fmt $lib))
    }
    if ($Arg.Modo -eq 'analisar') { Send 'Limpeza' ("Dá para liberar cerca de {0}" -f (Fmt $total)) }
    else { Send 'Limpeza' ("Pronto! {0} liberados (arquivos em uso ficam para depois)." -f (Fmt $total)) }
}
$btnAnalisarLimpeza.Add_Click({ Start-Task 'Análise de limpeza' $jobLimpeza @{ Modo = 'analisar'; Cats = (Get-CleanCats) } })
$btnLimpar.Add_Click({
    if (Confirm 'Limpar os itens selecionados? Isso não apaga seus documentos.') { Start-Task 'Limpeza' $jobLimpeza @{ Modo = 'limpar'; Cats = (Get-CleanCats) } }
})
$btnDismClean.Add_Click({ Start-Console 'Limpeza profunda (DISM)' 'DISM /Online /Cleanup-Image /StartComponentCleanup' })

# ================================================================= OTIMIZAR
$GamesKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$Tweaks = @(
    @{ Id = 'power'; Nome = 'Plano de energia Desempenho Máximo'; Risco = 'Médio'; Rec = $true; Aviso = ''
       Desc = 'CPU não reduz o clock nos jogos. Aumenta o consumo de energia (ok em desktop).'
       Apply = { $prev = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
                 $new = [regex]::Match(((powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
                 if (-not $new) { $new = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
                 powercfg /setactive $new | Out-Null; "$prev|$new" }
       Undo  = { param($d) $p = $d -split '\|'; powercfg /setactive $p[0] | Out-Null; if ($p[1] -ne '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') { powercfg /delete $p[1] | Out-Null } }
       Check = { $b = $script:Backup['power']; if (-not $b) { return $false }; ((powercfg /getactivescheme) -join ' ') -match ($b.Custom -split '\|')[1] } }
    @{ Id = 'gamemode'; Nome = 'Modo de Jogo do Windows'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Prioriza o jogo aberto e segura o Windows Update durante a partida.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AutoGameModeEnabled'; V = 1; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AllowAutoGameMode'; V = 1; T = 'DWord' }) }
    @{ Id = 'gamedvr'; Nome = 'Desligar gravação em segundo plano (Game DVR)'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'A Xbox Game Bar para de gravar o jogo o tempo todo. Libera GPU e disco. Use o NVIDIA/AMD para gravar se precisar.'
       Reg = @(@{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_Enabled'; V = 0; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; N = 'AppCaptureEnabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'mmcss'; Nome = 'Prioridade de CPU/GPU para jogos (MMCSS)'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Diz ao agendador multimídia do Windows para dar prioridade máxima às tarefas de jogo.'
       Reg = @(@{ P = $GamesKey; N = 'SystemResponsiveness'; V = 10; T = 'DWord' }, @{ P = $GamesKey; N = 'NetworkThrottlingIndex'; V = -1; T = 'DWord' },
               @{ P = "$GamesKey\Tasks\Games"; N = 'GPU Priority'; V = 8; T = 'DWord' }, @{ P = "$GamesKey\Tasks\Games"; N = 'Priority'; V = 6; T = 'DWord' },
               @{ P = "$GamesKey\Tasks\Games"; N = 'Scheduling Category'; V = 'High'; T = 'String' }, @{ P = "$GamesKey\Tasks\Games"; N = 'SFIO Priority'; V = 'High'; T = 'String' }) }
    @{ Id = 'mouse'; Nome = 'Desligar aceleração do mouse'; Risco = 'Baixo'; Rec = $true; Aviso = 'Vale após sair e entrar no Windows.'
       Desc = 'Mira consistente: o cursor anda exatamente o quanto você move o mouse.'
       Reg = @(@{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseSpeed'; V = '0'; T = 'String' }, @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold1'; V = '0'; T = 'String' }, @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold2'; V = '0'; T = 'String' }) }
    @{ Id = 'hags'; Nome = 'Agendamento de GPU acelerado por hardware'; Risco = 'Médio'; Rec = $false; Aviso = 'Exige reiniciar o PC.'
       Desc = 'Reduz a latência em GPUs recentes (NVIDIA GTX 10+ / AMD RX 5000+). Se der instabilidade, desfaça.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N = 'HwSchMode'; V = 2; T = 'DWord' }) }
    @{ Id = 'tips'; Nome = 'Desligar sugestões e apps instalados automaticamente'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Para de mostrar propaganda no menu Iniciar e de instalar apps sem pedir.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SubscribedContent-338389Enabled'; V = 0; T = 'DWord' },
               @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SystemPaneSuggestionsEnabled'; V = 0; T = 'DWord' },
               @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SilentInstalledAppsEnabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'bing'; Nome = 'Tirar a pesquisa Bing do menu Iniciar'; Risco = 'Baixo'; Rec = $true; Aviso = 'Vale após reiniciar o Explorer/PC.'
       Desc = 'A busca do Iniciar fica só local: mais rápida e sem resultados da web.'
       Reg = @(@{ P = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; V = 1; T = 'DWord' }) }
    @{ Id = 'telemetry'; Nome = 'Reduzir telemetria e ID de anúncios'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Envia o mínimo de dados de diagnóstico e desliga o ID de publicidade.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N = 'AllowTelemetry'; V = 1; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; N = 'Enabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'visual'; Nome = 'Efeitos visuais para melhor desempenho'; Risco = 'Baixo'; Rec = $false; Aviso = 'O Windows fica com visual mais simples.'
       Desc = 'Desliga animações e sombras do Windows. Ajuda mais em PCs fracos.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N = 'VisualFXSetting'; V = 2; T = 'DWord' }) }
    @{ Id = 'bgapps'; Nome = 'Bloquear apps da Store em segundo plano'; Risco = 'Médio'; Rec = $false; Aviso = 'Alguns apps podem parar de notificar.'
       Desc = 'Impede que apps da Microsoft Store rodem escondidos.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; N = 'GlobalUserDisabled'; V = 1; T = 'DWord' }) }
    @{ Id = 'hiber'; Nome = 'Desligar hibernação'; Risco = 'Médio'; Rec = $false; Aviso = 'Também desliga a Inicialização rápida.'
       Desc = 'Apaga o hiberfil.sys e libera vários GB no disco C:.'
       Apply = { powercfg /h off | Out-Null; 'on' }
       Undo  = { param($d) powercfg /h on | Out-Null }
       Check = { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -EA SilentlyContinue).HibernateEnabled -eq 0 } }
)

function Load-Backup {
    $script:Backup = @{}
    if (Test-Path $BackupFile) {
        try { $o = Get-Content $BackupFile -Raw | ConvertFrom-Json; foreach ($p in $o.PSObject.Properties) { $script:Backup[$p.Name] = $p.Value } } catch {}
    }
}
function Save-Backup { $script:Backup | ConvertTo-Json -Depth 6 | Set-Content $BackupFile -Encoding UTF8 }
function Set-Reg($P, $N, $V, $T) {
    if (-not (Test-Path $P)) { New-Item -Path $P -Force | Out-Null }
    New-ItemProperty -Path $P -Name $N -Value $V -PropertyType $T -Force | Out-Null
}
function Test-Tweak($t) {
    if ($t.Check) { return [bool](& $t.Check) }
    foreach ($r in $t.Reg) {
        $cur = (Get-ItemProperty -Path $r.P -Name $r.N -EA SilentlyContinue).($r.N)
        if ("$cur" -ne "$($r.V)") { return $false }
    }
    $true
}
function Apply-Tweak($id) {
    $t = $Tweaks | Where-Object { $_.Id -eq $id }
    if ($script:Backup.ContainsKey($id)) { Log "$($t.Nome): já aplicado (original preservado)."; return }
    try {
        if ($t.Apply) { $script:Backup[$id] = @{ Custom = (& $t.Apply) } }
        else {
            $prev = foreach ($r in $t.Reg) {
                $exists = $false; $val = $null; $kind = $r.T
                if (Test-Path $r.P) {
                    $k = Get-Item $r.P
                    if ($k.GetValueNames() -contains $r.N) { $exists = $true; $val = $k.GetValue($r.N, $null, 'DoNotExpandEnvironmentNames'); $kind = "$($k.GetValueKind($r.N))" }
                }
                @{ P = $r.P; N = $r.N; Exists = $exists; Value = $val; Kind = $kind }
            }
            $script:Backup[$id] = @{ Reg = @($prev) }
            foreach ($r in $t.Reg) { Set-Reg $r.P $r.N $r.V $r.T }
        }
        Save-Backup
        Log "Aplicado: $($t.Nome) $($t.Aviso)"
    } catch { Log "Erro em $($t.Nome): $($_.Exception.Message)" }
}
function Undo-Tweak($id) {
    $t = $Tweaks | Where-Object { $_.Id -eq $id }
    $b = $script:Backup[$id]
    if (-not $b) { Log "$($t.Nome): nada para desfazer."; return }
    try {
        if ($t.Undo) { & $t.Undo $b.Custom }
        else {
            foreach ($e in @($b.Reg)) {
                if ($e.Exists) { Set-Reg $e.P $e.N $e.Value $e.Kind }
                else { Remove-ItemProperty -Path $e.P -Name $e.N -EA SilentlyContinue }
            }
        }
        $script:Backup.Remove($id); Save-Backup
        Log "Desfeito: $($t.Nome)"
    } catch { Log "Erro ao desfazer $($t.Nome): $($_.Exception.Message)" }
}

$script:TweakUi = @{}
function Build-Tweaks {
    $spTweaks.Children.Clear()
    foreach ($t in $Tweaks) {
        $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card')
        $g = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
        $left = New-Object Windows.Controls.StackPanel
        $head = New-Object Windows.Controls.StackPanel; $head.Orientation = 'Horizontal'
        $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $t.Nome; $tt.FontSize = 14; $tt.FontWeight = 'SemiBold'
        $badge = New-Object Windows.Controls.Border; $badge.CornerRadius = 6; $badge.Padding = '8,1'; $badge.Margin = '10,0,0,0'
        $badge.Background = if ($t.Risco -eq 'Baixo') { Brush '#1E3B2C' } else { Brush '#3D3219' }
        $bt = New-Object Windows.Controls.TextBlock; $bt.Text = "risco $($t.Risco.ToLower())"; $bt.FontSize = 11
        $bt.Foreground = if ($t.Risco -eq 'Baixo') { Brush '#3DDC84' } else { Brush '#F5B83D' }
        $badge.Child = $bt
        [void]$head.Children.Add($tt); [void]$head.Children.Add($badge)
        if ($t.Rec) { $rb = New-Object Windows.Controls.TextBlock; $rb.Text = '★ recomendado'; $rb.FontSize = 11; $rb.Foreground = Brush '#4F8CFF'; $rb.Margin = '10,2,0,0'; [void]$head.Children.Add($rb) }
        $d = New-Object Windows.Controls.TextBlock; $d.Text = ($t.Desc + ' ' + $t.Aviso).Trim(); $d.Style = $win.FindResource('Sub'); $d.Margin = '0,6,12,0'
        [void]$left.Children.Add($head); [void]$left.Children.Add($d)
        $right = New-Object Windows.Controls.StackPanel; $right.Orientation = 'Horizontal'; $right.VerticalAlignment = 'Center'
        [Windows.Controls.Grid]::SetColumn($right, 1)
        $st = New-Object Windows.Controls.TextBlock; $st.Width = 90; $st.VerticalAlignment = 'Center'; $st.Margin = '0,0,8,8'
        $ba = New-Object Windows.Controls.Button; $ba.Content = 'Aplicar'; $ba.Tag = $t.Id
        $bu = New-Object Windows.Controls.Button; $bu.Content = 'Desfazer'; $bu.Tag = $t.Id; $bu.Style = $win.FindResource('Ghost')
        $ba.Add_Click({ Apply-Tweak $this.Tag; Refresh-Tweaks })
        $bu.Add_Click({ Undo-Tweak $this.Tag; Refresh-Tweaks })
        [void]$right.Children.Add($st); [void]$right.Children.Add($ba); [void]$right.Children.Add($bu)
        [void]$g.Children.Add($left); [void]$g.Children.Add($right)
        $card.Child = $g
        [void]$spTweaks.Children.Add($card)
        $script:TweakUi[$t.Id] = @{ Status = $st; Undo = $bu }
    }
}
function Refresh-Tweaks {
    foreach ($t in $Tweaks) {
        $ui = $script:TweakUi[$t.Id]; if (-not $ui) { continue }
        $on = Test-Tweak $t
        $ui.Status.Text = if ($on) { '● Ativo' } else { '○ Inativo' }
        $ui.Status.Foreground = if ($on) { Brush '#3DDC84' } else { Brush '#9AA1AE' }
        $ui.Undo.IsEnabled = $script:Backup.ContainsKey($t.Id)
    }
}
$btnAplicarRec.Add_Click({
    $names = ($Tweaks | Where-Object { $_.Rec } | ForEach-Object { '• ' + $_.Nome }) -join "`n"
    if (Confirm "Aplicar os ajustes recomendados?`n`n$names`n`nTudo pode ser desfeito depois.") {
        foreach ($t in $Tweaks | Where-Object { $_.Rec }) { if (-not (Test-Tweak $t)) { Apply-Tweak $t.Id } }
        Refresh-Tweaks
    }
})
$btnDesfazerTudo.Add_Click({
    if (Confirm 'Desfazer todos os ajustes feitos pelo Odin e voltar aos valores originais?') {
        foreach ($id in @($script:Backup.Keys)) { Undo-Tweak $id }
        Refresh-Tweaks
    }
})

# ================================================================= INICIALIZAÇÃO
function Get-Approved($appr, $name) {
    try { $v = (Get-ItemProperty -Path $appr -Name $name -EA Stop).$name; if ($v[0] % 2 -eq 1) { 'Desativado' } else { 'Ativado' } } catch { 'Ativado' }
}
function Load-Startup {
    $AP = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    $items = New-Object System.Collections.ArrayList
    $srcs = @(
        @{ Root = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKCU:\$AP\Run"; Local = 'Usuário' }
        @{ Root = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$AP\Run"; Local = 'Todos' }
        @{ Root = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$AP\Run32"; Local = 'Todos (32 bits)' }
    )
    foreach ($s in $srcs) {
        if (-not (Test-Path $s.Root)) { continue }
        $k = Get-Item $s.Root
        foreach ($n in $k.GetValueNames()) { if ($n) { [void]$items.Add([pscustomobject]@{ Status = (Get-Approved $s.Appr $n); Nome = $n; Comando = "$($k.GetValue($n))"; Local = $s.Local; Appr = $s.Appr }) } }
    }
    foreach ($f in @(@{ D = [Environment]::GetFolderPath('Startup'); Appr = "HKCU:\$AP\StartupFolder"; Local = 'Pasta (usuário)' }, @{ D = [Environment]::GetFolderPath('CommonStartup'); Appr = "HKLM:\$AP\StartupFolder"; Local = 'Pasta (todos)' })) {
        Get-ChildItem $f.D -File -EA SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } | ForEach-Object {
            [void]$items.Add([pscustomobject]@{ Status = (Get-Approved $f.Appr $_.Name); Nome = $_.Name; Comando = $_.FullName; Local = $f.Local; Appr = $f.Appr })
        }
    }
    $lvStartup.ItemsSource = @($items | Sort-Object Status, Nome)
    try {
        $e = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -EA Stop
        $bt = ([xml]$e.ToXml()).Event.EventData.Data | Where-Object { $_.Name -eq 'BootTime' } | Select-Object -ExpandProperty '#text'
        $tBoot.Text = 'Tempo do último boot: {0:N1} s ({1:dd/MM HH:mm})' -f ([double]$bt / 1000), $e.TimeCreated
    } catch { $tBoot.Text = 'Tempo do último boot: não disponível' }
}
function Set-Startup([bool]$enable) {
    foreach ($i in @($lvStartup.SelectedItems)) {
        if (-not (Test-Path $i.Appr)) { New-Item -Path $i.Appr -Force | Out-Null }
        $bytes = [byte[]](@($(if ($enable) { 2 } else { 3 })) + (@(0) * 11))
        New-ItemProperty -Path $i.Appr -Name $i.Nome -Value $bytes -PropertyType Binary -Force | Out-Null
        Log ("{0}: {1}" -f $i.Nome, $(if ($enable) { 'ativado na inicialização' } else { 'desativado na inicialização' }))
    }
    Load-Startup
}
$btnStartupRefresh.Add_Click({ Load-Startup })
$btnStartupOff.Add_Click({ Set-Startup $false })
$btnStartupOn.Add_Click({ Set-Startup $true })

# ================================================================= PROGRAMAS (winget)
$Apps = [ordered]@{
    'Jogos e comunicação' = [ordered]@{ 'Steam' = 'Valve.Steam'; 'Battle.net' = 'Blizzard.BattleNet'; 'Epic Games' = 'EpicGames.EpicGamesLauncher'; 'EA app' = 'ElectronicArts.EADesktop'; 'Ubisoft Connect' = 'Ubisoft.Connect'; 'Discord' = 'Discord.Discord' }
    'Hardware e monitoramento' = [ordered]@{ 'HWiNFO' = 'REALiX.HWiNFO'; 'MSI Afterburner' = 'Guru3D.Afterburner'; 'CPU-Z' = 'CPUID.CPU-Z'; 'GPU-Z' = 'TechPowerUp.GPU-Z'; 'CrystalDiskInfo' = 'CrystalDewWorld.CrystalDiskInfo'; 'CrystalDiskMark' = 'CrystalDewWorld.CrystalDiskMark' }
    'Navegadores' = [ordered]@{ 'Google Chrome' = 'Google.Chrome'; 'Firefox' = 'Mozilla.Firefox'; 'Brave' = 'Brave.Brave'; 'Opera GX' = 'Opera.OperaGX' }
    'Utilitários' = [ordered]@{ '7-Zip' = '7zip.7zip'; 'WinRAR' = 'RARLab.WinRAR'; 'Everything (busca)' = 'voidtools.Everything'; 'PowerToys' = 'Microsoft.PowerToys'; 'ShareX' = 'ShareX.ShareX'; 'AnyDesk' = 'AnyDesk.AnyDesk'; 'Notepad++' = 'Notepad++.Notepad++'; 'Speedtest CLI (Ookla)' = 'Ookla.Speedtest.CLI' }
    'Mídia' = [ordered]@{ 'VLC' = 'VideoLAN.VLC'; 'Spotify' = 'Spotify.Spotify'; 'OBS Studio' = 'OBSProject.OBSStudio'; 'Telegram' = 'Telegram.TelegramDesktop' }
    'Celular' = [ordered]@{ 'scrcpy (espelhar Android)' = 'Genymobile.scrcpy'; 'Android Platform Tools (ADB)' = 'Google.PlatformTools' }
    'Essenciais para jogos' = [ordered]@{ 'Visual C++ 2015-2022' = 'Microsoft.VCRedist.2015+.x64'; 'DirectX (runtime)' = 'Microsoft.DirectX'; '.NET Desktop 8' = 'Microsoft.DotNet.DesktopRuntime.8' }
    'Office e documentos' = [ordered]@{ 'Microsoft 365 (Word, Excel, PowerPoint)' = 'Microsoft.Office'; 'LibreOffice (grátis)' = 'TheDocumentFoundation.LibreOffice'; 'ONLYOFFICE (grátis)' = 'ONLYOFFICE.DesktopEditors'; 'WPS Office (grátis)' = 'Kingsoft.WPSOffice'; 'Adobe Reader' = 'Adobe.Acrobat.Reader.64-bit' }
    'Trabalho e programação' = [ordered]@{ 'VS Code' = 'Microsoft.VisualStudioCode'; 'Python 3.12' = 'Python.Python.3.12'; 'Git' = 'Git.Git' }
}
$AppSites = @{
    'Valve.Steam' = 'steampowered.com'; 'Blizzard.BattleNet' = 'battle.net'; 'EpicGames.EpicGamesLauncher' = 'epicgames.com'; 'ElectronicArts.EADesktop' = 'ea.com'
    'Ubisoft.Connect' = 'ubisoft.com'; 'Discord.Discord' = 'discord.com'; 'REALiX.HWiNFO' = 'hwinfo.com'; 'Guru3D.Afterburner' = 'msi.com'; 'CPUID.CPU-Z' = 'cpuid.com'
    'TechPowerUp.GPU-Z' = 'techpowerup.com'; 'CrystalDewWorld.CrystalDiskInfo' = 'crystalmark.info'; 'CrystalDewWorld.CrystalDiskMark' = 'crystalmark.info'
    'Google.Chrome' = 'https://www.google.com/chrome/'; 'Mozilla.Firefox' = 'firefox.com'; 'Brave.Brave' = 'brave.com'; 'Opera.OperaGX' = 'opera.com'
    '7zip.7zip' = '7-zip.org'; 'RARLab.WinRAR' = 'win-rar.com'; 'voidtools.Everything' = 'voidtools.com'; 'Microsoft.PowerToys' = 'https://learn.microsoft.com/windows/powertoys/'
    'ShareX.ShareX' = 'getsharex.com'; 'AnyDesk.AnyDesk' = 'anydesk.com'; 'Notepad++.Notepad++' = 'notepad-plus-plus.org'; 'VideoLAN.VLC' = 'videolan.org'
    'Spotify.Spotify' = 'spotify.com'; 'OBSProject.OBSStudio' = 'obsproject.com'; 'Telegram.TelegramDesktop' = 'telegram.org'; 'Genymobile.scrcpy' = 'github.com'
    'Google.PlatformTools' = 'developer.android.com'; 'Microsoft.VCRedist.2015+.x64' = 'visualstudio.microsoft.com'; 'Microsoft.DirectX' = 'microsoft.com'
    'Microsoft.DotNet.DesktopRuntime.8' = 'dotnet.microsoft.com'; 'Microsoft.Office' = 'microsoft365.com'; 'TheDocumentFoundation.LibreOffice' = 'libreoffice.org'
    'ONLYOFFICE.DesktopEditors' = 'onlyoffice.com'; 'Kingsoft.WPSOffice' = 'wps.com'; 'Adobe.Acrobat.Reader.64-bit' = 'adobe.com'
    'Microsoft.VisualStudioCode' = 'code.visualstudio.com'; 'Python.Python.3.12' = 'python.org'; 'Git.Git' = 'git-scm.com'; 'Ookla.Speedtest.CLI' = 'speedtest.net'
}
$IconDir = Join-Path $DataDir 'icones'
if (-not (Test-Path $IconDir)) { New-Item -ItemType Directory -Path $IconDir -Force | Out-Null }
function Icon-File($id) { Join-Path $IconDir (($id -replace '[^\w\.\-]', '_') + '.png') }
function Set-AppIcon($id, $file) {
    $ui = $script:AppIcons[$id]; if (-not $ui -or -not (Test-Path $file)) { return }
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit(); $bi.UriSource = New-Object Uri($file); $bi.CacheOption = 'OnLoad'; $bi.CreateOptions = 'IgnoreImageCache'; $bi.EndInit(); $bi.Freeze()
        if ($bi.PixelWidth -lt 8) { return }
        $ui.Img.Source = $bi; $ui.Avatar.Visibility = 'Collapsed'
    } catch {}
}
$AvatarColors = @('#4F8CFF', '#6CCB5F', '#B57BFF', '#FF8C42', '#FF99A4', '#2EC4B6', '#FCE100')
$script:AppBoxes = New-Object System.Collections.ArrayList
$script:AppIcons = @{}
foreach ($cat in $Apps.Keys) {
    $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.Width = 300
    $sp = New-Object Windows.Controls.StackPanel
    $h = New-Object Windows.Controls.TextBlock; $h.Text = $cat; $h.Style = $win.FindResource('H2'); [void]$sp.Children.Add($h)
    foreach ($n in $Apps[$cat].Keys) {
        $id = $Apps[$cat][$n]
        $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
        $ig = New-Object Windows.Controls.Grid; $ig.Width = 22; $ig.Height = 22; $ig.Margin = '0,0,9,0'; $ig.VerticalAlignment = 'Center'
        $av = New-Object Windows.Controls.Border; $av.CornerRadius = 5; $av.Background = Brush $AvatarColors[[math]::Abs($id.GetHashCode()) % $AvatarColors.Count]
        $al = New-Object Windows.Controls.TextBlock; $al.Text = $n.Substring(0, 1).ToUpper(); $al.FontSize = 12; $al.FontWeight = 'SemiBold'; $al.Foreground = Brush '#1B1B1B'
        $al.HorizontalAlignment = 'Center'; $al.VerticalAlignment = 'Center'; $av.Child = $al
        $im = New-Object Windows.Controls.Image; $im.Width = 22; $im.Height = 22
        [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality')
        [void]$ig.Children.Add($av); [void]$ig.Children.Add($im)
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $n; $tx.VerticalAlignment = 'Center'
        $bg = New-Object Windows.Controls.TextBlock; $bg.Text = '  ✓ instalado'; $bg.FontSize = 11; $bg.Foreground = Brush '#6CCB5F'; $bg.VerticalAlignment = 'Center'; $bg.Visibility = 'Collapsed'
        [void]$row.Children.Add($ig); [void]$row.Children.Add($tx); [void]$row.Children.Add($bg)
        $cb = New-Object Windows.Controls.CheckBox; $cb.Content = $row; $cb.Tag = $id; $cb.Margin = '0,4,0,4'
        [void]$sp.Children.Add($cb); [void]$script:AppBoxes.Add($cb)
        $script:AppIcons[$id] = @{ Img = $im; Avatar = $av; Badge = $bg }
        Set-AppIcon $id (Icon-File $id)
    }
    $card.Child = $sp; [void]$wpApps.Children.Add($card)
}
# Baixa os ícones que ainda não estão no cache (uma vez; depois funciona offline)
$faltando = @($AppSites.Keys | Where-Object { $script:AppIcons.ContainsKey($_) -and -not (Test-Path (Icon-File $_)) } | ForEach-Object { @{ Id = $_; Site = $AppSites[$_]; File = (Icon-File $_) } })
if ($faltando.Count) {
    Start-Task 'Baixar ícones dos programas' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object Net.WebClient
        foreach ($a in $Arg) {
            $u = if ($a.Site -like 'http*') { 'https://www.google.com/s2/favicons?sz=64&domain_url=' + [Uri]::EscapeDataString($a.Site) } else { 'https://www.google.com/s2/favicons?sz=64&domain=' + $a.Site }
            try { $wc.DownloadFile($u, $a.File); Send 'AppIcon' @{ Id = $a.Id; File = $a.File } } catch {}
        }
    } $faltando
}
function Test-Winget {
    if (Get-Command winget -EA SilentlyContinue) { return $true }
    if (Confirm 'O winget (Instalador de Aplicativo) não está instalado neste Windows. Abrir a Microsoft Store para instalar?') { Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1' }
    $false
}
$btnInstalar.Add_Click({
    $ids = @($script:AppBoxes | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
    if (-not $ids.Count) { Log 'Nenhum programa selecionado.'; return }
    if (-not (Test-Winget)) { return }
    $cmd = (($ids | ForEach-Object { "Write-Host '>> $_' -ForegroundColor Cyan; winget install --id $_ -e --accept-package-agreements --accept-source-agreements -h" }) -join '; ')
    Start-Console "Instalando $($ids.Count) programa(s)" $cmd
    foreach ($cb in $script:AppBoxes) { $cb.IsChecked = $false }
})
$btnVerAtualizacoes.Add_Click({ if (Test-Winget) { Start-Console 'Atualizações disponíveis' 'winget upgrade --accept-source-agreements' } })
$btnAtualizarTodos.Add_Click({ if ((Test-Winget) -and (Confirm 'Atualizar todos os programas que têm atualização pelo winget?')) { Start-Console 'Atualizando todos os programas' 'winget upgrade --all --accept-package-agreements --accept-source-agreements -h' } })

# ================================================================= DESINSTALADOR
function Load-Progs {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $script:AllProgs = @(Get-ItemProperty $paths -EA SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.UninstallString -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName } |
        ForEach-Object { [pscustomobject]@{ Nome = $_.DisplayName; Editor = $_.Publisher; Versao = $_.DisplayVersion; Tamanho = $(if ($_.EstimatedSize) { Fmt ($_.EstimatedSize * 1KB) } else { '' }); Cmd = $_.UninstallString; Icone = (Get-ProgIcon $_.DisplayIcon) } } |
        Sort-Object Nome -Unique)
    Filter-Progs
}
function Filter-Progs {
    $q = $txtBusca.Text
    $lvProgs.ItemsSource = if ($q) { @($script:AllProgs | Where-Object { $_.Nome -like "*$q*" -or $_.Editor -like "*$q*" }) } else { $script:AllProgs }
}
$txtBusca.Add_TextChanged({ Filter-Progs })
$btnRecarregarProg.Add_Click({ Load-Progs })
$btnDesinstalar.Add_Click({
    $sel = @($lvProgs.SelectedItems)
    if (-not $sel.Count) { Log 'Selecione um ou mais programas (Ctrl+clique).'; return }
    if (-not (Confirm ("Desinstalar {0} programa(s)?`n`n{1}" -f $sel.Count, (($sel | ForEach-Object { '• ' + $_.Nome }) -join "`n")))) { return }
    $lista = @($sel | ForEach-Object { @{ Nome = $_.Nome; Cmd = $_.Cmd } })
    Start-Task 'Desinstalação em lote' {
        foreach ($p in $Arg) {
            Log "Desinstalando $($p.Nome)..."
            $c = $p.Cmd
            if ($c -match 'msiexec') { $c = ($c -replace '/I', '/X') }
            Start-Process cmd.exe -ArgumentList "/c `"$c`"" -Wait
        }
        Send 'ReloadProgs' $null
    } $lista
})

$Bloat = [ordered]@{
    'Microsoft.BingNews' = 'Notícias'; 'Microsoft.BingWeather' = 'Clima'; 'Microsoft.BingSearch' = 'Pesquisa Bing'; 'Microsoft.GetHelp' = 'Obter Ajuda'
    'Microsoft.Getstarted' = 'Dicas'; 'Microsoft.MicrosoftSolitaireCollection' = 'Paciência'; 'Microsoft.People' = 'Pessoas'; 'Microsoft.WindowsFeedbackHub' = 'Hub de Comentários'
    'Microsoft.ZuneMusic' = 'Media Player / Groove'; 'Microsoft.ZuneVideo' = 'Filmes e TV'; 'Microsoft.MicrosoftOfficeHub' = 'Microsoft 365 (Office Hub)'; 'Clipchamp.Clipchamp' = 'Clipchamp'
    'Microsoft.Todos' = 'To Do'; 'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'MicrosoftTeams' = 'Teams (pessoal)'; 'MSTeams' = 'Teams'
    'Microsoft.549981C3F5F10' = 'Cortana'; 'Microsoft.WindowsMaps' = 'Mapas'; 'Microsoft.OutlookForWindows' = 'Outlook (novo)'; 'Microsoft.Copilot' = 'Copilot'
    'Microsoft.MixedReality.Portal' = 'Realidade Mista'; 'Microsoft.SkypeApp' = 'Skype'; 'Microsoft.WindowsAlarms' = 'Alarmes'; 'Microsoft.YourPhone' = 'Vincular ao Celular'
    'Microsoft.Windows.DevHome' = 'Dev Home'; 'MicrosoftCorporationII.QuickAssist' = 'Assistência Rápida'; 'king.com.CandyCrushSaga' = 'Candy Crush'; 'SpotifyAB.SpotifyMusic' = 'Spotify (Store)'
}
$btnCarregarBloat.Add_Click({
    $inst = Get-AppxPackage | Select-Object -ExpandProperty Name
    $lvBloat.ItemsSource = @($Bloat.Keys | Where-Object { $inst -contains $_ } | ForEach-Object { [pscustomobject]@{ Nome = $Bloat[$_]; Pacote = $_ } })
    Log ("{0} app(s) pré-instalado(s) encontrado(s)." -f @($lvBloat.ItemsSource).Count)
})
$btnRemoverBloat.Add_Click({
    $sel = @($lvBloat.SelectedItems)
    if (-not $sel.Count) { Log 'Selecione os apps para remover.'; return }
    if (-not (Confirm ("Remover {0} app(s)? Dá para reinstalar pela Microsoft Store." -f $sel.Count))) { return }
    Start-Task 'Remover bloatware' { foreach ($p in $Arg) { Log "Removendo $p"; Get-AppxPackage -Name $p | Remove-AppxPackage -EA SilentlyContinue } } @($sel | ForEach-Object { $_.Pacote })
})

# ================================================================= REPARO
$btnSfc.Add_Click({ Start-Console 'SFC' 'sfc /scannow' })
$btnDism.Add_Click({ Start-Console 'DISM' 'DISM /Online /Cleanup-Image /RestoreHealth' })
$btnReparoCompleto.Add_Click({ Start-Console 'Reparo completo' 'DISM /Online /Cleanup-Image /RestoreHealth; sfc /scannow' })
$btnChkdsk.Add_Click({ Start-Console 'chkdsk' 'chkdsk C: /scan' })
$btnIcones.Add_Click({ Start-Console 'Cache de ícones' 'Stop-Process -Name explorer -Force; Start-Sleep 1; Remove-Item "$env:LOCALAPPDATA\IconCache.db" -Force -EA SilentlyContinue; Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db" -Force -EA SilentlyContinue; Start-Process explorer.exe' })
$btnResetWU.Add_Click({
    if (Confirm 'Reiniciar os componentes do Windows Update? (para os serviços, renomeia as pastas de cache e inicia de novo)') {
        Start-Console 'Reparar Windows Update' 'Stop-Service wuauserv,bits,cryptsvc,msiserver -Force; $t=Get-Date -Format yyyyMMddHHmm; Rename-Item "$env:SystemRoot\SoftwareDistribution" "SoftwareDistribution.old$t" -EA SilentlyContinue; Rename-Item "$env:SystemRoot\System32\catroot2" "catroot2.old$t" -EA SilentlyContinue; Start-Service wuauserv,bits,cryptsvc,msiserver; Write-Host "Windows Update reiniciado."'
    }
})
$jobPontos = { Send 'Pontos' @(Get-ComputerRestorePoint -EA SilentlyContinue | Sort-Object SequenceNumber -Descending | ForEach-Object { [pscustomobject]@{ Num = $_.SequenceNumber; Data = ([Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime)).ToString('dd/MM/yyyy HH:mm'); Desc = $_.Description } }) }
$btnListarPontos.Add_Click({ Start-Task 'Listar pontos de restauração' $jobPontos })
$btnCriarPonto.Add_Click({
    Start-Task 'Criar ponto de restauração' {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        New-ItemProperty -Path $k -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description ("Odin {0:dd/MM/yyyy HH:mm}" -f (Get-Date)) -RestorePointType MODIFY_SETTINGS -EA Stop
        Log 'Ponto de restauração criado.'
        Send 'Pontos' @(Get-ComputerRestorePoint | Sort-Object SequenceNumber -Descending | ForEach-Object { [pscustomobject]@{ Num = $_.SequenceNumber; Data = ([Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime)).ToString('dd/MM/yyyy HH:mm'); Desc = $_.Description } })
    }
})
$btnRestaurar.Add_Click({ Start-Process rstrui.exe })

# ================================================================= REDE E DRIVERS
$btnTesteRede.Add_Click({
    $tRedeRes.Text = 'Testando...'
    Start-Task 'Teste de rede' {
        function P($h) { $p = New-Object Net.NetworkInformation.Ping; $ok = 0; $ts = @()
            1..6 | ForEach-Object { try { $r = $p.Send($h, 1500); if ($r.Status -eq 'Success') { $ok++; $ts += $r.RoundtripTime } } catch {} }
            $j = 0; if ($ts.Count -gt 1) { $j = [math]::Round((($ts | Select-Object -Skip 1 | ForEach-Object -Begin { $i = 0 } -Process { [math]::Abs($_ - $ts[$i]); $i++ }) | Measure-Object -Average).Average) }
            @{ Ok = $ok; Ms = $(if ($ok) { [math]::Round(($ts | Measure-Object -Average).Average) } else { $null }); Perda = [math]::Round(100 * (6 - $ok) / 6); Jitter = $j } }
        $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -EA SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
        $out = New-Object System.Text.StringBuilder
        if (-not $gw) { Send 'Rede' 'Sem rota de rede: o PC não está conectado (cabo solto ou Wi-Fi desligado).'; return }
        $r1 = P $gw; $r2 = P '1.1.1.1'; $r3 = P '8.8.8.8'
        $dns = $true; try { [void][Net.Dns]::GetHostAddresses('www.google.com') } catch { $dns = $false }
        [void]$out.AppendLine(("Roteador ({0,-15}) ping {1,4} ms  perda {2,3}%  jitter {3} ms" -f $gw, $r1.Ms, $r1.Perda, $r1.Jitter))
        [void]$out.AppendLine(("Internet (1.1.1.1)        ping {0,4} ms  perda {1,3}%  jitter {2} ms" -f $r2.Ms, $r2.Perda, $r2.Jitter))
        [void]$out.AppendLine(("Internet (8.8.8.8)        ping {0,4} ms  perda {1,3}%  jitter {2} ms" -f $r3.Ms, $r3.Perda, $r3.Jitter))
        [void]$out.AppendLine(("DNS (google.com)          {0}" -f $(if ($dns) { 'OK' } else { 'FALHOU' })))
        [void]$out.AppendLine('')
        $diag = if ($r1.Ok -eq 0) { 'DIAGNÓSTICO: o PC não alcança o roteador. Problema no cabo/Wi-Fi ou no roteador. Reinicie o roteador e confira o cabo.' }
                elseif ($r2.Ok -eq 0 -and $r3.Ok -eq 0) { 'DIAGNÓSTICO: o roteador responde mas não há internet. O problema é no provedor (ou modem). Ligue para a operadora.' }
                elseif (-not $dns) { 'DIAGNÓSTICO: internet funciona mas o DNS falhou. Use o botão "DNS Cloudflare".' }
                elseif ($r1.Ms -gt 20 -or $r1.Perda -gt 0) { 'DIAGNÓSTICO: conexão até o roteador está instável (Wi-Fi fraco/interferência). Para jogar, use cabo ou 5 GHz.' }
                elseif ($r2.Perda -gt 0 -or $r2.Jitter -gt 15) { 'DIAGNÓSTICO: perda de pacotes/oscilação depois do roteador: instabilidade no provedor.' }
                else { 'DIAGNÓSTICO: tudo OK! Conexão estável para jogar.' }
        [void]$out.Append($diag)
        Send 'Rede' $out.ToString()
    }
})
$btnResetRede.Add_Click({ if (Confirm 'Reparar a rede? Vai resetar winsock/TCP-IP e limpar o DNS. Reinicie o PC depois.') { Start-Console 'Reparar rede' 'netsh winsock reset; netsh int ip reset; ipconfig /release; ipconfig /renew; ipconfig /flushdns; Write-Host "Reinicie o PC para concluir."' } })
$btnDnsCf.Add_Click({
    Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses ('1.1.1.1', '1.0.0.1'); Log "DNS Cloudflare aplicado em $($_.Name)" }
    ipconfig /flushdns | Out-Null
})
$btnDnsAuto.Add_Click({ Get-NetAdapter -Physical | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses; Log "DNS automático em $($_.Name)" } })
$btnDrvScan.Add_Click({
    Start-Task 'Procurar problemas de driver' {
        $codes = @{ 1 = 'Não configurado'; 10 = 'Não consegue iniciar'; 18 = 'Reinstalar driver'; 22 = 'Desativado'; 28 = 'Sem driver instalado'; 31 = 'Driver com falha'; 43 = 'Dispositivo reportou erro'; 45 = 'Desconectado' }
        $l = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 45 } | ForEach-Object {
            [pscustomobject]@{ Nome = $(if ($_.Name) { $_.Name } else { $_.DeviceID }); Classe = $_.PNPClass; Problema = ("{0} (código {1})" -f $codes[[int]$_.ConfigManagerErrorCode], $_.ConfigManagerErrorCode) } })
        Log ("{0} dispositivo(s) com problema." -f $l.Count)
        Send 'Drivers' $l
    }
})
$btnDrvWU.Add_Click({ Start-Process 'ms-settings:windowsupdate-optionalupdates' })
$btnDrvGpu.Add_Click({
    $g = (Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name) -join ' '
    $url = if ($g -match 'NVIDIA') { 'https://www.nvidia.com/pt-br/drivers/' } elseif ($g -match 'AMD|Radeon') { 'https://www.amd.com/pt/support/download/drivers.html' } else { 'https://www.intel.com.br/content/www/br/pt/download-center/home.html' }
    Start-Process $url
})
$btnDrvBackup.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha a pasta (ex.: um pendrive) para salvar os drivers'
    if ($dlg.ShowDialog() -eq 'OK') {
        $dest = Join-Path $dlg.SelectedPath ("Drivers-{0}-{1:yyyyMMdd}" -f $env:COMPUTERNAME, (Get-Date))
        Start-Task 'Backup de drivers' { New-Item -ItemType Directory -Path $Arg -Force | Out-Null; $n = @(Export-WindowsDriver -Online -Destination $Arg).Count; Log "$n driver(s) salvos em $Arg. Para restaurar: Gerenciador de Dispositivos > Atualizar driver > Procurar nesta pasta." } $dest
    }
})

# ================================================================= ANDROID
$AndBloat = [ordered]@{
    # Samsung
    'com.samsung.android.bixby.agent' = 'Bixby'; 'com.samsung.android.bixby.wakeup' = 'Bixby (ativação por voz)'; 'com.samsung.android.bixbyvision.framework' = 'Bixby Vision'
    'com.samsung.android.visionintelligence' = 'Bixby Vision (inteligência)'; 'com.samsung.android.app.spage' = 'Samsung Free'; 'com.samsung.android.app.tips' = 'Dicas Samsung'
    'com.samsung.android.tvplus' = 'Samsung TV Plus'; 'com.samsung.android.ardrawing' = 'AR Doodle'; 'com.samsung.android.aremoji' = 'AR Emoji'; 'com.samsung.android.arzone' = 'AR Zone'
    'com.samsung.android.aremojieditor' = 'Editor AR Emoji'; 'com.sec.android.app.kidshome' = 'Samsung Kids'; 'com.samsung.android.kidsinstaller' = 'Samsung Kids (instalador)'
    'com.samsung.android.service.peoplestripe' = 'Edge Pessoas'; 'com.samsung.android.app.sharelive' = 'Music Share'; 'com.samsung.android.game.gametools' = 'Game Tools (se não usa)'
    'com.samsung.android.mateagent' = 'Galaxy Friends'; 'com.samsung.android.livestickers' = 'Live Stickers'; 'com.samsung.android.stickercenter' = 'Central de Stickers'
    # Terceiros pré-instalados
    'com.facebook.katana' = 'Facebook'; 'com.facebook.appmanager' = 'Facebook App Manager'; 'com.facebook.services' = 'Facebook Services'; 'com.facebook.system' = 'Facebook App Installer'
    'com.microsoft.skydrive' = 'OneDrive'; 'com.linkedin.android' = 'LinkedIn'; 'com.netflix.partner.activation' = 'Netflix (ativação)'; 'com.netflix.mediaclient' = 'Netflix'
    'com.spotify.music' = 'Spotify'; 'com.amazon.mShop.android.shopping' = 'Amazon Shopping'; 'com.booking' = 'Booking'
    # OnePlus / OxygenOS
    'com.oneplus.brickmode' = 'Zen Mode'; 'com.heytap.cloud' = 'HeyTap Cloud'; 'com.heytap.music' = 'Música HeyTap'; 'com.oplus.games' = 'Games (OnePlus) (se não usa)'
    'com.oneplus.membership' = 'Red Cable Club'; 'com.oplus.member' = 'Membership'; 'com.heytap.market' = 'App Market'
    # Google opcionais
    'com.google.android.apps.youtube.music' = 'YouTube Music'; 'com.google.android.videos' = 'Google TV'; 'com.google.android.apps.tachyon' = 'Google Meet (Duo)'
    'com.google.android.apps.subscriptions.red' = 'Google One'; 'com.google.android.apps.podcasts' = 'Google Podcasts'
}

function Find-Adb {
    $c = @((Join-Path $DataDir 'platform-tools\adb.exe'), "$env:LOCALAPPDATA\Microsoft\WinGet\Links\adb.exe")
    $g = Get-Command adb -EA SilentlyContinue; if ($g) { $c += $g.Source }
    foreach ($p in $c) { if ($p -and (Test-Path $p)) { return $p } }
    $null
}
function Set-AdbStatus {
    $Sync.Adb = Find-Adb
    $tAdbStatus.Text = if ($Sync.Adb) { "ADB pronto: $($Sync.Adb)" } else { 'ADB não encontrado. Clique em "Baixar ADB (Google)" (≈ 7 MB, oficial).' }
}
function Need-Device {
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro.'; return $false }
    if (-not $Sync.Serial) { Log 'Nenhum celular selecionado. Clique em Procurar celulares.'; return $false }
    $true
}

$btnAdbBaixar.Add_Click({
    Start-Task 'Baixar ADB (platform-tools)' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $zip = Join-Path $Arg 'platform-tools.zip'
        Invoke-WebRequest 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile $zip -UseBasicParsing
        Expand-Archive $zip -DestinationPath $Arg -Force; Remove-Item $zip -Force
        Send 'AdbPath' $null
    } $DataDir
})
$jobDevs = {
    & $Sync.Adb start-server 2>&1 | Out-Null
    $devs = @(& $Sync.Adb devices -l 2>&1 | Select-Object -Skip 1 | Where-Object { "$_".Trim() } | ForEach-Object {
        $p = "$_" -split '\s+'
        $model = if ("$_" -match 'model:(\S+)') { $matches[1] -replace '_', ' ' } else { '' }
        $state = switch ($p[1]) { 'device' { '' } 'unauthorized' { ' (toque em PERMITIR no celular)' } 'offline' { ' (offline)' } default { " ($($p[1]))" } }
        @{ Serial = $p[0]; Label = "$model  [$($p[0])]$state"; Ok = ($p[1] -eq 'device') }
    })
    Log ("{0} celular(es) encontrado(s)." -f $devs.Count)
    Send 'AdbDevs' $devs
}
$btnAdbProcurar.Add_Click({ if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs } else { Log 'Baixe o ADB primeiro.' } })
$cbDev.Add_SelectionChanged({ if ($cbDev.SelectedItem) { $Sync.Serial = $cbDev.SelectedItem.Tag } })
$btnPair.Add_Click({ if ($Sync.Adb -and $txtWifiIp.Text -and $txtWifiCode.Text) { Start-Task 'Parear por Wi-Fi' { Log (& $Sync.Adb pair $Arg.Ip $Arg.Code 2>&1 | Out-String) } @{ Ip = $txtWifiIp.Text.Trim(); Code = $txtWifiCode.Text.Trim() } } else { Log 'Preencha IP:porta e o código de pareamento.' } })
$btnConnect.Add_Click({ if ($Sync.Adb -and $txtWifiIp.Text) { Start-Task 'Conectar por Wi-Fi' { Log (& $Sync.Adb connect $Arg 2>&1 | Out-String); Send 'AdbPath' $null } $txtWifiIp.Text.Trim() } else { Log 'Digite o IP:porta mostrado em Depuração por Wi-Fi (não a porta de pareamento).' } })

$jobAndDiag = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    $S = @{ v = 100 }; $tips = New-Object System.Collections.ArrayList
    function Pen($p, $t) { $S.v -= $p; [void]$tips.Add("• $t (-$p)") }
    $props = A shell getprop
    function GP($k) { if ($props -match ("\[" + [regex]::Escape($k) + "\]: \[(.*?)\]")) { $matches[1] } else { '' } }
    $marca = GP 'ro.product.manufacturer'; $modelo = GP 'ro.product.model'; $nome = GP 'ro.product.marketname'
    if (-not $nome) { $nome = GP 'ro.config.marketing_name' }
    L "== APARELHO =="
    L ("{0} {1} {2}" -f $marca, $modelo, $(if ($nome) { "($nome)" } else { '' }))
    L ("Android {0} (SDK {1})   Build: {2}" -f (GP 'ro.build.version.release'), (GP 'ro.build.version.sdk'), (GP 'ro.build.display.id'))
    $one = GP 'ro.build.version.oneui'
    if ($one -match '^\d+$') { $oi = [int]$one; $one = '{0}.{1}' -f [math]::Floor($oi / 10000), [math]::Floor(($oi % 10000) / 100) }
    if ($one) { L ("One UI: {0}" -f $one) }
    $soc = GP 'ro.soc.model'; if (-not $soc) { $soc = GP 'ro.board.platform' }; L ("Processador: {0} {1}" -f (GP 'ro.soc.manufacturer'), $soc)
    $sp = GP 'ro.build.version.security_patch'
    L ("Patch de segurança: {0}" -f $sp)
    try { $age = ((Get-Date) - [datetime]::ParseExact($sp, 'yyyy-MM-dd', $null)).TotalDays; if ($age -gt 180) { Pen 10 ("Patch de segurança com {0:N0} meses — procure atualização do sistema" -f ($age / 30)) } } catch {}
    $up = [double](((A shell 'cat /proc/uptime') -split '\s+')[0])
    $ut = [TimeSpan]::FromSeconds($up); L ("Ligado há: {0}d {1}h {2}min" -f $ut.Days, $ut.Hours, $ut.Minutes)
    if ($ut.TotalDays -gt 7) { Pen 5 'Mais de 7 dias sem reiniciar' }
    L ""
    L "== BATERIA =="
    $b = A shell 'dumpsys battery'
    function BV($k) { if ($b -match ("(?m)^\s*" + [regex]::Escape($k) + ":\s*(.+)$")) { $matches[1].Trim() } else { '' } }
    $lvl = [int](BV 'level'); $temp = [double](BV 'temperature') / 10; $volt = BV 'voltage'
    $hmap = @{ '1' = 'Desconhecida'; '2' = 'Boa'; '3' = 'Superaquecida'; '4' = 'Esgotada (trocar)'; '5' = 'Sobretensão'; '6' = 'Falha'; '7' = 'Fria' }
    $hl = BV 'health'; $smap = @{ '1' = 'desconhecido'; '2' = 'carregando'; '3' = 'descarregando'; '4' = 'não carregando'; '5' = 'cheia' }
    L ("Nível: {0}% ({1})   Temperatura: {2:N1}°C   Tensão: {3} mV" -f $lvl, $smap["$(BV 'status')"], $temp, $volt)
    L ("Saúde: {0}   Tecnologia: {1}" -f $hmap[$hl], (BV 'technology'))
    if ($hl -and $hl -ne '2') { Pen 25 ("Bateria com saúde: {0}" -f $hmap[$hl]) }
    if ($temp -ge 42) { Pen 10 ("Bateria quente ({0:N1}°C)" -f $temp) }
    $cc = BV 'Charge counter'
    $full = $null
    if ($cc -and $lvl -gt 0) { $full = [math]::Round(([double]$cc / 1000) / ($lvl / 100)); L ("Capacidade estimada atual: ~{0} mAh (compare com a capacidade original do seu modelo)" -f $full) }
    $cyc = (A shell 'cat /sys/class/power_supply/battery/cycle_count 2>/dev/null').Trim()
    if ($cyc -match '^\d+$') { L "Ciclos de carga: $cyc" }
    L ""
    L "== ARMAZENAMENTO E MEMÓRIA =="
    $df = ((A shell 'df -k /data').Trim() -split "`n")[-1] -split '\s+'
    $tot = [double]$df[1] * 1KB; $usd = [double]$df[2] * 1KB; $av = [double]$df[3] * 1KB
    $pf = if ($tot) { 100 * $av / $tot } else { 100 }
    L ("Armazenamento: {0} livres de {1} ({2:N0}% livre)" -f (Fmt $av), (Fmt $tot), $pf)
    if ($pf -lt 10) { Pen 20 'Armazenamento quase cheio (menos de 10% livre) — deixa o celular lento' } elseif ($pf -lt 20) { Pen 8 'Pouco espaço livre (menos de 20%)' }
    $mi = A shell 'cat /proc/meminfo'
    $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    if ($mt) { L ("RAM: {0} disponíveis de {1}" -f (Fmt $ma), (Fmt $mt)); if ($ma / $mt -lt 0.12) { Pen 5 'RAM quase toda em uso' } }
    $nu = @((A shell 'pm list packages -3') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    L ("Apps instalados por você: {0}" -f $nu)
    L ""
    L "== TEMPERATURAS =="
    $th = A shell 'dumpsys thermalservice'
    $seen = @{}
    foreach ($m in [regex]::Matches($th, 'mValue=([\d\.\-]+), mType=\d+, mName=([^,]+)')) {
        $n = $m.Groups[2].Value; if ($seen[$n]) { continue }; $seen[$n] = 1
        $v = [double]$m.Groups[1].Value; if ($v -le 0) { continue }
        L ("  {0,-22} {1:N1}°C" -f $n, $v)
        if ($seen.Count -ge 10) { break }
    }
    if (-not $seen.Count) { L '  (sensores não disponíveis neste aparelho)' }
    L ""
    L "== APPS QUE MAIS USAM MEMÓRIA =="
    $mem = A shell 'dumpsys meminfo'
    if ($mem -match 'Total [PR]SS by process:\s*\r?\n((?:.*\r?\n){1,8})') { foreach ($ln in ($matches[1] -split "`n")) { if ($ln.Trim()) { L ("  " + $ln.Trim()) } } }
    L ""
    L "== PROBLEMAS E DICAS =="
    if ($tips.Count) { foreach ($t in $tips) { L $t } } else { L '• Nenhum problema encontrado.' }
    $score = [math]::Max(0, $S.v)
    $sr = $Sync.Serial; if ($Ser) { $sr = $Ser }
    Send 'AndInfo' @{ Text = $sb.ToString(); Score = $score; Bat = @{ Serial = $sr; Modelo = $modelo; Nivel = $lvl; Temp = $temp; Cap = $full; Saude = $hmap[$hl] } }
}
$btnAndDiag.Add_Click({ if (Need-Device) { $txtAndInfo.Text = 'Lendo o celular...'; Start-Task 'Diagnóstico do celular' $jobAndDiag } })

$btnAndLimpar.Add_Click({
    if (-not (Need-Device)) { return }
    if (-not (Confirm 'Limpar os itens selecionados no celular? Fotos, vídeos e conversas NÃO são apagados.')) { return }
    Start-Task 'Limpeza do celular' {
        function Free { [double](((((A shell 'df -k /data').Trim() -split "`n")[-1]) -split '\s+')[3]) * 1KB }
        $antes = Free
        if ($Arg.Cache) { Log '  Limpando cache dos apps...'; A shell 'pm trim-caches 999999999999' | Out-Null }
        if ($Arg.Thumbs) { Log '  Limpando miniaturas...'; A shell 'rm -rf /sdcard/DCIM/.thumbnails/*' | Out-Null }
        if ($Arg.DataCache) { Log '  Limpando caches em Android/data...'; A shell 'rm -rf /sdcard/Android/data/*/cache/*' | Out-Null }
        if ($Arg.Apk) { $l = A shell 'ls /sdcard/Download/*.apk 2>/dev/null'; if ($l.Trim()) { Log ("  Apagando:`n" + $l.Trim()); A shell 'rm -f /sdcard/Download/*.apk' | Out-Null } }
        Start-Sleep 2
        Log ("Celular: {0} liberados." -f (Fmt ([math]::Max(0, (Free) - $antes))))
    } @{ Cache = [bool]$aCache.IsChecked; Thumbs = [bool]$aThumbs.IsChecked; DataCache = [bool]$aDataCache.IsChecked; Apk = [bool]$aApk.IsChecked }
})
$btnAndGrandes.Add_Click({
    if (Need-Device) {
        Start-Task 'Arquivos grandes no celular' {
            $o = A shell 'find /sdcard/ -type f -size +100M -exec du -m {} + 2>/dev/null'
            $l = @($o -split "`n" | Where-Object { $_ -match '^\s*\d+\s' } | Sort-Object { [int](($_.Trim() -split '\s+')[0]) } -Descending | Select-Object -First 25)
            if ($l.Count) { Log ("Arquivos acima de 100 MB (MB  caminho):`n" + ($l -join "`n") + "`nApague pelo app Meus Arquivos se não precisar.") } else { Log 'Nenhum arquivo acima de 100 MB.' }
        }
    }
})
$btnAnim05.Add_Click({ if (Need-Device) { Start-Task 'Animações 0,5x' { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k 0.5" | Out-Null } } } })
$btnAnim1.Add_Click({ if (Need-Device) { Start-Task 'Animações normais' { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k 1" | Out-Null } } } })
$btnDexopt.Add_Click({ if ((Need-Device) -and (Confirm 'Otimizar (compilar) todos os apps? Leva de 5 a 20 minutos; deixe o celular conectado. Melhora a abertura dos apps após atualizações.')) { Start-Task 'Otimizar apps do celular' { Log (A shell 'cmd package bg-dexopt-job') } } })
$btnKillBg.Add_Click({ if (Need-Device) { Start-Task 'Fechar apps em 2º plano' { A shell 'am kill-all' | Out-Null } } })
$btnAndReboot.Add_Click({ if ((Need-Device) -and (Confirm 'Reiniciar o celular agora?')) { Start-Task 'Reiniciar celular' { A reboot | Out-Null } } })
$btnScrcpy.Add_Click({
    if (-not (Need-Device)) { return }
    $s = Get-Command scrcpy -EA SilentlyContinue
    $p = if ($s) { $s.Source } elseif (Test-Path "$env:LOCALAPPDATA\Microsoft\WinGet\Links\scrcpy.exe") { "$env:LOCALAPPDATA\Microsoft\WinGet\Links\scrcpy.exe" } else { $null }
    if ($p) { Start-Process $p -ArgumentList "-s $($Sync.Serial)" } else { Log 'scrcpy não instalado: marque "scrcpy" na aba Programas e instale.' }
})



# ================================================================= APPS (celular e TV) - genérico
$TvBloat = [ordered]@{
    'com.google.android.youtube.tvmusic' = 'YouTube Music'; 'com.google.android.youtube.tvkids' = 'YouTube Kids'; 'com.google.android.play.games' = 'Play Games'
    'com.google.android.videos' = 'Google TV / Play Filmes'; 'com.google.android.music' = 'Play Música'; 'com.google.android.marvin.talkback' = 'TalkBack'
    'com.google.android.feedback' = 'Feedback do Google'; 'com.android.printspooler' = 'Serviço de impressão'; 'com.google.android.tvrecommendations' = 'Recomendações do Google'
    'com.google.android.partnersetup' = 'Partner Setup'; 'com.android.dreams.basic' = 'Protetor de tela básico'; 'com.google.android.backdrop' = 'Protetor Ambient Mode'
    'tv.pluto.android' = 'Pluto TV'; 'com.netflix.ninja' = 'Netflix (se não usa)'; 'com.amazon.amazonvideo.livingroom' = 'Prime Video (se não usa)'
    'com.disney.disneyplus' = 'Disney+ (se não usa)'; 'com.spotify.tv.android' = 'Spotify (se não usa)'; 'com.globo.globoplay' = 'Globoplay (se não usa)'
    'com.google.android.katniss' = 'Pesquisa por voz (desativa o microfone do controle)'; 'com.facebook.katana' = 'Facebook'
}
$PkgProf = @{
    And = @{ Lv = $lvAnd; Cb = $cbAndFiltro; Busca = $txtAndBusca; Bloat = $AndBloat; Data = $null; Uso = $tAndUso }
    Tv  = @{ Lv = $lvTv;  Cb = $cbTvFiltro;  Busca = $txtTvBusca;  Bloat = $TvBloat;  Data = $null; Uso = $tTvUso }
}
function Get-Ser($k) { if ($k -eq 'Tv') { $Sync.TvSerial } else { $Sync.Serial } }
function Need-Tv {
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro (aba Odin Mobile > Baixar ADB).'; return $false }
    if (-not $Sync.TvSerial) { Log 'TV não conectada. Digite o IP e clique em Conectar.'; return $false }
    $true
}
function Need-For($k) { if ($k -eq 'Tv') { Need-Tv } else { Need-Device } }

$jobPkgs = {
    function PL($f) { @((A shell "pm list packages $f") -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() }) }
    $D = @{ All = (PL ''); User = (PL '-3'); Sys = (PL '-s'); Dis = (PL '-d'); U = (PL '-u'); Last = @{}; Size = @{} }
    # Último uso de cada app (estatísticas de uso do Android)
    $us = A shell "dumpsys usagestats | grep -E 'package=.*lastTime'"
    foreach ($m in [regex]::Matches($us, 'package=(\S+).*?lastTime(?:Used)?="([^"]+)"')) {
        $p = $m.Groups[1].Value; $t = $null
        foreach ($f in 'yyyy-MM-dd HH:mm:ss', 'yyyy-MM-dd HH:mm') { try { $t = [datetime]::ParseExact($m.Groups[2].Value, $f, $null); break } catch {} }
        if ($t -and $t.Year -gt 2000 -and (-not $D.Last[$p] -or $t -gt $D.Last[$p])) { $D.Last[$p] = $t }
    }
    # Tamanho (app + dados), atualizado pelo Android uma vez por dia
    $ds = A shell 'dumpsys diskstats'
    try {
        if ($ds -match 'Package Names:\s*(\[.*?\])') {
            $names = @($matches[1] | ConvertFrom-Json)
            $a = if ($ds -match 'App Sizes:\s*(\[.*?\])') { @($matches[1] | ConvertFrom-Json) } else { @() }
            $b = if ($ds -match 'App Data Sizes:\s*(\[.*?\])') { @($matches[1] | ConvertFrom-Json) } else { @() }
            for ($i = 0; $i -lt $names.Count; $i++) { $D.Size[$names[$i]] = [double]$(if ($i -lt $a.Count) { $a[$i] } else { 0 }) + [double]$(if ($i -lt $b.Count) { $b[$i] } else { 0 }) }
        }
    } catch {}
    $up = [double](((A shell 'cat /proc/uptime') -split '\s+')[0])
    Send 'Pkgs' @{ K = $Arg; D = $D }
}
function Load-Pkgs($k) { if (Need-For $k) { Start-Task 'Listar apps' $jobPkgs $k (Get-Ser $k) } }
function Filter-Pkgs($k) {
    $pf = $PkgProf[$k]; $d = $pf.Data; if (-not $d) { return }
    $bl = $pf.Bloat
    $all = @{}; foreach ($p in $d.All) { $all[$p] = 1 }
    $usr = @{}; foreach ($p in $d.User) { $usr[$p] = 1 }
    $dis = @{}; foreach ($p in $d.Dis) { $dis[$p] = 1 }
    $now = Get-Date
    $mk = { param($p, $estado)
        $lt = $d.Last[$p]; $dias = if ($lt) { [int]($now - $lt).TotalDays } else { 99999 }
        $uso = if (-not $lt) { 'sem registro' } elseif ($dias -lt 1) { 'hoje' } elseif ($dias -eq 1) { 'ontem' } else { "há $dias dias" }
        $sz = $d.Size[$p]
        [pscustomobject]@{ Nome = $(if ($bl.Contains($p)) { $bl[$p] } else { ($p -split '\.')[-1] }); Pacote = $p; Tipo = $(if ($usr[$p]) { 'Instalado' } else { 'Sistema' }); Estado = $estado
            Uso = $uso; Dias = $dias; Tamanho = $(if ($sz) { Fmt $sz } else { '' }); Bytes = [double]$sz } }
    $st = { param($p) if ($dis[$p]) { 'Desativado' } else { 'Ativo' } }
    $list = switch ($pf.Cb.SelectedIndex) {
        0 { $d.All | Where-Object { $bl.Contains($_) } | ForEach-Object { & $mk $_ (& $st $_) } }
        1 { $d.User | ForEach-Object { & $mk $_ (& $st $_) } }
        2 { $d.Sys | Where-Object { $all[$_] } | ForEach-Object { & $mk $_ (& $st $_) } }
        3 { @($d.U | Where-Object { -not $all[$_] } | ForEach-Object { & $mk $_ 'Removido' }) + @($d.Dis | ForEach-Object { & $mk $_ 'Desativado' }) }
        4 { $d.User | ForEach-Object { & $mk $_ (& $st $_) } }
    }
    $q = $pf.Busca.Text
    if ($q) { $list = $list | Where-Object { $_.Pacote -like "*$q*" -or $_.Nome -like "*$q*" } }
    $pf.Lv.ItemsSource = if ($pf.Cb.SelectedIndex -eq 4) { @($list | Sort-Object @{ Expression = 'Dias'; Descending = $true }, @{ Expression = 'Bytes'; Descending = $true }) } else { @($list | Sort-Object Nome) }
    $old = @($d.User | Where-Object { -not $d.Last[$_] -or ($now - $d.Last[$_]).TotalDays -ge 90 })
    $oldB = 0; foreach ($p in $old) { $oldB += [double]$d.Size[$p] }
    $pf.Uso.Text = if ($d.Last.Count) { "{0} app(s) instalados por você sem uso há 90 dias ou mais{1}. Escolha 'Menos usados' para ver." -f $old.Count, $(if ($oldB) { " (ocupando $(Fmt $oldB))" } else { '' }) } else { 'Este aparelho não informou o histórico de uso.' }
}
function Pkg-Action($k, [string]$acao) {
    if (-not (Need-For $k)) { return }
    $sel = @($PkgProf[$k].Lv.SelectedItems); if (-not $sel.Count) { Log 'Selecione apps na lista (Ctrl+clique para vários).'; return }
    $txt = @{ remover = 'Remover'; desativar = 'Desativar'; restaurar = 'Restaurar/reativar' }[$acao]
    if (-not (Confirm ("{0} {1} app(s)?`n`n{2}" -f $txt, $sel.Count, (($sel | Select-Object -First 15 | ForEach-Object { "• $($_.Nome) ($($_.Pacote))" }) -join "`n")))) { return }
    Start-Task "$txt apps" {
        foreach ($p in $Arg.Items) {
            $r = switch ($Arg.Acao) {
                'remover'   { if ($p.Tipo -eq 'Instalado') { A shell "pm uninstall $($p.Pacote)" } else { A shell "pm uninstall -k --user 0 $($p.Pacote)" } }
                'desativar' { A shell "pm disable-user --user 0 $($p.Pacote)" }
                'restaurar' { (A shell "cmd package install-existing $($p.Pacote)") + (A shell "pm enable $($p.Pacote)") }
            }
            Log ("  {0}: {1}" -f $p.Pacote, ($r -replace '\s+', ' ').Trim())
        }
        Send 'RefreshPkgs' $Arg.K
    } @{ K = $k; Acao = $acao; Items = @($sel | ForEach-Object { @{ Pacote = $_.Pacote; Tipo = $_.Tipo } }) } (Get-Ser $k)
}
$btnAndApps.Add_Click({ Load-Pkgs 'And' })
$cbAndFiltro.Add_SelectionChanged({ Filter-Pkgs 'And' })
$txtAndBusca.Add_TextChanged({ Filter-Pkgs 'And' })
$btnAndRemover.Add_Click({ Pkg-Action 'And' 'remover' })
$btnAndDesativar.Add_Click({ Pkg-Action 'And' 'desativar' })
$btnAndRestaurar.Add_Click({ Pkg-Action 'And' 'restaurar' })
$btnTvApps.Add_Click({ Load-Pkgs 'Tv' })
function Mark-Old($k) {
    $pf = $PkgProf[$k]; if (-not $pf.Data) { Log 'Clique em Carregar apps primeiro.'; return }
    $pf.Cb.SelectedIndex = 4; Filter-Pkgs $k
    $pf.Lv.SelectedItems.Clear()
    foreach ($i in @($pf.Lv.ItemsSource)) { if ($i.Dias -ge 90 -and $i.Tipo -eq 'Instalado') { [void]$pf.Lv.SelectedItems.Add($i) } }
    Log ("{0} app(s) marcados (sem uso há 90+ dias). Confira a lista e clique em Remover." -f $pf.Lv.SelectedItems.Count)
}
$btnAndAntigos.Add_Click({ Mark-Old 'And' })
$btnTvAntigos.Add_Click({ Mark-Old 'Tv' })

# Loja de apps para a TV (abre a página na Play Store da própria TV)
$TvLoja = @(
    @('Steam Link', 'com.valvesoftware.steamlink', 'Jogue os jogos do PC (Steam) na TV pela rede'),
    @('Moonlight', 'com.limelight', 'Transmite qualquer jogo do PC para a TV (use com o Sunshine no PC)'),
    @('Projectivy Launcher', 'com.spocky.projengmenu', 'Tela inicial leve e sem propagandas'),
    @('Send Files to TV', 'com.yablio.sendfilestotv', 'Envia arquivos e APKs do celular para a TV'),
    @('X-plore', 'com.lonelycatgames.Xplore', 'Gerenciador de arquivos (instala APKs pela TV)'),
    @('Downloader', 'com.esaba.downloader', 'Baixa arquivos digitando um link no controle'),
    @('Button Mapper', 'flar2.homebutton', 'Muda a função dos botões do controle'),
    @('VLC', 'org.videolan.vlc', 'Player de vídeo que abre quase qualquer formato'),
    @('Kodi', 'org.xbmc.kodi', 'Central de mídia para filmes e séries do PC/pendrive'),
    @('Plex', 'com.plexapp.android', 'Assista os vídeos do seu PC na TV'),
    @('YouTube', 'com.google.android.youtube.tv', 'YouTube para TV'),
    @('Netflix', 'com.netflix.ninja', 'Streaming'),
    @('Prime Video', 'com.amazon.amazonvideo.livingroom', 'Streaming'),
    @('Disney+', 'com.disney.disneyplus', 'Streaming'),
    @('Spotify', 'com.spotify.tv.android', 'Música'),
    @('Twitch', 'tv.twitch.android.app', 'Lives de jogos')
)
function Show-TvLoja {
    $inst = @{}; if ($PkgProf.Tv.Data) { foreach ($p in $PkgProf.Tv.Data.All) { $inst[$p] = 1 } }
    $lvTvLoja.ItemsSource = @($TvLoja | ForEach-Object { [pscustomobject]@{ Nome = $_[0]; Pacote = $_[1]; Desc = $_[2]; Status = $(if (-not $PkgProf.Tv.Data) { '' } elseif ($inst[$_[1]]) { '✓ instalado' } else { '—' }) } })
}
Show-TvLoja
$btnTvLoja.Add_Click({
    $i = $lvTvLoja.SelectedItem; if (-not $i) { Log 'Escolha um app na lista.'; return }
    if (Need-Tv) { Start-Task "Play Store da TV: $($i.Nome)" { Log (A shell "am start -a android.intent.action.VIEW -d market://details?id=$Arg").Trim(); Log 'Confirme a instalação na TV com o controle.' } $i.Pacote $Sync.TvSerial }
})
$btnTvAbrir.Add_Click({
    $i = $lvTvLoja.SelectedItem; if (-not $i) { Log 'Escolha um app na lista.'; return }
    if (Need-Tv) { Start-Task "Abrir na TV: $($i.Nome)" { A shell "monkey -p $Arg -c android.intent.category.LEANBACK_LAUNCHER 1" | Out-Null } $i.Pacote $Sync.TvSerial }
})
$btnTvApk2.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'Tv' $f } })
$cbTvFiltro.Add_SelectionChanged({ Filter-Pkgs 'Tv' })
$txtTvBusca.Add_TextChanged({ Filter-Pkgs 'Tv' })
$btnTvRemover.Add_Click({ Pkg-Action 'Tv' 'remover' })
$btnTvDesativar.Add_Click({ Pkg-Action 'Tv' 'desativar' })
$btnTvRestaurar.Add_Click({ Pkg-Action 'Tv' 'restaurar' })

# Ferramentas ADB compartilhadas
function Take-Shot($k) {
    if (-not (Need-For $k)) { return }
    $dest = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Print-{0}-{1:yyyyMMdd-HHmmss}.png" -f $(if ($k -eq 'Tv') { 'TV' } else { 'celular' }), (Get-Date))
    Start-Task 'Print da tela' { A shell 'screencap -p /sdcard/odin_print.png' | Out-Null; A pull /sdcard/odin_print.png $Arg | Out-Null; A shell 'rm /sdcard/odin_print.png' | Out-Null; if (Test-Path $Arg) { Log "Salvo em $Arg"; Start-Process $Arg } else { Log 'Não foi possível tirar o print.' } } $dest (Get-Ser $k)
}
function Install-Apk($k, $files) {
    if (-not (Need-For $k)) { return }
    $files = @($files | Where-Object { $_ -like '*.apk' })
    if (-not $files.Count) { Log 'Nenhum arquivo .apk.'; return }
    Start-Task 'Instalar APK' { foreach ($f in $Arg) { Log ("  {0}: {1}" -f (Split-Path $f -Leaf), ((A install -r $f) -replace '\s+', ' ').Trim()) } } $files (Get-Ser $k)
}
function Pick-Apk {
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Aplicativos Android (*.apk)|*.apk'; $d.Multiselect = $true
    if ($d.ShowDialog()) { return $d.FileNames }; @()
}
$btnShot.Add_Click({ Take-Shot 'And' })
$btnTvShot.Add_Click({ Take-Shot 'Tv' })
$btnApk.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'And' $f } })
$btnTvApk.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'Tv' $f } })

# ================================================================= ODIN MOBILE extras
$btnMobBackup.Add_Click({
    if (-not (Need-Device)) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha onde salvar as fotos e mídias do celular'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $base = Join-Path $dlg.SelectedPath 'Odin-Celular'
    $srcs = @()
    if ($mFotos.IsChecked)  { $srcs += @{ Nome = 'Câmera'; Remote = '/sdcard/DCIM/Camera'; Local = "$base\Camera" } }
    if ($mPrints.IsChecked) { $srcs += @{ Nome = 'Capturas'; Remote = '/sdcard/DCIM/Screenshots'; Local = "$base\Capturas" }; $srcs += @{ Nome = 'Capturas (Pictures)'; Remote = '/sdcard/Pictures/Screenshots'; Local = "$base\Capturas" } }
    if ($mWhats.IsChecked)  { $srcs += @{ Nome = 'WhatsApp'; Remote = '/sdcard/Android/media/com.whatsapp/WhatsApp/Media'; Local = "$base\WhatsApp" } }
    Start-Task 'Backup do celular' {
        $tot = 0
        foreach ($s in $Arg) {
            $list = A shell "find '$($s.Remote)' -type f 2>/dev/null"
            $files = @($list -split "`r?`n" | Where-Object { $_.StartsWith('/') -and $_ -notmatch '/\.' })
            $new = 0
            foreach ($f in $files) {
                $rel = $f.Substring($s.Remote.Length).TrimStart('/')
                $lp = Join-Path $s.Local ($rel -replace '/', '\')
                if (Test-Path -LiteralPath $lp) { continue }
                $dir = Split-Path $lp; if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                A pull $f $lp | Out-Null
                $new++; if ($new % 25 -eq 0) { Log "  $($s.Nome): $new copiados..." }
            }
            $tot += $new
            Log ("  {0}: {1} novo(s) de {2} arquivo(s)" -f $s.Nome, $new, $files.Count)
        }
        Log "Backup concluído: $tot arquivo(s) copiados."
        if ($Arg.Count) { Start-Process explorer.exe (Split-Path $Arg[0].Local) }
    } $srcs
})

# ================================================================= ODIN TV
$btnTvConnect.Add_Click({
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro (aba Odin Mobile > Baixar ADB).'; return }
    $ip = $txtTvIp.Text.Trim(); if (-not $ip) { Log 'Digite o IP da TV (Configurações > Rede, na própria TV).'; return }
    $script:Cfg.TvIp = $ip; Save-Cfg
    if ($ip -notmatch ':') { $ip = "$ip`:5555" }
    $tTvStatus.Text = 'Conectando...'
    Start-Task 'Conectar TV' {
        $o = (& $Sync.Adb connect $Arg 2>&1 | Out-String).Trim(); Log "  $o"
        Start-Sleep 1
        $st = (& $Sync.Adb devices 2>&1 | Out-String)
        $ok = $st -match ([regex]::Escape($Arg) + '\s+device')
        $msg = if ($ok) { "Conectada ($Arg)" } elseif ($st -match ([regex]::Escape($Arg) + '\s+unauthorized')) { 'Aceite o aviso "Permitir depuração" na TV e clique em Conectar de novo.' } else { 'Não conectou. Confira o IP e a depuração ADB na TV.' }
        Send 'TvConn' @{ Serial = $(if ($ok) { $Arg } else { $null }); Msg = $msg }
    } $ip
})
$jobTvDiag = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    $S = @{ v = 100 }; $tips = New-Object System.Collections.ArrayList
    function Pen($p, $t) { $S.v -= $p; [void]$tips.Add("• $t (-$p)") }
    $props = A shell getprop
    function GP($k) { if ($props -match ("\[" + [regex]::Escape($k) + "\]: \[(.*?)\]")) { $matches[1] } else { '' } }
    L "== TV =="
    L ("{0} {1}   ({2})" -f (GP 'ro.product.manufacturer'), (GP 'ro.product.model'), (GP 'ro.product.device'))
    L ("Android TV {0} (SDK {1})   Build: {2}" -f (GP 'ro.build.version.release'), (GP 'ro.build.version.sdk'), (GP 'ro.build.display.id'))
    L ("Patch de segurança: {0}   Processador: {1}" -f (GP 'ro.build.version.security_patch'), (GP 'ro.board.platform'))
    $up = [double](((A shell 'cat /proc/uptime') -split '\s+')[0]); $ut = [TimeSpan]::FromSeconds($up)
    L ("Ligada há: {0}d {1}h {2}min" -f $ut.Days, $ut.Hours, $ut.Minutes)
    if ($ut.TotalDays -gt 7) { Pen 5 'Mais de 7 dias sem reiniciar (TVs ficam lentas assim)' }
    L ""
    L "== MEMÓRIA E ARMAZENAMENTO =="
    $mi = A shell 'cat /proc/meminfo'
    $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    if ($mt) {
        L ("RAM: {0} livres de {1} ({2:N0}%)" -f (Fmt $ma), (Fmt $mt), (100 * $ma / $mt))
        if ($ma / $mt -lt 0.15) { Pen 20 'RAM quase toda ocupada: remova bloatware e use Liberar RAM' } elseif ($ma / $mt -lt 0.25) { Pen 10 'Pouca RAM livre' }
    }
    $df = ((A shell 'df -k /data').Trim() -split "`n")[-1] -split '\s+'
    $tot = [double]$df[1] * 1KB; $av = [double]$df[3] * 1KB
    if ($tot) { $pf = 100 * $av / $tot; L ("Armazenamento: {0} livres de {1} ({2:N0}%)" -f (Fmt $av), (Fmt $tot), $pf); if ($pf -lt 10) { Pen 20 'Armazenamento quase cheio' } elseif ($pf -lt 20) { Pen 8 'Pouco espaço livre' } }
    $nu = @((A shell 'pm list packages -3') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    $na = @((A shell 'pm list packages') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    L ("Apps: {0} no total, {1} instalados por você" -f $na, $nu)
    $an = (A shell 'settings get global window_animation_scale').Trim()
    L ("Animações: {0}" -f $(if ($an -eq 'null' -or -not $an) { '1x (padrão)' } else { "${an}x" }))
    if ($an -eq 'null' -or $an -eq '1.0' -or $an -eq '1') { [void]$tips.Add('• Dica: use "Sem animações" ou 0,5x para o menu responder mais rápido.') }
    L ""
    L "== TEMPERATURAS =="
    $th = A shell 'dumpsys thermalservice'; $seen = @{}
    foreach ($m in [regex]::Matches($th, 'mValue=([\d\.\-]+), mType=\d+, mName=([^,]+)')) {
        $n = $m.Groups[2].Value; if ($seen[$n]) { continue }; $seen[$n] = 1
        $v = [double]$m.Groups[1].Value; if ($v -le 0) { continue }
        L ("  {0,-22} {1:N1}°C" -f $n, $v); if ($v -ge 80) { Pen 10 "$n em $([int]$v)°C — deixe a TV ventilada" }
        if ($seen.Count -ge 8) { break }
    }
    if (-not $seen.Count) { L '  (sensores não disponíveis nesta TV)' }
    L ""
    L "== APPS QUE MAIS USAM MEMÓRIA =="
    $mem = A shell 'dumpsys meminfo'
    if ($mem -match 'Total [PR]SS by process:\s*\r?\n((?:.*\r?\n){1,10})') { foreach ($ln in ($matches[1] -split "`n")) { if ($ln.Trim()) { L ("  " + $ln.Trim()) } } }
    L ""
    L "== PROBLEMAS E DICAS =="
    if ($tips.Count) { foreach ($t in $tips) { L $t } } else { L '• Nenhum problema encontrado.' }
    Send 'TvInfo' @{ Text = $sb.ToString(); Score = [math]::Max(0, $S.v) }
}
$btnTvDiag.Add_Click({ if (Need-Tv) { $txtTvInfo.Text = 'Lendo a TV...'; Start-Task 'Diagnóstico da TV' $jobTvDiag $null $Sync.TvSerial } })
$btnTvLimpar.Add_Click({
    if (Need-Tv) {
        Start-Task 'Limpeza da TV' {
            function Free { [double](((((A shell 'df -k /data').Trim() -split "`n")[-1]) -split '\s+')[3]) * 1KB }
            $a = Free; A shell 'pm trim-caches 999999999999' | Out-Null; Start-Sleep 2
            Log ("TV: {0} liberados." -f (Fmt ([math]::Max(0, (Free) - $a))))
        } $null $Sync.TvSerial
    }
})
$btnTvRam.Add_Click({
    if (Need-Tv) {
        Start-Task 'Liberar RAM da TV' {
            function Av { $mi = A shell 'cat /proc/meminfo'; if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 } }
            $a = Av; A shell 'am kill-all' | Out-Null; Start-Sleep 2
            Log ("TV: RAM livre {0} -> {1}" -f (Fmt $a), (Fmt (Av)))
        } $null $Sync.TvSerial
    }
})
function Set-TvAnim($v) { if (Need-Tv) { Start-Task "Animações da TV: $v" { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k $Arg" | Out-Null } } $v $Sync.TvSerial } }
$btnTvAnim05.Add_Click({ Set-TvAnim '0.5' })
$btnTvAnimOff.Add_Click({ Set-TvAnim '0' })
$btnTvAnim1.Add_Click({ Set-TvAnim '1' })
$btnTvReboot.Add_Click({ if ((Need-Tv) -and (Confirm 'Reiniciar a TV agora?')) { Start-Task 'Reiniciar TV' { A reboot | Out-Null; Log 'A TV vai reiniciar. Conecte de novo quando ela ligar.' } $null $Sync.TvSerial; $Sync.TvSerial = $null; $tTvStatus.Text = 'Reiniciando...' } })

# ================================================================= OVERLAY
[xml]$ovXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False"
        SizeToContent="WidthAndHeight" ShowActivated="False" Left="10" Top="10">
  <Border Background="#A6000000" CornerRadius="8" Padding="10,6">
    <TextBlock x:Name="ovText" FontFamily="Consolas" FontSize="14" Foreground="#3DDC84" Text="Odin"/>
  </Border>
</Window>
'@
$script:Ov = $null
function Show-Overlay([bool]$on) {
    if ($on) {
        if (-not $script:Ov) {
            $script:Ov = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $ovXaml))
            $script:OvText = $script:Ov.FindName('ovText')
            $script:Ov.Add_SourceInitialized({ try { [OdinNative.Win]::ClickThrough((New-Object System.Windows.Interop.WindowInteropHelper($script:Ov)).Handle) } catch {} })
        }
        $script:Ov.Show()
    } elseif ($script:Ov) { $script:Ov.Hide() }
}
function Update-Overlay($s) {
    if (-not $script:Ov -or -not $script:Ov.IsVisible) { return }
    $cpuT = if ($s.CpuTemp) { " $($s.CpuTemp)°C" } else { '' }
    $gpuT = if ($s.GpuTemp) { " $($s.GpuTemp)°C" } else { '' }
    $ping = if ($null -ne $s.Ping) { "$($s.Ping) ms" } else { '--' }
    $script:OvText.Text = "CPU {0,3}%{1}  GPU {2,3}%{3}`nRAM {4,3}%      Ping {5}" -f $s.Cpu, $cpuT, [int]$s.Gpu, $gpuT, [int](100 * $s.RamUsed / $s.RamTotal), $ping
    $wa = [System.Windows.SystemParameters]::WorkArea; $w = $script:Ov.ActualWidth; $h = $script:Ov.ActualHeight
    switch ($cbOvPos.SelectedIndex) {
        0 { $script:Ov.Left = $wa.Left + 10; $script:Ov.Top = $wa.Top + 10 }
        1 { $script:Ov.Left = $wa.Right - $w - 10; $script:Ov.Top = $wa.Top + 10 }
        2 { $script:Ov.Left = $wa.Left + 10; $script:Ov.Top = $wa.Bottom - $h - 10 }
        3 { $script:Ov.Left = $wa.Right - $w - 10; $script:Ov.Top = $wa.Bottom - $h - 10 }
    }
}
$btnOverlay.Add_Click({ Show-Overlay (-not ($script:Ov -and $script:Ov.IsVisible)) })
$btnOverlayP.Add_Click({ Show-Overlay (-not ($script:Ov -and $script:Ov.IsVisible)) })

# ================================================================= GRAVAÇÃO DE SESSÕES / GRÁFICO
$SessDir = Join-Path $DataDir 'sessoes'
if (-not (Test-Path $SessDir)) { New-Item -ItemType Directory -Path $SessDir -Force | Out-Null }
$script:Rec = $null
function Start-Rec { if ($script:Rec) { return }; $script:Rec = New-Object System.Collections.ArrayList; $script:RecStart = Get-Date; Log 'Gravação de desempenho iniciada.' }
function Stop-Rec {
    if (-not $script:Rec) { return }
    $data = $script:Rec; $script:Rec = $null
    if ($data.Count -lt 5) { Log 'Gravação muito curta, não foi salva.'; $tRecStatus.Text = ''; return }
    $f = Join-Path $SessDir ("sessao-{0:yyyyMMdd-HHmm}.csv" -f $script:RecStart)
    $data | Export-Csv -Path $f -NoTypeInformation -Encoding UTF8
    Log "Sessão salva: $f ($($data.Count) s)"
    $tRecStatus.Text = ''
    Load-Sessoes; $cbSessoes.SelectedIndex = 0
}
function Load-Sessoes {
    $cbSessoes.Items.Clear()
    Get-ChildItem $SessDir -Filter 'sessao-*.csv' -EA SilentlyContinue | Sort-Object Name -Descending | ForEach-Object {
        $i = New-Object Windows.Controls.ComboBoxItem
        $i.Content = if ($_.BaseName -match 'sessao-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})') { '{2}/{1}/{0} {3}:{4}' -f $matches[1], $matches[2], $matches[3], $matches[4], $matches[5] } else { $_.BaseName }
        $i.Tag = $_.FullName; [void]$cbSessoes.Items.Add($i)
    }
}
function Num($v) { if ("$v" -eq '') { $null } else { [double]$v } }
function Draw-Chart($rows) {
    $cvChart.Children.Clear()
    $w = $cvChart.ActualWidth; $h = $cvChart.ActualHeight
    if ($w -le 0) { $w = 800 }; if ($h -le 0) { $h = 228 }
    foreach ($g in 25, 50, 75) {
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $h - $h * $g / 100; $ln.Y2 = $ln.Y1; $ln.Stroke = Brush '#262A33'; $ln.StrokeThickness = 1
        [void]$cvChart.Children.Add($ln)
    }
    $n = $rows.Count; if ($n -lt 2) { return }
    $series = @(@('Cpu', '#4F8CFF', 100), @('Gpu', '#3DDC84', 100), @('GpuTemp', '#FF5C5C', 100), @('CpuTemp', '#F5B83D', 100), @('Ping', '#B57BFF', 200))
    foreach ($se in $series) {
        $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 1.6
        $pts = New-Object Windows.Media.PointCollection
        for ($i = 0; $i -lt $n; $i++) {
            $v = $rows[$i].($se[0]); if ($null -eq $v) { continue }
            $pts.Add([Windows.Point]::new($i * $w / ($n - 1), $h - [math]::Min($se[2], $v) / $se[2] * $h))
        }
        if ($pts.Count -gt 1) { $pl.Points = $pts; [void]$cvChart.Children.Add($pl) }
    }
}
function Show-Sessao($file) {
    $raw = @(Import-Csv $file)
    $rows = @($raw | ForEach-Object { [pscustomobject]@{ Seg = (Num $_.Seg); Cpu = (Num $_.Cpu); Gpu = (Num $_.Gpu); GpuTemp = (Num $_.GpuTemp); CpuTemp = (Num $_.CpuTemp); Ram = (Num $_.Ram); Ping = (Num $_.Ping) } })
    Draw-Chart $rows
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine(("Duração: {0:N0} min" -f ($rows.Count / 60)))
    foreach ($c in @(@('Cpu', 'CPU', '%'), @('Gpu', 'GPU', '%'), @('GpuTemp', 'Temp. GPU', '°C'), @('CpuTemp', 'Temp. CPU', '°C'), @('Ram', 'RAM', '%'), @('Ping', 'Ping', ' ms'))) {
        $vals = @($rows | ForEach-Object { $_.($c[0]) } | Where-Object { $null -ne $_ })
        if ($vals.Count) { $m = $vals | Measure-Object -Average -Maximum; [void]$sb.AppendLine(("{0,-10} média {1,5:N0}{3}   máximo {2,5:N0}{3}" -f $c[1], $m.Average, $m.Maximum, $c[2])) }
    }
    $mx = { param($p) ($rows | ForEach-Object { $_.$p } | Where-Object { $null -ne $_ } | Measure-Object -Maximum).Maximum }
    $av = { param($p) ($rows | ForEach-Object { $_.$p } | Where-Object { $null -ne $_ } | Measure-Object -Average).Average }
    $notes = @()
    if ((& $mx 'GpuTemp') -ge 83) { $notes += "• A GPU chegou a $(& $mx 'GpuTemp')°C: limpe a poeira e revise a curva das ventoinhas (pode reduzir o clock)." }
    if ((& $mx 'CpuTemp') -ge 90) { $notes += '• A CPU passou de 90°C: confira o cooler e a pasta térmica.' }
    if ((& $av 'Ping') -gt 80) { $notes += '• Ping médio alto: prefira cabo e veja a aba Rede e drivers.' }
    if ((& $av 'Cpu') -gt 85 -and (& $av 'Gpu') -lt 85) { $notes += '• CPU no limite e GPU sobrando: possível gargalo de CPU. Feche programas ou suba a qualidade gráfica (usa mais a GPU sem perder FPS).' }
    if ((& $av 'Ram') -gt 85) { $notes += '• RAM acima de 85%: use o Modo Partida para fechar programas.' }
    if ($notes.Count) { [void]$sb.AppendLine(''); [void]$sb.Append(($notes -join "`n")) }
    $tSessaoRes.Text = $sb.ToString()
}
$btnRec.Add_Click({ Start-Rec })
$btnRecStop.Add_Click({ Stop-Rec })
$cbSessoes.Add_SelectionChanged({ if ($cbSessoes.SelectedItem) { Show-Sessao $cbSessoes.SelectedItem.Tag } })
$btnSessaoPasta.Add_Click({ Start-Process explorer.exe $SessDir })

# ================================================================= BENCHMARK
$BenchFile = Join-Path $DataDir 'benchmark.json'
$btnBench.Add_Click({
    if (-not (Confirm 'Rodar o benchmark agora? Leva cerca de 1 minuto e o PC vai ficar ocupado.')) { return }
    $tBench.Text = 'Rodando...'
    Start-Task 'Benchmark' {
        $r = @{}
        Log '  CPU 1 núcleo...'; $r.Single = [OdinNative.Bench]::Single(4000)
        Log '  CPU todos os núcleos...'; $r.Multi = [OdinNative.Bench]::Multi(4000)
        Log '  Memória...'; $r.Ram = [OdinNative.Bench]::Ram(2000)
        [GC]::Collect()
        function WS([string[]]$a) { $o = & winsat disk @a -drive c 2>&1 | Out-String; if ($o -match '([\d\.,]+)\s*MB/s') { [double]($matches[1] -replace ',', '.') } else { 0 } }
        Log '  SSD leitura sequencial...'; $r.Read = WS @('-seq', '-read')
        Log '  SSD escrita sequencial...'; $r.Write = WS @('-seq', '-write')
        Log '  SSD leitura aleatória 4K...'; $r.Rand = WS @('-ran', '-read')
        Send 'Bench' $r
    }
})
function Show-Bench {
    $h = @(); if (Test-Path $BenchFile) { try { $h = @(Get-Content $BenchFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
    if (-not $h.Count) { $tBench.Text = 'Nenhum benchmark ainda.'; return }
    $c = $h[-1]; $p = if ($h.Count -gt 1) { $h[-2] } else { $null }
    function D($a, $b) { if ($b -and $b -ne 0) { $d = 100 * ($a - $b) / $b; ' ({0}{1:N0}%)' -f $(if ($d -ge 0) { '+' } else { '' }), $d } else { '' } }
    $lines = @(
        ("Data: {0}" -f $c.Data), ''
        ("CPU 1 núcleo     {0,7:N0} pts{1}" -f $c.PSingle, (D $c.PSingle $p.PSingle))
        ("CPU todos        {0,7:N0} pts{1}" -f $c.PMulti, (D $c.PMulti $p.PMulti))
        ("Memória          {0,7:N0} pts{1}   ({2:N1} GB/s)" -f $c.PRam, (D $c.PRam $p.PRam), $c.Ram)
        ("SSD              {0,7:N0} pts{1}   (leitura {2:N0} / escrita {3:N0} MB/s, 4K {4:N0} MB/s)" -f $c.PDisk, (D $c.PDisk $p.PDisk), $c.Read, $c.Write, $c.Rand)
        ("TOTAL            {0,7:N0} pts{1}" -f $c.Total, (D $c.Total $p.Total))
    )
    if ($p) { $lines += ''; $lines += ("Comparado com o anterior ({0})." -f $p.Data) }
    $tBench.Text = $lines -join "`n"
}

# ================================================================= LATÊNCIA PARA SERVIDORES
$btnPingJogos.Add_Click({
    $tPingJogos.Text = 'Medindo...'
    Start-Task 'Latência para servidores' {
        $alvos = [ordered]@{
            'São Paulo (BR)' = 'dynamodb.sa-east-1.amazonaws.com'; 'Virgínia (EUA Leste)' = 'dynamodb.us-east-1.amazonaws.com'; 'Ohio (EUA)' = 'dynamodb.us-east-2.amazonaws.com'
            'Califórnia (EUA Oeste)' = 'dynamodb.us-west-1.amazonaws.com'; 'Frankfurt (Europa)' = 'dynamodb.eu-central-1.amazonaws.com'
        }
        $out = @()
        foreach ($k in $alvos.Keys) {
            $ms = $null
            try {
                $ip = [Net.Dns]::GetHostAddresses($alvos[$k]) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
                $ts = @()
                for ($i = 0; $i -lt 4; $i++) {
                    $c = New-Object Net.Sockets.TcpClient; $sw = [Diagnostics.Stopwatch]::StartNew()
                    try { $ia = $c.BeginConnect($ip, 443, $null, $null); if ($ia.AsyncWaitHandle.WaitOne(2000) -and $c.Connected) { $ts += $sw.ElapsedMilliseconds } } catch {} finally { $c.Close() }
                }
                if ($ts.Count) { $ms = ($ts | Measure-Object -Minimum).Minimum }
            } catch {}
            $q = if ($null -eq $ms) { 'sem resposta' } elseif ($ms -le 40) { 'ótimo' } elseif ($ms -le 80) { 'bom' } elseif ($ms -le 130) { 'jogável' } else { 'alto' }
            $out += ("{0,-24} {1,6} {2}" -f $k, $(if ($null -ne $ms) { "$ms ms" } else { '--' }), $q)
        }
        Send 'PingJogos' ($out -join "`n")
    }
})

# ================================================================= MODO PARTIDA
$CfgFile = Join-Path $DataDir 'config.json'
$script:Cfg = @{ Fechar = @('msedge', 'chrome', 'WhatsApp', 'WhatsApp.Root', 'OneDrive', 'Teams', 'ms-teams', 'Spotify'); GamePath = ''; GameProc = '' }
if (Test-Path $CfgFile) { try { $o = Get-Content $CfgFile -Raw | ConvertFrom-Json; foreach ($p in $o.PSObject.Properties) { $script:Cfg[$p.Name] = $p.Value } } catch {} }
function Save-Cfg { try { $script:Cfg | ConvertTo-Json -Depth 4 | Set-Content $CfgFile -Encoding UTF8 } catch {} }
$txtGamePath.Text = $script:Cfg.GamePath; $txtGameProc.Text = $script:Cfg.GameProc
$SkipProcs = @('explorer', 'powershell', 'pwsh', 'dwm', 'csrss', 'winlogon', 'svchost', 'steam', 'steamwebhelper', 'ApplicationFrameHost', 'TextInputHost', 'SystemSettings',
    'ShellExperienceHost', 'StartMenuExperienceHost', 'SearchHost', 'LockApp', 'Widgets', 'conhost', 'WindowsTerminal', 'nvcontainer', 'NVIDIA app', 'NVIDIA Overlay', 'Battle.net',
    'Agent', 'cod', 'RuntimeBroker', 'sihost', 'ctfmon', 'taskhostw', 'Idle', 'System', 'Registry', 'smss', 'services', 'lsass', 'fontdrvhost', 'audiodg', 'MsMpEng', 'claude', 'Claude')
function Load-PartidaProcs {
    $wpPartidaProcs.Children.Clear()
    $running = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -ExpandProperty ProcessName)
    $bg = @(Get-Process | Select-Object -ExpandProperty ProcessName)
    $names = @($running + @($script:Cfg.Fechar)) | Where-Object { $_ -and $SkipProcs -notcontains $_ } | Sort-Object -Unique
    foreach ($n in $names) {
        $cb = New-Object Windows.Controls.CheckBox; $cb.Tag = $n
        $cb.Content = if ($bg -contains $n) { $n } else { "$n (fechado)" }
        $cb.IsChecked = @($script:Cfg.Fechar) -contains $n
        [void]$wpPartidaProcs.Children.Add($cb)
    }
}
function Get-MaxPlan {
    $l = (powercfg /list) -join "`n"
    foreach ($ln in ($l -split "`n")) { if ($ln -match 'Ultimate|M.ximo|Maximum') { $g = [regex]::Match($ln, '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value; if ($g) { return $g } } }
    $g = [regex]::Match(((powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
    if ($g) { return $g }
    '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
}
function Start-Partida {
    if ($script:Partida) { Log 'O Modo Partida já está ativo.'; return }
    $sel = @($wpPartidaProcs.Children | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
    $script:Cfg.Fechar = $sel; $script:Cfg.GamePath = $txtGamePath.Text.Trim(); $script:Cfg.GameProc = $txtGameProc.Text.Trim(); Save-Cfg
    $script:Partida = @{ Plan = $null; Closed = @(); Overlay = $false; Rec = $false; Prio = [bool]$oPrio.IsChecked; Proc = $script:Cfg.GameProc; PrioOk = $false }
    if ($oPower.IsChecked) {
        $cur = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
        $t = Get-MaxPlan
        if ($t -and $t -ne $cur) { powercfg /setactive $t | Out-Null; $script:Partida.Plan = $cur; Log 'Plano de energia: Desempenho Máximo.' }
    }
    if ($oOverlay.IsChecked -and -not ($script:Ov -and $script:Ov.IsVisible)) { Show-Overlay $true; $script:Partida.Overlay = $true }
    if ($oRec.IsChecked -and -not $script:Rec) { Start-Rec; $script:Partida.Rec = $true }
    Start-Task 'Preparar partida' {
        $closed = @()
        foreach ($n in $Arg.Fechar) {
            $ps = @(Get-Process -Name $n -EA SilentlyContinue); if (-not $ps.Count) { continue }
            $path = ($ps | Where-Object { $_.Path } | Select-Object -First 1).Path
            foreach ($p in $ps) { try { [void]$p.CloseMainWindow() } catch {} }
            Start-Sleep -Milliseconds 1500
            Get-Process -Name $n -EA SilentlyContinue | Stop-Process -Force -EA SilentlyContinue
            if ($path -and $path -notmatch '\\WindowsApps\\') { $closed += $path }
            Log "  Fechado: $n"
        }
        Send 'PartidaClosed' $closed
        if ($Arg.Ram) {
            $mb = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
            $st = [OdinNative.Mem]::PurgeStandby()
            $ma = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
            if ($st -eq 0) { Log ("  Memória em espera liberada (+{0})" -f (Fmt ([math]::Max(0, ($ma - $mb)) * 1KB))) } else { Log "  Não foi possível liberar a memória em espera (código $st)." }
        }
        if ($Arg.Launch -and $Arg.Game) { Log "  Abrindo o jogo: $($Arg.Game)"; Start-Process $Arg.Game }
        Log 'Modo Partida pronto. Bom jogo!'
    } @{ Fechar = $sel; Ram = [bool]$oRam.IsChecked; Launch = [bool]$oLaunch.IsChecked; Game = $script:Cfg.GamePath }
    $tPartidaStatus.Text = '● Ativo'; $tPartidaStatus.Foreground = Brush '#3DDC84'
}
function Stop-Partida {
    if (-not $script:Partida) { Log 'O Modo Partida não está ativo.'; return }
    $pt = $script:Partida; $script:Partida = $null
    if ($pt.Plan) { powercfg /setactive $pt.Plan | Out-Null; Log 'Plano de energia restaurado.' }
    if ($pt.Overlay) { Show-Overlay $false }
    if ($pt.Rec) { Stop-Rec }
    if ($oReabrir.IsChecked) { foreach ($p in @($pt.Closed)) { try { Start-Process $p; Log "  Reaberto: $(Split-Path $p -Leaf)" } catch {} } }
    $tPartidaStatus.Text = '● Desligado'; $tPartidaStatus.Foreground = Brush '#9AA1AE'
    Log 'Modo Partida encerrado.'
}
function Watch-Partida {
    $pt = $script:Partida
    if (-not $pt -or -not $pt.Prio -or $pt.PrioOk -or -not $pt.Proc) { return }
    foreach ($p in @(Get-Process -Name $pt.Proc -EA SilentlyContinue)) {
        try { if ($p.PriorityClass -ne 'High') { $p.PriorityClass = 'High' }; $pt.PrioOk = $true; Log "Prioridade alta aplicada ao $($pt.Proc)." } catch { $pt.PrioOk = $true; Log 'O jogo não permite mudar a prioridade (anti-cheat). Tudo bem, seguimos sem isso.' }
    }
}
$btnPartidaOn.Add_Click({ Start-Partida })
$btnPartidaOff.Add_Click({ Stop-Partida })
$btnPartidaLista.Add_Click({ Load-PartidaProcs })

# ================================================================= PERIFÉRICOS
$script:KeysSeen = New-Object 'System.Collections.Generic.HashSet[string]'
$bdKbd.Add_MouseDown({ [void]$bdKbd.Focus(); [void][Windows.Input.Keyboard]::Focus($bdKbd) })
$bdKbd.Add_GotKeyboardFocus({ $bdKbd.BorderBrush = Brush '#4F8CFF' })
$bdKbd.Add_LostKeyboardFocus({ $bdKbd.BorderBrush = Brush '#2A2F3A' })
$bdKbd.Add_PreviewKeyDown({
    param($s, $e)
    $k = if ($e.Key -eq 'System') { $e.SystemKey } else { $e.Key }
    [void]$script:KeysSeen.Add("$k")
    $tKbd.Text = "$k"
    $tKbdList.Text = "Teclas que funcionaram ($($script:KeysSeen.Count)): " + (($script:KeysSeen | Sort-Object) -join '  ')
    $e.Handled = $true
})
$btnKbdReset.Add_Click({ $script:KeysSeen.Clear(); $tKbdList.Text = ''; $tKbd.Text = 'Clique aqui e aperte as teclas uma por uma.' })
$script:Clicks = [ordered]@{ Left = 0; Right = 0; Middle = 0; XButton1 = 0; XButton2 = 0 }; $script:WheelUp = 0; $script:WheelDown = 0
function Show-Clicks { $c = $script:Clicks; $tMouse.Text = "Esquerdo: $($c.Left)   Direito: $($c.Right)   Meio: $($c.Middle)`nLateral 1 (voltar): $($c.XButton1)   Lateral 2 (avançar): $($c.XButton2)`nRodinha: ↑ $($script:WheelUp)   ↓ $($script:WheelDown)" }
$bdMouse.Add_MouseDown({ param($s, $e) $script:Clicks["$($e.ChangedButton)"]++; Show-Clicks; $e.Handled = $true })
$bdMouse.Add_MouseWheel({ param($s, $e) if ($e.Delta -gt 0) { $script:WheelUp++ } else { $script:WheelDown++ }; Show-Clicks; $e.Handled = $true })
$script:RawReady = $false
$btnPolling.Add_Click({
    if (-not $script:RawReady) {
        $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
        [void][OdinNative.RawMouse]::Register($h)
        $script:RawHook = [OdinNative.RawMouse].GetMethod('Hook').CreateDelegate([System.Windows.Interop.HwndSourceHook])
        [System.Windows.Interop.HwndSource]::FromHwnd($h).AddHook($script:RawHook)
        $script:RawReady = $true
    }
    $script:PollMax = 0; $script:PollTicks = 0; $script:PollLast = [OdinNative.RawMouse]::Count
    $tPolling.Text = 'Mexa o mouse rápido em círculos...'
    $script:PollTimer = New-Object Windows.Threading.DispatcherTimer; $script:PollTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:PollTimer.Add_Tick({
        $c = [OdinNative.RawMouse]::Count; $rate = ($c - $script:PollLast) * 2; $script:PollLast = $c
        if ($rate -gt $script:PollMax) { $script:PollMax = $rate }
        $script:PollTicks++
        if ($script:PollTicks -ge 10) {
            $script:PollTimer.Stop()
            $std = @(125, 250, 500, 1000, 2000, 4000, 8000) | Sort-Object { [math]::Abs($_ - $script:PollMax) } | Select-Object -First 1
            $tPolling.Text = if ($script:PollMax -lt 60) { 'Não detectei movimento. Tente de novo.' } else { "≈ $std Hz (medido: $($script:PollMax)/s)" }
        } else { $tPolling.Text = "Medindo... $($script:PollMax)/s" }
    })
    $script:PollTimer.Start()
})
$script:PixColors = @('#000000', '#FFFFFF', '#FF0000', '#00FF00', '#0000FF', '#808080')
function Next-Pix($w) { $w.Tag = ([int]$w.Tag + 1) % $script:PixColors.Count; $w.Background = Brush $script:PixColors[$w.Tag] }
$btnPixels.Add_Click({
    $w = New-Object Windows.Window; $w.WindowStyle = 'None'; $w.ResizeMode = 'NoResize'; $w.WindowState = 'Maximized'; $w.Topmost = $true
    $w.Cursor = [Windows.Input.Cursors]::None; $w.Tag = 0; $w.Background = Brush $script:PixColors[0]
    $w.Add_MouseDown({ param($s, $e) Next-Pix $s })
    $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $s.Close() } else { Next-Pix $s } })
    $w.Show(); [void]$w.Activate()
})
$btnCam.Add_Click({ Start-Process 'microsoft.windows.camera:' })
function Play-Tone([int]$ch) { $script:Snd = New-Object System.Media.SoundPlayer (New-Object IO.MemoryStream (, [OdinNative.Audio]::Tone(440, 1.2, $ch))); $script:Snd.Play() }
$btnSomEsq.Add_Click({ Play-Tone 0 })
$btnSomDir.Add_Click({ Play-Tone 1 })
$btnSomAmbos.Add_Click({ Play-Tone 2 })
$btnSomConfig.Add_Click({ Start-Process 'ms-settings:sound' })
$btnMic.Add_Click({
    $tMic.Text = 'Gravando 5 segundos... fale algo!'
    Start-Task 'Teste do microfone' {
        $f = Join-Path $Arg 'teste-microfone.wav'
        [void][OdinNative.Audio]::Mci('close odinrec')
        $r = [OdinNative.Audio]::Mci('open new type waveaudio alias odinrec')
        if ($r -ne 0) { Send 'Mic' 'Nenhum microfone encontrado.'; return }
        [void][OdinNative.Audio]::Mci('set odinrec bitspersample 16 channels 1 samplespersec 44100')
        [void][OdinNative.Audio]::Mci('record odinrec'); Start-Sleep 5
        [void][OdinNative.Audio]::Mci('stop odinrec'); [void][OdinNative.Audio]::Mci("save odinrec `"$f`""); [void][OdinNative.Audio]::Mci('close odinrec')
        Send 'Mic' 'Tocando a gravação...'
        (New-Object System.Media.SoundPlayer $f).PlaySync()
        Send 'Mic' 'Pronto. Se não ouviu nada, confira o microfone padrão em Configurações de som.'
    } $DataDir
})

# ================================================================= ARQUIVOS
Add-Type -AssemblyName Microsoft.VisualBasic
function Pick-Folder($desc, $tb) { $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = $desc; if ($tb.Text -and (Test-Path $tb.Text)) { $d.SelectedPath = $tb.Text }; if ($d.ShowDialog() -eq 'OK') { $tb.Text = $d.SelectedPath; return $true }; $false }
$jobMapa = {
    $root = $Arg; $items = @()
    try { $dirs = [IO.Directory]::GetDirectories($root) } catch { $dirs = @() }
    foreach ($d in $dirs) {
        try { if (([IO.DirectoryInfo]$d).Attributes -band [IO.FileAttributes]::ReparsePoint) { continue } } catch { continue }
        $items += [pscustomobject]@{ Nome = [IO.Path]::GetFileName($d); Caminho = $d; Bytes = [OdinNative.Files]::DirSize($d); Pasta = $true }
    }
    try { foreach ($f in [IO.Directory]::GetFiles($root)) { try { $items += [pscustomobject]@{ Nome = ([IO.Path]::GetFileName($f) + '  (arquivo)'); Caminho = $f; Bytes = (New-Object IO.FileInfo $f).Length; Pasta = $false } } catch {} } } catch {}
    $tot = [double](($items | Measure-Object Bytes -Sum).Sum); if (-not $tot) { $tot = 1 }
    $rows = @($items | Sort-Object Bytes -Descending | ForEach-Object {
        $pc = 100 * $_.Bytes / $tot
        [pscustomobject]@{ Nome = $_.Nome; Caminho = $_.Caminho; Pasta = $_.Pasta; Tamanho = (Fmt $_.Bytes); Pct = ('{0:N1}%' -f $pc); Barra = ('█' * [math]::Round($pc / 3)) }
    })
    Send 'Mapa' @{ Root = $root; Rows = $rows; Total = $tot }
}
function Run-Mapa { $p = $txtMapa.Text.Trim(); if (-not (Test-Path -LiteralPath $p)) { Log 'Pasta não encontrada.'; return }; $tMapa.Text = "Analisando $p ..."; Start-Task "Mapa do disco: $p" $jobMapa $p }
$btnMapa.Add_Click({ Run-Mapa })
$btnMapaPasta.Add_Click({ if (Pick-Folder 'Pasta para analisar' $txtMapa) { Run-Mapa } })
$btnMapaUp.Add_Click({ $p = Split-Path $txtMapa.Text.TrimEnd('\'); if ($p) { if ($p -match '^[A-Za-z]:$') { $p += '\' }; $txtMapa.Text = $p; Run-Mapa } })
$lvMapa.Add_MouseDoubleClick({ $i = $lvMapa.SelectedItem; if ($i -and $i.Pasta) { $txtMapa.Text = $i.Caminho; Run-Mapa } elseif ($i) { Start-Process explorer.exe "/select,`"$($i.Caminho)`"" } })

$txtDup.Text = $env:USERPROFILE
$btnDupPasta.Add_Click({ [void](Pick-Folder 'Pasta para procurar duplicados' $txtDup) })
$btnDup.Add_Click({
    $p = $txtDup.Text.Trim(); if (-not (Test-Path -LiteralPath $p)) { Log 'Pasta não encontrada.'; return }
    $min = [long]$cbDupMin.SelectedItem.Tag
    $tDup.Text = 'Procurando... (pode levar alguns minutos em pastas grandes)'
    Start-Task 'Procurar duplicados' {
        $groups = [OdinNative.Files]::Duplicates($Arg.Path, $Arg.Min)
        $rows = @(); $gi = 0; $waste = 0
        foreach ($g in $groups) {
            $gi++
            foreach ($f in $g) { $fi = New-Object IO.FileInfo $f; $rows += [pscustomobject]@{ Grupo = $gi; Arquivo = $f; Tamanho = (Fmt $fi.Length); Modificado = $fi.LastWriteTime.ToString('dd/MM/yyyy HH:mm'); Data = $fi.LastWriteTime } }
            $waste += (New-Object IO.FileInfo $g[0]).Length * ($g.Count - 1)
        }
        Send 'Dup' @{ Rows = $rows; Groups = $gi; Waste = $waste }
    } @{ Path = $p; Min = $min }
})
$btnDupAuto.Add_Click({
    $lvDup.SelectedItems.Clear()
    foreach ($g in (@($lvDup.ItemsSource) | Group-Object Grupo)) { $g.Group | Sort-Object Data | Select-Object -Skip 1 | ForEach-Object { [void]$lvDup.SelectedItems.Add($_) } }
    Log ("{0} cópia(s) marcada(s). Confira antes de apagar." -f $lvDup.SelectedItems.Count)
})
$btnDupDel.Add_Click({
    $sel = @($lvDup.SelectedItems); if (-not $sel.Count) { Log 'Selecione os arquivos (ou use Marcar cópias).'; return }
    if (-not (Confirm ("Enviar {0} arquivo(s) para a Lixeira?" -f $sel.Count))) { return }
    $ok = 0
    foreach ($i in $sel) { try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($i.Arquivo, 'OnlyErrorDialogs', 'SendToRecycleBin'); $ok++ } catch { Log "  Erro: $($i.Arquivo)" } }
    Log "$ok arquivo(s) enviados para a Lixeira."
    $lvDup.ItemsSource = @(@($lvDup.ItemsSource) | Where-Object { Test-Path -LiteralPath $_.Arquivo })
})

# ================================================================= BACKUP E FORMATAÇÃO
$btnBkPasta.Add_Click({ [void](Pick-Folder 'Escolha o pendrive ou a pasta do backup' $txtBk) })
$btnRsPasta.Add_Click({ [void](Pick-Folder 'Escolha a pasta Odin-Backup-...' $txtRs) })
$btnBackupPC.Add_Click({
    $base = $txtBk.Text.Trim(); if (-not $base -or -not (Test-Path $base)) { Log 'Escolha a pasta/pendrive do backup.'; return }
    $dest = Join-Path $base ("Odin-Backup-{0}-{1:yyyyMMdd-HHmm}" -f $env:COMPUTERNAME, (Get-Date))
    $c = New-Object System.Collections.ArrayList
    [void]$c.Add("New-Item -ItemType Directory -Path '__D__' -Force | Out-Null")
    if ($bkDrivers.IsChecked) { [void]$c.Add("Write-Host '>> Drivers...' -ForegroundColor Cyan; `$n = @(Export-WindowsDriver -Online -Destination '__D__\Drivers').Count; Write-Host `"   `$n drivers salvos`"") }
    if ($bkWifi.IsChecked) { [void]$c.Add("Write-Host '>> Redes Wi-Fi...' -ForegroundColor Cyan; New-Item -ItemType Directory -Path '__D__\WiFi' -Force | Out-Null; Start-Process netsh -ArgumentList 'wlan export profile key=clear folder=`"__D__\WiFi`"' -Wait -NoNewWindow") }
    if ($bkApps.IsChecked) {
        [void]$c.Add("Write-Host '>> Lista de programas...' -ForegroundColor Cyan; winget export -o '__D__\programas-winget.json' --accept-source-agreements | Out-Null")
        [void]$c.Add("Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA SilentlyContinue | Where-Object DisplayName | Sort-Object DisplayName -Unique | Select-Object DisplayName, DisplayVersion, Publisher | Format-Table -AutoSize | Out-File '__D__\programas-instalados.txt' -Width 300")
    }
    if ($bkPessoal.IsChecked) {
        $pastas = [ordered]@{ 'Area de Trabalho' = [Environment]::GetFolderPath('Desktop'); 'Documentos' = [Environment]::GetFolderPath('MyDocuments'); 'Imagens' = [Environment]::GetFolderPath('MyPictures'); 'Videos' = [Environment]::GetFolderPath('MyVideos'); 'Downloads' = (Join-Path $env:USERPROFILE 'Downloads') }
        foreach ($k in $pastas.Keys) { [void]$c.Add("Write-Host '>> $k...' -ForegroundColor Cyan; robocopy '$($pastas[$k])' '__D__\Pessoal\$k' /E /R:1 /W:1 /XJ /NFL /NDL /NP | Select-Object -Last 12") }
    }
    [void]$c.Add("Write-Host ''; Write-Host 'Backup salvo em: __D__' -ForegroundColor Green; Start-Process explorer.exe '__D__'")
    Start-Console 'Odin - Backup para formatar' (($c -join '; ').Replace('__D__', $dest))
})
$btnRestaurarPC.Add_Click({
    $src = $txtRs.Text.Trim(); if (-not $src -or -not (Test-Path $src)) { Log 'Escolha a pasta do backup.'; return }
    if (-not (Confirm "Restaurar Wi-Fi, drivers e programas a partir de:`n$src ?")) { return }
    $cmd = @'
if (Test-Path '__S__\WiFi') { Write-Host '>> Redes Wi-Fi...' -ForegroundColor Cyan; Get-ChildItem '__S__\WiFi' -Filter *.xml | ForEach-Object { Start-Process netsh -ArgumentList ('wlan add profile filename="' + $_.FullName + '" user=all') -Wait -NoNewWindow } }
if (Test-Path '__S__\Drivers') { Write-Host '>> Drivers...' -ForegroundColor Cyan; pnputil /add-driver '__S__\Drivers\*.inf' /subdirs /install }
if (Test-Path '__S__\programas-winget.json') { Write-Host '>> Programas (winget)...' -ForegroundColor Cyan; winget import -i '__S__\programas-winget.json' --accept-package-agreements --accept-source-agreements --ignore-unavailable }
if (Test-Path '__S__\programas-instalados.txt') { Write-Host ''; Write-Host 'Programas fora do winget: veja a lista em programas-instalados.txt' -ForegroundColor Yellow }
if (Test-Path '__S__\Pessoal') { Write-Host 'Seus arquivos pessoais estão em __S__\Pessoal' -ForegroundColor Yellow }
'@
    Start-Console 'Odin - Restaurar após formatar' (($cmd -split "`r?`n" | Where-Object { $_ }) -join '; ').Replace('__S__', $src)
})

# ================================================================= ÍCONE E ATALHO
function New-OdinBitmap([int]$s) {
    $dv = New-Object Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    $c1 = [Windows.Media.ColorConverter]::ConvertFromString('#4F8CFF'); $c2 = [Windows.Media.ColorConverter]::ConvertFromString('#6A3FD9')
    $gb = New-Object Windows.Media.LinearGradientBrush($c1, $c2, 45)
    $dc.DrawRoundedRectangle($gb, $null, [Windows.Rect]::new(0, 0, $s, $s), $s * 0.22, $s * 0.22)
    $tf = New-Object Windows.Media.Typeface((New-Object Windows.Media.FontFamily('Segoe UI Historic, Segoe UI Symbol, Segoe UI')), [Windows.FontStyles]::Normal, [Windows.FontWeights]::Bold, [Windows.FontStretches]::Normal)
    $ft = New-Object Windows.Media.FormattedText([string][char]0x16A8, [Globalization.CultureInfo]::InvariantCulture, [Windows.FlowDirection]::LeftToRight, $tf, ($s * 0.72), [Windows.Media.Brushes]::White)
    $dc.DrawText($ft, [Windows.Point]::new(($s - $ft.Width) / 2, ($s - $ft.Height) / 2))
    $dc.Close()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap($s, $s, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($dv); $bmp
}
$IcoFile = Join-Path $DataDir 'odin.ico'
$OdinPngB64 = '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'
$OdinIcoB64 = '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'
try {
    $bi = New-Object Windows.Media.Imaging.BitmapImage
    $bi.BeginInit(); $bi.StreamSource = New-Object IO.MemoryStream(, [Convert]::FromBase64String($OdinPngB64)); $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()
    $win.Icon = $bi; $imgLogo.Source = $bi
    [IO.File]::WriteAllBytes($IcoFile, [Convert]::FromBase64String($OdinIcoB64))
} catch {
    try { $win.Icon = New-OdinBitmap 64; $imgLogo.Source = New-OdinBitmap 72 } catch {}
}
$btnAtalho.Add_Click({
    try {
        $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Odin.lnk'
        $sh = New-Object -ComObject WScript.Shell; $sc = $sh.CreateShortcut($lnk)
        $sc.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        $sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
        $sc.WorkingDirectory = Split-Path $PSCommandPath; $sc.IconLocation = "$IcoFile,0"; $sc.WindowStyle = 7; $sc.Description = 'Odin - central do PC, celular e TV'
        $sc.Save(); Log "Atalho criado na Área de Trabalho: $lnk"
    } catch { Log "Erro ao criar atalho: $($_.Exception.Message)" }
})

# Arrastar .apk para a janela (funciona mesmo com o Odin como administrador)
$win.Add_SourceInitialized({
    try {
        $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
        [OdinNative.Drop]::Enable($h)
        $script:DropHook = [OdinNative.Drop].GetMethod('Hook').CreateDelegate([System.Windows.Interop.HwndSourceHook])
        [System.Windows.Interop.HwndSource]::FromHwnd($h).AddHook($script:DropHook)
    } catch {}
})
function Check-Drop {
    if ($NativeErr) { return }
    $f = @([OdinNative.Drop]::Take()); if (-not $f.Count) { return }
    $apks = @($f | Where-Object { $_ -like '*.apk' })
    $outros = @($f | Where-Object { $_ -notlike '*.apk' -and (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($Nav.SelectedItem.Tag -eq 'pAndroid' -and $outros.Count) { Mf-Push $outros }
    if (-not $apks.Count) { if ($Nav.SelectedItem.Tag -ne 'pAndroid') { Log 'Arraste arquivos .apk com a aba Odin Mobile ou Odin TV aberta (na Odin Mobile, outros arquivos vão para o celular).' }; return }
    switch ($Nav.SelectedItem.Tag) { 'pTv' { Install-Apk 'Tv' $apks } default { Install-Apk 'And' $apks } }
}

# Sparklines do Painel
$script:Spark = @{ Cpu = New-Object System.Collections.ArrayList; Ram = New-Object System.Collections.ArrayList; Gpu = New-Object System.Collections.ArrayList; Temp = New-Object System.Collections.ArrayList }
function Push-Spark($k, $v) { $l = $script:Spark[$k]; [void]$l.Add([double]$v); while ($l.Count -gt 120) { $l.RemoveAt(0) } }
function Draw-Spark($cv, $vals, [double]$max, [string]$color) {
    $w = $cv.ActualWidth; $h = $cv.ActualHeight; if ($w -le 0 -or $h -le 0 -or $vals.Count -lt 2) { return }
    $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $color; $pl.StrokeThickness = 1.5
    $pts = New-Object Windows.Media.PointCollection; $n = $vals.Count; $step = $w / 59
    for ($i = 0; $i -lt $n; $i++) { $v = [math]::Min($max, [double]$vals[$i]); $pts.Add([Windows.Point]::new($w - ($n - 1 - $i) * $step, $h - 2 - ($v / $max) * ($h - 4))) }
    $pl.Points = $pts; $cv.Children.Clear(); [void]$cv.Children.Add($pl)
}
function Update-Extras {
    $s = $Sync.Stats; if (-not $s) { return }
    $rp = 100 * $s.RamUsed / $s.RamTotal
    Push-Spark 'Cpu' $s.Cpu; Push-Spark 'Ram' $rp; Push-Spark 'Gpu' ([int]$s.Gpu)
    $tv = if ($s.GpuTemp) { $s.GpuTemp } elseif ($s.CpuTemp) { $s.CpuTemp } else { 0 }; Push-Spark 'Temp' $tv
    if ($pPainel.Visibility -eq 'Visible') { Draw-Live }
    if ($null -ne $s.Ping) { $tNetInfo.Text = "↑ $(Fmt $s.NetUp)/s   ·   ping $($s.Ping) ms" }
    Update-Overlay $s
    Check-Alerts $s
    if ($script:Rec) {
        [void]$script:Rec.Add([pscustomobject]@{ Seg = [int]((Get-Date) - $script:RecStart).TotalSeconds; Cpu = $s.Cpu; Gpu = $s.Gpu; GpuTemp = $s.GpuTemp; CpuTemp = $s.CpuTemp; Ram = [int]$rp; Ping = $s.Ping })
        $el = (Get-Date) - $script:RecStart
        $tRecStatus.Text = "● Gravando... {0}min {1:00}s" -f [int][math]::Floor($el.TotalMinutes), $el.Seconds
    }
}

# ================================================================= LAYOUT WINDOWS 11
$NavDef = @(
    @('INÍCIO', @(@('pPainel', 'E80F', 'Painel'), @('pPartida', 'E7FC', 'Modo Partida'), @('pDesempenho', 'E9D9', 'Desempenho'))),
    @('MEU PC', @(@('pMeuPC', 'E770', 'Meu PC'), @('pLimpeza', 'E74D', 'Limpeza'), @('pOtimizar', 'E945', 'Otimizar (Gamer)'), @('pInicializacao', 'E7E8', 'Inicialização'), @('pArquivos', 'E8B7', 'Arquivos'))),
    @('PROGRAMAS', @(@('pProgramas', 'E719', 'Programas'), @('pDesinstalar', 'E71D', 'Desinstalador'), @('pBackup', 'E74E', 'Backup e formatação'))),
    @('MANUTENÇÃO', @(@('pReparo', 'E90F', 'Reparo e segurança'), @('pRede', 'E701', 'Rede e drivers'), @('pPerifericos', 'E765', 'Periféricos'))),
    @('DISPOSITIVOS', @(@('pAndroid', 'E8EA', 'Odin Mobile'), @('pTv', 'E7F4', 'Odin TV'))),
    @('ODIN', @(, @('pConfig', 'E713', 'Configurações')))
)
$NavColors = @{ pPainel = '#3B82F6'; pPartida = '#A855F7'; pDesempenho = '#F97316'; pMeuPC = '#06B6D4'; pLimpeza = '#10B981'; pOtimizar = '#F59E0B'
    pInicializacao = '#EF4444'; pArquivos = '#EAB308'; pProgramas = '#6366F1'; pDesinstalar = '#EC4899'; pBackup = '#8B5CF6'; pReparo = '#F43F5E'
    pRede = '#0EA5E9'; pPerifericos = '#14B8A6'; pAndroid = '#22C55E'; pTv = '#7C3AED'; pConfig = '#64748B' }
$script:NavTexts = New-Object System.Collections.ArrayList
$script:NavHeaders = New-Object System.Collections.ArrayList
$script:NavFirst = $null
foreach ($g in $NavDef) {
    $h = New-Object Windows.Controls.ListBoxItem; $h.Style = $win.FindResource('NavHeader')
    $ht = New-Object Windows.Controls.TextBlock; $ht.Text = $g[0]; $ht.Tag = $g[0]; $ht.FontSize = 11; $ht.FontWeight = 'SemiBold'; $ht.Foreground = Brush '#9D9D9D'
    $h.Content = $ht; [void]$Nav.Items.Add($h); [void]$script:NavHeaders.Add($ht)
    foreach ($it in $g[1]) {
        $li = New-Object Windows.Controls.ListBoxItem; $li.Style = $win.FindResource('NavItem'); $li.Tag = $it[0]; $li.ToolTip = $it[2]
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        $ic = New-Object Windows.Controls.Border; $ic.Width = 28; $ic.Height = 28; $ic.CornerRadius = 8; $ic.VerticalAlignment = 'Center'
        $c0 = [Windows.Media.ColorConverter]::ConvertFromString($NavColors[$it[0]]); $c1 = [Windows.Media.Color]::FromRgb([byte]($c0.R * 0.62), [byte]($c0.G * 0.62), [byte]($c0.B * 0.62))
        $ic.Background = New-Object Windows.Media.LinearGradientBrush($c0, $c1, 60)
        $ic.Effect = New-Object Windows.Media.Effects.DropShadowEffect -Property @{ BlurRadius = 8; ShadowDepth = 1; Opacity = 0.35; Color = $c1 }
        $gl = New-Object Windows.Controls.TextBlock; $gl.Text = [string][char][Convert]::ToInt32($it[1], 16); $gl.FontFamily = $win.FindResource('Icons'); $gl.FontSize = 14
        $gl.Foreground = [Windows.Media.Brushes]::White; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $ic.Child = $gl
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $it[2]; $tx.Margin = '14,0,0,0'; $tx.VerticalAlignment = 'Center'
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx); $li.Content = $sp
        [void]$Nav.Items.Add($li); [void]$script:NavTexts.Add($tx)
        if (-not $script:NavFirst) { $script:NavFirst = $li }
    }
}
function Set-NavCollapsed([bool]$c) {
    $colNav.Width = if ($c) { [Windows.GridLength]::new(64) } else { [Windows.GridLength]::new(264) }
    $vis = if ($c) { 'Collapsed' } else { 'Visible' }
    foreach ($t in $script:NavTexts) { $t.Visibility = $vis }
    foreach ($t in $script:NavHeaders) { $t.Text = if ($c) { '' } else { $t.Tag } }
    $spBrand.Visibility = $vis; $spFooter.Visibility = $vis
}
$btnMenu.Add_Click({ $c = $colNav.Width.Value -gt 100; Set-NavCollapsed $c; $script:Cfg.NavCollapsed = $c; Save-Cfg })
if ($script:Cfg.NavCollapsed) { Set-NavCollapsed $true }

# Barra de atividade
$btnLog.Add_Click({
    if ($txtLog.Visibility -eq 'Visible') { $txtLog.Visibility = 'Collapsed'; $btnLog.Content = 'Atividade  ▴' }
    else { $txtLog.Visibility = 'Visible'; $btnLog.Content = 'Atividade  ▾'; $txtLog.ScrollToEnd() }
})

# Medidores circulares do Painel
function Arc-Geo([double]$frac) {
    $cx = 70; $cy = 70; $r = 60
    $f = [math]::Max(0.002, [math]::Min(0.999, $frac)); $sweep = 270 * $f
    $a1 = 135 * [math]::PI / 180; $a2 = (135 + $sweep) * [math]::PI / 180
    $fig = New-Object Windows.Media.PathFigure
    $fig.StartPoint = [Windows.Point]::new($cx + $r * [math]::Cos($a1), $cy + $r * [math]::Sin($a1))
    $seg = New-Object Windows.Media.ArcSegment([Windows.Point]::new($cx + $r * [math]::Cos($a2), $cy + $r * [math]::Sin($a2)), [Windows.Size]::new($r, $r), 0, ($sweep -gt 180), [Windows.Media.SweepDirection]::Clockwise, $true)
    $fig.Segments.Add($seg)
    $geo = New-Object Windows.Media.PathGeometry; $geo.Figures.Add($fig); $geo
}
$script:G = @{}
function New-Gauge([string]$key, [string]$title) {
    $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card')
    $sp = New-Object Windows.Controls.StackPanel
    $hd = New-Object Windows.Controls.TextBlock; $hd.Text = $title; $hd.Style = $win.FindResource('Sub')
    $gr = New-Object Windows.Controls.Grid; $gr.Width = 140; $gr.Height = 132; $gr.Margin = '0,8,0,0'; $gr.HorizontalAlignment = 'Center'
    $tr = New-Object Windows.Shapes.Path; $tr.Stroke = Brush '#1FFFFFFF'; $tr.StrokeThickness = 10; $tr.StrokeStartLineCap = 'Round'; $tr.StrokeEndLineCap = 'Round'; $tr.Data = Arc-Geo 1
    $ar = New-Object Windows.Shapes.Path; $ar.Stroke = Brush '#4F8CFF'; $ar.StrokeThickness = 10; $ar.StrokeStartLineCap = 'Round'; $ar.StrokeEndLineCap = 'Round'; $ar.Data = Arc-Geo 0
    $ct = New-Object Windows.Controls.StackPanel; $ct.VerticalAlignment = 'Center'; $ct.HorizontalAlignment = 'Center'; $ct.Margin = '0,0,0,6'
    $vl = New-Object Windows.Controls.TextBlock; $vl.Text = '--'; $vl.FontSize = 30; $vl.FontWeight = 'SemiBold'; $vl.HorizontalAlignment = 'Center'; $vl.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Display, Segoe UI')
    $un = New-Object Windows.Controls.TextBlock; $un.FontSize = 12; $un.Foreground = Brush '#C5C5C5'; $un.HorizontalAlignment = 'Center'
    [void]$ct.Children.Add($vl); [void]$ct.Children.Add($un)
    [void]$gr.Children.Add($tr); [void]$gr.Children.Add($ar); [void]$gr.Children.Add($ct)
    $inf = New-Object Windows.Controls.TextBlock; $inf.Style = $win.FindResource('Sub'); $inf.FontSize = 12; $inf.TextAlignment = 'Center'; $inf.HorizontalAlignment = 'Center'; $inf.MinHeight = 36
    [void]$sp.Children.Add($hd); [void]$sp.Children.Add($gr); [void]$sp.Children.Add($inf)
    $card.Child = $sp; [void]$ugGauges.Children.Add($card)
    $script:G[$key] = @{ Arc = $ar; Val = $vl; Unit = $un; Info = $inf }
}
New-Gauge 'Cpu' 'Processador'; New-Gauge 'Gpu' 'Placa de vídeo'; New-Gauge 'Ram' 'Memória RAM'; New-Gauge 'Temp' 'Temperatura'
function Set-Gauge($k, [double]$frac, [string]$val, [string]$unit, [string]$info, [string]$level) {
    $g = $script:G[$k]
    $g.Arc.Data = Arc-Geo $frac; $g.Val.Text = $val; $g.Unit.Text = $unit; $g.Info.Text = $info
    $g.Arc.Stroke = switch ($level) { 'crit' { Brush '#FF99A4' } 'warn' { Brush '#FCE100' } default { Brush '#4F8CFF' } }
}
function Draw-Live {
    $cv = $cvLive; $w = $cv.ActualWidth; $h = $cv.ActualHeight; if ($w -le 0 -or $h -le 0) { return }
    $cv.Children.Clear()
    foreach ($gl in 25, 50, 75) { $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $h - $h * $gl / 100; $ln.Y2 = $ln.Y1; $ln.Stroke = Brush '#12FFFFFF'; [void]$cv.Children.Add($ln) }
    foreach ($se in @(@('Cpu', '#4F8CFF'), @('Gpu', '#6CCB5F'), @('Temp', '#FF99A4'))) {
        $vals = $script:Spark[$se[0]]; $n = $vals.Count; if ($n -lt 2) { continue }
        $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 2; $pl.StrokeLineJoin = 'Round'
        $pts = New-Object Windows.Media.PointCollection
        for ($i = 0; $i -lt $n; $i++) { $v = [math]::Min(100, [double]$vals[$i]); $pts.Add([Windows.Point]::new($w - ($n - 1 - $i) * $w / 119, $h - 2 - $v / 100 * ($h - 6))) }
        $pl.Points = $pts; [void]$cv.Children.Add($pl)
    }
}

# Mica (Windows 11 22H2+) e barra de título escura
$BuildNo = 0; try { $BuildNo = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuild } catch {}
$chkMica.IsChecked = ($script:Cfg.Mica -ne $false)
if ($BuildNo -lt 22621) { $chkMica.IsChecked = $false; $chkMica.IsEnabled = $false; $chkMica.Content = 'Efeito Mica (Windows 11 22H2+)' }
$chkMica.Add_Click({ $script:Cfg.Mica = [bool]$chkMica.IsChecked; Save-Cfg; Log 'Feche e abra o Odin de novo para aplicar o efeito transparente.' })
$win.Add_SourceInitialized({
    try {
        $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
        [OdinNative.Win]::DarkTitle($h)
        if ($BuildNo -ge 22621 -and $script:Cfg.Mica -ne $false) {
            $win.Background = [Windows.Media.Brushes]::Transparent
            [System.Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
            if ([OdinNative.Win]::Mica($h) -ne 0) { $win.Background = Brush '#202020' }
        }
    } catch { $win.Background = Brush '#202020' }
})
$tPcName.Text = "Monitoramento em tempo real  ·  $env:COMPUTERNAME"

# ================================================================= KITS E PROGRAMAS INSTALADOS
$Kits = @{
    Gamer  = @('Valve.Steam', 'Blizzard.BattleNet', 'EpicGames.EpicGamesLauncher', 'Discord.Discord', 'REALiX.HWiNFO', 'Guru3D.Afterburner', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.DirectX', 'Microsoft.DotNet.DesktopRuntime.8', '7zip.7zip')
    Pos    = @('Google.Chrome', '7zip.7zip', 'VideoLAN.VLC', 'Adobe.Acrobat.Reader.64-bit', 'AnyDesk.AnyDesk', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.DotNet.DesktopRuntime.8', 'Microsoft.PowerToys', 'voidtools.Everything')
    Stream = @('OBSProject.OBSStudio', 'Discord.Discord', 'Spotify.Spotify', 'ShareX.ShareX', 'Guru3D.Afterburner')
}
$script:Instalados = @{}
function Select-Kit($k) {
    $n = 0
    foreach ($cb in $script:AppBoxes) { if ($Kits[$k] -contains $cb.Tag -and -not $script:Instalados[$cb.Tag]) { $cb.IsChecked = $true; $n++ } }
    Log ("Kit selecionado: {0} programa(s) marcados{1}. Clique em Instalar selecionados." -f $n, $(if ($script:Instalados.Count) { ' (os já instalados ficaram de fora)' } else { '' }))
}
$btnKitGamer.Add_Click({ Select-Kit 'Gamer' })
$btnKitPos.Add_Click({ Select-Kit 'Pos' })
$btnKitStream.Add_Click({ Select-Kit 'Stream' })
$btnKitLimpar.Add_Click({ foreach ($cb in $script:AppBoxes) { $cb.IsChecked = $false } })
function Check-Instalados {
    if (-not (Get-Command winget -EA SilentlyContinue)) { $tInstStatus.Text = 'winget não encontrado'; return }
    $tInstStatus.Text = 'verificando o que já está instalado...'
    Start-Task 'Verificar programas instalados' {
        $f = Join-Path $env:TEMP ("odin-winget-{0}.json" -f [guid]::NewGuid().ToString('N'))
        & winget export -o $f --accept-source-agreements 2>&1 | Out-Null
        $ids = @()
        if (Test-Path $f) { try { $j = Get-Content $f -Raw | ConvertFrom-Json; $ids = @($j.Sources | ForEach-Object { $_.Packages } | ForEach-Object { $_.PackageIdentifier }) } catch {}; Remove-Item $f -Force -EA SilentlyContinue }
        Send 'Instalados' $ids
    }
}
$btnChecarInst.Add_Click({ Check-Instalados })

# Ícones dos programas instalados (Desinstalador)
Add-Type -AssemblyName System.Drawing
$script:IconCache = @{}
function Get-ProgIcon([string]$di) {
    if (-not $di) { return $null }
    $p = [Environment]::ExpandEnvironmentVariables(($di.Trim() -replace ',\s*-?\d+\s*$', '').Trim('"', ' '))
    if ($script:IconCache.ContainsKey($p)) { return $script:IconCache[$p] }
    $img = $null
    try {
        if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) {
            $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($p)
            if ($ic) { $img = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions()); $img.Freeze(); $ic.Dispose() }
        }
    } catch {}
    $script:IconCache[$p] = $img; $img
}

# ================================================================= TESTE DE VELOCIDADE
$SpeedFile = Join-Path $DataDir 'velocidade.json'
$Colos = @{ GRU = 'São Paulo'; GIG = 'Rio de Janeiro'; FOR = 'Fortaleza'; BEL = 'Belém'; MAO = 'Manaus'; BSB = 'Brasília'; SSA = 'Salvador'; REC = 'Recife'
    POA = 'Porto Alegre'; CWB = 'Curitiba'; CNF = 'Belo Horizonte'; VCP = 'Campinas'; FLN = 'Florianópolis'; GYN = 'Goiânia'; CGB = 'Cuiabá'; SJP = 'São José do Rio Preto'
    JOI = 'Joinville'; ITJ = 'Itajaí'; QWJ = 'Americana'; RAO = 'Ribeirão Preto'; SOD = 'Sorocaba'; UDI = 'Uberlândia'; BNU = 'Blumenau'; NVT = 'Navegantes'; CAW = 'Campos'
    XAP = 'Chapecó'; MIA = 'Miami (EUA)'; ATL = 'Atlanta (EUA)'; IAD = 'Virgínia (EUA)'; EWR = 'Nova Jersey (EUA)'; LIS = 'Lisboa'; MAD = 'Madri' }
# Escala não linear, como num velocímetro de internet
$script:SpTicks = @(0, 5, 10, 50, 100, 250, 500, 750, 1000)
$SpC = @{ X = 180; Y = 178; R = 140 }
function SpAngle([double]$v) {
    $t = $script:SpTicks; $n = $t.Count - 1
    if ($v -le 0) { return 150 }; if ($v -ge $t[$n]) { return 390 }
    for ($i = 0; $i -lt $n; $i++) { if ($v -lt $t[$i + 1]) { $pos = ($i + ($v - $t[$i]) / ($t[$i + 1] - $t[$i])) / $n; return 150 + 240 * $pos } }
    390
}
function Arc-Path([double]$a0, [double]$a1, [double]$r) {
    $rad = [math]::PI / 180; $sw = [math]::Max(0.01, $a1 - $a0)
    $fig = New-Object Windows.Media.PathFigure
    $fig.StartPoint = [Windows.Point]::new($SpC.X + $r * [math]::Cos($a0 * $rad), $SpC.Y + $r * [math]::Sin($a0 * $rad))
    $fig.Segments.Add((New-Object Windows.Media.ArcSegment([Windows.Point]::new($SpC.X + $r * [math]::Cos(($a0 + $sw) * $rad), $SpC.Y + $r * [math]::Sin(($a0 + $sw) * $rad)), [Windows.Size]::new($r, $r), 0, ($sw -gt 180), [Windows.Media.SweepDirection]::Clockwise, $true)))
    $g = New-Object Windows.Media.PathGeometry; $g.Figures.Add($fig); $g
}
function Build-SpeedGauge {
    $cvSpeed.Children.Clear()
    $tr = New-Object Windows.Shapes.Path; $tr.Data = Arc-Path 150 390 $SpC.R; $tr.Stroke = Brush '#26FFFFFF'; $tr.StrokeThickness = 24
    [void]$cvSpeed.Children.Add($tr)
    $script:SpArc = New-Object Windows.Shapes.Path; $script:SpArc.StrokeThickness = 24
    $gb = New-Object Windows.Media.LinearGradientBrush; $gb.StartPoint = '0,0.5'; $gb.EndPoint = '1,0.5'
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#0EA5FF'), 0)))
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($AccentHex), 0.5)))
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#6CCB5F'), 1)))
    $script:SpBrushDown = $gb
    $ub = New-Object Windows.Media.LinearGradientBrush; $ub.StartPoint = '0,1'; $ub.EndPoint = '1,0'
    foreach ($st in @(@('#7B4DFF', 0), @('#C86BFA', 0.55), @('#FF6FD8', 1))) { $ub.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($st[0]), $st[1]))) }
    $script:SpBrushUp = $ub
    $script:SpArc.Stroke = $gb
    [void]$cvSpeed.Children.Add($script:SpArc)
    $script:SpLabels = @()
    for ($i = 0; $i -lt $script:SpTicks.Count; $i++) {
        $a = (150 + 240 * $i / ($script:SpTicks.Count - 1)) * [math]::PI / 180
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = "$($script:SpTicks[$i])"; $tb.FontSize = 13; $tb.FontWeight = 'SemiBold'; $tb.Foreground = Brush '#C5C5C5'
        $tb.Measure([Windows.Size]::new(200, 200))
        [Windows.Controls.Canvas]::SetLeft($tb, $SpC.X + 102 * [math]::Cos($a) - $tb.DesiredSize.Width / 2)
        [Windows.Controls.Canvas]::SetTop($tb, $SpC.Y + 102 * [math]::Sin($a) - $tb.DesiredSize.Height / 2)
        [void]$cvSpeed.Children.Add($tb); $script:SpLabels += $tb
    }
    $nd = New-Object Windows.Shapes.Polygon
    $nd.Points = New-Object Windows.Media.PointCollection
    foreach ($p in @(@(-5, 0), @(5, 0), @(1, -112), @(-1, -112))) { $nd.Points.Add([Windows.Point]::new($SpC.X + $p[0], $SpC.Y + $p[1])) }
    $ng = New-Object Windows.Media.LinearGradientBrush; $ng.StartPoint = '0.5,1'; $ng.EndPoint = '0.5,0'
    $ng.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::Transparent, 0)))
    $ng.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::White, 1)))
    $nd.Fill = $ng
    $script:SpRot = New-Object Windows.Media.RotateTransform(-120, $SpC.X, $SpC.Y); $nd.RenderTransform = $script:SpRot
    [void]$cvSpeed.Children.Add($nd)
    $hub = New-Object Windows.Shapes.Ellipse; $hub.Width = 14; $hub.Height = 14; $hub.Fill = Brush '#FFFFFF'
    [Windows.Controls.Canvas]::SetLeft($hub, $SpC.X - 7); [Windows.Controls.Canvas]::SetTop($hub, $SpC.Y - 7); [void]$cvSpeed.Children.Add($hub)
    $script:SpAng = 150
}
function Set-SpeedNeedle([double]$v) {
    if ($v -gt $script:SpTicks[-1] -and $script:SpTicks[-1] -eq 1000) {
        $script:SpTicks = @(0, 10, 50, 100, 250, 500, 1000, 2500, 5000); for ($i = 0; $i -lt $script:SpLabels.Count; $i++) { $script:SpLabels[$i].Text = "$($script:SpTicks[$i])" }
    }
    $target = SpAngle $v
    $script:SpAng += ($target - $script:SpAng) * 0.35
    $script:SpRot.Angle = $script:SpAng - 270
    $script:SpArc.Data = Arc-Path 150 $script:SpAng $SpC.R
}

# Qualidade por atividade
$script:QualUi = @{}
foreach ($q in @(@('nav', 'E774', 'Navegação'), @('game', 'E7FC', 'Jogos online'), @('stream', 'E714', 'Streaming 4K'), @('video', 'E8AA', 'Videochamada'))) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.ToolTip = $q[2]
    $ic = New-Object Windows.Controls.TextBlock; $ic.Text = [string][char][Convert]::ToInt32($q[1], 16); $ic.FontFamily = $win.FindResource('Icons'); $ic.FontSize = 26; $ic.HorizontalAlignment = 'Center'
    $lb = New-Object Windows.Controls.TextBlock; $lb.Text = $q[2]; $lb.FontSize = 11; $lb.Foreground = Brush '#C5C5C5'; $lb.HorizontalAlignment = 'Center'; $lb.Margin = '0,4,0,2'
    $dt = New-Object Windows.Controls.TextBlock; $dt.Text = '○○○○○'; $dt.FontSize = 11; $dt.HorizontalAlignment = 'Center'; $dt.Foreground = Brush '#9D9D9D'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($lb); [void]$sp.Children.Add($dt); [void]$ugQual.Children.Add($sp)
    $script:QualUi[$q[0]] = $dt
}
function Set-Qual($k, [int]$n) {
    $n = [math]::Max(1, [math]::Min(5, $n))
    $script:QualUi[$k].Text = ('●' * $n) + ('○' * (5 - $n))
    $script:QualUi[$k].Foreground = if ($n -ge 4) { Brush '#6CCB5F' } elseif ($n -eq 3) { Brush '#FCE100' } else { Brush '#FF99A4' }
}
function Rate($v, $lims) { $s = 1; foreach ($l in $lims) { if ($v -ge $l) { $s++ } }; $s }

function Find-SpeedCli {
    $c = @("$env:LOCALAPPDATA\Microsoft\WinGet\Links\speedtest.exe"); $g = Get-Command speedtest -EA SilentlyContinue; if ($g) { $c += $g.Source }
    foreach ($p in $c) { if ($p -and (Test-Path $p)) { return $p } }; $null
}
$cbSpeedSrv.Add_SelectionChanged({ $btnSpeedCli.Visibility = if ($cbSpeedSrv.SelectedIndex -eq 1 -and -not (Find-SpeedCli)) { 'Visible' } else { 'Collapsed' } })
$btnSpeedCli.Add_Click({ if (Test-Winget) { Start-Console 'Instalando Speedtest CLI' 'winget install --id Ookla.Speedtest.CLI -e --accept-package-agreements --accept-source-agreements -h'; Log 'Depois de instalar, feche e abra o Odin e escolha o servidor Ookla.' } })

$script:SpTimer = New-Object Windows.Threading.DispatcherTimer; $script:SpTimer.Interval = [TimeSpan]::FromMilliseconds(50)
$script:SpTimer.Add_Tick({
    $S = [OdinNative.Speed]
    $ph = $S::Phase
    switch ($ph) {
        1 { $tSpeedUnit.Text = 'medindo o ping...'; $tSpeedVal.Text = '' }
        2 { if ($script:SpArc.Stroke -ne $script:SpBrushDown) { $script:SpArc.Stroke = $script:SpBrushDown; $tSpeedUnit.Foreground = Brush '#C5C5C5' }; $tSpeedUnit.Text = '↓ Download  ·  Mbps'; $v = $S::CurMbps; Set-SpeedNeedle $v; $tSpeedVal.Text = '{0:N2}' -f $v; $tSpDown.Text = '{0:N2}' -f $v }
        3 { if ($script:SpArc.Stroke -ne $script:SpBrushUp) { $script:SpArc.Stroke = $script:SpBrushUp; $tSpeedUnit.Foreground = Brush '#D58CFF' }; $tSpeedUnit.Text = '↑ Upload  ·  Mbps'; $v = $S::CurMbps; Set-SpeedNeedle $v; $tSpeedVal.Text = '{0:N2}' -f $v; $tSpUp.Text = '{0:N2}' -f $v; if ($S::DownMbps) { $tSpDown.Text = '{0:N2}' -f $S::DownMbps } }
        default { Set-SpeedNeedle 0 }
    }
    if ($S::PingIdle) { $rPingIdle.Text = " {0:N0}     " -f $S::PingIdle }
    if ($S::PingDown) { $rPingDl.Text = " {0:N0}     " -f $S::PingDown }
    if ($S::PingUp) { $rPingUl.Text = " {0:N0}" -f $S::PingUp }
    if ($ph -eq 4 -or $ph -eq 5) { Finish-Speed $ph }
})
function Start-Speed {
    if ($script:SpTimer.IsEnabled) { return }
    $S = [OdinNative.Speed]; $S::Phase = 0; $S::CurMbps = 0; $S::DownMbps = 0; $S::UpMbps = 0; $S::PingIdle = 0; $S::PingDown = 0; $S::PingUp = 0; $S::Jitter = 0; $S::Error = ''
    $script:SpTicks = @(0, 5, 10, 50, 100, 250, 500, 750, 1000)
    Build-SpeedGauge
    $btnSpeed.Visibility = 'Collapsed'; $cvSpeed.Visibility = 'Visible'; $spSpeedVal.Visibility = 'Visible'
    $tSpDown.Text = '—'; $tSpUp.Text = '—'; $rPingIdle.Text = ' —     '; $rPingDl.Text = ' —     '; $rPingUl.Text = ' —'; $tSpNote.Text = ''
    foreach ($k in @($script:QualUi.Keys)) { $script:QualUi[$k].Text = '○○○○○'; $script:QualUi[$k].Foreground = Brush '#9D9D9D' }
    $cli = Find-SpeedCli
    if ($cbSpeedSrv.SelectedIndex -eq 1 -and $cli) {
        $tSpConn.Text = 'Múltiplas (Ookla)'
        Start-Task 'Teste de velocidade (Ookla)' {
            $S = [OdinNative.Speed]; $S::Phase = 1
            $psi = New-Object Diagnostics.ProcessStartInfo($Arg, '--accept-license --accept-gdpr -f jsonl -p yes')
            $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
            $p = [Diagnostics.Process]::Start($psi)
            while (-not $p.StandardOutput.EndOfStream) {
                $ln = $p.StandardOutput.ReadLine(); if (-not $ln) { continue }
                try { $j = $ln | ConvertFrom-Json } catch { continue }
                switch ($j.type) {
                    'ping' { $S::Phase = 1; if ($j.ping.latency) { $S::PingIdle = [double]$j.ping.latency } }
                    'download' { $S::Phase = 2; if ($j.download.bandwidth) { $S::CurMbps = [double]$j.download.bandwidth * 8 / 1e6 }; if ($j.download.latency.iqm) { $S::PingDown = [double]$j.download.latency.iqm } }
                    'upload' { if ($S::Phase -ne 3) { $S::DownMbps = $S::CurMbps }; $S::Phase = 3; if ($j.upload.bandwidth) { $S::CurMbps = [double]$j.upload.bandwidth * 8 / 1e6 }; if ($j.upload.latency.iqm) { $S::PingUp = [double]$j.upload.latency.iqm } }
                    'result' {
                        $S::PingIdle = [double]$j.ping.latency; $S::Jitter = [double]$j.ping.jitter
                        $S::DownMbps = [double]$j.download.bandwidth * 8 / 1e6; $S::UpMbps = [double]$j.upload.bandwidth * 8 / 1e6
                        if ($j.download.latency.iqm) { $S::PingDown = [double]$j.download.latency.iqm }; if ($j.upload.latency.iqm) { $S::PingUp = [double]$j.upload.latency.iqm }
                        Send 'SpeedInfo' @{ Isp = $j.isp; Ip = $j.interface.externalIp; Server = $j.server.name; City = $j.server.location }
                    }
                    'log' { if ($j.level -eq 'error') { $S::Error = "$($j.message)" } }
                }
            }
            $p.WaitForExit()
            if ($S::DownMbps -gt 0) { $S::Phase = 4 } else { if (-not $S::Error) { $S::Error = ($p.StandardError.ReadToEnd()).Trim() }; $S::Phase = 5 }
        } $cli
    } else {
        $tSpConn.Text = 'Múltiplas (8 download / 6 upload)'
        Start-Task 'Dados do provedor' {
            try {
                $m = [OdinNative.Speed]::Meta() | ConvertFrom-Json
                Send 'SpeedInfo' @{ Isp = $m.asOrganization; Ip = $m.clientIp; Server = 'Cloudflare'; Colo = $m.colo; ClientCity = $m.city }
            } catch {
                $t = (Invoke-WebRequest 'https://speed.cloudflare.com/cdn-cgi/trace' -UseBasicParsing).Content
                $ip = if ($t -match '(?m)^ip=(.+)$') { $matches[1].Trim() } else { '' }; $co = if ($t -match '(?m)^colo=(.+)$') { $matches[1].Trim() } else { '' }
                Send 'SpeedInfo' @{ Isp = ''; Ip = $ip; Server = 'Cloudflare'; Colo = $co }
            }
        }
        [OdinNative.Speed]::Start(10)
    }
    $script:SpTimer.Start()
    Log 'Teste de velocidade iniciado.'
}
function Finish-Speed($ph) {
    $script:SpTimer.Stop()
    $S = [OdinNative.Speed]
    $cvSpeed.Visibility = 'Collapsed'; $spSpeedVal.Visibility = 'Collapsed'; $btnSpeed.Visibility = 'Visible'; $btnSpeed.Content = 'DE NOVO'
    if ($ph -eq 5) { Log "Teste de velocidade falhou: $($S::Error)"; $tSpNote.Text = "Não foi possível testar: $($S::Error)"; return }
    $d = $S::DownMbps; $u = $S::UpMbps; $pi = $S::PingIdle; $pd = $S::PingDown; $pu = $S::PingUp; $jt = $S::Jitter
    $tSpDown.Text = '{0:N2}' -f $d; $tSpUp.Text = '{0:N2}' -f $u
    $rPingIdle.Text = " {0:N0}     " -f $pi; $rPingDl.Text = $(if ($pd) { " {0:N0}     " -f $pd } else { ' —     ' }); $rPingUl.Text = $(if ($pu) { " {0:N0}" -f $pu } else { ' —' })
    $tSpJitter.Text = "Ping parado · durante o download · durante o upload   ·   jitter {0:N1} ms" -f $jt
    Set-Qual 'nav' ((Rate $d @(5, 10, 25, 50)) - $(if ($pi -gt 100) { 1 } else { 0 }))
    $g = 6 - (Rate $pi @(20, 35, 60, 100)); if ($jt -gt 10) { $g-- }; if ($pd -and ($pd - $pi) -gt 100) { $g-- }; if ($d -lt 10) { $g-- }; Set-Qual 'game' $g
    Set-Qual 'stream' (Rate $d @(8, 15, 25, 50))
    Set-Qual 'video' ((Rate $u @(1.5, 3, 5, 10)) - $(if ($jt -gt 30) { 1 } else { 0 }))
    $notes = @()
    if ($pd -and ($pd - $pi) -gt 60) { $notes += "O ping sobe {0:N0} ms quando a internet está em uso (bufferbloat). Se o roteador tiver QoS/SQM, ative para jogar com ping estável." -f ($pd - $pi) }
    if ($cbSpeedSrv.SelectedIndex -eq 0) { $notes += 'Servidor Cloudflare: o resultado pode ficar abaixo do contratado se o servidor for de outra cidade. Para medir até o seu provedor, use o servidor Ookla.' }
    $tSpNote.Text = $notes -join "`n"
    try {
        $h = @(); if (Test-Path $SpeedFile) { $h = @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
        $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Ts = (Get-Date).ToString('o'); Down = [math]::Round($d, 1); Up = [math]::Round($u, 1); Ping = [math]::Round($pi); Srv = $(if ($tSpServer.Text -eq 'Servidor') { $(if ($cbSpeedSrv.SelectedIndex -eq 1) { 'Ookla' } else { 'Cloudflare' }) } else { ($tSpServer.Text + ' ' + $tSpCity.Text).Trim() }) }
        ConvertTo-Json -InputObject @($h | Select-Object -Last 2000) | Set-Content $SpeedFile -Encoding UTF8
        Draw-Monitor
        Show-SpeedHist
    } catch {}
    Log ("Velocidade: ↓ {0:N1} Mbps  ↑ {1:N1} Mbps  ping {2:N0} ms" -f $d, $u, $pi)
}
function Show-SpeedHist {
    if (-not (Test-Path $SpeedFile)) { return }
    try {
        $h = @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) | Select-Object -Last 4
        $tSpHist.Text = "Últimos testes:`n" + (($h | ForEach-Object { '{0}   ↓ {1,7:N1}   ↑ {2,7:N1}   ping {3,3}   {4}' -f $_.Data, [double]$_.Down, [double]$_.Up, $_.Ping, $_.Srv }) -join "`n")
    } catch {}
}
$btnSpeed.Add_Click({ Start-Speed })
Show-SpeedHist

# ================================================================= CONFIGURAÇÕES PADRÃO (novas)
foreach ($kv in @(@('Bandeja', $false), @('IniciarWin', $false), @('AlertaTemp', $true), @('LimGpu', 85), @('LimCpu', 90), @('DriverNv', $true), @('Manut', $false),
                  @('ManutDia', 'Sunday'), @('ManutHora', '10:00'), @('Monitor', $false), @('Contratado', 0), @('PartidaAuto', $false), @('UltDriverCheck', ''))) {
    if ($null -eq $script:Cfg[$kv[0]]) { $script:Cfg[$kv[0]] = $kv[1] }
}

# ================================================================= TAREFAS AGENDADAS DO ODIN
function Set-OdinTask([string]$name, [string]$arg, $trigger, [bool]$on) {
    $tn = "Odin - $name"
    try {
        Unregister-ScheduledTask -TaskName $tn -Confirm:$false -EA SilentlyContinue
        if (-not $on) { Log "Tarefa removida: $tn"; return $true }
        $act = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`" $arg"
        $pr = New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 3)
        if ($arg -eq '-Bandeja') { $set.ExecutionTimeLimit = 'PT0S' }
        Register-ScheduledTask -TaskName $tn -Action $act -Trigger $trigger -Principal $pr -Settings $set -Force | Out-Null
        Log "Tarefa agendada: $tn"; $true
    } catch { Log "Não foi possível agendar ($tn): $($_.Exception.Message)"; $false }
}
function Test-OdinTask($name) { [bool](Get-ScheduledTask -TaskName "Odin - $name" -EA SilentlyContinue) }

# ================================================================= BANDEJA DO WINDOWS
$script:Tray = New-Object System.Windows.Forms.NotifyIcon
try { $script:Tray.Icon = New-Object System.Drawing.Icon($IcoFile) } catch { $script:Tray.Icon = [System.Drawing.SystemIcons]::Application }
$script:Tray.Text = 'Odin'
$cm = New-Object System.Windows.Forms.ContextMenuStrip
function Show-Odin { $win.Show(); $win.ShowInTaskbar = $true; if ($win.WindowState -eq 'Minimized') { $win.WindowState = 'Normal' }; [void]$win.Activate() }
[void]$cm.Items.Add('Abrir o Odin', $null, { Show-Odin })
$script:TrayPartida = $cm.Items.Add('Iniciar Modo Partida', $null, { if ($script:Partida) { Stop-Partida } else { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }; Start-Partida } })
[void]$cm.Items.Add('Mostrar / esconder overlay', $null, { Show-Overlay (-not ($script:Ov -and $script:Ov.IsVisible)) })
[void]$cm.Items.Add('-')
[void]$cm.Items.Add('Sair do Odin', $null, { $script:SairDeVez = $true; $win.Close() })
$cm.Add_Opening({ $script:TrayPartida.Text = if ($script:Partida) { 'Encerrar Modo Partida' } else { 'Iniciar Modo Partida' } })
$script:Tray.ContextMenuStrip = $cm
$script:Tray.Add_MouseDoubleClick({ Show-Odin })
$script:Tray.Visible = $true
function Notify([string]$title, [string]$text, [string]$kind = 'Info') { try { $script:Tray.ShowBalloonTip(6000, $title, $text, $kind) } catch {} }

# Alertas de temperatura + dica na bandeja
$script:Hot = @{ Gpu = 0; Cpu = 0; LastGpu = [datetime]::MinValue; LastCpu = [datetime]::MinValue }
function Check-Alerts($s) {
    $t = "Odin  ·  CPU $($s.Cpu)%  ·  GPU $([int]$s.Gpu)%" + $(if ($s.GpuTemp) { "  ·  $($s.GpuTemp)°C" } else { '' })
    $script:Tray.Text = $t.Substring(0, [math]::Min(63, $t.Length))
    if (-not $script:Cfg.AlertaTemp) { return }
    foreach ($k in 'Gpu', 'Cpu') {
        $v = if ($k -eq 'Gpu') { $s.GpuTemp } else { $s.CpuTemp }; $lim = [int]$script:Cfg["Lim$k"]
        if ($v -and $v -ge $lim) { $script:Hot[$k]++ } else { $script:Hot[$k] = 0 }
        if ($script:Hot[$k] -ge 10 -and ((Get-Date) - $script:Hot["Last$k"]).TotalMinutes -ge 10) {
            $script:Hot["Last$k"] = Get-Date
            Notify "Odin: $k quente" ("A {0} está em {1}°C (limite {2}°C). Confira a ventilação e a poeira." -f $(if ($k -eq 'Gpu') { 'placa de vídeo' } else { 'CPU' }), $v, $lim) 'Warning'
            Log "Alerta: $k a $v°C"
        }
    }
}

# ================================================================= MODO PARTIDA AUTOMÁTICO
$oAuto.IsChecked = [bool]$script:Cfg.PartidaAuto
$oAuto.Add_Click({ $script:Cfg.PartidaAuto = [bool]$oAuto.IsChecked; $script:Cfg.GameProc = $txtGameProc.Text.Trim(); Save-Cfg })
function Watch-AutoPartida {
    if (-not $script:Cfg.PartidaAuto -or -not $script:Cfg.GameProc) { return }
    $run = [bool](Get-Process -Name $script:Cfg.GameProc -EA SilentlyContinue)
    if ($run -and -not $script:Partida) {
        if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }
        $l = $oLaunch.IsChecked; $oLaunch.IsChecked = $false; Start-Partida; $oLaunch.IsChecked = $l
        if ($script:Partida) { $script:Partida.Auto = $true }
        Notify 'Modo Partida ativado' "Detectei o $($script:Cfg.GameProc). Bom jogo!"
    } elseif (-not $run -and $script:Partida -and $script:Partida.Auto) {
        Stop-Partida; Notify 'Modo Partida encerrado' 'O jogo foi fechado e o PC voltou ao normal.'
    }
}

# ================================================================= DRIVER NVIDIA
$jobNvidia = {
    $smi = "$env:SystemRoot\System32\nvidia-smi.exe"
    if (-not (Test-Path $smi)) { Send 'Nvidia' @{ Erro = 'Nenhuma placa NVIDIA encontrada.' }; return }
    $o = (& $smi --query-gpu=name,driver_version --format=csv,noheader 2>$null | Select-Object -First 1) -split ',\s*'
    $gpu = $o[0].Trim(); $atual = $o[1].Trim()
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $x = [xml](Invoke-WebRequest 'https://www.nvidia.com/Download/API/lookupValueSearch.aspx?TypeID=3' -UseBasicParsing).Content
    $nome = $gpu -replace '^NVIDIA\s+', ''
    $node = @($x.LookupValueSearch.LookupValues.LookupValue | Where-Object { $_.Name -eq $nome }) | Select-Object -First 1
    if (-not $node) { Send 'Nvidia' @{ Gpu = $gpu; Atual = $atual; Erro = 'Modelo não encontrado no site da NVIDIA.' }; return }
    $u = "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=$($node.ParentID)&pfid=$($node.Value)&osID=57&languageCode=1033&isWHQL=1&dch=1&sort1=0&numberOfResults=1"
    $j = (Invoke-WebRequest $u -UseBasicParsing).Content | ConvertFrom-Json
    $d = $j.IDS[0].downloadInfo
    Send 'Nvidia' @{ Gpu = $gpu; Atual = $atual; Novo = "$($d.Version)"; Url = "$($d.DetailsURL)"; Data = "$($d.ReleaseDateTime)"; Nome = [Uri]::UnescapeDataString("$($d.Name)") }
}
$btnNvCheck.Add_Click({ $tNv.Text = 'Verificando o driver da NVIDIA...'; Start-Task 'Verificar driver NVIDIA' $jobNvidia })
$script:NvUrl = $null
$btnNvAbrir.Add_Click({ if ($script:NvUrl) { Start-Process $script:NvUrl } else { Start-Process 'https://www.nvidia.com/pt-br/drivers/' } })

# ================================================================= MONITOR DO PROVEDOR
$chkMonitor.IsChecked = Test-OdinTask 'Monitor do provedor'
$txtContratado.Text = "$($script:Cfg.Contratado)"
$chkMonitor.Add_Click({
    $tr = New-ScheduledTaskTrigger -Once -At ((Get-Date).Date.AddHours((Get-Date).Hour + 1)) -RepetitionInterval (New-TimeSpan -Hours 1)
    if (-not (Set-OdinTask 'Monitor do provedor' '-Monitor' $tr ([bool]$chkMonitor.IsChecked))) { $chkMonitor.IsChecked = -not $chkMonitor.IsChecked }
})
$txtContratado.Add_LostFocus({ $v = 0; if ([double]::TryParse($txtContratado.Text, [ref]$v)) { $script:Cfg.Contratado = $v; Save-Cfg; Draw-Monitor } })
function Get-SpeedHist { if (Test-Path $SpeedFile) { try { return @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.Ts }) } catch {} }; @() }
function Draw-Monitor {
    $h = @(Get-SpeedHist | Where-Object { ((Get-Date) - [datetime]$_.Ts).TotalDays -le 7 })
    $cv = $cvMonitor; $cv.Children.Clear()
    $w = $cv.ActualWidth; $hh = $cv.ActualHeight; if ($w -le 0) { $w = 800 }; if ($hh -le 0) { $hh = 174 }
    $ct = [double]$script:Cfg.Contratado
    $mx = [math]::Max($ct, (@($h | ForEach-Object { [double]$_.Down }) + 1 | Measure-Object -Maximum).Maximum) * 1.1
    foreach ($ref in @(@($ct, '#6CCB5F', 'contratado'), @(($ct * 0.8), '#FCE100', '80%'), @(($ct * 0.4), '#FF99A4', '40%'))) {
        if ($ct -le 0) { break }
        $y = $hh - $ref[0] / $mx * $hh
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $y; $ln.Y2 = $y; $ln.Stroke = Brush $ref[1]; $ln.StrokeDashArray = '4,4'; $ln.Opacity = 0.6; [void]$cv.Children.Add($ln)
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $ref[2]; $tb.FontSize = 10; $tb.Foreground = Brush $ref[1]; [Windows.Controls.Canvas]::SetLeft($tb, 4); [Windows.Controls.Canvas]::SetTop($tb, $y - 14); [void]$cv.Children.Add($tb)
    }
    if ($h.Count -ge 2) {
        $t0 = (Get-Date).AddDays(-7)
        foreach ($se in @(@('Down', '#4F8CFF'), @('Up', '#D58CFF'))) {
            $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 2
            $pts = New-Object Windows.Media.PointCollection
            foreach ($r in $h) { $x = ([datetime]$r.Ts - $t0).TotalHours / 168 * $w; $pts.Add([Windows.Point]::new($x, $hh - [double]$r.($se[0]) / $mx * $hh)) }
            $pl.Points = $pts; [void]$cv.Children.Add($pl)
        }
    }
    if (-not $h.Count) { $tMonitor.Text = 'Sem medições nos últimos 7 dias. Ative o teste automático ou rode o teste de velocidade acima.'; return }
    $dn = @($h | ForEach-Object { [double]$_.Down }); $m = $dn | Measure-Object -Average -Minimum -Maximum
    $txt = "Últimos 7 dias: {0} medições   ·   download médio {1:N0} Mbps (mín {2:N0}, máx {3:N0})   ·   upload médio {4:N0} Mbps   ·   ping médio {5:N0} ms" -f $h.Count, $m.Average, $m.Minimum, $m.Maximum, ($h | ForEach-Object { [double]$_.Up } | Measure-Object -Average).Average, ($h | ForEach-Object { [double]$_.Ping } | Measure-Object -Average).Average
    if ($ct -gt 0) { $b40 = @($dn | Where-Object { $_ -lt $ct * 0.4 }).Count; $txt += "`nMédia = {0:N0}% do contratado   ·   medições abaixo de 40%: {1}" -f (100 * $m.Average / $ct), $b40 }
    $tMonitor.Text = $txt
}
$btnRelProv.Add_Click({
    $h = @(Get-SpeedHist | Where-Object { ((Get-Date) - [datetime]$_.Ts).TotalDays -le 30 })
    if (-not $h.Count) { Log 'Ainda não há medições para o relatório.'; return }
    $ct = [double]$script:Cfg.Contratado
    $dn = @($h | ForEach-Object { [double]$_.Down }); $m = $dn | Measure-Object -Average -Minimum -Maximum
    $W = 900; $H = 260; $mx = [math]::Max($ct, $m.Maximum) * 1.1; $t0 = [datetime]$h[0].Ts; $span = [math]::Max(1, ([datetime]$h[-1].Ts - $t0).TotalHours)
    $pts = ($h | ForEach-Object { '{0:F1},{1:F1}' -f ((([datetime]$_.Ts - $t0).TotalHours / $span) * $W), ($H - [double]$_.Down / $mx * $H) }) -join ' '
    $ptsU = ($h | ForEach-Object { '{0:F1},{1:F1}' -f ((([datetime]$_.Ts - $t0).TotalHours / $span) * $W), ($H - [double]$_.Up / $mx * $H) }) -join ' '
    $refs = if ($ct -gt 0) { foreach ($r in @(@(1, '#16a34a', 'contratado'), @(0.8, '#ca8a04', '80%'), @(0.4, '#dc2626', '40%'))) { $y = $H - $ct * $r[0] / $mx * $H; "<line x1='0' x2='$W' y1='$y' y2='$y' stroke='$($r[1])' stroke-dasharray='5,5'/><text x='4' y='$($y-4)' fill='$($r[1])' font-size='11'>$($r[2]) ($([math]::Round($ct*$r[0])) Mbps)</text>" } } else { '' }
    $rows = ($h | ForEach-Object { $c = if ($ct -gt 0 -and [double]$_.Down -lt $ct * 0.4) { " style='color:#dc2626;font-weight:600'" } else { '' }; "<tr$c><td>$(([datetime]$_.Ts).ToString('dd/MM/yyyy HH:mm'))</td><td>$($_.Down)</td><td>$($_.Up)</td><td>$($_.Ping)</td><td>$($_.Srv)</td></tr>" }) -join "`n"
    $resumo = "Medições: <b>$($h.Count)</b> · Download médio: <b>$([math]::Round($m.Average,1)) Mbps</b> (mín. $([math]::Round($m.Minimum,1)), máx. $([math]::Round($m.Maximum,1)))"
    if ($ct -gt 0) { $resumo += " · Contratado: <b>$ct Mbps</b> · Média = <b>$([math]::Round(100*$m.Average/$ct))%</b> do contratado · Medições abaixo de 40%: <b>$(@($dn | Where-Object { $_ -lt $ct*0.4 }).Count)</b>" }
    $isp = $tSpIsp.Text
    $html = @"
<!doctype html><html lang='pt-br'><head><meta charset='utf-8'><title>Relatório de velocidade da internet</title>
<style>body{font-family:Segoe UI,Arial,sans-serif;margin:32px;color:#1f2937}h1{margin:0 0 4px}small{color:#6b7280}.card{border:1px solid #e5e7eb;border-radius:10px;padding:16px;margin:16px 0}
table{border-collapse:collapse;width:100%;font-size:13px}td,th{border-bottom:1px solid #e5e7eb;padding:6px 8px;text-align:left}th{background:#f3f4f6}svg{background:#fafafa;border-radius:8px}</style></head><body>
<h1>Relatório de velocidade da internet</h1><small>Provedor: $isp · Computador: $env:COMPUTERNAME · Período: $(([datetime]$h[0].Ts).ToString('dd/MM/yyyy')) a $(([datetime]$h[-1].Ts).ToString('dd/MM/yyyy')) · Gerado pelo Odin em $(Get-Date -Format 'dd/MM/yyyy HH:mm')</small>
<div class='card'>$resumo<br><small>Referência Anatel (banda larga fixa): velocidade média mensal de pelo menos 80% da contratada e instantânea de pelo menos 40%.</small></div>
<div class='card'><b>Download (azul) e upload (roxo) em Mbps</b><br><svg width='$W' height='$H' viewBox='0 0 $W $H'>$refs<polyline fill='none' stroke='#2563eb' stroke-width='2' points='$pts'/><polyline fill='none' stroke='#9333ea' stroke-width='2' points='$ptsU'/></svg></div>
<div class='card'><table><tr><th>Data</th><th>Download (Mbps)</th><th>Upload (Mbps)</th><th>Ping (ms)</th><th>Servidor</th></tr>
$rows
</table></div><small>Para salvar em PDF: Ctrl+P &gt; Salvar como PDF.</small></body></html>
"@
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Relatorio-internet-{0:yyyyMMdd}.html" -f (Get-Date))
    Set-Content -Path $f -Value $html -Encoding UTF8; Start-Process $f; Log "Relatório salvo em $f"
})

# ================================================================= ODIN TV: CONTROLE REMOTO
function TvAdb([string]$args2) {
    if (-not $Sync.Adb -or -not $Sync.TvSerial) { Log 'Conecte a TV primeiro.'; return }
    $psi = New-Object Diagnostics.ProcessStartInfo($Sync.Adb, "-s $($Sync.TvSerial) $args2"); $psi.CreateNoWindow = $true; $psi.UseShellExecute = $false
    try { [void][Diagnostics.Process]::Start($psi) } catch {}
}
function TvKey($code) { TvAdb "shell input keyevent $code" }
foreach ($b in @($gRemote.Children) + @($wpRemote.Children)) { if ($b -is [Windows.Controls.Button]) { $b.Add_Click({ TvKey $this.Tag; [void]$bdRemote.Focus() }) } }
$btnRcSend.Add_Click({ $t = ($txtRcText.Text -replace "['""\\`]", '') -replace ' ', '%s'; if ($t) { TvAdb "shell input text '$t'"; $txtRcText.Text = '' } })
$txtRcText.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { $btnRcSend.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } })
$bdRemote.Add_MouseDown({ [void]$bdRemote.Focus() })
$bdRemote.Add_GotKeyboardFocus({ $bdRemote.BorderBrush = Brush '#4F8CFF' })
$bdRemote.Add_LostKeyboardFocus({ $bdRemote.BorderBrush = Brush '#17FFFFFF' })
$bdRemote.Add_PreviewKeyDown({
    param($s, $e)
    $map = @{ Up = 19; Down = 20; Left = 21; Right = 22; Return = 23; Back = 4; Escape = 4; Home = 3; Space = 85; Add = 24; OemPlus = 24; Subtract = 25; OemMinus = 25 }
    $k = "$($e.Key)"; if ($map.ContainsKey($k)) { TvKey $map[$k]; $e.Handled = $true }
})

# ================================================================= ODIN MOBILE: ARQUIVOS E BACKUP DE APPS
$jobMfList = {
    $p = $Arg
    $o = A shell "ls -la '$p'"
    $rows = @()
    foreach ($ln in ($o -split "`r?`n")) {
        if ($ln -match '^([dl\-])\S*\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(\d{4}-\d{2}-\d{2} \d{2}:\d{2})\s+(.+)$') {
            $n = $matches[4] -replace ' -> .*$', ''; if ($n -eq '.' -or $n -eq '..') { continue }
            $dir = $matches[1] -ne '-'
            $rows += [pscustomobject]@{ Ic = $(if ($dir) { '📁' } else { '📄' }); Nome = $n; Pasta = $dir; Bytes = [double]$matches[2]; Tamanho = $(if ($dir) { '' } else { Fmt ([double]$matches[2]) }); Data = $matches[3] }
        }
    }
    Send 'MfList' @{ Path = $p; Rows = @($rows | Sort-Object @{ Expression = 'Pasta'; Descending = $true }, Nome) }
}
function Mf-Path { $p = $txtMfPath.Text.Trim(); if (-not $p.EndsWith('/')) { $p += '/' }; $p }
function Mf-Load { if (Need-Device) { Start-Task 'Listar arquivos do celular' $jobMfList (Mf-Path) } }
$btnMfLoad.Add_Click({ Mf-Load })
$txtMfPath.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Mf-Load } })
$btnMfUp.Add_Click({ $p = (Mf-Path).TrimEnd('/'); $i = $p.LastIndexOf('/'); if ($i -gt 0) { $txtMfPath.Text = $p.Substring(0, $i + 1); Mf-Load } })
$lvMf.Add_MouseDoubleClick({ $i = $lvMf.SelectedItem; if ($i -and $i.Pasta) { $txtMfPath.Text = (Mf-Path) + $i.Nome + '/'; Mf-Load } })
$btnMfPull.Add_Click({
    if (-not (Need-Device)) { return }
    $sel = @($lvMf.SelectedItems); if (-not $sel.Count) { Log 'Selecione arquivos ou pastas.'; return }
    $dest = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\Odin-Celular'
    Start-Task 'Copiar do celular' { New-Item -ItemType Directory -Path $Arg.Dest -Force | Out-Null; foreach ($n in $Arg.Items) { Log ("  {0}: {1}" -f $n, ((A pull ($Arg.Path + $n) $Arg.Dest) -split "`n" | Select-Object -Last 1).Trim()) }; Start-Process explorer.exe $Arg.Dest } @{ Path = (Mf-Path); Items = @($sel | ForEach-Object { $_.Nome }); Dest = $dest }
})
function Mf-Push($files) {
    if (-not (Need-Device)) { return }
    Start-Task 'Enviar para o celular' { foreach ($f in $Arg.Files) { Log ("  {0}: {1}" -f (Split-Path $f -Leaf), ((A push $f $Arg.Path) -split "`n" | Select-Object -Last 1).Trim()) }; Send 'MfRefresh' $null } @{ Files = @($files); Path = (Mf-Path) }
}
$btnMfPush.Add_Click({ $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect = $true; if ($d.ShowDialog()) { Mf-Push $d.FileNames } })
$btnApkBackup.Add_Click({
    if (-not (Need-Device)) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Onde salvar o backup dos apps'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $dest = Join-Path $dlg.SelectedPath ("Odin-Apps-{0:yyyyMMdd}" -f (Get-Date))
    Start-Task 'Backup dos apps (APK)' {
        $pk = @((A shell 'pm list packages -3') -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() })
        $i = 0
        foreach ($p in $pk) {
            $i++; $paths = @((A shell "pm path $p") -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() })
            $dir = Join-Path $Arg $p; New-Item -ItemType Directory -Path $dir -Force | Out-Null
            foreach ($ap in $paths) { A pull $ap (Join-Path $dir (Split-Path $ap -Leaf)) | Out-Null }
            Log ("  [{0}/{1}] {2}" -f $i, $pk.Count, $p)
        }
        Log "Backup de $($pk.Count) app(s) salvo em $Arg"; Start-Process explorer.exe $Arg
    } $dest
})
$btnApkRestore.Add_Click({
    if (-not (Need-Device)) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha a pasta Odin-Apps-...'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    Start-Task 'Restaurar apps (APK)' {
        foreach ($d in Get-ChildItem $Arg -Directory) {
            $apks = @(Get-ChildItem $d.FullName -Filter *.apk | ForEach-Object { $_.FullName }); if (-not $apks.Count) { continue }
            $r = if ($apks.Count -eq 1) { A install -r $apks[0] } else { $a = @('install-multiple', '-r') + $apks; A @a }
            Log ("  {0}: {1}" -f $d.Name, (($r -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 1)).Trim())
        }
        Log 'Restauração concluída.'
    } $dlg.SelectedPath
})

# ================================================================= CONFIGURAÇÕES (página)
$chkIniciarWin.IsChecked = Test-OdinTask 'Iniciar com o Windows'
$chkBandeja.IsChecked = [bool]$script:Cfg.Bandeja
$chkAlertaTemp.IsChecked = [bool]$script:Cfg.AlertaTemp
$txtLimGpu.Text = "$($script:Cfg.LimGpu)"; $txtLimCpu.Text = "$($script:Cfg.LimCpu)"
$chkDriverNv.IsChecked = [bool]$script:Cfg.DriverNv
$chkManut.IsChecked = Test-OdinTask 'Manutenção semanal'
$txtManutHora.Text = "$($script:Cfg.ManutHora)"
foreach ($it in $cbManutDia.Items) { if ($it.Tag -eq $script:Cfg.ManutDia) { $cbManutDia.SelectedItem = $it } }
$chkIniciarWin.Add_Click({ $tr = New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name); if (-not (Set-OdinTask 'Iniciar com o Windows' '-Bandeja' $tr ([bool]$chkIniciarWin.IsChecked))) { $chkIniciarWin.IsChecked = -not $chkIniciarWin.IsChecked } })
$chkBandeja.Add_Click({ $script:Cfg.Bandeja = [bool]$chkBandeja.IsChecked; Save-Cfg })
$chkAlertaTemp.Add_Click({ $script:Cfg.AlertaTemp = [bool]$chkAlertaTemp.IsChecked; Save-Cfg })
$chkDriverNv.Add_Click({ $script:Cfg.DriverNv = [bool]$chkDriverNv.IsChecked; Save-Cfg })
$txtLimGpu.Add_LostFocus({ $v = 0; if ([int]::TryParse($txtLimGpu.Text, [ref]$v)) { $script:Cfg.LimGpu = $v; Save-Cfg } })
$txtLimCpu.Add_LostFocus({ $v = 0; if ([int]::TryParse($txtLimCpu.Text, [ref]$v)) { $script:Cfg.LimCpu = $v; Save-Cfg } })
function Save-Manut {
    $h = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($txtManutHora.Text.Trim(), 'H:mm', $null, 'None', [ref]$h)) { Log 'Hora inválida (use por exemplo 10:00).'; return }
    $script:Cfg.ManutDia = $cbManutDia.SelectedItem.Tag; $script:Cfg.ManutHora = $txtManutHora.Text.Trim(); Save-Cfg
    $tr = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $script:Cfg.ManutDia -At $h
    if (Set-OdinTask 'Manutenção semanal' '-Manutencao' $tr ([bool]$chkManut.IsChecked)) { $tManut.Text = if ($chkManut.IsChecked) { "Agendada: toda $($cbManutDia.SelectedItem.Content) às $($script:Cfg.ManutHora)." } else { 'Desligada.' } }
}
$chkManut.Add_Click({ Save-Manut })
$btnManutSalvar.Add_Click({ Save-Manut })
$btnManutAgora.Add_Click({ if (Confirm 'Rodar a manutenção agora? (ponto de restauração, limpeza de temporários e atualização dos programas)') { Start-Console 'Odin - Manutenção' "& `"$PSCommandPath`" -Manutencao -Visivel" } })
$tManut.Text = if ($chkManut.IsChecked) { "Agendada: toda $($cbManutDia.SelectedItem.Content) às $($script:Cfg.ManutHora)." } else { 'Desligada.' }
$tSobre.Text = "Odin · central do PC, celular e TV`nPasta do programa: $(Split-Path $PSCommandPath)`nDados: $DataDir`nSe mudar a pasta do Odin de lugar, ligue de novo as opções automáticas."
$btnAbrirDados.Add_Click({ Start-Process explorer.exe $DataDir })
$btnAbrirLog.Add_Click({ Start-Process notepad.exe $LogFile })

# ================================================================= VERSÃO 1.0: BOAS-VINDAS, ATUALIZAÇÃO, RELATÓRIO
foreach ($kv in @(@('Bemvindo', $false), @('AutoUpdate', $true), @('UltUpdCheck', ''), @('TvIp', ''))) { if ($null -eq $script:Cfg[$kv[0]]) { $script:Cfg[$kv[0]] = $kv[1] } }
$RepoOk = $OdinRepo -and $OdinRepo -notmatch 'SEU-USUARIO'

# Boas-vindas (primeira vez)
try { $imgWelcome.Source = $imgLogo.Source } catch {}
if (-not $script:Cfg.Bemvindo) { $ovWelcome.Visibility = 'Visible' }
$btnWelcome.Add_Click({
    $script:Cfg.Bemvindo = $true; $script:Cfg.AlertaTemp = [bool]$wAlertas.IsChecked; $script:Cfg.AutoUpdate = [bool]$wUpdate.IsChecked
    $chkAlertaTemp.IsChecked = $script:Cfg.AlertaTemp; $chkUpd.IsChecked = $script:Cfg.AutoUpdate
    Save-Cfg
    if ($wIniciar.IsChecked) { $chkIniciarWin.IsChecked = $true; [void](Set-OdinTask 'Iniciar com o Windows' '-Bandeja' (New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name)) $true) }
    if ($wPonto.IsChecked) { $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
    $ovWelcome.Visibility = 'Collapsed'
    Log 'Bem-vindo ao Odin! Comece pelo Painel > Analisar saúde.'
})

# Atualização pelo GitHub Releases
$chkUpd.IsChecked = [bool]$script:Cfg.AutoUpdate
$chkUpd.Add_Click({ $script:Cfg.AutoUpdate = [bool]$chkUpd.IsChecked; Save-Cfg })
$jobUpdate = {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $r = Invoke-RestMethod "https://api.github.com/repos/$($Arg.Repo)/releases/latest" -Headers @{ 'User-Agent' = 'Odin'; 'Accept' = 'application/vnd.github+json' } -UseBasicParsing
    $ver = ("$($r.tag_name)" -replace '^[vV]', '')
    $asset = @($r.assets | Where-Object { $_.name -like '*.zip' }) + @($r.assets | Where-Object { $_.name -like '*.exe' }) | Select-Object -First 1
    Send 'Update' @{ Ver = $ver; Url = "$($asset.browser_download_url)"; Page = "$($r.html_url)"; Notes = "$($r.body)"; Manual = $Arg.Manual }
}
function Check-Update([bool]$manual) {
    if (-not $RepoOk) { if ($manual) { Log 'Atualizações: o repositório do GitHub ainda não foi configurado ($OdinRepo no início do Odin.ps1).' }; return }
    if ($manual) { $tUpd.Text = 'Procurando atualizações...' }
    Start-Task 'Procurar atualizações' $jobUpdate @{ Repo = $OdinRepo; Manual = $manual }
}
function Test-Newer($a, $b) { try { return ([version]$a -gt [version]$b) } catch { return $false } }
$script:UpdInfo = $null
$btnUpd.Add_Click({ Check-Update $true })
$btnUpdNow.Add_Click({ if ($script:UpdInfo) { Install-Update $script:UpdInfo.Url } })
$btnUpdBanner.Add_Click({ if ($script:UpdInfo) { Install-Update $script:UpdInfo.Url } })
$btnUpdNotes.Add_Click({ if ($script:UpdInfo) { Start-Process $script:UpdInfo.Page } })
$btnUpdFechar.Add_Click({ $bdUpdate.Visibility = 'Collapsed' })
function Install-Update($url) {
    if (-not $url) { Log 'Esta versão não tem arquivo para download; abra a página da versão.'; return }
    if (-not (Confirm "Baixar e instalar a nova versão do Odin agora? O Odin vai fechar e abrir de novo sozinho.")) { return }
    Start-Task 'Baixar atualização' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $tmp = Join-Path $env:TEMP ('odin-upd-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        $file = Join-Path $tmp ([Uri]$Arg).Segments[-1]
        Invoke-WebRequest $Arg -OutFile $file -UseBasicParsing
        Send 'UpdateReady' @{ File = $file; Dir = $tmp }
    } $url
}
function Apply-Update($v) {
    $app = Split-Path $PSCommandPath
    if ($v.File -like '*.exe') { Start-Process $v.File -ArgumentList '/SILENT'; $script:SairDeVez = $true; $win.Close(); return }
    $x = Join-Path $v.Dir 'x'; Expand-Archive $v.File -DestinationPath $x -Force
    $src = $x; if (-not (Test-Path (Join-Path $x 'Odin.ps1'))) { $sub = Get-ChildItem $x -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Odin.ps1') } | Select-Object -First 1; if ($sub) { $src = $sub.FullName } }
    if (-not (Test-Path (Join-Path $src 'Odin.ps1'))) { Log 'O pacote da atualização não tem o Odin.ps1.'; return }
    $cmd = "Wait-Process -Id $PID -EA SilentlyContinue; Start-Sleep 1; Get-ChildItem -LiteralPath '$src' | Copy-Item -Destination '$app' -Recurse -Force; Start-Process powershell.exe -ArgumentList '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$app\Odin.ps1`"'"
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
    $script:SairDeVez = $true; $win.Close()
}

# Reportar problema
$btnReport.Add_Click({
    try {
        $d = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Odin-problema-{0:yyyyMMdd-HHmm}" -f (Get-Date))
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        if (Test-Path $LogFile) { Get-Content $LogFile -Tail 400 | Set-Content (Join-Path $d 'log.txt') -Encoding UTF8 }
        $os = Get-CimInstance Win32_OperatingSystem; $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $info = @(
            "Odin $OdinVersion", "Windows: $($os.Caption) $($cv.DisplayVersion) (build $($cv.CurrentBuild).$($cv.UBR))", "PowerShell: $($PSVersionTable.PSVersion)",
            "CPU: $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)", "GPU: $((Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' / ')",
            "RAM: $(Fmt (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory)", "Notebook: $([bool](Get-CimInstance Win32_Battery -EA SilentlyContinue))",
            "Recursos avançados: $(if ($NativeErr) { 'ERRO - ' + $NativeErr } else { 'ok' })", "Idioma: $([Globalization.CultureInfo]::CurrentCulture.Name)"
        )
        $info | Set-Content (Join-Path $d 'sistema.txt') -Encoding UTF8
        $zip = "$d.zip"; Compress-Archive -Path "$d\*" -DestinationPath $zip -Force; Remove-Item $d -Recurse -Force
        Start-Process explorer.exe "/select,`"$zip`""
        if ($RepoOk) {
            $body = "**O que aconteceu:**`n(descreva aqui e anexe o arquivo $(Split-Path $zip -Leaf), que está na sua Área de Trabalho)`n`n" + (($info | ForEach-Object { "- $_" }) -join "`n")
            Start-Process ("https://github.com/$OdinRepo/issues/new?title=" + [Uri]::EscapeDataString('Problema: ') + '&body=' + [Uri]::EscapeDataString($body))
        }
        Log "Relatório de problema salvo em $zip"
    } catch { Log "Erro ao gerar o relatório: $($_.Exception.Message)" }
})
$tSobre.Text = "Odin $OdinVersion  ·  central do PC, celular e TV`nPasta do programa: $(Split-Path $PSCommandPath)`nDados: $DataDir" + $(if ($RepoOk) { "`nProjeto: github.com/$OdinRepo" } else { '' }) + "`nSe mudar a pasta do Odin de lugar, ligue de novo as opções automáticas."
if ($script:Cfg.TvIp) { $txtTvIp.Text = $script:Cfg.TvIp }
if ($RepoOk -and $script:Cfg.AutoUpdate -and $script:Cfg.UltUpdCheck -ne (Get-Date -Format 'yyyy-MM-dd')) { $script:Cfg.UltUpdCheck = (Get-Date -Format 'yyyy-MM-dd'); Save-Cfg; Check-Update $false }

# ================================================================= Resultados das tarefas
$Handlers = @{
    'Score' = { param($v)
        $tScore.Text = $v.Score; $tIssues.Text = $v.Issues
        $tScore.Foreground = if ($v.Score -ge 80) { Brush '#3DDC84' } elseif ($v.Score -ge 60) { Brush '#F5B83D' } else { Brush '#FF5C5C' }
        try {
            $h = @(); if (Test-Path $HistFile) { $h = @(Get-Content $HistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
            $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nota = $v.Score }
            ConvertTo-Json -InputObject @($h | Select-Object -Last 30) | Set-Content $HistFile -Encoding UTF8
        } catch {}
        Show-Hist }
    'Info'        = { param($v) $txtInfo.Text = $v }
    'Disks'       = { param($v) $lvDisks.ItemsSource = @($v) }
    'Limpeza'     = { param($v) $tLimpezaRes.Text = $v }
    'Rede'        = { param($v) $tRedeRes.Text = $v }
    'Drivers'     = { param($v) $lvDrivers.ItemsSource = @($v) }
    'Pontos'      = { param($v) $lvPontos.ItemsSource = @($v) }
    'ReloadProgs' = { param($v) Load-Progs }
    'AdbPath'     = { param($v) Set-AdbStatus; if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs } }
    'AdbDevs'     = { param($v)
        $cbDev.Items.Clear()
        foreach ($d in $v) { $i = New-Object Windows.Controls.ComboBoxItem; $i.Content = $d.Label; $i.Tag = $(if ($d.Ok) { $d.Serial } else { $null }); [void]$cbDev.Items.Add($i) }
        if ($cbDev.Items.Count) { $cbDev.SelectedIndex = 0 } else { $Sync.Serial = $null; Log 'Nenhum celular. Confira o cabo, a Depuração USB e o modo USB "Transferência de arquivos".' } }
    'AndInfoOld'  = { param($v) $txtAndInfo.Text = $v.Text; $tAndScore.Text = $v.Score; $tAndScore.Foreground = if ($v.Score -ge 80) { Brush '#3DDC84' } elseif ($v.Score -ge 60) { Brush '#F5B83D' } else { Brush '#FF5C5C' } }
    'AndInfo'     = { param($v)
        $tAndScore.Text = $v.Score; $tAndScore.Foreground = if ($v.Score -ge 80) { Brush '#3DDC84' } elseif ($v.Score -ge 60) { Brush '#F5B83D' } else { Brush '#FF5C5C' }
        $txt = $v.Text
        try {
            $b = $v.Bat; $f = Join-Path $DataDir ("bateria-{0}.json" -f ($b.Serial -replace '[^\w\-]', '_'))
            $h = @(); if (Test-Path $f) { $h = @(Get-Content $f -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
            $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nivel = $b.Nivel; Temp = $b.Temp; Cap = $b.Cap; Saude = $b.Saude }
            ConvertTo-Json -InputObject @($h | Select-Object -Last 100) | Set-Content $f -Encoding UTF8
            $lines = @($h | Select-Object -Last 10 | ForEach-Object { '  {0}  {1,3}%  {2,5:N1}°C  {3,7}  {4}' -f $_.Data, $_.Nivel, [double]$_.Temp, $(if ($_.Cap) { "~$($_.Cap) mAh" } else { '-' }), $_.Saude })
            $txt += "`r`n== HISTÓRICO DA BATERIA ($($b.Modelo)) ==`r`n" + ($lines -join "`r`n")
            $caps = @($h | Where-Object { $_.Cap } | ForEach-Object { [double]$_.Cap })
            if ($caps.Count -ge 3) { $txt += ("`r`n  Tendência da capacidade estimada: {0:N0} mAh (1ª) -> {1:N0} mAh (média das 3 últimas). Meça com a bateria acima de 50% para comparar melhor." -f $caps[0], (($caps | Select-Object -Last 3 | Measure-Object -Average).Average)) }
        } catch {}
        $txtAndInfo.Text = $txt }
    'Pkgs'        = { param($v) $PkgProf[$v.K].Data = $v.D; Filter-Pkgs $v.K; if ($v.K -eq 'Tv') { Show-TvLoja }; Log ("{0} apps no total, {1} instalados pelo usuário." -f @($v.D.All).Count, @($v.D.User).Count) }
    'RefreshPkgs' = { param($v) Load-Pkgs $v }
    'TvConn'      = { param($v) $Sync.TvSerial = $v.Serial; if ($v.Serial) { Load-Pkgs 'Tv' }; $tTvStatus.Text = $v.Msg; $tTvStatus.Foreground = if ($v.Serial) { Brush '#3DDC84' } else { Brush '#F5B83D' } }
    'TvInfo'      = { param($v) $txtTvInfo.Text = $v.Text; $tTvScore.Text = $v.Score; $tTvScore.Foreground = if ($v.Score -ge 80) { Brush '#3DDC84' } elseif ($v.Score -ge 60) { Brush '#F5B83D' } else { Brush '#FF5C5C' } }
    'PingJogos'   = { param($v) $tPingJogos.Text = $v }
    'Update'      = { param($v)
        if (Test-Newer $v.Ver $OdinVersion) {
            $script:UpdInfo = $v
            $rUpdBanner.Text = "  Nova versão do Odin disponível: $($v.Ver) (você tem a $OdinVersion)."
            $bdUpdate.Visibility = 'Visible'; $btnUpdNow.Visibility = 'Visible'; $tUpd.Text = "Versão $($v.Ver) disponível."
            Notify 'Atualização do Odin' "A versão $($v.Ver) está disponível."
        } elseif ($v.Manual) { $tUpd.Text = "Você já tem a versão mais recente ($OdinVersion)." } }
    'UpdateReady' = { param($v) Apply-Update $v }
    'MfList'      = { param($v) $lvMf.ItemsSource = @($v.Rows); $txtMfPath.Text = $v.Path }
    'MfRefresh'   = { param($v) Mf-Load }
    'Nvidia'      = { param($v)
        if ($v.Erro) { $tNv.Text = "$($v.Erro)"; return }
        $script:NvUrl = $v.Url
        $novo = $false; try { $novo = [double]$v.Novo -gt [double]$v.Atual } catch {}
        $tNv.Text = if ($novo) { "Driver novo disponível para a $($v.Gpu): $($v.Novo) (lançado em $($v.Data)). Você tem o $($v.Atual). Atualize pelo app da NVIDIA ou em Página do driver." } else { "Driver da $($v.Gpu) em dia: $($v.Atual)." }
        $tNv.Foreground = if ($novo) { Brush '#FCE100' } else { Brush '#6CCB5F' }
        if ($novo) { Notify 'Driver NVIDIA novo' "A versão $($v.Novo) está disponível para a sua $($v.Gpu)." } }
    'AppIcon'     = { param($v) Set-AppIcon $v.Id $v.File }
    'Instalados'  = { param($v)
        $script:Instalados = @{}; foreach ($i in @($v)) { $script:Instalados[$i] = $true }
        $n = 0; foreach ($id in @($script:AppIcons.Keys)) { $on = [bool]$script:Instalados[$id]; $script:AppIcons[$id].Badge.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }; if ($on) { $n++ } }
        $tInstStatus.Text = "$n da lista já instalados" }
    'SpeedInfo'   = { param($v)
        $tSpIsp.Text = if ($v.Isp) { "$($v.Isp)" } else { 'Provedor' }; $tSpIp.Text = "$($v.Ip)"
        if ($v.Colo) { $tSpServer.Text = 'Cloudflare'; $tSpCity.Text = $(if ($Colos[$v.Colo]) { $Colos[$v.Colo] } else { $v.Colo }) + $(if ($v.ClientCity) { "  (você: $($v.ClientCity))" } else { '' }) }
        else { $tSpServer.Text = "$($v.Server)"; $tSpCity.Text = "$($v.City)" } }
    'Mic'         = { param($v) $tMic.Text = $v }
    'PartidaClosed' = { param($v) if ($script:Partida) { $script:Partida.Closed = @($v) } }
    'Mapa'        = { param($v) $lvMapa.ItemsSource = $v.Rows; $tMapa.Text = "$($v.Root)  —  $(Fmt $v.Total) no total. Clique duas vezes numa pasta para entrar." }
    'Dup'         = { param($v) $lvDup.ItemsSource = $v.Rows; $tDup.Text = if ($v.Groups) { "$($v.Groups) grupo(s) de arquivos iguais. Dá para liberar $(Fmt $v.Waste) apagando as cópias." } else { 'Nenhum duplicado encontrado.' } }
    'Bench'       = { param($v)
        $e = [ordered]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Single = $v.Single; Multi = $v.Multi; Ram = $v.Ram; Read = $v.Read; Write = $v.Write; Rand = $v.Rand
            PSingle = [math]::Round($v.Single / 2000); PMulti = [math]::Round($v.Multi / 10000); PRam = [math]::Round($v.Ram * 50); PDisk = [math]::Round(($v.Read + $v.Write) / 20 + $v.Rand * 10) }
        $e.Total = $e.PSingle + $e.PMulti + $e.PRam + $e.PDisk
        $h = @(); if (Test-Path $BenchFile) { try { $h = @(Get-Content $BenchFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
        $h += [pscustomobject]$e
        ConvertTo-Json -InputObject @($h | Select-Object -Last 30) | Set-Content $BenchFile -Encoding UTF8
        Show-Bench }
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:tick = 0
$timer.Add_Tick({
    $line = $null
    $new = New-Object System.Text.StringBuilder
    $lastL = $null
    while ($LogQ.TryDequeue([ref]$line)) { [void]$new.AppendLine($line); $lastL = $line }
    if ($new.Length) { $txtLog.AppendText($new.ToString()); $txtLog.ScrollToEnd(); $tLastLog.Text = $lastL; try { Add-Content -Path $LogFile -Value $new.ToString().TrimEnd() -Encoding UTF8 } catch {} }
    $r = $null
    while ($ResQ.TryDequeue([ref]$r)) { if ($Handlers.ContainsKey($r.K)) { try { & $Handlers[$r.K] $r.V } catch { $txtLog.AppendText("Erro na interface: $($_.Exception.Message)`n") } } }
    foreach ($j in @($script:Jobs)) { if ($j.H.IsCompleted) { try { [void]$j.PS.EndInvoke($j.H) } catch {}; $j.PS.Dispose(); $j.RS.Dispose(); $script:Jobs.Remove($j) } }
    $pbBusy.Visibility = if ($script:Jobs.Count) { 'Visible' } else { 'Hidden' }
    $script:tick++
    Check-Drop
    if ($script:tick % 2 -eq 0) { Update-Painel; Update-Extras }
    if ($script:tick % 10 -eq 0) { Watch-Partida; Watch-AutoPartida }
})

# ================================================================= Iniciar
$Nav.SelectedItem = $script:NavFirst
Load-Backup
Build-Tweaks
Show-Hist
Set-AdbStatus
Load-Sessoes
if ($script:Cfg.DriverNv -and $script:Cfg.UltDriverCheck -ne (Get-Date -Format 'yyyy-MM-dd')) { $script:Cfg.UltDriverCheck = (Get-Date -Format 'yyyy-MM-dd'); Save-Cfg; Start-Task 'Verificar driver NVIDIA' $jobNvidia }
Show-Bench
if ($NativeErr) { Log "Aviso: recursos avançados indisponíveis ($NativeErr)" }
Start-Task 'Monitoramento em tempo real' $sampler
$timer.Start()
$win.Dispatcher.Add_UnhandledException({ param($s, $e) $e.Handled = $true; try { Log ('Erro: ' + $e.Exception.Message) } catch {} })
Log 'Odin iniciado. Dica: crie um ponto de restauração (Reparo e segurança) antes de mudanças grandes.'
$win.Add_Closing({
    param($s, $e)
    if (-not $script:SairDeVez -and $script:Cfg.Bandeja) {
        $e.Cancel = $true; $win.Hide()
        if (-not $script:AvisouBandeja) { $script:AvisouBandeja = $true; Notify 'O Odin continua rodando' 'Ele está na bandeja, perto do relógio. Botão direito no ícone para sair.' }
        return
    }
    try { [OdinNative.Speed]::Stop() } catch {}
    if ($script:Partida) { Stop-Partida }; if ($script:Rec) { Stop-Rec }; if ($script:Ov) { $script:Ov.Close() }
    $Sync.Run = $false; $timer.Stop()
    if ($Sync.Adb) { try { & $Sync.Adb kill-server 2>&1 | Out-Null } catch {} }
    try { $script:Tray.Visible = $false; $script:Tray.Dispose() } catch {}
})
$app = New-Object System.Windows.Application
$app.ShutdownMode = 'OnExplicitShutdown'
$win.Add_Closed({ $app.Shutdown() })
try {
    if (-not $Bandeja) { $win.Show() }
    [void]$app.Run()
} catch { $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m += "`n" + $_.Exception.InnerException.Message }; [System.Windows.MessageBox]::Show("Erro: $m`n`nLog: $LogFile", 'Odin') | Out-Null }
