// Cloudchaser Addons: Touch buttons. Optional, off until switched on from the tray icon, and no use without the Touch add-on.
//
// One touch on the panel presses one key combination, once. There is no list of keys to run through, no repeat, no timer
// and nothing that presses by itself. The add-on decides what each key does; none of them casts, moves, targets, buys, sells or loots.
using System;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

static class Touch
{
    static readonly string Note = Path.Combine(Home.Data, "touch buttons are on.txt");
    static readonly object One = new object();
    static DateTime last = DateTime.MinValue;
#if STORE
    public static readonly bool Offered = false;                       // the Store's copy comes without them: nothing in it can press a key
#else
    public static readonly bool Offered = true;
#endif
    static volatile bool on = Offered && File.Exists(Note);
    public static bool On { get { return on; } }
    public static void Read() { on = Offered && File.Exists(Note); }            // again, once an older helper has handed on its switches

    // ---------------------------------------------------------------- the switch, and the warning that comes with it
    public const string Heading = "Touch buttons: use at your own risk";
    public static readonly string[] Warning =
    {
        "Buttons on the Glasswright panel will press keys in World of Warcraft for you: to open your bags, tidy them, or point Polestar at someone in town.",
        "This is a grey area. Blizzard has not approved it. Its licence does not allow outside programs that make play easier, and it can warn, suspend or close an account.",
        "Do your own research before you turn this on. I use them, and players press keys with a Stream Deck in much the same way, but nobody can promise you that it is safe.",
        "One touch presses one key, once. Nothing is pressed in a fight, and nothing is pressed unless you touch it. Everything else in Glasswright works the same with this off."
    };

    public static void Switch()
    {
        if (!on) using (var ask = new Question()) if (ask.ShowDialog() != DialogResult.OK) return;
        on = !on;
        try { if (on) File.WriteAllText(Note, "Touch buttons were switched on from the helper's icon. Switch them off there, or delete this file while the helper is closed."); else File.Delete(Note); }
        catch (Exception e) { if (!(e is IOException || e is UnauthorizedAccessException)) throw; }        // it holds until the helper closes
    }

    public sealed class Question : Form
    {
        public Question()
        {
            Text = "Glasswright"; Font = new Font("Segoe UI", 10.5f); AutoScaleMode = AutoScaleMode.Dpi; TopMost = true;
            FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = MinimizeBox = false; StartPosition = FormStartPosition.CenterScreen; BackColor = Color.White;
            var all = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoSize = true, Padding = new Padding(24, 20, 24, 20) };
            all.Controls.Add(new Label { Text = "\u26a0  " + Heading, Font = new Font("Segoe UI", 17f, FontStyle.Bold), AutoSize = true, Margin = new Padding(0, 0, 0, 10) });
            foreach (var line in Warning) all.Controls.Add(new Label { Text = line, AutoSize = true, MaximumSize = new Size(600, 0), Margin = new Padding(0, 0, 0, 12) });
            var read = new CheckBox { Text = "I have read this. It is my choice and my risk.", AutoSize = true, Font = new Font(Font, FontStyle.Bold), Margin = new Padding(3, 4, 0, 14) };
            var yes = new Button { Text = "Turn on", DialogResult = DialogResult.OK, Enabled = false, Size = new Size(130, 36) };
            var no = new Button { Text = "Leave off", DialogResult = DialogResult.Cancel, Size = new Size(130, 36) };
            read.CheckedChanged += delegate { yes.Enabled = read.Checked; };
            var buttons = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0) };
            buttons.Controls.Add(no); buttons.Controls.Add(yes);
            all.Controls.Add(read); all.Controls.Add(buttons); Controls.Add(all);
            AutoSize = true; AutoSizeMode = AutoSizeMode.GrowAndShrink; AcceptButton = CancelButton = no;
            Shown += delegate { no.Focus(); };
        }
    }

    // ---------------------------------------------------------------- one touch
    [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint type);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    const byte Ctrl = 0x11, Shift = 0x10, F1 = 0x70, F24 = 0x87;

    // The same eleven as in the add-on: Ctrl and Shift with F1, F2, F3 and F5 to F12. F4 is left out on purpose: with Alt or Ctrl it closes things.
    static readonly byte[] Keys = { F1, F1 + 1, F1 + 2, F1 + 4, F1 + 5, F1 + 6, F1 + 7, F1 + 8, F1 + 9, F1 + 10, F1 + 11 };

    static bool Held(int key) { return (GetAsyncKeyState(key) & 0x8000) != 0; }
    static void Send(byte key, bool down) { keybd_event(key, (byte)MapVirtualKey(key, 0), down ? 0u : 2u, UIntPtr.Zero); }

    // "refusal" is asked last thing before the key goes down, so a fight that starts meanwhile still stops it.
    public static string Press(int n, IntPtr game, Func<string> refusal)
    {
        if (!Offered) return "Not in this copy";
        if (n < 1 || n > Keys.Length) return "No such button";
        lock (One)
        {
            if (!on) return "Switched off";
            if ((DateTime.UtcNow - last).TotalSeconds < 1) return "One at a time";
            string no = refusal();
            if (no != null) return no;
            if (Held(Ctrl) || Held(0x12) || Held(Shift) || Held(0x5B) || Held(0x5C)) return "Let go of Ctrl, Alt and Shift";
            last = DateTime.UtcNow;
            if (GetForegroundWindow() != game)
            {
                keybd_event(F24, 0, 0, UIntPtr.Zero); keybd_event(F24, 0, 2, UIntPtr.Zero);     // Windows lets a program change windows only after a key; F24 does nothing
                SetForegroundWindow(game); Thread.Sleep(300);
                if (GetForegroundWindow() != game) return "Click on the game first";
                no = refusal();
                if (no != null) return no;
            }
            var keys = new[] { Ctrl, Shift, Keys[n - 1] };
            int down = 0;
            try
            {
                for (; down < 2; down++) { Send(keys[down], true); Thread.Sleep(25); }
                if (GetForegroundWindow() != game) return "Click on the game first";
                down = 3; Send(keys[2], true); Thread.Sleep(80);
            }
            finally { while (down > 0) { Send(keys[--down], false); Thread.Sleep(15); } }
            return "ok";
        }
    }
}
