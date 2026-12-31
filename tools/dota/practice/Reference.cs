// Local build companion for the optional single-player test. No map, assets,
// player executable, or native library are distributed with the project.
using System;
using System.Diagnostics;
using System.IO;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

internal static class Reference
{
    [DllImport(Local.Storm, SetLastError=true, ExactSpelling=true)]
    static extern bool SFileOpenArchive(byte[] path, uint priority, uint flags, out IntPtr archive);
    [DllImport(Local.Storm, SetLastError=true, ExactSpelling=true)]
    static extern bool SFileCreateFile(IntPtr archive, string name, long time, uint length,
        uint locale, uint flags, out IntPtr file);
    [DllImport(Local.Storm, SetLastError=true, ExactSpelling=true)]
    static extern bool SFileWriteFile(IntPtr file, byte[] data, uint bytes, uint compression);
    [DllImport(Local.Storm, SetLastError=true, ExactSpelling=true)]
    static extern bool SFileFinishFile(IntPtr file);
    [DllImport(Local.Storm, SetLastError=true, ExactSpelling=true)]
    static extern bool SFileCloseArchive(IntPtr archive);

    static void Check(bool ok, string step)
    {
        if (!ok) throw new Win32Exception(Marshal.GetLastWin32Error(), step);
    }

    static string Digest(byte[] bytes)
    {
        using (SHA256 h = SHA256.Create())
            return BitConverter.ToString(h.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant();
    }

    static void MakeMap(string fileName, byte[] script)
    {
        byte[] bytes = File.ReadAllBytes(Local.Source);
        if (Digest(bytes) != Local.Expected) throw new InvalidDataException("6.83d map differs from manifest");
        // Only modify this tool's copy. Never overwrite an existing user map.
        string marker = fileName + ".sha256";
        if (File.Exists(fileName) || File.Exists(marker))
        {
            if (!File.Exists(fileName) || !File.Exists(marker) ||
                (File.GetAttributes(fileName) & FileAttributes.ReparsePoint) != 0 ||
                (File.GetAttributes(marker) & FileAttributes.ReparsePoint) != 0 ||
                Digest(File.ReadAllBytes(fileName)) != File.ReadAllText(marker))
                throw new IOException("Unrecognized map in output folder");
        }
        string temporary = Guid.NewGuid().ToString("N") + ".w3x";
        using (FileStream stream = File.Open(temporary, FileMode.CreateNew))
            stream.Write(bytes, 0, bytes.Length);
        try
        {
            AddScript(temporary, script);
            string hash = Digest(File.ReadAllBytes(temporary));
            if (File.Exists(fileName)) File.Replace(temporary, fileName, null);
            else File.Move(temporary, fileName);
            File.WriteAllText(marker, hash);
        }
        finally { if (File.Exists(temporary)) File.Delete(temporary); }
    }

    static void AddScript(string fileName, byte[] script)
    {
        IntPtr archive, file;
        // Both StormLib TCHAR variants accept this ASCII-only local basename.
        Check(SFileOpenArchive(Encoding.ASCII.GetBytes(fileName + "\0\0"), 0, 0, out archive) ||
              SFileOpenArchive(Encoding.Unicode.GetBytes(fileName + "\0"), 0, 0, out archive), "Open practice map");
        try
        {
            Check(SFileCreateFile(archive, "war3map.j", 0, (uint)script.Length, 0, 0x200, out file), "Create practice entry");
            try { Check(SFileWriteFile(file, script, (uint)script.Length, 2), "Write practice entry"); }
            finally { Check(SFileFinishFile(file), "Finish practice entry"); }
        }
        finally { Check(SFileCloseArchive(archive), "Close practice map"); }
    }

    static int Main(string[] args)
    {
        try
        {
            int level;
            bool manual = args.Length >= 3 && args[args.Length - 1] == "--manual";
            int count = args.Length - (manual ? 1 : 0);
            bool buildOnly = count == 3 && args[2] == "--build-only";
            if ((!buildOnly && count != 2) || args[0].Length != 4 ||
                !int.TryParse(args[1], out level) || level < 1 || level > 25)
                throw new ArgumentException("Expected hero id and level 1-25");
            int slot = Array.IndexOf(Local.Roster, args[0]) + 1;
            if (slot < 1) throw new ArgumentException("Hero not in the 6.83d map");
            string home = Path.GetDirectoryName(typeof(Reference).Assembly.Location);
            string installation = Path.GetDirectoryName(Local.Player);
            if (!buildOnly)
            {
                if (!File.Exists(Local.Player)) throw new FileNotFoundException("Warcraft III missing");
                if (Process.GetProcessesByName(Path.GetFileNameWithoutExtension(Local.Player)).Length > 0)
                    throw new IOException("Warcraft III already running");
                home = Path.Combine(installation, "Maps", "D1Lab");
                if ((Directory.CreateDirectory(home).Attributes & FileAttributes.ReparsePoint) != 0)
                    throw new IOException("Unexpected map directory");
            }
            Directory.SetCurrentDirectory(home);
            string body;
            using (StreamReader s = new StreamReader(typeof(Reference).Assembly.GetManifestResourceStream("trial"), Encoding.UTF8))
                body = s.ReadToEnd();
            string[] plan = Local.Levels[slot - 1].Split(' ');
            var skills = new System.Collections.Generic.List<string>();
            for (int i = 0; !manual && i < Math.Min(level, plan.Length); i++)
                if (plan[i] != "_") skills.Add("call SelectHeroSkill(D1LabHero, '" + plan[i] + "')");
            string chosen = body.Replace("D1LAB_LEARN", string.Join("\r\n    ", skills))
                .Replace("D1LAB_SLOT", slot.ToString()).Replace("D1LAB_ID", args[0])
                .Replace("D1LAB_LEVEL", level.ToString());
            const string name = "D1Try.w3x";
            MakeMap(name, Encoding.UTF8.GetBytes(chosen));
            string output = Path.Combine(home, name);
            if (buildOnly) { Console.WriteLine(output); return 0; }
            // 1.27a loads a short, installation-relative map name directly.
            ProcessStartInfo start = new ProcessStartInfo(Local.Player, @"-loadfile Maps\D1Lab\D1Try.w3x -window -nosound");
            start.WorkingDirectory = installation;
            start.UseShellExecute = false;
            using (Process game = Process.Start(start)) Console.WriteLine(game.Id);
            return 0;
        }
        catch (Exception error)
        {
            Console.Error.WriteLine(error.Message);
            return 1;
        }
    }
}
