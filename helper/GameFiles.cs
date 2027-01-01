// Cloudchaser Addons: reads single pictures out of the player's own World of Warcraft install, by file number.
// It opens files for reading only. The game's storage is called CASC; the layout follows the public notes at
// wowdev.wiki and in CascLib. In short, a file number leads through three tables to a place in Data\data\data.NNN:
//   root      file number -> content key
//   encoding  content key -> encoded key
//   *.idx     encoded key -> which data file, and where in it
// The first two are large, so they are read once for each version of the game and boiled down to one small sorted file.
using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Runtime;
using System.Text;
using System.Threading;

public sealed class GameFiles
{
    const int Row = 13;                       // in our own index: a file number (4 bytes) and the start of its encoded key (9)
    const int KeySize = 9;

    readonly string data, indexPath, buildKey, language, buildInfo;
    readonly DateTime written;
    readonly Dictionary<int, byte[]> buckets = new Dictionary<int, byte[]>();
    readonly object gate = new object();
    readonly Timer rest;
    byte[] index;

    // gameFolder is the folder with the game's program in it; cache is where our own files may be kept.
    public GameFiles(string gameFolder, string cache)
    {
        rest = new Timer(delegate { Rest(); });
        string top = gameFolder;
        while (top != null && !File.Exists(Path.Combine(top, ".build.info"))) top = Path.GetDirectoryName(top);
        if (top == null) throw new FileNotFoundException("No .build.info above " + gameFolder);
        data = Path.Combine(top, "Data");
        buildInfo = Path.Combine(top, ".build.info");
        written = File.GetLastWriteTimeUtc(buildInfo);

        string product = null, flavor = Path.Combine(gameFolder, ".flavor.info");
        if (File.Exists(flavor)) { var lines = Lines(flavor); if (lines.Length > 1) product = lines[1].Trim(); }
        var row = Build(Lines(Path.Combine(top, ".build.info")), product);
        buildKey = row["Build Key"].ToLowerInvariant();
        language = "enUS";
        if (row.ContainsKey("Tags"))
            foreach (var part in row["Tags"].Split(':'))
                if (part.Contains(" text")) foreach (var word in part.Trim().Split(' ')) if (Languages.ContainsKey(word)) language = word;
        indexPath = Path.Combine(cache, "index-" + buildKey + "-" + language + ".bin");
    }

