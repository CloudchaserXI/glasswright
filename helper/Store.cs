// Cloudchaser Addons, the Microsoft Store's copy. Built only with /define:STORE (see build-store.cmd).
//
// Windows keeps this copy's program where nothing can change it, starts it, updates it and takes it off again. So here the program
// never fetches anything, writes nothing to the registry, and keeps its few files in the folder Windows gives each app.
#if STORE
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;
using Windows.ApplicationModel;
using Windows.ApplicationModel.Activation;
using Windows.Foundation;

static class Store
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetCurrentPackageFamilyName(ref int length, StringBuilder name);

    // The folder that Windows removes together with the app.
    public static string Folder()
    {
        var name = new StringBuilder(256);
        int length = name.Capacity;
        if (GetCurrentPackageFamilyName(ref length, name) != 0) throw new InvalidOperationException("open it from the Start menu");
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Packages", name.ToString(), "LocalState");
    }

    // ---------------------------------------------------------------- "Start with Windows", which Windows itself looks after
    static T Wait<T>(IAsyncOperation<T> work)
    {
        for (int i = 0; work.Status == AsyncStatus.Started && i < 500; i++) Thread.Sleep(10);
        return work.GetResults();
    }
    static StartupTask Task() { return Wait(StartupTask.GetAsync("CloudchaserAddons")); }
    public static bool Starts { get { try { var s = Task().State; return s == StartupTaskState.Enabled || s == StartupTaskState.EnabledByPolicy; } catch (Exception) { return false; } } }
    public static void Start(bool on)
    {
        var task = Task();
        if (!on) { task.Disable(); return; }
        if (task.State == StartupTaskState.Disabled) Wait(task.RequestEnableAsync());
        // Switched off in Windows' own settings, only you can switch it on again, and only there.
        else if (task.State == StartupTaskState.DisabledByUser && Open("ms-settings:startupapps"))
            MessageBox.Show("Windows has this switched off. Switch on Cloudchaser Addons in the window that has just opened.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information);
    }
    public static bool ByWindows { get { try { var how = AppInstance.GetActivatedEventArgs(); return how != null && how.Kind == ActivationKind.StartupTask; } catch (Exception) { return false; } } }

    public static bool Open(string place) { try { Process.Start(place); return true; } catch (System.ComponentModel.Win32Exception) { return false; } }

    // ---------------------------------------------------------------- the copy from the website, if that is here already
    // Both would answer at the same place, so there is only ever one. This one never touches the other: it says so and closes.
    public static bool Another(Func<int, string> placeOf)
    {
        string at = null;
        foreach (var name in new[] { "Cloudchaser Addons", "Glasswright helper" })
            foreach (var p in Process.GetProcessesByName(name)) using (p) at = at ?? placeOf(p.Id);
        string set = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Cloudchaser Addons", "Cloudchaser Addons.exe");
        if (at == null && File.Exists(set)) at = set;
        if (at == null)
            using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run"))
                foreach (var name in new[] { "Cloudchaser Addons", "Glasswright helper" })
                {
                    string exe = ((k == null ? null : k.GetValue(name) as string) ?? "").Trim().Trim('"');
                    if (at == null && exe != "" && File.Exists(exe)) at = exe;
                }
        if (at == null) return false;
        bool listed = string.Equals(at, set, StringComparison.OrdinalIgnoreCase);
        MessageBox.Show("The copy from the website is already on this PC:\n" + at + "\n\n" + (listed ? "Uninstall it first in Windows' Installed apps, which opens next." : "Right-click the plane by the clock, switch off Start with Windows and choose Exit. Then delete that folder.")
            + "\n\nAfter that, open this one again.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information);
        if (listed) Open("ms-settings:appsfeatures");
        return true;
    }

    // Asks Windows to take this app off, which closes it. If that does not work, Windows' own list is opened instead.
    public static void Leave(bool quiet)
    {
        try
        {
            var work = new Windows.Management.Deployment.PackageManager().RemovePackageAsync(Package.Current.Id.FullName);
            for (int i = 0; work.Status == AsyncStatus.Started && i < 300; i++) Thread.Sleep(100);
        }
        catch (Exception) { }
        if (quiet) return;
        MessageBox.Show("Windows did not take the program off. Its list of installed apps opens next: choose Uninstall beside Cloudchaser Addons.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information);
        Open("ms-settings:appsfeatures");
    }

    // ---------------------------------------------------------------- the first time. True if it is set up now.
    public static bool Edge;                               // chosen just now: the panel file is shown instead of a window
    public static bool First(bool quiet)
    {
        bool first;
        using (new Mutex(true, "GlasswrightSetup", out first))
        {
            if (!first) return false;
            string game = AddOns.Find();
            bool glass = true, quill = true, update = true, start = false;               // only for a test, which answers no questions
            if (!quiet)
                using (var ask = new Setup.Question(null, game, true, true, false, "Set up", true))
                {
                    if (ask.ShowDialog() != DialogResult.OK) return false;
                    game = ask.Game; update = ask.Update; start = ask.Start; glass = ask.Glass; quill = ask.Quill; Edge = ask.Edge;
                }
            Directory.CreateDirectory(Home.Folder);
            Setup.Off(!update);
            if (glass) Products.Set(Products.Glass, true);
            if (quill) Products.Set(Products.Quill, true);
            Home.Chosen(game);
            if (start) try { Start(true); } catch (Exception e) { if (!(e is COMException || AddOns.Usual(e))) throw; }
            string problem = game == null ? null : Setup.Put(game, false);
            if (!quiet) Setup.Tell("Cloudchaser Addons", game, problem);
            return true;
        }
    }
}
#endif
