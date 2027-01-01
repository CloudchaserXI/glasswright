// Cloudchaser Addons: a small tray program for Glasswright and Quill & Compass. Either can be on or off (see Products.cs).
//
// It looks at the few rows of pixels along the edge of the World of Warcraft window, which is where the add-on draws its strip, and gives what
// it reads to Glasswright's panel and to the Quill & Compass guide.
//
// For the map it also reads the zone pictures out of the game's own files on this PC, and keeps copies beside itself.
// It does not look into the running game. The only things it writes in the game's folder are its own add-ons, if you ask it to
// (see AddOns.cs), and all it uses the internet for is its own new versions, which can be switched off (see Update.cs).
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

[assembly: System.Reflection.AssemblyTitle("Cloudchaser Addons")]
[assembly: System.Reflection.AssemblyProduct("Cloudchaser Addons")]
[assembly: System.Reflection.AssemblyCompany("CloudchaserXI")]
[assembly: System.Reflection.AssemblyCopyright("Copyright 2026 CloudchaserXI")]
[assembly: System.Reflection.AssemblyVersion("1.3.0.0")]

static class Program
{
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run", RunName = "Cloudchaser Addons", RunBefore = "Glasswright helper",
        AllowedKey = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run";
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

    // A start that fails says so on the screen, and leaves the older helper running if there was one.
    static string closed;                                  // the folder of the older helper this one has just closed, until this one is up
    [STAThread]
    static void Main(string[] words)
    {
        AppDomain.CurrentDomain.UnhandledException += (s, e) => Failed(e.ExceptionObject as Exception);
        Words = words;
        try { Run(); }
        catch (Exception e) { Server.Stop(); Failed(e); }
    }
    static string[] Words;
    static bool Said(string word) { return Array.IndexOf(Words, word) >= 0; }
    static void Failed(Exception e)
    {
        if (Said("/watched") && DateTime.Now - Process.GetCurrentProcess().StartTime < TimeSpan.FromSeconds(40)) Environment.Exit(1);             // the version that opened this one is watching, and takes over again
        string back = Takeover.Program(closed);
        closed = null;
        if (back != null) try { Process.Start(back); } catch (Exception) { back = null; }
        MessageBox.Show("Cloudchaser Addons " + Strip.Version + " could not run: " + (e == null ? "no reason given" : e.Message) + (back == null ? "" : "\n\nThe older one is open again.")
            + "\n\nPlease report this at github.com/CloudchaserXI/glasswright/issues", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }

    static void Run()
    {
        if (Parts.Here)
        {
            Server.Inside = Parts.Page;
            Products.Folder = Home.Folder;
            if (Said("/uninstall")) { Application.EnableVisualStyles(); if (Home.Here) Uninstall.Asked(Said("/quiet"), PlaceOf, () => StartWithWindows(false)); return; }
            if (Home.Here) Environment.CurrentDirectory = System.IO.Path.GetTempPath();       // or a browser opened from here would hold on to the folder
            if (!Home.Here) { Application.EnableVisualStyles(); Setup.Run(Said("/quiet"), Setup.Came(Said("/quill")), PlaceOf, StartupPlace(), (program, on) => StartWithWindows(program, on, !Said("/quiet"))); return; }
        }
        // Opened from inside the zip, Windows unpacks this one file and leaves the rest behind.
        if (!Server.HasPanel && System.Text.RegularExpressions.Regex.IsMatch(Application.StartupPath, @"\.zip([\\. ]|$)|\\(7z|Rar\$)[^\\]*$", System.Text.RegularExpressions.RegexOptions.IgnoreCase))
        {
            MessageBox.Show("This is still inside the zip.\n\nClose this, right-click the zip and choose Extract All. Then open Cloudchaser Addons from the new folder.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }
        bool first;
        using (var only = new Mutex(true, "GlasswrightHelper", out first))       // the name the older ones use too, so there is never one of each
        {
            string old = StartupPlace(), from = null, was = first ? null : Takeover.From(PlaceOf, out from);
            closed = from;
            if (was != null) try { first = only.WaitOne(5000); } catch (AbandonedMutexException) { first = true; }
            if (!first) { if (Server.HasPanel) Open(Said("/quill")); return; }      // started twice: show the window instead
            // Whichever older one there was, running or waiting for Windows to start: this one has its switches and its place now.
            string asleep = Takeover.Startup(old);
            Takeover.Settings(from ?? asleep, Application.StartupPath);
            Touch.Read(); Update.Read();
            try { Server.Start(() => { lock (Lock) { bool off = !Products.On(Products.Glass); return Reader.Json(off ? "Switched off in Cloudchaser Addons" : status, Pictures.Fault, Touch.On, Update.Told, DateTime.UtcNow, Update.Waiting, Parts.Here, off); } }, Picture, Press, () => { if (Update.Waiting != null) now = true; else Update.Open(); }, EdgePanel, () => { lock (Lock) return Reader.GuideJson(Products.On(Products.Quill), status, DateTime.UtcNow); }); }
            catch (System.Net.Sockets.SocketException e) { throw new InvalidOperationException("another program is using port " + Server.Port + ".", e); }
            Phone.Start(Application.StartupPath, () => { lock (Lock) { bool off = !Products.On(Products.Glass); return Reader.Json(off ? "Switched off in Cloudchaser Addons" : status, Pictures.Fault, false, null, DateTime.UtcNow, null, false, off); } }, Picture);
            var watch = new Thread(Watch);
            watch.IsBackground = true;
            watch.Start();
            Reader.AddOnIs = Update.AddOnIs;
            Update.Start();
            Uninstall.List();
            Tray(was, old != null && (asleep != null || was != null));
            Server.Stop(); Phone.Stop();
        }
        if (next != null && !Home.Over(Home.Fresh, next, "/new")) Process.Start(new ProcessStartInfo(Home.Program, "/back") { UseShellExecute = false });
    }

    static volatile bool now;                              // the panel's button was pressed
    static string next;                                    // the version that takes over once this one has closed

    static void EdgePanel()
    {
        try
        {
            string folder = Home.Downloads; bool had = System.IO.File.Exists(Parts.EdgeFile(folder)); string at = Parts.EdgePanel(folder);
            Uninstall.Panel(at, !had);
            Process.Start("explorer.exe", "/select,\"" + at + "\"");
        }
        catch (Exception e) { if (!AddOns.Usual(e)) throw; }
    }

    // ---------------------------------------------------------------- the tray icon
    static void Tray(string was, bool moved)
    {
        Application.EnableVisualStyles();
        var menu = new ContextMenuStrip();
        var state = new ToolStripMenuItem("") { Enabled = false };
        var open = new ToolStripMenuItem("Open Glasswright");
        open.Click += delegate { OpenPanel(); };
        var guide = new ToolStripMenuItem("Open Quill && Compass");
        guide.Click += delegate { OpenGuide(); };
        var glass = new ToolStripMenuItem("Use Glasswright") { Visible = Home.Here };
        glass.Click += delegate { Use(Products.Glass); };
        var quill = new ToolStripMenuItem("Use Quill && Compass") { Visible = Home.Here };
        quill.Click += delegate { Use(Products.Quill); };
        var phone = new ToolStripMenuItem("Phone or tablet");
        phone.Click += delegate { PhoneWindow.Open(); };
        var start = new ToolStripMenuItem("Start with Windows");
        start.Click += delegate { StartWithWindows(!StartsWithWindows()); };
        var touch = new ToolStripMenuItem("Touch buttons (your own risk)");
        touch.Click += delegate
        {
            Touch.Switch();
            string game = Home.GameFolder;                 // the add-on that goes with it, if this set came without
            if (!Touch.On || !Home.Here || !AddOns.IsGame(game) || AddOns.Has(game, AddOns.Touch) || !AddOns.Has(game, AddOns.Main)) return;
            string problem = Setup.Put(game, true);
            MessageBox.Show(problem ?? "The Touch add-on is in the game's folder." + (AddOns.Playing() ? " Close the game and open it again to load it." : ""), "Glasswright", MessageBoxButtons.OK, MessageBoxIcon.Information);
        };
        var look = new ToolStripMenuItem(Home.Here ? "Keep up to date" : "Look for new versions");
        look.Click += delegate { Update.Switch(); };
        var check = new ToolStripMenuItem("");
        check.Click += delegate { Update.Ask(); };
        var fresh = new ToolStripMenuItem("");
        fresh.Click += delegate { if (Update.Waiting != null) now = true; else Update.Open(); };
        var edge = new ToolStripMenuItem("Xeneon Edge: show the panel file");
        edge.Click += delegate { EdgePanel(); };
        var addons = new ToolStripMenuItem("") { Visible = Home.Here };
        addons.Click += delegate
        {
            using (var ask = new Setup.Question(null, Home.GameFolder ?? AddOns.Find(), true, Update.On, StartsWithWindows(), "Save"))
            {
                if (ask.ShowDialog() != DialogResult.OK) return;
                Home.Chosen(ask.Game);
                if (ask.Update != Update.On) Update.Switch();
                StartWithWindows(ask.Start); Uninstall.List();
                string problem = ask.Game == null ? null : Setup.Put(ask.Game, Touch.On);
                if (problem != null) MessageBox.Show(problem, "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                else if (ask.Game != null && AddOns.Playing()) MessageBox.Show("Close the game and open it again to load the add-ons.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
        };
        var remove = new ToolStripMenuItem("Remove Cloudchaser Addons") { Visible = Home.Here };
        remove.Click += delegate { Process.Start(new ProcessStartInfo(Home.Program, "/uninstall") { UseShellExecute = false }); };       // the same as from Windows' list: it asks, and closes this one
        var exit = new ToolStripMenuItem("Exit");
        exit.Click += delegate { Application.Exit(); };
        menu.Items.AddRange(new ToolStripItem[] { state, fresh, new ToolStripSeparator(), open, guide, new ToolStripSeparator(), glass, quill, new ToolStripSeparator() { Visible = Home.Here }, touch, phone, edge, start, look, check, new ToolStripSeparator() { Visible = Home.Here }, addons, remove, exit });
        menu.Opening += delegate { lock (Lock) state.Text = status + (Pictures.Fault == null ? "" : ". Map: " + Pictures.Fault); start.Checked = StartsWithWindows(); touch.Checked = Touch.On; look.Checked = Update.On; check.Enabled = !Update.Busy; check.Text = Update.Busy ? "Checking for updates..." : "Check for updates";
            glass.Checked = Products.On(Products.Glass); quill.Checked = Products.On(Products.Quill);
            string folder = Home.GameFolder; bool there = AddOns.IsGame(folder) && (!glass.Checked || AddOns.Has(folder, AddOns.Main)) && (!quill.Checked || AddOns.Has(folder, AddOns.Live));
            addons.Text = there ? "Add-ons are in the game. Change..." : "Add-ons are not in the game. Put them in...";
            open.Visible = Server.HasPanel && glass.Checked; guide.Visible = quill.Checked; touch.Visible = glass.Checked; phone.Visible = Server.HasPanel && glass.Checked; phone.Checked = Phone.On; edge.Visible = Parts.Here && glass.Checked;
            if (!glass.Checked && !quill.Checked) state.Text = "Neither is switched on";
            fresh.Visible = Update.Told != null; fresh.Text = "Version " + Update.Told + (Update.Waiting != null ? AddOns.Playing() ? " goes in when you close the game" : ": update now" : " is out: open the download page"); };
        using (var icon = new NotifyIcon { Text = "Cloudchaser Addons", ContextMenuStrip = menu, Icon = Parts.Icon() ?? SystemIcons.Application, Visible = true })
        {
            if (Server.HasPanel) icon.DoubleClick += delegate { Open(false); };
            if (was != null) icon.ShowBalloonTip(8000, "Now Cloudchaser Addons " + Strip.Version, "It has replaced Glasswright helper " + was + ". You can delete the old folder.", ToolTipIcon.None);
            else if (Said("/new")) icon.ShowBalloonTip(8000, "Cloudchaser Addons is now " + Strip.Version, Products.Said + " is up to date, and you can start the game again.", ToolTipIcon.None);
            else if (Said("/back")) icon.ShowBalloonTip(15000, "Still Cloudchaser Addons " + Strip.Version, "Version " + Home.WouldNotStart + " would not run on this PC, so this one is back.", ToolTipIcon.None);
            else if (Said("/open") || !StartsWithWindows())        // started by hand: say where it went
                icon.ShowBalloonTip(8000, "Cloudchaser Addons is running", Server.HasPanel ? "Double-click the plane by the clock to open " + (Products.On(Products.Glass) ? Products.Glass : Products.Quill) + "." : "Exit is in this icon's menu.", ToolTipIcon.None);
            // Until it has worked with the game once, it opens Glasswright by itself: that page says what is still missing.
            if (Said("/open") || was == null && !Said("/new") && !Said("/back") && Server.HasPanel && !StartsWithWindows() && !System.IO.Directory.Exists(System.IO.Path.Combine(Application.StartupPath, "game pictures"))) { if (Said("/edge")) EdgePanel(); else Open(Said("/quill")); }
            // Said once each time the helper runs, and not during a fight.
            string told = null;
            icon.BalloonTipClicked += delegate { if (told != null && Update.Waiting == null) Update.Open(); };
            bool looked = false; int beat = 0;
            var quiet = DateTime.MinValue;                                 // the last time the game was seen
            var tell = new System.Windows.Forms.Timer { Interval = 2000, Enabled = true };
            tell.Tick += delegate
            {
                if (Home.Here && beat++ % 10 == 0)                          // the add-on reads from this which helper it has
                    try { AddOns.Word(Home.GameFolder ?? AddOns.Near(gameFolder) ?? Home.Seen); } catch (Exception e) { if (!AddOns.Usual(e)) throw; }
                var said = Update.Answer();                                // you asked
                if (said != null)
                {
                    string v = said[0];
                    bool ready = v != null && v != "" && v == Update.Waiting;
                    if (!string.IsNullOrEmpty(v)) told = v;
                    icon.ShowBalloonTip(10000, v == null ? "GitHub did not answer" : v == "" ? "You are up to date" : "Cloudchaser Addons " + v + (ready ? " is ready" : " is out"),
                        v == null ? "Is this PC online? Try again in a moment." : v == "" ? "Cloudchaser Addons " + Strip.Version + " is the newest version." : ready ? AddOns.Playing() ? "It goes in when you close the game." : "It goes in now." : said[1] == "coming" ? "Its files are still on their way. It fetches them by itself within the hour." : "Click here for the download page.", ToolTipIcon.None);
                }
                if (AddOns.Playing()) { quiet = DateTime.UtcNow; now = false; looked = false; }
                else if (Home.Here && (now || DateTime.UtcNow - quiet > TimeSpan.FromSeconds(5)))
                {
                    if (Update.Waiting != null) { next = Update.Waiting; Application.Exit(); return; }
                    string game = Home.GameFolder;
                    foreach (var name in new[] { Products.Glass, Products.Quill })
                        if (Products.Leaving(name))
                            try { AddOns.Remove(game, name); Products.Left(name); }
                            catch (Exception e) { if (!AddOns.Usual(e)) throw; }       // tried again in two seconds
                    if (!looked && Update.On && game != null)              // once each time the game has closed
                    {
                        looked = true;
                        try { AddOns.Put(game, AddOns.Behind(game), System.IO.Path.Combine(Home.Folder, "add-ons before")); }
                        catch (Exception e)
                        {
                            if (!AddOns.Usual(e)) throw;
                            icon.ShowBalloonTip(15000, "The add-ons are still the old ones", "Windows did not let the helper write to the game's folder. Click here for the download page.", ToolTipIcon.None);
                            told = "";
                        }
                    }
                }
                bool here = Update.Waiting != null;                       // it is on this PC, and goes in once the game is closed
                string version = here ? Update.Waiting : Update.Told;
                bool fight;
                lock (Lock) fight = Reader.Fighting(DateTime.UtcNow);
                if (version == null || version == told || fight || here && !AddOns.Playing()) return;
                told = version;
                if (here) icon.ShowBalloonTip(15000, "Cloudchaser Addons " + version + " is ready", "Please close the game when it suits you. It updates itself, then you can play on.", ToolTipIcon.None);
                else icon.ShowBalloonTip(15000, "Cloudchaser Addons " + version + " is out", "Click here for the download page.", ToolTipIcon.None);
            };
            // It is up, so now the older one's place in "Start with Windows" can move here.
            if (moved) try { StartWithWindows(Application.ExecutablePath, true, false); } catch (Exception e) { if (!(e is UnauthorizedAccessException || e is System.Security.SecurityException || e is System.IO.IOException)) throw; }
            closed = null;
            Application.Run();
            icon.Visible = false;
        }
    }

    // A tick in the menu. What it needs goes into the game at once, and what is switched off comes out once the game is closed.
    static void Use(string name)
    {
        bool on = !Products.On(name);
        try { Products.Set(name, on); } catch (Exception e) { if (!AddOns.Usual(e)) throw; return; }
        if (!on) return;
        string game = Home.GameFolder, problem = AddOns.IsGame(game) ? Setup.Put(game, Touch.On) : null;
        Open(name == Products.Quill);
        if (game == null) MessageBox.Show("Its add-on is not in the game yet. Choose \"Add-ons are not in the game\" from this menu.", name, MessageBoxButtons.OK, MessageBoxIcon.Information);
        else Setup.Tell(name, game, problem);
    }

    // The one that was asked for, or the one that is on.
    static void Open(bool quill)
    {
        if (Products.On(Products.Quill) && (quill || !Products.On(Products.Glass))) OpenGuide();
        else if (Products.On(Products.Glass)) OpenPanel();
    }

    // The guide stays on its own web page, where your ticks are. The word at the end tells it that this program is here.
    static void OpenGuide() { Window(Products.GuidePage + "#live"); }

    // The second-screen edition, in a window of its own. Windows comes with Microsoft Edge, which can show a page without tabs or buttons.
    static void OpenPanel()
    {
        Window("http://127.0.0.1:" + Server.Port + "/");
    }
    static void Window(string address)
    {
        try { Process.Start("msedge.exe", "--app=" + address); }
        catch (System.ComponentModel.Win32Exception) { Process.Start(address); }       // no Edge: the usual browser will do
    }

    // The entry is there, and nobody has switched it off in Task Manager or Settings. Windows keeps that switch apart from the entry.
    static bool StartsWithWindows()
    {
        if (StartupPlace() == null) return false;
        using (var k = Registry.CurrentUser.OpenSubKey(AllowedKey)) return k == null || Allows(k.GetValue(RunName) as byte[]);
    }
    public static bool Allows(byte[] word) { return word == null || word.Length == 0 || (word[0] & 1) == 0; }      // an odd first byte means off
    static string StartupPlace()
    {
        using (var k = Registry.CurrentUser.OpenSubKey(RunKey)) return k == null ? null : (k.GetValue(RunName) ?? k.GetValue(RunBefore)) as string;
    }
    static void StartWithWindows(bool on) { StartWithWindows(Application.ExecutablePath, on, true); }
    static void StartWithWindows(string program, bool on, bool allow)      // allow: the player has just asked for it, so Windows' own switch goes back on too
    {
        using (var k = Registry.CurrentUser.CreateSubKey(RunKey))
        {
            if (on)
            {
                k.SetValue(RunName, "\"" + program + "\"");
                if (allow) using (var a = Registry.CurrentUser.OpenSubKey(AllowedKey, true)) if (a != null) a.DeleteValue(RunName, false);
            }
            else k.DeleteValue(RunName, false);
            k.DeleteValue(RunBefore, false);                               // the older name for the same entry
        }
    }

    // ---------------------------------------------------------------- watching the strip
    static IntPtr FindGame()
    {
        IntPtr found = IntPtr.Zero;                        // with two Warcrafts open, Forever's own window comes first
        string folder = null;
        foreach (var name in AddOns.Games)
            foreach (var p in Process.GetProcessesByName(name))
                using (p)
                {
                    if (p.MainWindowHandle == IntPtr.Zero) continue;
                    string at = FolderOf(p.Id);
                    bool forever = AddOns.Forever(at);
                    if (found != IntPtr.Zero && !forever) continue;
                    found = p.MainWindowHandle; folder = at;
                    if (forever) { gameFolder = folder; return window = found; }
                }
        if (found != IntPtr.Zero) { gameFolder = folder; window = found; }
        return found;
    }

    // Asks Windows only for the program's place on disk, which is the least a program can ask about another.
    static string FolderOf(int id) { return System.IO.Path.GetDirectoryName(PlaceOf(id)); }
    static string PlaceOf(int id)
    {
        IntPtr p = OpenProcess(0x1000, false, id);
        if (p == IntPtr.Zero) return null;
        var name = new System.Text.StringBuilder(1024);
        int size = name.Capacity;
        bool ok = QueryFullProcessImageName(p, 0, name, ref size);
        CloseHandle(p);
        return ok ? name.ToString() : null;
    }

    static byte[] Picture(string file)
    {
        lock (Lock) if (!Reader.OnThePanel(file) && !Pictures.Kept(file)) return null;
        return Pictures.Of(file, gameFolder);
    }

    static string Press(int button)
    {
        return !Products.On(Products.Glass) ? "Glasswright is switched off" : Touch.Press(button, window, () => { lock (Lock) return Reader.Refusal(button, DateTime.UtcNow); });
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
                    if (game == IntPtr.Zero) { Say(AddOns.Playing() ? "World of Warcraft is starting" : "World of Warcraft is not running"); Thread.Sleep(2000); continue; }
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
                    status = Reader.Live(DateTime.UtcNow) || !Products.On(Products.Glass) && Reader.GuideLive(DateTime.UtcNow) ? "Connected" : "Waiting for the add-on in the game";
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
        int rows = Math.Min(Strip.Rows, r.bottom);
        if (rows < 1) return null;
        using (var picture = new Bitmap(width, rows, PixelFormat.Format32bppRgb))
        {
            using (var g = Graphics.FromImage(picture))
                g.CopyFromScreen(origin.x + (right ? r.right - width : 0), origin.y + (bottom ? r.bottom - rows : 0), 0, 0, picture.Size);
            var data = picture.LockBits(new Rectangle(0, 0, width, rows), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
            var pixels = new int[width * rows];                 // 4 bytes a pixel, so the rows follow each other without a gap
            Marshal.Copy(data.Scan0, pixels, 0, pixels.Length);
            picture.UnlockBits(data);
            return Strip.Find(pixels, width, square, right, bottom);
        }
    }
}
