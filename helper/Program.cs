// Glasswright helper: a small tray program. It looks at one row of pixels along the edge of the World of Warcraft window,
// which is where the Glasswright add-on draws its strip, and gives the panel what it reads.
//
// For the map it also reads the zone pictures out of the game's own files on this PC, and keeps copies beside itself.
// It does not look into the running game or change any of its files, and it connects to nothing on the internet.
// It presses no keys unless you turn on Touch buttons, which are off and come with a warning (see Touch.cs).
// Written for C# 5, so the compiler that comes with Windows can build it (see build.cmd).
using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: System.Reflection.AssemblyTitle("Glasswright helper")]
[assembly: System.Reflection.AssemblyProduct("Glasswright")]
[assembly: System.Reflection.AssemblyCompany("CloudchaserXI")]
[assembly: System.Reflection.AssemblyCopyright("Copyright 2026 CloudchaserXI")]
[assembly: System.Reflection.AssemblyVersion("1.0.2.0")]

static class Program
{
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run", RunName = "Glasswright helper";
    static readonly string[] Games = { "Wow", "WowClassic", "WowT", "WowB" };
    static readonly object Lock = new object();
    static readonly Strip Reader = new Strip();
    static readonly Art Pictures = new Art(System.IO.Path.Combine(Application.StartupPath, "game pictures"));
    static string status = "Starting", gameFolder;
    static IntPtr window;

    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int access, bool inherit, int id);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr process, int flags, System.Text.StringBuilder name, ref int size);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int left, top, right, bottom; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int x, y; }
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr window, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr window, ref POINT p);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

    [STAThread]
    static void Main()
    {
        bool first;
        using (new Mutex(true, "GlasswrightHelper", out first))
        {
            if (!first) { if (Server.HasPanel) OpenPanel(); return; }      // started twice: show the window instead
            try { Server.Start(() => { lock (Lock) return Reader.Json(status, Pictures.Fault, Touch.On, DateTime.UtcNow); }, Picture, Press); }
            catch (System.Net.Sockets.SocketException)
            {
                MessageBox.Show("Another program is using port " + Server.Port + ", so the Glasswright helper cannot start.", "Glasswright helper");
                return;
            }
            var watch = new Thread(Watch);
            watch.IsBackground = true;
            watch.Start();
            Tray();
        }
    }

    // ---------------------------------------------------------------- the tray icon
    static void Tray()
    {
        Application.EnableVisualStyles();
        var menu = new ContextMenuStrip();
        var state = new ToolStripMenuItem("") { Enabled = false };
        var open = new ToolStripMenuItem("Open Glasswright") { Visible = Server.HasPanel };
        open.Click += delegate { OpenPanel(); };
        var start = new ToolStripMenuItem("Start with Windows");
        start.Click += delegate { StartWithWindows(!StartsWithWindows()); };
        var touch = new ToolStripMenuItem("Touch buttons (your own risk)");
        touch.Click += delegate { Touch.Switch(); };
        var exit = new ToolStripMenuItem("Exit");
        exit.Click += delegate { Application.Exit(); };
        menu.Items.AddRange(new ToolStripItem[] { state, new ToolStripSeparator(), open, start, touch, exit });
        menu.Opening += delegate { lock (Lock) state.Text = status + (Pictures.Fault == null ? "" : ". Map: " + Pictures.Fault); start.Checked = StartsWithWindows(); touch.Checked = Touch.On; };
        using (var icon = new NotifyIcon { Text = "Glasswright helper", ContextMenuStrip = menu, Icon = TrayIcon(), Visible = true })
        {
            if (Server.HasPanel) icon.DoubleClick += delegate { OpenPanel(); };
            if (!StartsWithWindows())                         // started by hand: say where it went
                icon.ShowBalloonTip(8000, "Glasswright helper is running", Server.HasPanel ? "Double-click this icon to open Glasswright." : "Exit is in this icon's menu.", ToolTipIcon.None);
            Application.Run();
            icon.Visible = false;
        }
    }

    // The second-screen edition, in a window of its own. Windows comes with Microsoft Edge, which can show a page without tabs or buttons.
    static void OpenPanel()
    {
        string address = "http://127.0.0.1:" + Server.Port + "/";
        try { Process.Start("msedge.exe", "--app=" + address); }
        catch (System.ComponentModel.Win32Exception) { Process.Start(address); }       // no Edge: the usual browser will do
    }

    static Icon TrayIcon()
    {
        using (var b = new Bitmap(32, 32))
        using (var g = Graphics.FromImage(b))
        using (var lead = new Pen(Color.Black, 3))
        {
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            Point top = new Point(16, 1), right = new Point(30, 16), bottom = new Point(16, 30), left = new Point(1, 16), middle = new Point(16, 16);
            g.FillPolygon(Brushes.Gold, new[] { top, right, middle });
            g.FillPolygon(Brushes.SteelBlue, new[] { right, bottom, middle });
            g.FillPolygon(Brushes.White, new[] { bottom, left, middle });
            g.FillPolygon(Brushes.DarkSlateGray, new[] { left, top, middle });
            g.DrawPolygon(lead, new[] { top, right, bottom, left });
            g.DrawLine(lead, top, bottom);
            g.DrawLine(lead, left, right);
            return Icon.FromHandle(b.GetHicon());
        }
    }

    static bool StartsWithWindows()
    {
        using (var k = Registry.CurrentUser.OpenSubKey(RunKey)) return k != null && k.GetValue(RunName) != null;
    }
    static void StartWithWindows(bool on)
    {
        using (var k = Registry.CurrentUser.CreateSubKey(RunKey))
        {
            if (on) k.SetValue(RunName, "\"" + Application.ExecutablePath + "\"");
            else k.DeleteValue(RunName, false);
        }
    }

    // ---------------------------------------------------------------- watching the strip
    static IntPtr FindGame()
    {
        foreach (var name in Games)
            foreach (var p in Process.GetProcessesByName(name))
                using (p) if (p.MainWindowHandle != IntPtr.Zero) { gameFolder = FolderOf(p.Id); return window = p.MainWindowHandle; }
        return IntPtr.Zero;
    }

    // Asks Windows only for the program's place on disk, which is the least a program can ask about another.
    static string FolderOf(int id)
    {
        IntPtr p = OpenProcess(0x1000, false, id);
        if (p == IntPtr.Zero) return null;
        var name = new System.Text.StringBuilder(1024);
        int size = name.Capacity;
        bool ok = QueryFullProcessImageName(p, 0, name, ref size);
        CloseHandle(p);
        return ok ? System.IO.Path.GetDirectoryName(name.ToString()) : null;
    }

    static byte[] Picture(int file)
    {
        lock (Lock) if (!Reader.OnThePanel(file) && !Pictures.Kept(file)) return null;
        return Pictures.Png(file, gameFolder);
    }

    static string Press(int button)
    {
        return Touch.Press(button, window, () => { lock (Lock) return Reader.Refusal(button, DateTime.UtcNow); });
    }

    static void Say(string s) { lock (Lock) status = s; }

    static void Watch()
    {
        try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) { }     // real pixels, whatever the scaling
        IntPtr game = IntPtr.Zero;
        int corner = 0, square = 3, misses = 0;           // corners: 0 top right, 1 top left, 2 bottom right, 3 bottom left
        while (true)
        {
            try
            {
                RECT r;
                if (game == IntPtr.Zero || !GetClientRect(game, out r))
                {
                    game = FindGame();
                    if (game == IntPtr.Zero) { Say("World of Warcraft is not running"); Thread.Sleep(2000); continue; }
                    GetClientRect(game, out r);
                }
                if (IsIconic(game) || r.right < 400) { Say("World of Warcraft is minimised"); Thread.Sleep(1000); continue; }

                var origin = new POINT();
                ClientToScreen(game, ref origin);
                byte[] frame = Look(origin, r, corner, square);
                // Not where it was last time: try every corner and square size, but only now and then.
                if (frame == null && ++misses % 10 == 1)
                    for (int c = 0; c < 4 && frame == null; c++)
                        for (int s = Strip.MinSquare; s <= Strip.MaxSquare && frame == null; s++)
                        {
                            frame = Look(origin, r, c, s);
                            if (frame != null) { corner = c; square = s; }
                        }
                lock (Lock)
                {
                    if (frame != null) { misses = 0; Reader.Take(frame, DateTime.UtcNow); }
                    status = Reader.Live(DateTime.UtcNow) ? "Connected" : "Waiting for the Glasswright add-on";
                }
                Thread.Sleep(frame != null ? 30 : 150);
            }
            catch (Exception e)                            // the desktop is not readable at a lock screen, for instance
            {
                Say("Cannot read the screen (" + e.GetType().Name + ")");
                Thread.Sleep(2000);
            }
        }
    }

    static byte[] Look(POINT origin, RECT r, int corner, int square)
    {
        bool right = corner % 2 == 0, bottom = corner >= 2;
        int width = Strip.Squares * square;
        if (width > r.right) return null;
        using (var picture = new Bitmap(width, 1, PixelFormat.Format32bppRgb))
        {
            using (var g = Graphics.FromImage(picture))
                g.CopyFromScreen(origin.x + (right ? r.right - width : 0), origin.y + (bottom ? r.bottom - 1 : 0), 0, 0, picture.Size);
            var data = picture.LockBits(new Rectangle(0, 0, width, 1), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
            var row = new int[width];
            Marshal.Copy(data.Scan0, row, 0, width);
            picture.UnlockBits(data);
            return Strip.Read(row, square, right);
        }
    }
}