    static string[] Lines(string path) { using (var r = new StreamReader(Open(path))) return r.ReadToEnd().Replace("\r", "").Split('\n'); }
    // The game may be running, so nothing here stands in its way.
    static FileStream Open(string path) { return new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete); }

    static Dictionary<string, string> Build(string[] lines, string product)
    {
        var names = lines[0].Split('|');
        Dictionary<string, string> best = null;
        for (int i = 1; i < lines.Length; i++)
        {
            var cells = lines[i].Split('|');
            if (cells.Length != names.Length) continue;
            var row = new Dictionary<string, string>();
            for (int c = 0; c < cells.Length; c++) row[names[c].Split('!')[0]] = cells[c];
            if (!row.ContainsKey("Build Key")) continue;
            if (product != null && row.ContainsKey("Product") && row["Product"] == product) return row;
            if (best == null) best = row;
        }
        if (best == null || (product != null && best.ContainsKey("Product"))) throw new InvalidDataException("No build for " + product);
        return best;
    }

    static readonly Dictionary<string, uint> Languages = new Dictionary<string, uint> {
        { "enUS", 0x2 }, { "koKR", 0x4 }, { "frFR", 0x10 }, { "deDE", 0x20 }, { "zhCN", 0x40 }, { "esES", 0x80 }, { "zhTW", 0x100 },
        { "enGB", 0x200 }, { "esMX", 0x1000 }, { "ruRU", 0x2000 }, { "ptBR", 0x4000 }, { "itIT", 0x8000 }, { "ptPT", 0x10000 } };

    // The file with this number, or null if this install does not have it.
    public byte[] Read(int file)
    {
        lock (gate)
        {
            rest.Change(20000, Timeout.Infinite);
            if (index == null)
            {
                if (!File.Exists(indexPath)) { MakeIndex(); Tidy(); }
                index = File.ReadAllBytes(indexPath);
            }
            int low = 0, high = index.Length / Row - 1;
            while (low <= high)
            {
                int mid = (low + high) / 2, at = mid * Row, id = BitConverter.ToInt32(index, at);
                if (id == file) { var key = new byte[KeySize]; Array.Copy(index, at + 4, key, 0, KeySize); return Stored(key); }
                if (id < file) low = mid + 1; else high = mid - 1;
            }
            return null;
        }
    }

    // Pictures are asked for in bursts, a new map at a time. In between, nothing needs to stay in memory, and it is handed back to Windows.
    public void Rest() { lock (gate) { index = null; buckets.Clear(); } Tidy(); }
    static void Tidy() { GCSettings.LargeObjectHeapCompactionMode = GCLargeObjectHeapCompactionMode.CompactOnce; GC.Collect(); }

    // ---------------------------------------------------------------- the two big tables
    void MakeIndex()
    {
        string rootKey = null, encodingKey = null;
        foreach (var line in Lines(Path.Combine(data, "config", buildKey.Substring(0, 2), buildKey.Substring(2, 2), buildKey)))
        {
            var p = line.Split(new[] { ' ', '=' }, StringSplitOptions.RemoveEmptyEntries);
            if (p.Length > 1 && p[0] == "root") rootKey = p[1];
            if (p.Length > 2 && p[0] == "encoding") encodingKey = p[2];
        }
        if (rootKey == null || encodingKey == null) throw new InvalidDataException("The build has no root or encoding");

        var encoding = Need(Bytes(encodingKey), "encoding");
        byte[] rootPlace = null, wanted = Bytes(rootKey);
        ulong ra = Big(wanted, 0), rb = Big(wanted, 8);
        Keys(encoding, (a, b, at) => { if (a == ra && b == rb) rootPlace = Slice(encoding, at, KeySize); });
        if (rootPlace == null) throw new InvalidDataException("The root is not in the encoding table");

        // Both lists are walked in the order of their content keys, side by side. The tables are large, so only numbers are kept beside them.
        var root = Need(rootPlace, "root");
        var places = Root(root, Languages[language]);
        int count = 0, next = 0, kept = 0;
        foreach (int p in places) if (p != 0) count++;
        var starts = new ulong[count];
        var files = new int[count];
        for (int f = 0, n = 0; f < places.Length; f++) if (places[f] != 0) { starts[n] = Big(root, places[f]); files[n++] = f; }
        Array.Sort(starts, files);
        var numbers = new int[count];
        var ats = new int[count];
        Keys(encoding, (a, b, at) =>
        {
            while (next < count && starts[next] < a) next++;
            for (int n = next; n < count && starts[n] == a; n++)
                if (Big(root, places[files[n]] + 8) == b) { numbers[kept] = files[n]; ats[kept++] = at; }
        });
        Array.Sort(numbers, ats, 0, kept);

        Directory.CreateDirectory(Path.GetDirectoryName(indexPath));
        foreach (var old in Directory.GetFiles(Path.GetDirectoryName(indexPath), "index-*.bin")) File.Delete(old);        // from an earlier version of the game
        string half = indexPath + ".part";
        using (var w = new BinaryWriter(File.Create(half)))
            for (int n = 0; n < kept; n++) { w.Write(numbers[n]); w.Write(encoding, ats[n], KeySize); }
        File.Move(half, indexPath);
    }

    byte[] Need(byte[] key, string name)
    {
        var b = Stored(key);
        if (b == null) throw new FileNotFoundException("The game's " + name + " table is not on this PC");
        return b;
    }

    // Calls back for every content key, in order, with the place of its first encoded key.
    static void Keys(byte[] e, Action<ulong, ulong, int> each)
    {
        if (e[0] != 'E' || e[1] != 'N' || e[3] != 16 || e[4] != 16) throw new InvalidDataException("Not an encoding table");
        int pageSize = (e[5] << 8 | e[6]) * 1024, pages = (int)Big32(e, 9), text = (int)Big32(e, 18);
        int first = 22 + text + pages * 32;
        for (int p = 0; p < pages; p++)
        {
            int at = first + p * pageSize, end = Math.Min(at + pageSize, e.Length);
            while (at + 22 <= end && e[at] != 0)
            {
                each(Big(e, at + 6), Big(e, at + 14), at + 22);
                at += 22 + e[at] * 16;
            }
        }
    }

    // The root's blocks have come in three shapes. Only the right one walks exactly to the end of the file, so each is tried.
    // Gives back, for each file number, where its content key is in the root, or 0.
    static int[] Root(byte[] r, uint language)
    {
        int start = 0;
        if (r.Length > 12 && (Magic(r) == "TSFM" || Magic(r) == "MFST"))
        {
            uint size = BitConverter.ToUInt32(r, 4), version = BitConverter.ToUInt32(r, 8);
            start = size >= 16 && size < 100 && version < 10 ? (int)size : 12;
        }
        foreach (int head in new[] { 12, 17, 18 })
        {
            int most = 0;
            if (!Walk(r, start, head, language, null, ref most)) continue;       // once to try the shape and find the highest number
            var places = new int[most + 1];
            Walk(r, start, head, language, places, ref most);
            return places;
        }
        throw new InvalidDataException("The root table has a shape this helper does not know");
    }
    static string Magic(byte[] b) { return Encoding.ASCII.GetString(b, 0, 4); }

    static bool Walk(byte[] r, long at, int head, uint language, int[] places, ref int most)
    {
        const uint NoNames = 0x10000000, DoNotLoad = 0x100, LowViolence = 0x80;
        const int MostFiles = 1 << 26;
        var mine = places == null ? null : new BitArray(places.Length);           // found in the player's own language, which beats any other
        while (at < r.Length)
        {
            if (at + head > r.Length) return false;
            int p = (int)at;
            long count = BitConverter.ToUInt32(r, p);
            uint one = BitConverter.ToUInt32(r, p + 4), two = BitConverter.ToUInt32(r, p + 8), flags, where;
            if (head == 12) { flags = one; where = two; }
            else { where = one; flags = two | BitConverter.ToUInt32(r, p + 12); if (head == 17) flags |= (uint)r[p + 16] << 17; }
            bool names = (flags & NoNames) == 0;
            long ids = at + head, keys = ids + count * 4, end = keys + count * (names ? 24 : 16);
            if (end > r.Length) return false;
            at = end;
            if ((flags & (DoNotLoad | LowViolence)) != 0) continue;
            bool own = where == 0 || (where & language) != 0;
            int file = -1;
            for (int i = 0; i < count; i++)
            {
                file += 1 + BitConverter.ToInt32(r, (int)ids + i * 4);
                if (file < 0 || file > MostFiles) return false;
                if (places == null) { if (file > most) most = file; continue; }
                if (mine[file] || (!own && places[file] != 0)) continue;
                places[file] = (int)keys + i * 16;
                if (own) mine[file] = true;
            }
        }
        return true;
    }

    // ---------------------------------------------------------------- out of the data files
    byte[] Stored(byte[] key)
    {
        int bucket = 0;
        for (int i = 0; i < KeySize; i++) bucket ^= key[i];
        bucket = (bucket & 15) ^ (bucket >> 4);
        byte[] idx = Bucket(bucket);
        if (idx == null) return null;
        int at = (8 + (int)BitConverter.ToUInt32(idx, 0) + 15) & ~15, end = at + 8 + (int)BitConverter.ToUInt32(idx, at);
        for (at += 8; at + 18 <= end; at += 18)
        {
            int i = 0;
            while (i < KeySize && idx[at + i] == key[i]) i++;
            if (i < KeySize) continue;
            long place = (long)idx[at + 9] << 32 | Big32(idx, at + 10);
            int archive = (int)(place >> 30), size = (int)BitConverter.ToUInt32(idx, at + 14);
            using (var f = Open(Path.Combine(data, "data", "data." + archive.ToString("000"))))
            {
                f.Position = (place & 0x3FFFFFFF) + 30;                    // past the 30 bytes that name the file
                var b = new byte[size - 30];
                for (int n = 0, got; n < b.Length; n += got) { got = f.Read(b, n, b.Length - n); if (got <= 0) return null; }
                return Unpack(b);
            }
        }
        return null;
    }

    // Sixteen lists, each replaced now and then by one with a higher number in its name.
    byte[] Bucket(int n)
    {
        byte[] b;
        if (buckets.TryGetValue(n, out b)) return b;
        string best = null;
        foreach (var f in Directory.GetFiles(Path.Combine(data, "data"), n.ToString("x2") + "*.idx"))
            if (best == null || string.CompareOrdinal(Path.GetFileName(f).ToLowerInvariant(), Path.GetFileName(best).ToLowerInvariant()) > 0) best = f;
        if (best != null)
            using (var s = Open(best)) { b = new byte[s.Length]; int at = 0, got; while (at < b.Length && (got = s.Read(b, at, b.Length - at)) > 0) at += got; }
        if (b != null && (b[8] != 7 || b[12] != 4 || b[13] != 5 || b[14] != KeySize || b[15] != 30)) throw new InvalidDataException("The .idx files have changed shape");
        return buckets[n] = b;
    }
    // Called when a picture was not found: the game may have fetched it since the lists were read.
    public void Forget() { lock (gate) buckets.Clear(); }
    // The game has been updated since this was made: the list of its files is another one now.
    public bool Old { get { return File.GetLastWriteTimeUtc(buildInfo) != written; } }

    static byte[] Unpack(byte[] b)
    {
        if (Encoding.ASCII.GetString(b, 0, 4) != "BLTE") throw new InvalidDataException("Not a BLTE file");
        int head = (int)Big32(b, 4);
        if (head == 0) { var to = new MemoryStream(); return Piece(b, 8, b.Length - 8, to) ? to.ToArray() : null; }
        int count = b[9] << 16 | b[10] << 8 | b[11], at = head;
        long length = 0;
        for (int i = 0; i < count; i++) length += Big32(b, 16 + i * 24);
        var whole = new byte[length];                                       // the size is known, so nothing is copied twice
        using (var to = new MemoryStream(whole))
            for (int i = 0; i < count; i++)
            {
                int size = (int)Big32(b, 12 + i * 24);
                if (!Piece(b, at, size, to)) return null;
                at += size;
            }
        return whole;
    }
    static bool Piece(byte[] b, int at, int size, Stream to)
    {
        if (b[at] == 'N') { to.Write(b, at + 1, size - 1); return true; }
        if (b[at] != 'Z') return false;                                     // encrypted, so not for us
        using (var z = new DeflateStream(new MemoryStream(b, at + 3, size - 3), CompressionMode.Decompress)) z.CopyTo(to, 16384);
        return true;
    }

    static ulong Big(byte[] b, int at) { return (ulong)Big32(b, at) << 32 | Big32(b, at + 4); }
    static uint Big32(byte[] b, int at) { return (uint)(b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]); }
    static byte[] Slice(byte[] b, int at, int n) { var s = new byte[n]; Array.Copy(b, at, s, 0, n); return s; }
    static byte[] Bytes(string hex) { var b = new byte[hex.Length / 2]; for (int i = 0; i < b.Length; i++) b[i] = Convert.ToByte(hex.Substring(i * 2, 2), 16); return b; }
}
