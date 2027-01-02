// Cloudchaser Addons: turns a row of screen pixels back into the add-on's bytes and text blocks.
// Nothing here touches Windows, so it can be tested on its own. The layout is described in the add-on's Core.lua.
using System;
using System.Collections.Generic;
using System.Text;

public sealed class Strip
{
    public const string Version = "1.4.0";
    public const int Bytes = 96, Chunk = 49, Squares = 8 + Bytes * 3, MinSquare = 2, MaxSquare = 6, Rows = 6;
    static readonly int[] Sync = { 7, 0, 7, 0, 1, 4, 2, 7 };

    // Windows can draw a window's own border over the outermost row of the game, and an overlay can cover it too. So this looks a few rows
    // in, from the edge, and takes the first that reads. The rows of the picture follow each other from the top.
    public static byte[] Find(int[] pixels, int width, int square, bool fromRight, bool fromBottom)
    {
        int rows = pixels.Length / width;
        var row = new int[width];
        for (int i = 0; i < rows; i++)
        {
            Array.Copy(pixels, (fromBottom ? rows - 1 - i : i) * width, row, 0, width);
            var bytes = Read(row, square, fromRight);
            if (bytes != null) return bytes;
        }
        return null;
    }

    // Pixels are 0xRRGGBB. fromRight is true when the strip ends at the last pixel instead of starting at the first.
    public static byte[] Read(int[] row, int square, bool fromRight)
    {
        int start = fromRight ? row.Length - Squares * square : 0;
        if (start < 0 || start + Squares * square > row.Length) return null;
        // The strip can be dimmed, so "on" and "off" are measured from the first four squares: white, black, white, black.
        int darkestOn = 255, brightestOff = 0;
        for (int i = 0; i < 4; i++)
        {
            int p = row[start + i * square + square / 2], r = p >> 16 & 255, g = p >> 8 & 255, b = p & 255;
            if (i % 2 == 0) darkestOn = Math.Min(darkestOn, Math.Min(r, Math.Min(g, b)));
            else brightestOff = Math.Max(brightestOff, Math.Max(r, Math.Max(g, b)));
        }
        if (darkestOn - brightestOff < 12) return null;
        int cut = (darkestOn + brightestOff) / 2;
        Func<int, int> at = i =>
        {
            int p = row[start + i * square + square / 2];
            return ((p >> 16 & 255) > cut ? 4 : 0) + ((p >> 8 & 255) > cut ? 2 : 0) + ((p & 255) > cut ? 1 : 0);
        };
        for (int i = 0; i < Sync.Length; i++) if (at(i) != Sync[i]) return null;

        var bytes = new byte[Bytes];
        int sum = 90;
        for (int i = 0; i < Bytes; i++)
        {
            int k = Sync.Length + i * 3, low = at(k + 2), v = at(k) * 32 + at(k + 1) * 4 + (low >> 1), ones = low & 1;
            for (int x = v; x > 0; x >>= 1) ones += x & 1;
            if (ones % 2 != 1) return null;
            bytes[i] = (byte)v;
            if (i < Bytes - 1) sum = (sum + v * ((i + 1) % 7 + 1)) % 256;
        }
        return bytes[Bytes - 1] == sum ? bytes : null;
    }

    // ---------------------------------------------------------------- the latest reading
    // Texts that haven't come whole yet, by number. Their missing pieces come with a later round; the add-on keeps a text's number until it changes.
    class Partial { public int Total; public DateTime Seen; public readonly SortedDictionary<int, byte[]> Pieces = new SortedDictionary<int, byte[]>(); }
    readonly Dictionary<int, Partial> partials = new Dictionary<int, Partial>();
    readonly Dictionary<char, string> blocks = new Dictionary<char, string>();
    byte[] frame;
    DateTime changedAt = DateTime.MinValue;

    public bool Live(DateTime now) { return frame != null && (now - changedAt).TotalSeconds < 3; }
    public bool Fighting(DateTime now) { return Live(now) && (frame[2] & 1) != 0 || Following(now) && fight; }

    // The guide's facts come over Glasswright's strip, or over one of their own that has nothing else in it (its first byte is 200).
    int alone = -1;
    bool fight;
    DateTime aloneAt = DateTime.MinValue;
    bool Following(DateTime now) { return (now - aloneAt).TotalSeconds < 3; }
    public bool GuideLive(DateTime now) { return Following(now) || Live(now) && blocks.ContainsKey('C'); }

