// Cloudchaser Addons: the pages, the Edge Panel and the add-ons travel inside this one program, so there is one thing to download and
// one file to replace when a new version comes. A copy built without them (see build.cmd) reads the "panel" folder beside it instead.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Reflection;

static class Parts
{
    static readonly object One = new object();
    static readonly Dictionary<string, byte[]> Pages = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase);
    static readonly Assembly Me = Assembly.GetExecutingAssembly();

    public static readonly bool Here = Array.IndexOf(Me.GetManifestResourceNames(), "edge.zip") >= 0;

    // The picture of each product for the set-up window, and the program's own icon.
    public static System.Drawing.Image Picture(string name)
    {
        using (var s = Me.GetManifestResourceStream(name + ".png")) return s == null ? null : new System.Drawing.Bitmap(s);
    }
    public static System.Drawing.Icon Icon()
    {
        using (var s = Me.GetManifestResourceStream("icon.ico")) return s == null ? null : new System.Drawing.Icon(s, System.Windows.Forms.SystemInformation.SmallIconSize);
    }

    static byte[] Raw(string name)
    {
        using (var s = Me.GetManifestResourceStream(name)) return All(s);
    }
    static byte[] All(Stream s)
    {
        using (var m = new MemoryStream()) { s.CopyTo(m); return m.ToArray(); }
    }
    static IEnumerable<KeyValuePair<string, byte[]>> Inside(string name)
    {
        using (var z = new ZipArchive(Me.GetManifestResourceStream(name)))
            foreach (var e in z.Entries)
                if (!e.FullName.EndsWith("/"))
                    using (var s = e.Open()) yield return new KeyValuePair<string, byte[]>(e.FullName, All(s));
    }

    // One of the Companion's files, such as "scripts/main.js", or null.
    public static byte[] Page(string name)
    {
        lock (One)
        {
            if (Pages.Count == 0)
                foreach (var zip in new[] { "edge.zip", "tall.zip" })
                    foreach (var file in Inside(zip)) Pages[file.Key] = file.Value;
            byte[] found;
            return Pages.TryGetValue(name, out found) ? found : null;
        }
    }

    // The add-on files, by their place in the game's AddOns folder.
    public static IEnumerable<KeyValuePair<string, byte[]>> AddOns() { return Inside("addons.zip"); }

    // The Edge Panel as the one file that iCUE imports.
    public static string EdgeFile(string folder) { return Path.Combine(folder, "glasswright-edge-panel-" + Strip.Version + ".icuewidget"); }
    public static string EdgePanel(string folder)
    {
        string at = EdgeFile(folder);
        var file = Raw("edge.zip");
        if (!File.Exists(at) || new FileInfo(at).Length != file.Length) File.WriteAllBytes(at, file);
        return at;
    }
}
