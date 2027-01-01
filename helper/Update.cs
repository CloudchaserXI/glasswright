// Cloudchaser Addons: is there a newer version, and fetching it. The one thing it uses the internet for.
//
// Once after it starts, once a day, when the add-on in the game is newer than itself, and when you choose "Check for updates", it asks GitHub which release is the latest. If there is a newer one it downloads the
// helper from that release, and from nowhere else, checks it against the checksum published there, and keeps it until the game is
// closed (see Home.cs). It sends nothing about you, your PC or your character; as with any page you open, GitHub sees your
// internet address. The tray icon's menu switches all of it off.
#if STORE
// This copy fetches nothing: the Microsoft Store brings its new versions. The switch here is for the add-ons in the game, which it carries with it.
using System;
using System.IO;

static class Update
{
    static readonly string Off = Path.Combine(Home.Folder, "update checks are off.txt");
    static volatile bool on = !File.Exists(Off);
    public static bool On { get { return on; } }
    public static string Newer { get { return null; } }
    public static string Waiting { get { return null; } }
    public static string Told { get { return null; } }
    public static bool Busy { get { return false; } }
    public static void AddOnIs(string version) { }
    public static void Ask() { }
    public static string[] Answer() { return null; }
    public static void Read() { on = !File.Exists(Off); }
    public static void Start() { }
    public static void Switch() { on = !on; try { Setup.Off(!on); } catch (Exception e) { if (!AddOns.Usual(e)) throw; } }
    public static void Open() { Store.Open(Products.On(Products.Glass) ? "https://cloudchaserxi.com/glasswright/" : Products.GuidePage); }
}
#else
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;

static class Update
{
    public const string Page = "https://github.com/CloudchaserXI/glasswright/releases/latest";
    const string Files = "https://github.com/CloudchaserXI/glasswright/releases/download/v";
    static readonly Regex Release = new Regex(@"^https://github\.com/CloudchaserXI/glasswright/releases/tag/v(\d{1,4}\.\d{1,4}\.\d{1,4})$", RegexOptions.IgnoreCase);
    static readonly string Folder = AppDomain.CurrentDomain.BaseDirectory, Off = Path.Combine(Folder, "update checks are off.txt");
    static volatile bool on = !File.Exists(Off);
    static volatile string newer, waiting;
    static readonly AutoResetEvent Now = new AutoResetEvent(false);

    public static bool On { get { return on; } }
    public static void Read() { on = !File.Exists(Off); }
    public static string Newer { get { return on ? newer : null; } }       // the version that is out, or null
    public static string Waiting { get { return on ? waiting : null; } }   // the same, once it is here and only waits for the game to close