    // The line that the Quill & Compass guide reads, or null. Both halves carry the number of the same login, or they do not belong together.
    public string Guide()
    {
        string brief, quests;
        if (!blocks.TryGetValue('C', out brief) || !blocks.TryGetValue('K', out quests)) return null;
        var a = brief.Split('\n');
        var b = quests.Split('\n');
        if (a.Length != 2 || b.Length != 2 || a[0] != b[0]) return null;
        var cells = a[1].Split(';');
        if (cells.Length != 10 || cells[0] != "FFGA1") return null;
        foreach (var s in new[] { a[1], b[1] }) foreach (char c in s) if (!(c >= '0' && c <= '9' || c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || ";:,.!".IndexOf(c) >= 0)) return null;
        cells[7] = b[1];
        string line = string.Join(";", cells), sum = "";
        for (int n = line.Length; n > 0; n /= 36) sum = "0123456789abcdefghijklmnopqrstuvwxyz"[n % 36] + sum;
        return line + ";" + sum;
    }
    public string GuideJson(bool on, string status, DateTime now)
    {
        string line = on ? Guide() : null;
        return "{\"app\":\"cloudchaser-addons\",\"helper\":" + Quote(Version) + ",\"on\":" + Bool(on) + ",\"status\":" + Quote(on ? status : "") + ",\"live\":" + Bool(on && GuideLive(now)) + ",\"code\":" + (line == null ? "null" : Quote(line)) + "}";
    }

    // Why a touch may not press a key just now, or null if it may. The add-on says which buttons work, and when it is a bad moment.
    public string Refusal(int button, DateTime now)
    {
        string how;
        if (!Live(now)) return "The game is not live";
        if ((frame[3] & 16) == 0 || !blocks.TryGetValue('H', out how)) return "Touch add-on not loaded";
        if ((frame[2] & 1) != 0) return "Not in a fight";
        if ((frame[3] & 32) != 0) return "You are typing";
        foreach (var line in how.Split('\n'))
        {
            var cells = line.Split('\t');
            if (cells[0] == "touch" && cells.Length > 2 && Array.IndexOf(cells[2].Split(' '), button.ToString()) >= 0) return null;
        }
        return "Not available here";
    }

    // A frame whose number has stopped changing means the game is frozen or loading, so only a new number counts.
    public void Take(byte[] f, DateTime now)
    {
        if (f[0] == 200)
        {
            if (f[1] == alone) return;
            alone = f[1]; aloneAt = now; fight = (f[2] & 1) != 0;
            AddPiece(f, now);
            return;
        }
        if (frame != null && f[1] == frame[1]) return;
        frame = f; changedAt = now;
        AddPiece(f, now);
    }

