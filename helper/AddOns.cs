// Cloudchaser Addons: the add-ons in the game's own AddOns folder.
//
// They are put there when you say so in the set-up window, and brought up to date later while the game is closed. Only four folders are
// ever written to: Glasswright's three, and the small one that lets the Quill & Compass guide follow you. Only what is switched on is there. A folder you have deleted stays deleted, a newer one is never replaced by an older
// one, and the Touch add-on is never added to a set that came without it unless you switch Touch buttons on.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Text.RegularExpressions;
using Microsoft.Win32;

static class AddOns
{
    // The last version in which the add-ons themselves changed. Anything from here on works with this helper, whatever number it carries,
    // so add-ons that came from CurseForge are left alone until there is something in it for them. In 1.1.1 the strip
    // became tall enough to be read where Windows draws a border over the edge of the game.  1.2.0 brought flights, dungeons and the clock. 1.2.1 knows the wing you are in.
    public const string Changed = "1.2.1", ChangedForQuill = "1.2.0";
    public const string Main = "Glasswright", Touch = "Glasswright_Touch", Live = "QuillCompass_Live";
    static readonly string[] Glass = { Main, "Glasswright_Polestar", Touch }, Quill = { Live };
    public static readonly List<string> All = new List<string> { Main, "Glasswright_Polestar", Touch, Live };
    static string[] Of(string product) { return product == Products.Quill ? Quill : Glass; }
    static List<string> Ours
    {
        get
        {
            var all = new List<string>();
            foreach (var product in new[] { Products.Glass, Products.Quill }) if (Products.On(product)) all.AddRange(Of(product));
            return all;
        }
    }
    // With both switched on, Glasswright's strip carries the guide's facts too, so it has to be new enough for either.
    static Version Needed(string folder)
    {
        Version glass = new Version(Changed), quill = new Version(ChangedForQuill);
        return folder == Live ? quill : Products.On(Products.Quill) && quill > glass ? quill : glass;
    }
    static readonly string[] Games = { "Wow", "WowClassic", "WowT", "WowB" };

    public static bool Playing()
    {
        bool any = false;
        foreach (var name in Games) foreach (var p in Process.GetProcessesByName(name)) using (p) any = true;
        return any;
    }

    // ---------------------------------------------------------------- where the game is
    public static bool IsGame(string folder)
    {
        try
        {
            return !string.IsNullOrEmpty(folder) && string.Equals(new DirectoryInfo(folder).Name, "_forever_", StringComparison.OrdinalIgnoreCase)
                && (Directory.Exists(Path.Combine(folder, "Interface")) || Directory.GetFiles(folder, "Wow*.exe").Length > 0);
        }
        catch (Exception e) { if (!Usual(e)) throw; return false; }
    }

    // From the game's folder, the one above it, or the one beside it: the folder that Forever is in, or null.
    public static string Near(string place)
    {
        try
        {
            for (var at = string.IsNullOrEmpty(place) ? null : new DirectoryInfo(place.Trim().Trim(new[] { '"' })); at != null; at = at.Parent)
                foreach (var one in new[] { at.FullName, Path.Combine(at.FullName, "_forever_"), Path.Combine(at.FullName, "World of Warcraft", "_forever_") })
                    if (IsGame(one)) return one;
        }
        catch (Exception e) { if (!Usual(e)) throw; }
        return null;
    }

    // Where Blizzard's installer noted it, then the usual places on each drive.
    public static string Find()
    {
        foreach (var view in new[] { RegistryView.Registry32, RegistryView.Registry64 })
            try
            {
                using (var all = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view))
                {
                    using (var k = all.OpenSubKey(@"SOFTWARE\Blizzard Entertainment\World of Warcraft"))
                    {
                        string found = Near(k == null ? null : k.GetValue("InstallPath") as string);
                        if (found != null) return found;
                    }
                    using (var list = all.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"))
                        if (list != null) foreach (var name in list.GetSubKeyNames())
                                if (name.StartsWith("World of Warcraft", StringComparison.OrdinalIgnoreCase))
                                    using (var k = list.OpenSubKey(name))
                                    {
                                        string found = Near(k == null ? null : k.GetValue("InstallLocation") as string);
                                        if (found != null) return found;
                                    }
                }
            }
            catch (Exception e) { if (!Usual(e)) throw; }
        foreach (var drive in DriveInfo.GetDrives())
        {
            if (drive.DriveType != DriveType.Fixed || !drive.IsReady) continue;
            foreach (var place in new[] { "World of Warcraft", @"Program Files (x86)\World of Warcraft", @"Program Files\World of Warcraft", @"Games\World of Warcraft", @"Blizzard\World of Warcraft", @"Battle.net\World of Warcraft" })
            {
                string folder = Path.Combine(drive.RootDirectory.FullName, place, "_forever_");
                if (IsGame(folder)) return folder;
            }
        }
        return null;
    }

