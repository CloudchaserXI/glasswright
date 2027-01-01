// Cloudchaser Addons: the one window that sets it all up, and taking it off again.
//
// The download is a single program. Opened from anywhere, even from inside its zip, it asks three things once, puts itself in your
// Windows profile and the add-ons in the game, and carries on from there. Opening a newer one later updates everything and asks nothing.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;

static class Setup
{
    // What this copy was downloaded for. The two downloads are the same program: only the name of the file tells them apart.
    public static string Came(bool quill) { return quill || Path.GetFileName(Application.ExecutablePath).IndexOf("quill", StringComparison.OrdinalIgnoreCase) >= 0 ? Products.Quill : Products.Glass; }

    // From a copy that lies somewhere else. "quiet" takes every answer as it stands, for a test or a script.
    public static void Run(bool quiet, string came, Func<int, string> placeOf, string startup, Action<string, bool> startWithWindows)
    {
        bool first, edge = false;                                            // on a Xeneon Edge it is a widget, and needs no window
        using (new Mutex(true, "GlasswrightSetup", out first))
        {
            if (!first) return;
            Products.Folder = Home.Folder;
            string show = "/open " + (came == Products.Quill ? "/quill" : "/glass"), problem = null;
            bool new_ = !Products.On(came);                                  // set up for the first time, or switched off since
            Version there;
            if (Home.Ready && Takeover.Ours(Home.Program, out there) && (there > new Version(Strip.Version + ".0") || there == new Version(Strip.Version + ".0") && Same(Application.ExecutablePath, Home.Program)))
            {
                if (new_) { Products.Set(came, true); problem = Home.GameFolder == null ? null : Put(Home.GameFolder, false); }
                Process.Start(Home.Program, show);
                if (new_ && !quiet) Tell(came, Home.GameFolder, problem);
                return;
            }

            // What an older helper had switched on or off is how the boxes start.
            string asleep = Takeover.Startup(startup), was = Home.Ready ? Home.Folder : asleep;
            bool again = Home.Ready, update = was == null || !File.Exists(Path.Combine(was, "update checks are off.txt")), start = !again || startup != null;
            string game = again ? Home.GameFolder : AddOns.Find();
            if (!again && !quiet)
                using (var ask = new Question(came, game, true, update, start, "Set up"))
                {
                    if (ask.ShowDialog() != DialogResult.OK) return;
                    game = ask.Game; update = ask.Update; start = ask.Start; edge = ask.Edge;
                }

            string from; Takeover.From(placeOf, out from);
            string older = Takeover.Program(from);
            bool right = false;
            if (Home.Ready && Takeover.Ours(Home.Program, out there) && there == new Version(Strip.Version + ".0"))       // another build of this version, or a damaged one: put right
            {
                Takeover.Close(placeOf, Home.Program); older = Home.Program; right = true;
            }
            Directory.CreateDirectory(Home.Shelf);
            File.WriteAllBytes(Home.Fresh, File.ReadAllBytes(Application.ExecutablePath));
            Takeover.Settings(from ?? asleep, Home.Folder, false);
            Off(!update);
            Home.Chosen(game);
            if (new_) Products.Set(came, true);
            if (!again && (from ?? asleep) != null) Products.Set(Products.Glass, true);        // the older helper was Glasswright's, and stays so
            if (!Home.Over(Home.Fresh, Strip.Version, again && !new_ ? "/new" : edge ? show + " /edge" : show))
            {
                if (!again) { Home.Clear(); if (File.Exists(Home.Program)) File.Delete(Home.Program); }
                else if (new_) Products.Set(came, false);
                if (older != null && File.Exists(older)) Process.Start(older);
                throw new InvalidOperationException(Home.Why + "." + (older == null ? "" : " The older one is open again."));
            }
            startWithWindows(Home.Program, start);
            Home.Shortcut();
            if (new_ && game != null) problem = Put(game, false);
            if (right && problem == null && game != null) problem = Afresh(game);
            if (!quiet && (new_ || problem != null)) Tell(came, game, problem);
        }
        if (edge) LastStep();
    }

    public static void LastStep()
    {
        using (var above = new Form { TopMost = true, ShowInTaskbar = false })
            MessageBox.Show(above, "One step is left, in the folder that has just opened.\n\nDrag the selected file into the iCUE window. Then put Glasswright on a page of your Edge.", "Glasswright", MessageBoxButtons.OK, MessageBoxIcon.Information);
    }

