// Cloudchaser Addons: turns one of the game's pictures (BLP2) into plain pixels, 0xAARRGGBB, row by row.
using System;
using System.IO;

public static class Blp
{
    public static int[] Read(byte[] b, out int width, out int height)
    {
        if (b.Length < 1172 || b[0] != 'B' || b[1] != 'L' || b[2] != 'P' || b[3] != '2') throw new InvalidDataException("Not a BLP2 picture");
        int kind = b[8], alphaBits = b[9], alphaKind = b[10];
        width = BitConverter.ToInt32(b, 12); height = BitConverter.ToInt32(b, 16);
        int at = BitConverter.ToInt32(b, 20);
        if (width < 1 || height < 1 || width > 8192 || height > 8192) throw new InvalidDataException("Strange picture size");
        var p = new int[width * height];
        if (kind == 1)                                   // a palette of 256, then the alpha
            for (int i = 0; i < p.Length; i++)
            {
                int c = BitConverter.ToInt32(b, 148 + b[at + i] * 4) & 0xFFFFFF, a = 255, extra = at + p.Length;
                if (alphaBits == 8) a = b[extra + i];
                else if (alphaBits == 4) a = (b[extra + i / 2] >> (i % 2 * 4) & 15) * 17;
                else if (alphaBits == 1) a = (b[extra + i / 8] >> (i % 8) & 1) * 255;
                p[i] = a << 24 | c;
            }
        else if (kind == 3) Buffer.BlockCopy(b, at, p, 0, p.Length * 4);
        else if (kind == 2) Blocks(b, at, p, width, height, alphaKind == 7 ? 5 : alphaKind == 1 ? 3 : 1, alphaBits > 0);
        else throw new InvalidDataException("Unknown kind of picture");
        return p;
    }

    // DXT1, DXT3 and DXT5: every 4 by 4 pixels share two colours and the steps between them.
    static void Blocks(byte[] b, int at, int[] p, int width, int height, int dxt, bool holes)
    {
        var c = new int[4];
        var a = new int[8];
        for (int y = 0; y < height; y += 4)
            for (int x = 0; x < width; x += 4)
            {
                ulong alpha = 0;
                if (dxt != 1) { alpha = BitConverter.ToUInt64(b, at); at += 8; }
                if (dxt == 5)
                {
                    a[0] = (int)(alpha & 255); a[1] = (int)(alpha >> 8 & 255);
                    if (a[0] > a[1]) for (int i = 1; i < 7; i++) a[i + 1] = ((7 - i) * a[0] + i * a[1]) / 7;
                    else { for (int i = 1; i < 5; i++) a[i + 1] = ((5 - i) * a[0] + i * a[1]) / 5; a[6] = 0; a[7] = 255; }
                }
                int one = b[at] | b[at + 1] << 8, two = b[at + 2] | b[at + 3] << 8;
                uint pick = BitConverter.ToUInt32(b, at + 4);
                at += 8;
                c[0] = Wide(one); c[1] = Wide(two);
                bool four = dxt != 1 || one > two;
                c[2] = four ? Blend(c[0], c[1], 2, 1) : Blend(c[0], c[1], 1, 1);
                c[3] = four ? Blend(c[0], c[1], 1, 2) : 0;
                for (int i = 0; i < 16; i++)
                {
                    int px = x + i % 4, py = y + i / 4, n = (int)(pick >> i * 2 & 3);
                    if (px >= width || py >= height) continue;
                    int v = 255;
                    if (dxt == 1) v = !four && n == 3 && holes ? 0 : 255;
                    else if (dxt == 3) v = (int)(alpha >> i * 4 & 15) * 17;
                    else v = a[(int)(alpha >> 16 + i * 3 & 7)];
                    p[py * width + px] = v << 24 | c[n];
                }
            }
    }
    static int Wide(int v)
    {
        int r = v >> 11 & 31, g = v >> 5 & 63, b = v & 31;
        return (r << 3 | r >> 2) << 16 | (g << 2 | g >> 4) << 8 | (b << 3 | b >> 2);
    }
    static int Blend(int x, int y, int m, int n)
    {
        int d = m + n;
        return ((x >> 16 & 255) * m + (y >> 16 & 255) * n) / d << 16 | ((x >> 8 & 255) * m + (y >> 8 & 255) * n) / d << 8 | ((x & 255) * m + (y & 255) * n) / d;
    }
}