    public static void Switch()
    {
        on = !on;
        try { if (on) File.Delete(Off); else File.WriteAllText(Off, "The helper does not look for new versions, so it does not update itself. Switch it back on from the helper's icon, or delete this file while the helper is closed."); }
        catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException)) throw; }        // it holds until the helper closes
        if (on) Now.Set();
    }

    // An add-on that came from CurseForge can be newer than this helper, which then can't wait for tomorrow. Once for each version.
    static string ahead;
    public static void AddOnIs(string version)
    {
        if (version == ahead || newer != null || !Regex.IsMatch(version, @"^\d{1,4}\.\d{1,4}\.\d{1,4}$") || new Version(version) <= new Version(Mine())) return;
        ahead = version;
        Now.Set();
    }

    // "Check for updates" in the menu. The answer is the version that is out, "" for none or null if GitHub did not say, and "coming" if its files have yet to appear.
    static volatile bool asked, busy;
    static volatile string[] answer;
    public static bool Busy { get { return busy; } }
    public static void Ask() { if (busy) return; busy = asked = true; Now.Set(); }
    public static string[] Answer() { var a = answer; answer = null; return a; }

    public static void Start()
    {
        var t = new Thread(() =>
        {
            Now.WaitOne(TimeSpan.FromSeconds(15));                         // Windows may still be finding the network
            while (true)
            {
                bool heard = false, wanted = asked;
                asked = false;
                if (on) heard = Look(Page) && Bring();
                else if (wanted) heard = Look(Page);
                if (wanted) { answer = new[] { heard || newer != null ? newer ?? "" : null, on && newer != null && waiting == null && Home.Here && Fetching && newer != Home.WouldNotStart ? "coming" : "" }; busy = false; }
                Now.WaitOne(heard || !on ? TimeSpan.FromDays(1) : TimeSpan.FromHours(1));
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    // The newer version worth telling about: not one that is still on its way here.
    public static string Told { get { string v = Newer; return v == null || Waiting != null || !Home.Here || !Fetching || v == Home.WouldNotStart ? v : null; } }

    // Until it has gone wrong for six hours there is nothing to bother you with.
    static volatile bool failed;
    static readonly DateTime since = DateTime.UtcNow;
    public static bool Fetching { get { return Parts.Here && !failed; } }

    // Fetches the newer version if there is one. False means: try again in an hour, for the files of a new release take a few minutes to appear.
    static bool Bring()
    {
        string version = newer;
        failed = false;
        if (version == null || version == waiting || !Home.Here || !Parts.Here || version == Home.WouldNotStart) return true;
        try
        {
            waiting = null;
            Directory.CreateDirectory(Home.Shelf);
            Fetch(version, Files, Home.Fresh);
            waiting = version;
            return true;
        }
        catch (Exception e) { if (!(e is WebException || e is InvalidDataException || AddOns.Usual(e))) throw; failed = DateTime.UtcNow - since > TimeSpan.FromHours(6); return false; }
    }

    // Downloads the helper of that version and leaves it at "to", or throws and leaves nothing.
    public static void Fetch(string version, string files, string to)
    {
        string name = "glasswright-helper-" + version + ".zip", from = files + version + "/";
        var sum = Regex.Match(System.Text.Encoding.UTF8.GetString(Get(from + "checksums.txt", 1 << 16)), @"(?m)^([0-9a-f]{64})  " + Regex.Escape(name) + @"\r?$");
        if (!sum.Success) throw new InvalidDataException("no checksum");
        var zip = Get(from + name, 100 << 20);
        using (var sha = SHA256.Create())
            if (BitConverter.ToString(sha.ComputeHash(zip)).Replace("-", "").ToLowerInvariant() != sum.Groups[1].Value) throw new InvalidDataException("not the published file");
        if (File.Exists(to)) File.Delete(to);
        using (var z = new ZipArchive(new MemoryStream(zip)))
        {
            ZipArchiveEntry program = null;                                // named after what it sets up, and the only program in there
            foreach (var e in z.Entries) if (e.FullName.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) { if (program != null) throw new InvalidDataException("two programs in it"); program = e; }
            if (program == null) throw new InvalidDataException("no helper in it");
            using (var s = program.Open()) using (var f = File.Create(to)) s.CopyTo(f);
        }
        Version said;
        if (Takeover.Ours(to, out said) && said.ToString(3) == version) return;
        File.Delete(to);
        throw new InvalidDataException("not that version");
    }

    static byte[] Get(string address, int most)
    {
        ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;
        var ask = (HttpWebRequest)WebRequest.Create(address);
        ask.UserAgent = "CloudchaserAddons"; ask.Timeout = 30000; ask.ReadWriteTimeout = 60000;
        using (var answer = (HttpWebResponse)ask.GetResponse())
        using (var s = answer.GetResponseStream())
        using (var m = new MemoryStream())
        {
            if (answer.ResponseUri.Scheme != ask.RequestUri.Scheme) throw new InvalidDataException("sent somewhere unsafe");       // GitHub keeps the files on another address of its own, but always https
            var part = new byte[65536];
            for (int n; (n = s.Read(part, 0, part.Length)) > 0;) { m.Write(part, 0, n); if (m.Length > most) throw new InvalidDataException("too big"); }
            return m.ToArray();
        }
    }

    // GitHub answers that page by pointing at the latest release, so its address is all there is to read.
    static bool Look(string page)
    {
        try
        {
            ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;                                // TLS 1.2, which this compiler has no name for
            var ask = (HttpWebRequest)WebRequest.Create(page);
            ask.Method = "HEAD"; ask.AllowAutoRedirect = false; ask.UserAgent = "CloudchaserAddons"; ask.Timeout = 15000;
            using (var answer = (HttpWebResponse)ask.GetResponse())
            {
                string found = Read(answer.Headers["Location"], Mine());
                if (found == null) return false;
                newer = found == "" ? null : found;
                if (newer != waiting) waiting = null;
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
        try { Process.Start(Products.On(Products.Glass) ? "https://cloudchaserxi.com/glasswright/" : Products.GuidePage); } catch (System.ComponentModel.Win32Exception) { }
    }
}
#endif
