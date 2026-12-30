// Cloudchaser Addons: which of the two is switched on. Each has a small file in the program's folder, and nothing else decides it.
//
// The one you came for is switched on when you set it up. The other stays off until you tick it in the menu, or set it up yourself.
using System;
using System.IO;

static class Products
{
    public const string Glass = "Glasswright", Quill = "Quill & Compass";
    public static string Folder = Home.Here ? Home.Folder : null;           // null: a copy run from anywhere else, which is Glasswright's panel and nothing more
    public const string GuidePage = "https://cloudchaserxi.com/quill-and-compass/";

    static string Note(string name, string what) { return Path.Combine(Folder, name.Replace("&", "and") + what); }
    public static bool On(string name) { return Folder == null ? name == Glass : File.Exists(Note(name, " is on.txt")); }
    public static void Set(string name, bool on)
    {
        if (Folder == null) return;
        Directory.CreateDirectory(Folder);
        string at = Note(name, " is on.txt"), leave = Note(name, " leaves the game.txt");
        if (on) { File.WriteAllText(at, "Switch it off from the plane icon by the clock."); if (File.Exists(leave)) File.Delete(leave); }
        else { if (File.Exists(at)) File.Delete(at); File.WriteAllText(leave, "Its add-ons are taken out once the game is closed."); }
    }

    // Switched off, and its add-ons are still to be taken out of the game. Asked once: what you put back yourself afterwards stays.
    public static bool Leaving(string name) { return Folder != null && File.Exists(Note(name, " leaves the game.txt")); }
    public static void Left(string name) { File.Delete(Note(name, " leaves the game.txt")); }

    // What to call the whole of it in a sentence.
    public static string Said { get { return On(Glass) == On(Quill) ? "Everything" : On(Quill) ? Quill : Glass; } }
}
