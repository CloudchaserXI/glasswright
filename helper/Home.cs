// Cloudchaser Addons: where it lives, and how one version makes way for the next.
//
// It lives in one folder of your Windows profile, AppData\Local\Cloudchaser Addons, so updates and "Start with Windows" always know where it is.
// The old version stays until the new one answers. If the new one will not run, the old one is put back and opened again.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Threading;

static class Home
{
    public const string Exe = "Cloudchaser Addons.exe";
#if STORE
    public static readonly string Folder = Store.Folder(), Data = Folder, Program = System.Windows.Forms.Application.ExecutablePath;
    public static readonly bool ByStore = true;
#else
    public static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Cloudchaser Addons");
    public static readonly string Data = System.Windows.Forms.Application.StartupPath, Program = Path.Combine(Folder, Exe);       // Data: the switches and pictures, beside whichever copy is running
    public static readonly bool ByStore = false;
#endif
    public static readonly string Shelf = Path.Combine(Folder, "update"), Fresh = Path.Combine(Shelf, "new.exe"), Before = Path.Combine(Shelf, "before.exe");
    static readonly string SetUp = Path.Combine(Folder, "set up.txt"), Game = Path.Combine(Folder, "game folder.txt"), Refused = Path.Combine(Folder, "would not start.txt"), SeenNote = Path.Combine(Folder, "game seen.txt");
    public static readonly string Menu = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Cloudchaser Addons.lnk");

#if STORE
    public static bool Here { get { return true; } }
#else
    public static bool Here { get { return string.Equals(AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\'), Folder, StringComparison.OrdinalIgnoreCase); } }
#endif
    public static bool Ready { get { return File.Exists(SetUp) && File.Exists(Program); } }

    // Your Downloads folder, wherever you keep it: where a file dialog looks first.
    [System.Runtime.InteropServices.DllImport("shell32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] static extern int SHGetKnownFolderPath([System.Runtime.InteropServices.MarshalAs(System.Runtime.InteropServices.UnmanagedType.LPStruct)] Guid id, uint flags, IntPtr token, out IntPtr path);
    public static string Downloads
    {
        get
        {
            IntPtr at;
            if (SHGetKnownFolderPath(new Guid("374DE290-123F-4565-9164-39C4925E467B"), 0, IntPtr.Zero, out at) != 0) return Folder;
            string folder = System.Runtime.InteropServices.Marshal.PtrToStringUni(at);
            System.Runtime.InteropServices.Marshal.FreeCoTaskMem(at);
            return Directory.Exists(folder) ? folder : Folder;
        }
    }

    static string Note(string file) { try { return File.Exists(file) ? File.ReadAllText(file).Trim() : null; } catch (Exception e) { if (!AddOns.Usual(e)) throw; return null; } }
    static void Note(string file, string words) { if (words != null) File.WriteAllText(file, words); else if (File.Exists(file)) File.Delete(file); }

    // The game's folder, if you asked for the add-ons to be looked after. Null if you did not.
    public static string GameFolder { get { return Note(Game); } }
    public static void Chosen(string game) { Directory.CreateDirectory(Folder); Note(Game, game); Note(SetUp, "Cloudchaser Addons was set up here. To take it off this PC, right-click the plane by the clock and choose Remove Cloudchaser Addons."); }

    // Where the folder with this helper's version is (see AddOns.Word). You may have put the add-on in yourself, and then the line above is null.
    public static string Seen { get { return Note(SeenNote); } set { if (Seen != value) { Note(SeenNote, value); Uninstall.List(); } } }

    public static string WouldNotStart { get { return Note(Refused); } }

    // Puts the program at "fresh" in place of the one in the home folder and opens it. True once it answers. Otherwise all is as it was, but closed.
    public static bool Over(string fresh, string version, string words)
    {
        string failed = null;
        Process child = null;
        Directory.CreateDirectory(Shelf);
        if (File.Exists(Before)) File.Delete(Before);
        bool had = File.Exists(Program);
        if (had) File.Move(Program, Before);                                 // Windows lets a running program be moved, only not overwritten
        try
        {
            File.Move(fresh, Program);
            child = Process.Start(new ProcessStartInfo(Program, words + " /watched") { UseShellExecute = false, WorkingDirectory = Folder });
            for (var clock = Stopwatch.StartNew(); clock.Elapsed < TimeSpan.FromSeconds(30);)
            {
                if (Answers(version)) { Note(Refused, null); return true; }
                if (child.WaitForExit(250)) break;
            }
            failed = "it did not start";
        }
        catch (Win32Exception e) { failed = e.Message; }                     // Windows, or a virus scanner, would not have it
        catch (IOException e) { failed = e.Message; }
        catch (UnauthorizedAccessException e) { failed = e.Message; }
        if (child != null) try { if (!child.HasExited) { child.Kill(); child.WaitForExit(5000); } } catch (InvalidOperationException) { } catch (Win32Exception) { }
        for (int i = 0; ; i++)
            try { if (File.Exists(Program)) File.Delete(Program); if (had) File.Move(Before, Program); break; }
            catch (Exception e) { if (!AddOns.Usual(e) || i == 20) throw; Thread.Sleep(250); }
        try { Note(Refused, version); } catch (Exception e) { if (!AddOns.Usual(e)) throw; }
        Why = failed;
        return false;
    }
    public static string Why;

    static bool Answers(string version)
    {
        try
        {
            var ask = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + Server.Port + "/glasswright");
            ask.Proxy = null; ask.Timeout = 1000;
            using (var answer = ask.GetResponse())
            using (var r = new StreamReader(answer.GetResponseStream())) return r.ReadToEnd().Contains("\"helper\":\"" + version + "\"");
        }
        catch (WebException) { return false; }
        catch (IOException) { return false; }
    }

    // An entry in the Start menu, so it can be found again after it has been closed.
    public static void Shortcut()
    {
        try
        {
            var type = Type.GetTypeFromProgID("WScript.Shell");
            object shell = Activator.CreateInstance(type), link = type.InvokeMember("CreateShortcut", System.Reflection.BindingFlags.InvokeMethod, null, shell, new object[] { Menu });
            link.GetType().InvokeMember("TargetPath", System.Reflection.BindingFlags.SetProperty, null, link, new object[] { Program });
            link.GetType().InvokeMember("Save", System.Reflection.BindingFlags.InvokeMethod, null, link, null);
        }
        catch (Exception) { }                                                // Windows can have scripting switched off: it is only a convenience
    }

    // Everything but this program itself, which cannot delete itself while it runs.
    public static void Clear()
    {
        foreach (var file in Directory.GetFiles(Folder)) if (!string.Equals(Path.GetFileName(file), Exe, StringComparison.OrdinalIgnoreCase)) File.Delete(file);
        foreach (var name in new[] { "update", "game pictures", "add-ons before" }) { string at = Path.Combine(Folder, name); if (Directory.Exists(at)) Directory.Delete(at, true); }
#if !STORE
        if (File.Exists(Menu)) File.Delete(Menu);
        Uninstall.Unlist();
#endif
    }
}
