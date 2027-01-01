// Cloudchaser Addons: taking it off this PC, with nothing left to look for.
//
// Windows' own list of installed apps has it, and the menu of the plane by the clock does the same. What goes: this program and its folder,
// its entries in "Start with Windows", the Start menu and that list, the add-ons it put in the game and the settings the game kept for them,
// and the panel file it put in Downloads. If somebody deletes the folder by hand, the entry in Windows' list still clears the rest.
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

static class Uninstall
{
    const string Key = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Cloudchaser Addons", Run = @"Software\Microsoft\Windows\CurrentVersion\Run", Allowed = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run", Name = "Cloudchaser Addons";
    static readonly string[] Kept = { AddOns.Main, AddOns.Live };                    // the add-ons for which the game keeps a file of settings
    static readonly string PanelNote = Path.Combine(Home.Folder, "panel file.txt");
#if !STORE
    static readonly string Cmd = Path.Combine(Environment.SystemDirectory, "cmd.exe");
#endif

    // Its line in Windows' list. Written each time the program starts, so the version and the game's folder in it are the right ones.
    public static void List()
    {
#if !STORE
        if (!Home.Here || !Home.Ready) return;
        try
        {
            using (var k = Registry.CurrentUser.CreateSubKey(Key))
            {
                string game = Home.GameFolder;
                k.SetValue("DisplayName", Name); k.SetValue("DisplayVersion", Strip.Version); k.SetValue("Publisher", "CloudchaserXI");
                k.SetValue("DisplayIcon", Home.Program); k.SetValue("InstallLocation", Home.Folder); k.SetValue("URLInfoAbout", "https://cloudchaserxi.com/");
                k.SetValue("EstimatedSize", (int)(new FileInfo(Home.Program).Length / 1024), RegistryValueKind.DWord);
                k.SetValue("NoModify", 1, RegistryValueKind.DWord); k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                k.SetValue("UninstallString", "\"" + Cmd + "\" " + Words(AddOns.IsGame(game) ? game : null));
                k.SetValue("QuietUninstallString", "\"" + Home.Program + "\" /uninstall /quiet");
                if (game != null) k.SetValue("Game", game); else k.DeleteValue("Game", false);
            }
        }
        catch (Exception e) { if (!AddOns.Usual(e)) throw; }
#endif
    }
    public static void Unlist() { try { Registry.CurrentUser.DeleteSubKeyTree(Key, false); } catch (Exception e) { if (!AddOns.Usual(e)) throw; } }

#if !STORE
    // Opens the uninstaller. Only if the program is gone does Windows' own command line clear what was left behind, so that nobody is stuck with it.
    static string Words(string game)
    {
        var s = new StringBuilder("/d /c if exist \"" + Home.Program + "\" (start \"\" \"" + Home.Program + "\" /uninstall) else (");
        s.Append("reg delete \"HKCU\\" + Run + "\" /v \"" + Name + "\" /f & reg delete \"HKCU\\" + Allowed + "\" /v \"" + Name + "\" /f & del /q \"" + Home.Menu + "\" & ");
        if (game != null)
        {
            s.Append("for %d in (" + string.Join(" ", AddOns.All.ConvertAll(f => "\"" + Path.Combine(game, "Interface", "AddOns", f) + "\"").ToArray()) + ") do rd /s /q %d & ");
            s.Append("for /d %a in (\"" + Path.Combine(game, "WTF", "Account", "*") + "\") do del /q");
            foreach (var name in Kept) s.Append(" \"%a\\SavedVariables\\" + name + ".lua*\"");
            s.Append(" & ");
        }
        string seen = Home.Seen;
        if (seen != null && seen != game && AddOns.IsGame(seen)) s.Append("rd /s /q \"" + Path.Combine(seen, "Interface", "AddOns", AddOns.Helper) + "\" & ");
        return s.Append("reg delete \"HKCU\\" + Key + "\" /f)").ToString();
    }
#endif
    // From Windows' list: another copy of this program may still be running.
    public static void Asked(bool quiet, Func<int, string> placeOf, Action forget)
    {
        if (!Agreed(quiet)) return;
        using (var setup = new Mutex(false, "GlasswrightSetup"))                      // a set-up that is still at work finishes first
        {
            bool mine; try { mine = setup.WaitOne(10000); } catch (AbandonedMutexException) { mine = true; }
            try { Takeover.Close(placeOf, Home.Program); if (Done(quiet, forget)) Last(quiet); }
            finally { if (mine) setup.ReleaseMutex(); }
        }
    }

#if STORE
    // Windows runs nothing of ours when it takes a Store app off, so the clearing comes first, and then it is asked to take the program too.
    static void Last(bool quiet) { Store.Leave(quiet); }
#else
    static void Last(bool quiet) { Vanish(); }
#endif

