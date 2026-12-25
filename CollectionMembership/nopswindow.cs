using System;
using System.Diagnostics;
using System.Text;

/// <summary>
/// Startet ein PowerShell-Skript ohne sichtbares Fenster.
/// Die Konsole uebergibt einzelne Argumente; jedes wird hier wieder in Anfuehrungszeichen
/// gesetzt, damit ein Collection-Name mit Leerzeichen vollstaendig ankommt.
/// Kompilierung: csc.exe /out:nopswindow.exe nopswindow.cs
/// </summary>
class Program
{
    static void Main(string[] args)
    {
        if (args.Length == 0)
        {
            Console.WriteLine("Usage: nopswindow.exe <script.ps1> [args...]");
            Environment.Exit(1);
        }

        string scriptPath = args[0];

        // Restliche Parameter zusammensetzen
        StringBuilder additionalArgs = new StringBuilder();
        for (int i = 1; i < args.Length; i++)
        {
            additionalArgs.Append(' ');
            additionalArgs.Append(Quote(args[i]));
        }

        ProcessStartInfo psi = new ProcessStartInfo
        {
            FileName = "powershell.exe",
            Arguments = "-ExecutionPolicy Bypass -NonInteractive -File \"" + scriptPath + "\"" + additionalArgs,
            UseShellExecute = false,
            CreateNoWindow = true
        };

        Process.Start(psi);
    }

    // Same as in AZITC-TK-Launcher.cs; Tests\Test-Launcher.ps1 checks both.
    // Switches (-Name) stay bare so PowerShell binds them; everything else is quoted.
    static string Quote(string value)
    {
        if (value.StartsWith("-") && value.IndexOf(' ') < 0)
        {
            return value;
        }
        return "\"" + value.Replace("\"", "\\\"") + "\"";
    }
}