    static bool Same(string a, string b)
    {
        byte[] x = File.ReadAllBytes(a), y = File.ReadAllBytes(b);
        if (x.Length != y.Length) return false;
        for (int i = 0; i < x.Length; i++) if (x[i] != y[i]) return false;
        return true;
    }

    // Says what is left to do, if anything is.
    public static void Tell(string name, string game, string problem)
    {
        if (problem != null) MessageBox.Show(problem, name, MessageBoxButtons.OK, MessageBoxIcon.Warning);
        else if (game != null && AddOns.Playing())
            MessageBox.Show("What " + name + " needs is in the game's folder.\n\nThe game only finds new add-ons as it starts: close it and open it again.", name, MessageBoxButtons.OK, MessageBoxIcon.Information);
    }

    public static void Off(bool off)
    {
        string at = Path.Combine(Home.Folder, "update checks are off.txt");
        if (off) File.WriteAllText(at, "The helper does not look for new versions, so it does not update itself."); else if (File.Exists(at)) File.Delete(at);
    }

    // The program was put right, so its add-ons are too. Null, or what went wrong in words for the screen.
    static string Afresh(string game)
    {
        if (AddOns.Playing()) return "The game is open, so its add-ons stay as they are. Close the game and open this download once more.";
        try { AddOns.Put(game, AddOns.Level(game), Path.Combine(Home.Folder, "add-ons before")); return null; }
        catch (Exception e) { if (!AddOns.Usual(e)) throw; return "The add-ons could not be put in the game's folder:\n" + e.Message + "\n\nEverything there is as it was. Close the game and open this download once more."; }
    }

    // Null, or what went wrong in words for the screen. While the game runs, what is there already waits until it is closed.
    public static string Put(string game, bool touch)
    {
        try
        {
            var folders = AddOns.Wanted(game, touch);
            if (AddOns.Playing()) foreach (var old in AddOns.Behind(game)) folders.Remove(old);
            AddOns.Put(game, folders, Path.Combine(Home.Folder, "add-ons before"));
            return null;
        }
        catch (Exception e)
        {
            if (!AddOns.Usual(e)) throw;
            return "The add-ons could not be put in the game's folder:\n" + e.Message + "\n\nEverything there is as it was. Close the game, then choose the Add-ons line in the plane icon's menu.";
        }
    }

    // ---------------------------------------------------------------- the window
    public sealed class Question : Form
    {
        readonly CheckBox addons, update, start, glass, quillToo;
        public bool Glass { get { return glass != null && glass.Checked; } }
        public bool Quill { get { return quillToo != null && quillToo.Checked; } }
        readonly RadioButton onEdge;
        public bool Edge { get { return onEdge.Checked && (glass == null || glass.Checked); } }
        string game;
        public string Game { get { return addons.Checked ? game : null; } }
        public new bool Update { get { return update.Checked; } }
        public bool Start { get { return start.Checked; } }