    // True if there is nothing in the way, and the person says yes.
    static bool Agreed(bool quiet)
    {
        if (AddOns.Playing()) { if (!quiet) Say("Close World of Warcraft first, then choose this again.", MessageBoxButtons.OK, MessageBoxIcon.Information); return false; }
        return quiet || Say("Take Cloudchaser Addons off this PC?\n\nThis removes the program, its settings" + (Home.GameFolder == null ? "" : ", its add-ons in the game") + " and its Start with Windows entry."
            + (Products.On(Products.Glass) ? "\n\nOne thing is left to you: if you added the panel to a Xeneon Edge, remove it in iCUE." : "") + (Products.On(Products.Quill) ? "\n\nThe guide keeps your ticks: they are saved in your browser." : ""),
            MessageBoxButtons.OKCancel, MessageBoxIcon.Question) == DialogResult.OK;
    }

    static bool Done(bool quiet, Action forget)
    {
        string game = Home.GameFolder;
        for (int i = 0; ; i++) try
        {
            AddOns.Remove(game, Products.Glass); AddOns.Remove(game, Products.Quill);
            if (AddOns.IsGame(game)) Forget(game);
            if (File.Exists(PanelNote))
            {
                foreach (var panel in File.ReadAllLines(PanelNote))
                    if (Path.GetFileName(panel).StartsWith("glasswright-edge-panel-") && panel.EndsWith(".icuewidget") && File.Exists(panel)) File.Delete(panel);
            }
            forget();
            if (i == 0) PhoneWindow.Forget(Home.Program, quiet);
#if !STORE
            using (var k = Registry.CurrentUser.OpenSubKey(Allowed, true)) if (k != null) k.DeleteValue(Name, false);       // Windows' note of whether you had switched that entry off
#endif
            Home.Clear();
            break;
        }
        catch (Exception e)
        {
            if (!AddOns.Usual(e)) throw;
            if (i < 12) { Thread.Sleep(250); continue; }                   // a virus scanner, or the copy that has just closed, can hold on to a file for a moment
            if (!quiet) Say("Some of it is still here:\n" + e.Message + "\n\nTry once more from Windows' Installed apps.", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return false;
        }
        if (!quiet) Say(Home.ByStore ? "Its add-ons and settings are gone. Press OK and the program goes too." : "Cloudchaser Addons is off this PC.", MessageBoxButtons.OK, MessageBoxIcon.Information);
        return true;
    }

    // What the game saved for these add-ons, in each account's folder.
    public static void Forget(string game)
    {
        string accounts = Path.Combine(game, "WTF", "Account");
        if (!Directory.Exists(accounts)) return;
        foreach (var one in Directory.GetDirectories(accounts))
            foreach (var name in Kept)
                foreach (var end in new[] { ".lua", ".lua.bak" }) { string at = Path.Combine(one, "SavedVariables", name + end); if (File.Exists(at)) File.Delete(at); }
    }

    // The panel file, if it was not in Downloads already: that one is taken away again as well.
    public static void Panel(string at, bool ours) { if (ours && Home.Here) try { File.AppendAllText(PanelNote, at + "\r\n"); } catch (Exception e) { if (!AddOns.Usual(e)) throw; } }

#if !STORE
    // A program cannot delete itself while it runs, so Windows' own command line takes this one file and its empty folder a moment later.
    static void Vanish()
    {
        const string words = "/d /v:off /c for /l %i in (1,1,30) do @(del /q \"%GONE%\\" + Home.Exe + "\" & rd \"%GONE%\" & if not exist \"%GONE%\" (exit) else ping -n 2 127.0.0.1)";
        var last = new ProcessStartInfo(Cmd, words) { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Path.GetTempPath() };
        last.EnvironmentVariables["GONE"] = Home.Folder;
        using (Process.Start(last)) { }
    }
#endif
    static DialogResult Say(string words, MessageBoxButtons buttons, MessageBoxIcon icon)
    {
        using (var above = new Form { TopMost = true, ShowInTaskbar = false }) return MessageBox.Show(above, words, Name, buttons, icon);
    }
}
