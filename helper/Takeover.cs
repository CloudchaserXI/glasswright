// Cloudchaser Addons: opening a newer copy replaces the one that is running, wherever each of them lies.
//
// The older one is asked to close, as its own Exit does. Its switches and its place in "Start with Windows" are handed on, so there
// is never a second copy or a second entry. An older copy never replaces a newer one. The old folder is left for you to delete.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Threading;

static class Takeover
{
    [DllImport("user32.dll")] static extern bool PostThreadMessage(uint thread, uint message, IntPtr w, IntPtr l);
    static readonly string[] Switches = { "touch buttons are on.txt", "update checks are off.txt" };

    static readonly Version Mine = Assembly.GetExecutingAssembly().GetName().Version;
    public static bool Ours(string exe, out Version version)
    {
        version = null;
        try
        {
            var about = FileVersionInfo.GetVersionInfo(exe);
            return about.CompanyName == "CloudchaserXI" && (about.ProductName == "Cloudchaser Addons" || about.ProductName == "Glasswright") && Version.TryParse(about.FileVersion, out version);
        }
        catch (IOException) { return false; }
    }

    // Has Windows prepare every part of this program, which fails here and now if this PC lacks something that it needs.
    static void Ready()
    {
        const BindingFlags all = BindingFlags.DeclaredOnly | BindingFlags.Static | BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;
        foreach (var type in Assembly.GetExecutingAssembly().GetTypes())
        {
            if (type.ContainsGenericParameters) continue;
            var parts = new List<MethodBase>(type.GetMethods(all));
            parts.AddRange(type.GetConstructors(all));
            foreach (var part in parts)
                if (!part.IsAbstract && !part.ContainsGenericParameters && part.GetMethodBody() != null) RuntimeHelpers.PrepareMethod(part.MethodHandle);
        }
    }

    // Up to 1.0.3 this program was called Glasswright helper, for Glasswright was all it did.
#if STORE
    static readonly string[] Names = { "CloudchaserAddons" };                 // the copy from the website is left alone
#else
    static readonly string[] Names = { "Cloudchaser Addons", "Glasswright helper" };
#endif
    public static string Program(string folder)
    {
        foreach (var name in Names) if (folder != null && File.Exists(Path.Combine(folder, name + ".exe"))) return Path.Combine(folder, name + ".exe");
        return null;
    }

    // Closes an older helper if one is running. Gives its version, or null if there was none, or it would not go.
    public static string From(Func<int, string> placeOf, out string folder)
    {
        string was = null;
        folder = null;
        foreach (var name in Names)
        foreach (var p in Process.GetProcessesByName(name))
            using (p)
            {
                Version version;
                string exe = p.Id == Process.GetCurrentProcess().Id ? null : placeOf(p.Id);
                if (exe == null || !Ours(exe, out version) || version >= Mine) continue;
                Ready();                                                    // the older one is only closed for one that can run
                if (!Closed(p)) continue;
                was = version.ToString(3); folder = Path.GetDirectoryName(exe);
            }
        return was;
    }

    static bool Closed(Process p)
    {
        try
        {
            foreach (ProcessThread t in p.Threads) PostThreadMessage((uint)t.Id, 0x12, IntPtr.Zero, IntPtr.Zero);       // "quit", which is what Exit sends itself
            if (!p.WaitForExit(4000)) { p.Kill(); return p.WaitForExit(4000); }
            return true;
        }
        catch (InvalidOperationException) { return true; }                  // gone already
        catch (Win32Exception) { return false; }                            // running as administrator
    }

    // Closes the other copies of this very program.
    public static void Close(Func<int, string> placeOf, string program)
    {
        foreach (var p in Process.GetProcessesByName(Names[0]))
            using (p) if (p.Id != Process.GetCurrentProcess().Id && string.Equals(placeOf(p.Id), program, StringComparison.OrdinalIgnoreCase)) Closed(p);
    }

    // What was switched on or off in the old folder. Nothing here is overwritten.
    public static void Settings(string from, string to, bool all = true)
    {
        if (from == null || string.Equals(Path.GetFullPath(from).TrimEnd('\\', '/'), Path.GetFullPath(to).TrimEnd('\\', '/'), StringComparison.OrdinalIgnoreCase)) return;
        foreach (var name in Switches)
            try { if ((all || name == Switches[0]) && File.Exists(Path.Combine(from, name)) && !File.Exists(Path.Combine(to, name))) File.Copy(Path.Combine(from, name), Path.Combine(to, name)); }
            catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException)) throw; }
    }

    // The folder of an older helper that starts with Windows but is not running, or null.
    public static string Startup(string command)
    {
        Version version;
        string exe = (command ?? "").Trim().Trim(new[] { '"' });
        return exe != "" && File.Exists(exe) && Ours(exe, out version) && version < Mine ? Path.GetDirectoryName(exe) : null;
    }
}
