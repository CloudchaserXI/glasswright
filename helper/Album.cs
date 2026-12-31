// Cloudchaser Addons: keeps a picture of the panel. The panel draws it itself, from what it is showing, and hands it over; nothing is taken off the
// screen. It goes into a folder of its own among your pictures. Those are yours, so the uninstaller leaves them.
using System;
using System.IO;

public static class Album
{
    public const int Most = 24 * 1024 * 1024;
    public static string Folder;                                   // only the tests set this
    static readonly object one = new object();

    // The name of the new file, or null if that was no picture.
    public static string Keep(byte[] png, DateTime now)
    {
        byte[] start = { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A };
        if (png == null || png.Length < 100) return null;
        for (int i = 0; i < start.Length; i++) if (png[i] != start[i]) return null;
        string mine = Environment.GetFolderPath(Environment.SpecialFolder.MyPictures);
        if (mine == "") mine = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
        string folder = Folder ?? Path.Combine(mine, "Glasswright"), name = "Glasswright " + now.ToString("yyyy-MM-dd HH.mm.ss"), file;
        lock (one)
        {
            Directory.CreateDirectory(folder);
            file = Path.Combine(folder, name + ".png");
            for (int n = 2; File.Exists(file); n++) file = Path.Combine(folder, name + " (" + n + ").png");
            File.WriteAllBytes(file, png);
        }
        return Path.GetFileName(file);
    }
}
