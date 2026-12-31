// Local build companion for the optional single-player test. No map, assets,
// player executable, or native library are distributed with the project.
using System;
using System.Diagnostics;
using System.IO;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Collections.Generic;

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

    static List<string> Learn(int hero, int level, bool manual, string custom)
    {
        var calls = new List<string>();
        if (custom == null)
        {
            string[] plan = Local.Levels[hero].Split(' ');
            for (int i = 0; !manual && i < Math.Min(level, plan.Length); i++)
                if (plan[i] != "_") calls.Add(plan[i]);
        }
        else
        {
            string[] nums = custom.Split(',');
            string[] rules = Local.Skills[hero].Split(' ');
            if (nums.Length != 5 || !manual) throw new ArgumentException("Expected 5 manual skill ranks");
            for (int j = 0; j < nums.Length; j++)
            {
                int n;
                if (!int.TryParse(nums[j], out n) || n < 0 || n > level - calls.Count)
                    throw new ArgumentException("Illegal skill points");
                string[] entry = rules[j].Split(':');
                if (n > int.Parse(entry[3]) || (n > 0 && int.Parse(entry[1]) + int.Parse(entry[2]) * (n - 1) > level))
                    throw new ArgumentException("Illegal skill rank");
                for (int k = 0; k < n; k++) calls.Add(entry[0]);
            }
        }
        return calls;
    }

    static readonly Dictionary<string, string> ItemMap = new Dictionary<string, string> {
        {"boots", "udg_ItemIdx_BootsOfSpeed"}, {"wand", "udg_ItemIdx_MagicWand"},
        {"bracer", "udg_ItemIdx_Bracer"}, {"phase", "udg_ItemIdx_PhaseBoots"},
        {"treads", "udg_ItemIdx_PowerTreadsStr"}, {"arcane", "udg_ItemIdx_ArcaneBoots"},
        {"hood", "udg_ItemIdx_HoodOfDefiance"}, {"blademail", "udg_ItemIdx_BladeMail"},
        {"vanguard", "udg_ItemIdx_VanguardMelee"}, {"blink", "udg_ItemIdx_BlinkDagger"},
        {"force", "udg_ItemIdx_ForceStaff"}, {"mek", "udg_ItemIdx_Mekansm"},
        {"dagon", "udg_ItemIdx_Dagon1"}, {"dagon5", "udg_ItemIdx_Dagon5"},
        {"maelstrom", "udg_ItemIdx_Maelstrom"}, {"eul", "udg_ItemIdx_EulsScepter"},
        {"diffusal", "udg_ItemIdx_DiffusalBlade1"}, {"pipe", "udg_ItemIdx_PipeOfInsight"},
        {"bkb", "udg_ItemIdx_BlackKingBar10"}, {"deso", "udg_ItemIdx_StygianDesolator"},
        {"orchid", "udg_ItemIdx_OrchidMalevolence"}, {"scepter", "udg_ItemIdx_AghanimsScepterBasic"},
        {"bfury", "udg_ItemIdx_BattleFury"}, {"ethereal", "udg_ItemIdx_EtherealBlade"},
        {"shiva", "udg_ItemIdx_ShivasGuard"}, {"linken", "udg_ItemIdx_LinkensSphere"},
        {"refresher", "udg_ItemIdx_RefresherOrb"}, {"heart", "udg_ItemIdx_HeartOfTarrasque"},
        {"hex", "udg_ItemIdx_GuinsoosScythe"}, {"mjollnir", "udg_ItemIdx_Mjollnir"},
        {"daedalus", "udg_ItemIdx_BurizaDoKyanon"}, {"butterfly", "udg_ItemIdx_ButterflyActive"},
        {"satanic", "udg_ItemIdx_Satanic"}
    };

    static int Main(string[] args)
    {
        try
        {
            int level;
            if (args.Length < 2 || args[0].Length != 4 ||
                !int.TryParse(args[1], out level) || level < 1 || level > 25)
                throw new ArgumentException("Expected hero id and level 1-25");
            int slot = Array.IndexOf(Local.Roster, args[0]) + 1;
            if (slot < 1) throw new ArgumentException("Hero not in the 6.83d map");
            string target = "H000", gap = "450", custom = null, extraItems = null;
            int souls = 0;
            var flags = new HashSet<string>();
            for (int j = 2; j < args.Length; j++)
            {
                string[] arg = args[j].Split('=');
                if (!flags.Add(arg[0])) throw new ArgumentException("Duplicate option");
                if (arg.Length == 1 && Array.IndexOf(new [] { "--build-only", "--manual", "--staff",
                        "--pack", "--counter", "--night", "--immune" }, arg[0]) >= 0) continue;
                if (arg.Length != 2) throw new ArgumentException("Invalid option");
                switch (arg[0])
                {
                    case "--target": target = arg[1]; break;
                    case "--gap": gap = arg[1]; break;
                    case "--skills": custom = arg[1]; break;
                    case "--items": extraItems = arg[1]; break;
                    case "--souls":
                        if (!int.TryParse(arg[1], out souls) || souls < 0 || souls > 36)
                            throw new ArgumentException("Illegal soul count");
                        break;
                    default: throw new ArgumentException("Unrecognized option");
                }
            }
            if (Array.IndexOf(Local.Roster, target) < 0 || (gap != "200" && gap != "450" && gap != "700"))
                throw new ArgumentException("Invalid target or distance");
            bool buildOnly = flags.Contains("--build-only");
            var learned = Learn(slot - 1, level, flags.Contains("--manual"), custom);
            int necro = learned.FindAll(k => k == "A0BR").Count;
            if (souls > 0 && (necro == 0 || souls > 8 + 7 * necro))
                throw new ArgumentException("Soul count exceeds Necromastery");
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
            var itemCalls = new List<string>();
            if (!string.IsNullOrEmpty(extraItems))
            {
                foreach (string rawId in extraItems.Split(','))
                {
                    string id = rawId.Trim();
                    if (id.Length == 0) continue;
                    string idxName;
                    if (!ItemMap.TryGetValue(id, out idxName))
                        throw new ArgumentException("Unknown item: " + id);
                    if (itemCalls.Count < 6)
                        itemCalls.Add("call D1LabGiveItem(" + idxName + ")");
                }
            }
            var skills = learned.ConvertAll(k => "call SelectHeroSkill(D1LabHero, '" + k + "')");
            string chosen = body.Replace("D1LAB_LEARN", string.Join("\r\n    ", skills))
                .Replace("D1LAB_ITEMS", string.Join("\r\n    ", itemCalls))
                .Replace("D1LAB_SLOT", slot.ToString()).Replace("D1LAB_ID", args[0])
                .Replace("D1LAB_TARGET", target).Replace("D1LAB_GAP", gap)
                .Replace("D1LAB_SOULS", souls.ToString())
                .Replace("D1LAB_LEVEL", level.ToString());
            foreach (string flag in new [] { "staff", "pack", "counter", "immune", "night" })
                chosen = chosen.Replace("D1LAB_" + flag.ToUpperInvariant(), flags.Contains("--" + flag) ? "true" : "false");
            if (chosen.Contains("D1LAB_")) throw new InvalidDataException("Unresolved trial parameter");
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