    // ---------------------------------------------------------------- what is there, and bringing it up to date
    static string In(string game, string folder) { return Path.Combine(game, "Interface", "AddOns", folder); }
    public static bool Has(string game, string folder) { return File.Exists(Path.Combine(In(game, folder), folder + ".toc")); }

    static Version Number(string game, string folder)
    {
        var m = Regex.Match(File.ReadAllText(Path.Combine(In(game, folder), folder + ".toc")), @"(?m)^## Version: (\d+\.\d+\.\d+)\s*$");
        return m.Success ? new Version(m.Groups[1].Value) : new Version(0, 0, 0);
    }
    // A folder that is a link to somewhere else is somebody's own arrangement.
    static bool Linked(string game, string folder) { return (File.GetAttributes(In(game, folder)) & FileAttributes.ReparsePoint) != 0; }

    // The folders of what is switched on that are there, and older than the add-ons this helper needs.
    public static List<string> Behind(string game)
    {
        var old = new List<string>();
        if (IsGame(game)) foreach (var folder in Ours) if (Has(game, folder) && !Linked(game, folder) && Number(game, folder) < Needed(folder)) old.Add(folder);
        return old;
    }

    // The folders of what is switched on that carry this very version: a download opened again over the same version writes them afresh.
    public static List<string> Level(string game)
    {
        var same = new List<string>();
        if (IsGame(game)) foreach (var folder in Ours) if (Has(game, folder) && !Linked(game, folder) && Number(game, folder) == new Version(Strip.Version)) same.Add(folder);
        return same;
    }

    // The folders to write when you ask for the add-ons: all of them the first time. Afterwards only what is missing or old.
    public static List<string> Wanted(string game, bool touch)
    {
        var list = Behind(game);
        bool had = Has(game, Main);
        foreach (var folder in Ours) if (!Has(game, folder) && (folder != Touch || !had || touch)) list.Add(folder);
        return list;
    }

    // Writes them, keeping what was there under "keep". If anything goes wrong, everything is put back as it was.
    public static void Put(string game, ICollection<string> folders, string keep)
    {
        if (folders.Count == 0) return;
        var written = new List<KeyValuePair<string, string>>();                // the file, and its old copy or null
        try
        {
            if (Directory.Exists(keep)) Directory.Delete(keep, true);
            foreach (var file in Parts.AddOns())
            {
                string name = file.Key.Replace('/', Path.DirectorySeparatorChar);
                if (!folders.Contains(file.Key.Split('/')[0]) || name.Contains("..") || Path.IsPathRooted(name)) continue;
                string at = Path.Combine(game, "Interface", "AddOns", name), old = null;
                Directory.CreateDirectory(Path.GetDirectoryName(at));
                if (File.Exists(at)) { old = Path.Combine(keep, name); Directory.CreateDirectory(Path.GetDirectoryName(old)); File.Copy(at, old, true); }
                written.Add(new KeyValuePair<string, string>(at, old));
                File.WriteAllBytes(at, file.Value);
            }
        }
        catch (Exception e)
        {
            if (!Usual(e)) throw;
            foreach (var one in written)
                try { if (one.Value == null) File.Delete(one.Key); else File.Copy(one.Value, one.Key, true); }
                catch (Exception f) { if (!Usual(f)) throw; }
            throw;
        }
    }

    public static void Remove(string game, string product)
    {
        if (IsGame(game)) foreach (var folder in Of(product)) if (Has(game, folder) && !Linked(game, folder)) Directory.Delete(In(game, folder), true);
    }

    public static bool Usual(Exception e) { return e is IOException || e is UnauthorizedAccessException || e is System.Security.SecurityException || e is ArgumentException || e is NotSupportedException; }
}
