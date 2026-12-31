// Cloudchaser Addons: the map and item pictures, as PNG. Each is read once from the player's own install and then kept
// in "game pictures" beside this program. Delete that folder at any time; it is made again when needed.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public sealed class Art
{
    readonly string folder;
    readonly object gate = new object();
    readonly HashSet<int> missing = new HashSet<int>();
    DateTime missingSince = DateTime.MinValue;
    GameFiles files;
    string gameFolder;
    public string Fault;                                   // why the last picture could not be read, for the tray menu

    public Art(string folder) { this.folder = folder; }

    // Shown before, so already made. The panel remembers its maps and may ask for these at once.
    public bool Kept(int file) { return File.Exists(Path.Combine(folder, file + ".png")); }

    public byte[] Png(int file, string game)
    {
        if (game == null) { Fault = "the game's folder was not found"; return null; }
        lock (gate)
        {
            try
            {
                if (game != gameFolder) { files = new GameFiles(game, folder); gameFolder = game; missing.Clear(); }
                string kept = Path.Combine(folder, file + ".png");
                if (File.Exists(kept)) return File.ReadAllBytes(kept);
                // The game fetches some files as it goes, so what was missing is looked for again every minute.
                if ((DateTime.UtcNow - missingSince).TotalSeconds > 60) { missing.Clear(); files.Forget(); missingSince = DateTime.UtcNow; }
                if (missing.Contains(file)) return null;
                var raw = files.Read(file);
                if (raw == null) { missing.Add(file); Fault = "a picture is not on this PC yet"; return null; }
                var png = Encode(raw);
                Directory.CreateDirectory(folder);
                File.WriteAllBytes(kept, png);
                Fault = null;
                return png;
            }
            catch (Exception e) { missing.Add(file); Fault = e.Message; return null; }
        }
    }

    static byte[] Encode(byte[] blp)
    {
        int w, h;
        var pixels = Blp.Read(blp, out w, out h);
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        using (var to = new MemoryStream())
        {
            var d = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(pixels, 0, d.Scan0, pixels.Length);
            b.UnlockBits(d);
            b.Save(to, ImageFormat.Png);
            return to.ToArray();
        }
    }
}
