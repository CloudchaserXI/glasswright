// Glasswright helper: is there a newer version? The one thing it asks the internet.
//
// Once after it starts and once a day it asks GitHub which release of Glasswright is the latest. It sends nothing about you, your
// PC or your character; as with any page you open, GitHub sees your internet address. It downloads and installs nothing: if there
// is a newer version it says so, and a click opens the download page. The tray icon's menu switches it off.
using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Text.RegularExpressions;
using System.Threading;

static class Update
{
    const string Downloads = "https://cloudchaserxi.com/glasswright/";
    public const string Page = "https://github.com/CloudchaserXI/glasswright/releases/latest";
    static readonly Regex Release = new Regex(@"^https://github\.com/CloudchaserXI/glasswright/releases/tag/v(\d{1,4}\.\d{1,4}\.\d{1,4})$", RegexOptions.IgnoreCase);
    static readonly string Folder = AppDomain.CurrentDomain.BaseDirectory, Off = Path.Combine(Folder, "update checks are off.txt");
    static volatile bool on = !File.Exists(Off);
    static volatile string newer;
    static readonly AutoResetEvent Now = new AutoResetEvent(false);

    public static bool On { get { return on; } }
    public static void Read() { on = !File.Exists(Off); }
    public static string Newer { get { return on ? newer : null; } }       // the version that is out, or null

    public static void Switch()
    {
        on = !on;
        try { if (on) File.Delete(Off); else File.WriteAllText(Off, "The helper does not look for new versions. Switch it back on from the helper's icon, or delete this file while the helper is closed."); }
        catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException)) throw; }        // it holds until the helper closes
        if (on) Now.Set();
    }

    public static void Start()
    {
        var t = new Thread(() =>
        {
            Now.WaitOne(TimeSpan.FromSeconds(15));                         // Windows may still be finding the network
            while (true)
            {
                bool heard = false;
                if (on) heard = Look(Page);
                Now.WaitOne(heard || !on ? TimeSpan.FromDays(1) : TimeSpan.FromHours(1));
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    // GitHub answers that page by pointing at the latest release, so its address is all there is to read.
    static bool Look(string page)
    {
        try
        {
            ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;                                // TLS 1.2, which this compiler has no name for
            var ask = (HttpWebRequest)WebRequest.Create(page);
            ask.Method = "HEAD"; ask.AllowAutoRedirect = false; ask.UserAgent = "Glasswright"; ask.Timeout = 15000;
            using (var answer = (HttpWebResponse)ask.GetResponse())
            {
                string found = Read(answer.Headers["Location"], Mine());
                if (found == null) return false;
                newer = found == "" ? null : found;
                return true;
            }
        }
        catch (WebException) { return false; }                             // no internet, or GitHub is having a day: say nothing
    }

    // The newer version, "" if this one is the latest, or null if the answer is not one of our own releases.
    public static string Read(string address, string mine)
    {
        var m = Release.Match(address ?? "");
        if (!m.Success) return null;
        return new Version(m.Groups[1].Value) > new Version(mine) ? m.Groups[1].Value : "";
    }

    // To see the notice before there is anything newer: a file beside the helper with an older version number in it.
    static string Mine()
    {
        try
        {
            string note = Path.Combine(Folder, "pretend version.txt"), said = File.Exists(note) ? File.ReadAllText(note).Trim() : "";
            if (Regex.IsMatch(said, @"^\d{1,4}\.\d{1,4}\.\d{1,4}$")) return said;
        }
        catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException)) throw; }
        return Strip.Version;
    }

    // Always our own page, never an address that came from anywhere else.
    public static void Open()
    {
        try { Process.Start(Downloads); } catch (System.ComponentModel.Win32Exception) { }
    }
}
