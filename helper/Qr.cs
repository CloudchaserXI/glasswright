// Cloudchaser Addons: draws the square code a phone scans. Made here on the PC, so the address in it goes nowhere else.
// Only what an address needs: bytes, the lowest correction level, and sizes 1 to 5, which hold up to 106 letters.
using System;
using System.Text;

static class Qr
{
    static readonly int[] Room = { 19, 34, 55, 80, 108 }, Spare = { 7, 10, 15, 20, 26 };      // bytes of words and of correction, for each size

    // True where the code is dark, [down, across], without the quiet edge it needs around it.
    public static bool[,] Make(string words)
    {
        var text = Encoding.ASCII.GetBytes(words);
        int size = 0;
        while (size < 5 && text.Length + 2 > Room[size]) size++;
        if (size == 5) throw new ArgumentException("too long for this code");
        var data = new byte[Room[size]];
        int bit = 0;
        Action<int, int> put = (value, count) => { for (int i = count - 1; i >= 0; i--, bit++) if ((value >> i & 1) != 0) data[bit >> 3] |= (byte)(128 >> (bit & 7)); };
        put(4, 4); put(text.Length, 8);
        foreach (var b in text) put(b, 8);
        bit += Math.Min(4, data.Length * 8 - bit); bit = (bit + 7) / 8 * 8;
        for (bool first = true; bit < data.Length * 8; first = !first) put(first ? 0xEC : 0x11, 8);
        var all = new byte[data.Length + Spare[size]];
        data.CopyTo(all, 0); Correction(data, Spare[size]).CopyTo(all, data.Length);

        int n = 21 + size * 4;
        bool[,] dark = new bool[n, n], taken = new bool[n, n];
        Action<int, int, bool> set = (y, x, on) => { dark[y, x] = on; taken[y, x] = true; };
        foreach (var at in new[] { new[] { 0, 0 }, new[] { 0, n - 7 }, new[] { n - 7, 0 } })
            for (int y = -1; y < 8; y++) for (int x = -1; x < 8; x++)
            {
                int r = at[0] + y, c = at[1] + x, far = Math.Max(Math.Abs(y - 3), Math.Abs(x - 3));
                if (r >= 0 && c >= 0 && r < n && c < n) set(r, c, far != 2 && far != 4);
            }
        for (int i = 8; i < n - 8; i++) { set(6, i, i % 2 == 0); set(i, 6, i % 2 == 0); }
        if (size > 0) for (int y = -2; y < 3; y++) for (int x = -2; x < 3; x++) set(n - 7 + y, n - 7 + x, Math.Max(Math.Abs(y), Math.Abs(x)) != 1);
        for (int i = 0; i < 9; i++) { taken[8, i] = taken[i, 8] = true; if (i < 8) taken[8, n - 1 - i] = taken[n - 1 - i, 8] = true; }

        int k = 0;
        for (int right = n - 1; right > 0; right -= 2)
        {
            if (right == 6) right = 5;
            for (int step = 0; step < n; step++) for (int side = 0; side < 2; side++)
            {
                int x = right - side, y = ((right + 1) & 2) == 0 ? n - 1 - step : step;
                if (taken[y, x]) continue;
                if (k < all.Length * 8) dark[y, x] = (all[k >> 3] >> (7 - (k & 7)) & 1) != 0;
                k++;
            }
        }
        bool[,] best = null;
        int least = int.MaxValue;
        for (int mask = 0; mask < 8; mask++)
        {
            var one = Masked(dark, taken, n, mask);
            int bad = Untidy(one, n);
            if (bad < least) { least = bad; best = one; }
        }
        return best;
    }

    static bool[,] Masked(bool[,] dark, bool[,] taken, int n, int mask)
    {
        var m = (bool[,])dark.Clone();
        for (int y = 0; y < n; y++) for (int x = 0; x < n; x++)
        {
            if (taken[y, x]) continue;
            bool flip;
            switch (mask)
            {
                case 0: flip = (x + y) % 2 == 0; break;
                case 1: flip = y % 2 == 0; break;
                case 2: flip = x % 3 == 0; break;
                case 3: flip = (x + y) % 3 == 0; break;
                case 4: flip = (x / 3 + y / 2) % 2 == 0; break;
                case 5: flip = x * y % 2 + x * y % 3 == 0; break;
                case 6: flip = (x * y % 2 + x * y % 3) % 2 == 0; break;
                default: flip = ((x + y) % 2 + x * y % 3) % 2 == 0; break;
            }
            m[y, x] ^= flip;
        }
        int what = 1 << 3 | mask, rest = what;                       // which level and which mask, written twice
        for (int i = 0; i < 10; i++) rest = rest << 1 ^ (rest >> 9) * 0x537;
        int bits = (what << 10 | rest) ^ 0x5412;
        for (int i = 0; i < 15; i++)
        {
            bool on = (bits >> i & 1) != 0;
            if (i < 6) m[i, 8] = on; else if (i < 8) m[i + 1, 8] = on; else if (i == 8) m[8, 7] = on; else m[8, 14 - i] = on;
            if (i < 8) m[8, n - 1 - i] = on; else m[n - 15 + i, 8] = on;
        }
        m[n - 8, 8] = true;
        return m;
    }

    // Long runs, solid blocks and too much of one shade make a code harder to scan.
    static int Untidy(bool[,] m, int n)
    {
        int bad = 0, dark = 0;
        for (int a = 0; a < n; a++) for (int turn = 0; turn < 2; turn++)
        {
            int run = 0;
            for (int b = 0; b < n; b++)
            {
                bool here = turn == 0 ? m[a, b] : m[b, a], before = b > 0 && (turn == 0 ? m[a, b - 1] : m[b - 1, a]);
                run = b > 0 && here == before ? run + 1 : 1;
                if (run == 5) bad += 3; else if (run > 5) bad++;
            }
        }
        for (int y = 0; y < n; y++) for (int x = 0; x < n; x++)
        {
            if (m[y, x]) dark++;
            if (y > 0 && x > 0 && m[y, x] == m[y - 1, x] && m[y, x] == m[y, x - 1] && m[y, x] == m[y - 1, x - 1]) bad += 3;
        }
        return bad + Math.Abs(dark * 20 - n * n * 10) / (n * n) * 10;
    }

    static byte[] Correction(byte[] data, int count)
    {
        var by = new byte[count];                                   // what to divide by
        by[count - 1] = 1;
        int root = 1;
        for (int i = 0; i < count; i++, root = Times(root, 2))
            for (int j = 0; j < count; j++) by[j] = (byte)(Times(by[j], root) ^ (j + 1 < count ? by[j + 1] : 0));
        var rest = new byte[count];
        foreach (var b in data)
        {
            int f = b ^ rest[0];
            Array.Copy(rest, 1, rest, 0, count - 1); rest[count - 1] = 0;
            for (int j = 0; j < count; j++) rest[j] ^= (byte)Times(by[j], f);
        }
        return rest;
    }
    static int Times(int a, int b)
    {
        int z = 0;
        for (int i = 7; i >= 0; i--) { z = z << 1 ^ (z >> 7) * 0x11D; z ^= (b >> i & 1) * a; }
        return z;
    }
}
