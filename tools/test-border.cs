// Stands in for the game's window in test-border.ps1: a borderless window with the add-on's strip in one corner, and a line over the edge.
// Usage: Wow.exe CORNER HEIGHT DIM COVERED     COVERED is how many rows the line hides, counted from the edge.
using System;
using System.Drawing;
using System.Windows.Forms;
class Wow : Form
{
    static readonly int[] Sync = { 7, 0, 7, 0, 1, 4, 2, 7 };
    readonly string corner; readonly int high, on, covered; int number;
    Wow(string[] a)
    {
        corner = a[0]; high = int.Parse(a[1]); on = (int)Math.Round(int.Parse(a[2]) * 2.55); covered = int.Parse(a[3]);
        FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual; Bounds = Screen.PrimaryScreen.Bounds; TopMost = true; DoubleBuffered = true; BackColor = Color.FromArgb(90, 60, 40); Text = "World of Warcraft";
        var clock = new Timer { Interval = 100 }; clock.Tick += (s, e) => { number = number % 255 + 1; Invalidate(); }; clock.Start();
    }
    protected override void OnPaint(PaintEventArgs e)
    {
        var bytes = new byte[96]; bytes[0] = 2; bytes[1] = (byte)number; int sum = 90;
        for (int i = 0; i < 95; i++) sum = (sum + bytes[i] * ((i + 1) % 7 + 1)) % 256;
        bytes[95] = (byte)sum;
        var v = new int[8 + 96 * 3]; Sync.CopyTo(v, 0);
        for (int i = 0; i < 96; i++) { int b = bytes[i], ones = 0; for (int x = b; x > 0; x >>= 1) ones += x & 1; v[8 + i * 3] = b >> 5; v[9 + i * 3] = b >> 2 & 7; v[10 + i * 3] = (b & 3) * 2 + (ones % 2 == 0 ? 1 : 0); }
        bool bottom = corner[0] == 'b'; int left = corner[1] == 'r' ? ClientSize.Width - v.Length * 3 : 0;
        for (int i = 0; i < v.Length; i++) using (var c = new SolidBrush(Color.FromArgb((v[i] & 4) != 0 ? on : 0, (v[i] & 2) != 0 ? on : 0, (v[i] & 1) != 0 ? on : 0))) e.Graphics.FillRectangle(c, left + i * 3, bottom ? ClientSize.Height - high : 0, 3, high);
        using (var c = new SolidBrush(Color.FromArgb(25, 25, 25))) if (covered > 0) e.Graphics.FillRectangle(c, 0, bottom ? ClientSize.Height - covered : 0, ClientSize.Width, covered);
    }
    [System.Runtime.InteropServices.DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [STAThread] static void Main(string[] a) { SetProcessDPIAware(); Application.Run(new Wow(a)); }
}
