// ROdin.exe: abre o Odin.ps1 da mesma pasta, sem janela preta do PowerShell.
// O manifesto pede administrador (o ROdin precisa) e repassa os argumentos (-Bandeja, -Abrir, arquivos do "Enviar para").
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("ROdin")]
[assembly: AssemblyProduct("ROdin")]
[assembly: AssemblyDescription("Central gratuita do seu PC, celular Android e TV")]
[assembly: AssemblyCompany("Rennan")]
[assembly: AssemblyCopyright("Copyright (c) 2026 Rennan")]
[assembly: AssemblyVersion(ROdinVersao.Numero)]
[assembly: AssemblyFileVersion(ROdinVersao.Numero)]

static class ROdinVersao { public const string Numero = "1.0.0.0"; }

static class Programa
{
    static string Aspas(string a)
    {
        if (a.Length > 0 && a.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return a;
        var sb = new StringBuilder("\"");
        int barras = 0;
        foreach (char c in a)
        {
            if (c == '\\') { barras++; continue; }
            if (c == '"') { sb.Append('\\', barras * 2 + 1); sb.Append('"'); barras = 0; continue; }
            sb.Append('\\', barras); barras = 0; sb.Append(c);
        }
        sb.Append('\\', barras * 2); sb.Append('"');
        return sb.ToString();
    }

    [STAThread]
    static int Main(string[] args)
    {
        string pasta = AppDomain.CurrentDomain.BaseDirectory;
        string ps1 = Path.Combine(pasta, "Odin.ps1");
        if (!File.Exists(ps1))
        {
            MessageBox.Show("Não achei o Odin.ps1 nesta pasta:\n" + pasta + "\n\nReinstale o ROdin ou extraia o ROdin.zip de novo.", "ROdin", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
        string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
        var linha = new StringBuilder("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File " + Aspas(ps1));
        foreach (string a in args) linha.Append(' ').Append(Aspas(a));
        try
        {
            var psi = new ProcessStartInfo(ps, linha.ToString());
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.WorkingDirectory = pasta;
            Process p = Process.Start(psi);
            // se o Odin.ps1 nem conseguir começar (arquivo danificado), abre o modo seguro
            string ms = Path.Combine(pasta, @"modulos\ModoSeguro.ps1");
            if (p != null && p.WaitForExit(8000) && p.ExitCode != 0 && File.Exists(ms))
            {
                var ps2 = new ProcessStartInfo(ps, "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File " + Aspas(ms));
                ps2.UseShellExecute = false; ps2.CreateNoWindow = true; ps2.WorkingDirectory = pasta;
                Process.Start(ps2);
            }
            return 0;
        }
        catch (Exception e)
        {
            MessageBox.Show("Não consegui abrir o ROdin:\n" + e.Message, "ROdin", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 2;
        }
    }
}