    void AddPiece(byte[] f, DateTime now)
    {
        int id = f[40], at = f[41] * 256 + f[42], total = f[43] * 256 + f[44], n = f[45];
        if (id == 0 || n == 0 || n > Chunk || at + n > total) return;
        Partial part;
        if (!partials.TryGetValue(id, out part) || part.Total != total || Math.Abs((now - part.Seen).TotalMinutes) > 10) partials[id] = part = new Partial { Total = total };
        part.Seen = now;
        var pieces = part.Pieces;
        var piece = new byte[n];
        Array.Copy(f, 46, piece, 0, n);
        byte[] before;
        if (pieces.TryGetValue(at, out before) && !Same(before, piece)) pieces.Clear();       // another text under the same number
        pieces[at] = piece;
        var all = new byte[total];
        int have = 0;
        foreach (var p in pieces)
        {
            if (p.Key != have) return;
            Array.Copy(p.Value, 0, all, have, p.Value.Length);
            have += p.Value.Length;
        }
        if (have != total) return;
        partials.Remove(id);
        string text = Encoding.UTF8.GetString(all);
        if (text.Length >= 2 && text[1] == '\n') blocks[text[0]] = text.Substring(2);
        if (text.StartsWith("H\n") && AddOnIs != null)
            foreach (var line in text.Split('\n')) if (line.StartsWith("addon\t")) AddOnIs(line.Split('\t')[1]);
    }
    static bool Same(byte[] a, byte[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
        return true;
    }
    // Told the version of the add-on in the game, each time it says so.
    public Action<string> AddOnIs;

    // Only pictures the panel is showing may be asked for: the numbers in these blocks and no others. In "A" and "W" (the
    // zone and the continent) they end each line, with commas between. In the lists it is the one column that holds a picture.
    static readonly Dictionary<char, int> PictureColumn = new Dictionary<char, int> { { 'B', 4 }, { 'G', 2 }, { 'P', -1 }, { 'E', 4 }, { 'J', 4 } };
    public bool OnThePanel(string wanted)
    {
        string text;
        if (string.IsNullOrEmpty(wanted) || wanted == "0") return false;
        if (blocks.TryGetValue('E', out text))           // the map of a dungeon: its pieces, or a file of another add-on
            foreach (var line in text.Split('\n'))
            {
                var cells = line.Split('\t');
                if (cells[0] == "floor" && cells.Length > 2 && Array.IndexOf(cells[2].Split(','), wanted.StartsWith("AddOns/") ? "Interface/" + wanted : wanted) >= 0) return true;
                if (cells[0] == "boss" && cells.Length > 8 && cells[8] == wanted) return true;      // its portrait
            }
        foreach (char map in "AW")
            if (blocks.TryGetValue(map, out text))
                foreach (var line in text.Split('\n'))
                {
                    var cells = line.Split('\t');
                    if ((cells[0] == "base" || cells[0] == "seen") && Array.IndexOf(cells[cells.Length - 1].Split(','), wanted) >= 0) return true;
                }
        if (blocks.TryGetValue('T', out text))
            foreach (var line in text.Split('\n')) if (line.EndsWith("\ti:" + wanted)) return true;
        foreach (var list in PictureColumn)
            if (blocks.TryGetValue(list.Key, out text))
                foreach (var line in text.Split('\n'))
                {
                    var cells = line.Split('\t');
                    int at = list.Value >= 0 ? list.Value : cells[0] == "skill" ? 4 : 3;      // "P" has two kinds of line
                    if (cells.Length > at && cells[at] == wanted) return true;
                }
        return false;
    }

    // ---------------------------------------------------------------- what the panel is given
    static int Word(byte[] f, int i) { return f[i] * 256 + f[i + 1]; }
    static string Share(byte[] f, int i) { return Number(Word(f, i) / 65535.0, 5); }
    static string Number(double v, int places) { return Math.Round(v, places).ToString(System.Globalization.CultureInfo.InvariantCulture); }
    static string Bool(bool b) { return b ? "true" : "false"; }

    static string Quote(string s)
    {
        var sb = new StringBuilder("\"");
        foreach (char c in s)
        {
            if (c == '"' || c == '\\') sb.Append('\\').Append(c);
            else if (c < 32 || c == '\u2028' || c == '\u2029') sb.Append("\\u").Append(((int)c).ToString("x4"));
            else sb.Append(c);
        }
        return sb.Append('"').ToString();
    }

    public string Json(string status, string pictures, bool touch, string newer, DateTime now, string waiting = null, bool edge = false, bool off = false)
    {
        var sb = new StringBuilder("{\"app\":\"glasswright\",\"status\":").Append(Quote(status)).Append(",\"helper\":").Append(Quote(Version)).Append(",\"pictures\":").Append(Quote(pictures ?? "")).Append(",\"touch\":").Append(Bool(touch)).Append(",\"newer\":").Append(Quote(newer ?? "")).Append(",\"waiting\":").Append(Quote(waiting ?? "")).Append(",\"edge\":").Append(Bool(edge)).Append(",\"live\":").Append(Bool(Live(now) && !off));
        sb.Append(",\"clock\":").Append((long)(now.ToUniversalTime() - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds);      // this PC's own, which a phone's may not match
        if (off) return sb.Append(",\"blocks\":{}}").ToString();
        if (frame != null)
        {
            var f = frame;
            string[] names = { "combat", "dead", "mounted", "taxi", "resting", "instance", "hasPosition", "hasFacing" };
            for (int i = 0; i < 8; i++) sb.Append(",\"").Append(names[i]).Append("\":").Append(Bool((f[2] >> i & 1) != 0));
            sb.Append(",\"protocol\":").Append(f[0]);
            sb.Append(",\"mail\":").Append(Bool((f[3] & 1) != 0)).Append(",\"vendor\":").Append(Bool((f[3] & 2) != 0)).Append(",\"bank\":").Append(Bool((f[3] & 4) != 0)).Append(",\"touchAddon\":").Append(Bool((f[3] & 16) != 0));
            sb.Append(",\"map\":").Append(Word(f, 4)).Append(",\"x\":").Append(Share(f, 6)).Append(",\"y\":").Append(Share(f, 8));
            sb.Append(",\"facing\":").Append(Number(f[10] / 255.0 * 360, 1)).Append(",\"level\":").Append(f[11]);
            sb.Append(",\"xp\":").Append(Number(Word(f, 12) / 100.0, 2)).Append(",\"rested\":").Append(Number(Word(f, 14) / 100.0, 2));
            sb.Append(",\"free\":").Append(f[16]).Append(",\"slots\":").Append(f[17]);
            sb.Append(",\"copper\":").Append(Word(f, 18) * 65536L + Word(f, 20));
            sb.Append(",\"form\":").Append(f[30]).Append(",\"stance\":").Append(f[31]).Append(",\"totems\":").Append(f[32]);
            sb.Append(",\"fps\":").Append(f[33]).Append(",\"delay\":").Append(Word(f, 34));
            sb.Append(",\"worldX\":").Append(Share(f, 36)).Append(",\"worldY\":").Append(Share(f, 38));
            sb.Append(",\"guide\":");
            if ((f[3] & 8) == 0) sb.Append("null");
            else sb.Append("{\"map\":").Append(Word(f, 22)).Append(",\"x\":").Append(Share(f, 24)).Append(",\"y\":").Append(Share(f, 26))
                   .Append(",\"yards\":").Append(Word(f, 28) == 65535 ? "null" : Word(f, 28).ToString()).Append('}');
        }
        sb.Append(",\"blocks\":{");
        string comma = "";
        foreach (var b in blocks) { if (b.Key == 'C' || b.Key == 'K') continue; sb.Append(comma).Append('"').Append(b.Key).Append("\":").Append(Quote(b.Value)); comma = ","; }
        return sb.Append("}}").ToString();
    }
}
