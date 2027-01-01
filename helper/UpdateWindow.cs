// Cloudchaser Addons: the answer to "Check for updates". A small window of its own, because Windows may keep pop-ups quiet.
using System;
using System.Drawing;
using System.Windows.Forms;

sealed class UpdateWindow : Form
{
    static UpdateWindow up;
    public static void Open()
    {
        if (up == null || up.IsDisposed) up = new UpdateWindow();
        up.Say("Looking for a newer version", "", false);
        up.Show(); up.Activate();
    }
    // False if it has been closed in the meantime.
    public static bool Answer(string[] words, bool page)
    {
        if (up == null || up.IsDisposed || !up.Visible) return false;
        up.Say(words[0], words[1], page);
        return true;
    }

    // What there is to say. found: the version that is out, "" for none, null if GitHub did not say.
    public static string[] Words(string found, bool ready, bool playing, bool coming)
    {
        if (found == null) return new[] { "GitHub did not answer", "Is this PC online? Try again in a moment." };
        if (found == "") return new[] { "You are up to date", "Cloudchaser Addons " + Strip.Version + " is the newest version." };
        return new[] { "Cloudchaser Addons " + found + (ready ? " is ready" : " is out"),
            ready ? playing ? "It goes in when you close the game." : "It goes in now. The plane by the clock goes away for a moment and comes back."
                : coming ? "Its files are still on their way. It fetches them by itself within the hour." : "You can get it from the download page." };
    }

    readonly Label head = new Label { AutoSize = true, MaximumSize = new Size(400, 0), Margin = new Padding(3, 0, 0, 8) }, body = new Label { AutoSize = true, MaximumSize = new Size(400, 0), Margin = new Padding(3, 0, 0, 16) };
    readonly Button page = new Button { Text = "Download page", AutoSize = true, Padding = new Padding(8, 3, 8, 3), Margin = new Padding(0, 0, 8, 0) };

    UpdateWindow()
    {
        Text = "Cloudchaser Addons " + Strip.Version; Font = new Font("Segoe UI", 10.5f); AutoScaleMode = AutoScaleMode.Dpi; BackColor = Color.White; Icon = Parts.Icon() ?? SystemIcons.Application;
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = MinimizeBox = false; StartPosition = FormStartPosition.CenterScreen; TopMost = true;
        AutoSize = true; AutoSizeMode = AutoSizeMode.GrowAndShrink; MinimumSize = new Size(440, 0);
        head.Font = new Font("Segoe UI", 14f, FontStyle.Bold);
        var close = new Button { Text = "Close", Size = new Size(110, 34), Margin = new Padding(0) };
        close.Click += delegate { Close(); };
        page.Click += delegate { global::Update.Open(); Close(); };
        AcceptButton = CancelButton = close;
        var row = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = new Padding(3, 0, 0, 0) };
        row.Controls.Add(page); row.Controls.Add(close);
        var all = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoSize = true, Padding = new Padding(24, 20, 24, 20) };
        all.Controls.Add(head); all.Controls.Add(body); all.Controls.Add(row);
        Controls.Add(all);
    }

    void Say(string what, string more, bool link) { head.Text = what; body.Text = more; body.Visible = more != ""; page.Visible = link; }
}