        // For the one you came for, or, from the menu, for whatever is switched on (name is null).
        public Question(string name, string found, bool look, bool updates, bool starts, string go, bool which = false)
        {
            game = found;
            Text = "Cloudchaser Addons " + Strip.Version; Font = new Font("Segoe UI", 10.5f); AutoScaleMode = AutoScaleMode.Dpi; TopMost = true;
            FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = MinimizeBox = false; StartPosition = FormStartPosition.CenterScreen; BackColor = Color.White;
            var all = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoSize = true, Padding = new Padding(24, 20, 24, 20) };
            bool quill = name == Products.Quill;
            var top = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = new Padding(0, 0, 0, 14) };
            var picture = name == null ? null : Parts.Picture(quill ? "quill" : "glasswright");
            if (picture != null) top.Controls.Add(new PictureBox { Image = picture, Size = new Size(48, 48), SizeMode = PictureBoxSizeMode.Zoom, Margin = new Padding(0, 0, 12, 0) });
            top.Controls.Add(new Label { Text = which ? "What would you like to use?" : name == null ? "Add-ons and updates" : "Set up " + name, UseMnemonic = false, Font = new Font("Segoe UI", 17f, FontStyle.Bold), AutoSize = true, Margin = new Padding(0, 6, 0, 0) });
            all.Controls.Add(top);
            onEdge = new RadioButton { Text = "On a Corsair Xeneon Edge, as a widget in iCUE", AutoSize = true, Margin = new Padding(22, 0, 0, 14) };
            foreach (var s in Screen.AllScreens) if (Math.Min(s.Bounds.Width, s.Bounds.Height) <= 800 && Math.Abs(Math.Max(s.Bounds.Width, s.Bounds.Height) / (double)Math.Min(s.Bounds.Width, s.Bounds.Height) - 3.556) < .05) onEdge.Checked = true;      // there is one
            var window = new RadioButton { Text = "In a window, on a second monitor", Checked = !onEdge.Checked, AutoSize = true, Margin = new Padding(22, 0, 0, 0) };
            if (which)
            {
                glass = Box(Products.Glass, false); quillToo = Box(Products.Quill, false);
                all.Controls.AddRange(new Control[] { glass, Words("Your character, maps, bags and professions on a second screen while you play."), window, onEdge, quillToo, Words("The levelling guide on cloudchaserxi.com follows your character by itself.") });
            }
            addons = Box(quill ? "Put its add-on in the game" : "Put the add-ons in the game", look);
            var place = Words("");
            var choose = new Button { Text = "Choose the game's folder", AutoSize = true, Padding = new Padding(8, 3, 8, 3), Margin = new Padding(22, 0, 0, 14) };
            update = Box("Keep " + (Home.ByStore ? "the add-ons" : name == null ? "everything" : quill ? name : "Glasswright and its add-ons") + " up to date", updates);
            start = Box("Start with Windows", starts);
            var yes = new Button { Text = go, DialogResult = DialogResult.OK, Size = new Size(130, 36) };
            var no = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Size = new Size(130, 36) };
            Action show = delegate
            {
                place.Text = game ?? "World of Warcraft: Forever was not found. Choose its folder, named _forever_, or untick this.";
                if (which) window.Enabled = onEdge.Enabled = Glass;
                yes.Enabled = (!addons.Checked || game != null) && (!which || Glass || Quill);
            };
            if (which) { glass.CheckedChanged += delegate { show(); }; quillToo.CheckedChanged += delegate { show(); }; }
            addons.CheckedChanged += delegate { show(); };
            choose.Click += delegate
            {
                using (var pick = new FolderBrowserDialog { Description = "Choose the World of Warcraft folder", ShowNewFolderButton = false, SelectedPath = game ?? "" })
                {
                    if (pick.ShowDialog(this) != DialogResult.OK) return;
                    string near = AddOns.Near(pick.SelectedPath);
                    if (near == null) { MessageBox.Show(this, "World of Warcraft: Forever is not in that folder.", "Cloudchaser Addons", MessageBoxButtons.OK, MessageBoxIcon.Information); return; }
                    game = near; addons.Checked = true; show();
                }
            };
            var buttons = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0, 6, 0, 0) };
            buttons.Controls.Add(yes); buttons.Controls.Add(no);
            if (name == Products.Glass)
            {
                all.Controls.Add(new Label { Text = "Where will you see it?", Font = new Font(Font, FontStyle.Bold), AutoSize = true, Margin = new Padding(0, 0, 0, 2) });
                all.Controls.AddRange(new Control[] { window, onEdge });
            }
            all.Controls.AddRange(new Control[] { addons, place, choose, update, Words(Home.ByStore ? "They go in once the game is closed. The app itself is updated by the Microsoft Store." : "New versions come from GitHub and go in once the game is closed."),
                start, Words("It runs as Cloudchaser Addons, the plane by the clock.\n" + (Home.ByStore ? "To remove it all, choose Remove Cloudchaser Addons in its menu." : "To remove it all, uninstall it in Windows' Installed apps.")), buttons });
            Controls.Add(all);
            AutoSize = true; AutoSizeMode = AutoSizeMode.GrowAndShrink; AcceptButton = yes; CancelButton = no;
            show();
            Shown += delegate { (yes.Enabled ? yes : choose).Focus(); };
        }
        CheckBox Box(string text, bool on) { return new CheckBox { Text = text, UseMnemonic = false, Checked = on, AutoSize = true, Font = new Font(Font, FontStyle.Bold), Margin = new Padding(3, 0, 0, 2) }; }
        static Label Words(string text) { return new Label { Text = text, AutoSize = true, MaximumSize = new Size(560, 0), Margin = new Padding(20, 0, 0, 12) }; }
    }
}
