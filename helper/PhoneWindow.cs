// Cloudchaser Addons: the window for phones and tablets. The switch, the code to scan, the devices that may come in, and Windows' firewall.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using Microsoft.Win32;

sealed class PhoneWindow : Form
{
    static PhoneWindow up;
    public static void Open()
    {
        if (up == null || up.IsDisposed) up = new PhoneWindow();
        up.Show(); up.Activate();
    }

    readonly CheckBox allow = new CheckBox { Text = "Let my phone or tablet show Glasswright", AutoSize = true, Margin = new Padding(3, 0, 0, 10) };
    readonly PictureBox picture = new PictureBox { Size = new Size(300, 300), BackColor = Color.White, SizeMode = PictureBoxSizeMode.CenterImage, Margin = new Padding(0, 0, 24, 0) };
    readonly Label address = Words(""), problem = Words("");
    readonly FlowLayoutPanel body = Column(), list = Column();
    string shown = "", told = null;

    static Label Words(string text) { return new Label { Text = text, AutoSize = true, MaximumSize = new Size(330, 0), Margin = new Padding(0, 0, 0, 12) }; }
    static FlowLayoutPanel Column() { return new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoSize = true, Margin = new Padding(0) }; }

    PhoneWindow()
    {
        Text = "Phone or tablet"; Font = new Font("Segoe UI", 10.5f); AutoScaleMode = AutoScaleMode.Dpi; BackColor = Color.White; Icon = Parts.Icon() ?? SystemIcons.Application;
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false; StartPosition = FormStartPosition.CenterScreen;
        AutoSize = true; AutoSizeMode = AutoSizeMode.GrowAndShrink;
        var all = Column(); all.Padding = new Padding(24, 20, 24, 20);
        allow.Font = new Font(Font, FontStyle.Bold);
        var side = Column();
        side.Controls.Add(Words("1.  Scan this with its camera and open the link. It has to be on the same Wi-Fi as this PC."));
        side.Controls.Add(Words("2.  iPhone or iPad: Share, then Add to Home Screen, and open it from there.\nAndroid: press the four corners at the top for full screen."));
        side.Controls.Add(address);
        var blocked = new Button { Text = "It doesn't open", AutoSize = true, Padding = new Padding(8, 2, 8, 2) };
        blocked.Click += delegate { Help(); };
        side.Controls.Add(blocked);
        var row = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = new Padding(0, 4, 0, 14) };
        row.Controls.Add(picture); row.Controls.Add(side);
        body.Controls.Add(row); body.Controls.Add(list);
        all.Controls.Add(allow); all.Controls.Add(problem); all.Controls.Add(body);
        Controls.Add(all);
        allow.Checked = Phone.On;
        allow.CheckedChanged += delegate { told = Phone.Switch(allow.Checked); shown = ""; Look(); };
        var again = new Timer { Interval = 1000, Enabled = true };
        again.Tick += delegate { Look(); };
        FormClosed += delegate { again.Dispose(); Phone.Hide(); };
        if (Phone.On && !Phone.Listening) told = Phone.Switch(true);
        Look();
    }

    // Once a second: a device that has just come in shows up, and a new address gets a new picture.
    void Look()
    {
        string at = Phone.Listening ? Phone.Address() : null;
        problem.Text = told ?? (Phone.Listening && at == null ? "This PC isn't on a home network just now." : "");
        problem.Visible = problem.Text != "";
        body.Visible = at != null;
        if (at == null) { shown = ""; Phone.Hide(); }
        else if (at != shown)
        {
            shown = at;
            string link = "http://" + at + ":" + Phone.Port + "/join/" + Phone.Show();
            var old = picture.Image; picture.Image = Draw(Qr.Make(link), picture.Width); if (old != null) old.Dispose();
            address.Text = "No camera? Type " + link;
        }
        var here = Phone.Devices; var now = DateTime.UtcNow;
        string key = "";
        foreach (var d in here) key += d.Lock + (now - d.Seen < TimeSpan.FromSeconds(6)) + "\n";
        if (key == (string)list.Tag) return;
        list.Tag = key;
        list.SuspendLayout();
        while (list.Controls.Count > 0) list.Controls[0].Dispose();
        foreach (var one in here)
        {
            var d = one;
            var line = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = new Padding(0, 0, 0, 4) };
            var gone = new Button { Text = "Remove", AutoSize = true, Margin = new Padding(0, 0, 12, 0) };
            gone.Click += delegate { Phone.Remove(d); Look(); };
            line.Controls.Add(gone);
            line.Controls.Add(new Label { Text = d.Name + (now - d.Seen < TimeSpan.FromSeconds(6) ? ", showing Glasswright now" : ", added " + d.Since), AutoSize = true, Margin = new Padding(0, 7, 0, 0) });
            list.Controls.Add(line);
        }
        list.ResumeLayout();
    }

    static Bitmap Draw(bool[,] code, int room)
    {
        int n = code.GetLength(0), k = Math.Max(1, room / (n + 8));       // four empty squares all round, which a camera needs
        var b = new Bitmap((n + 8) * k, (n + 8) * k);
        using (var g = Graphics.FromImage(b))
        {
            g.Clear(Color.White);
            for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) if (code[y, x]) g.FillRectangle(Brushes.Black, (x + 4) * k, (y + 4) * k, k, k);
        }
        return b;
    }

    // ---------------------------------------------------------------- Windows' firewall
    const string Rule = "Cloudchaser Addons (phone or tablet)";
    void Help()
    {
        if (MessageBox.Show(this, "First check that the phone or tablet is on this PC's Wi-Fi, not on mobile data or a guest network, and that no VPN is on.\n\nStill nothing? Windows' firewall may be in the way. Press OK to let devices on your home network reach Glasswright. Windows asks whether you allow the change.",
            Text, MessageBoxButtons.OKCancel, MessageBoxIcon.Information) != DialogResult.OK) return;
        string me = Application.ExecutablePath;
        // The Store's copy moves to a new folder with each version, so there the rule is for the port alone: it would stop working at the first update.
        string whose = Home.ByStore ? "" : " program=\"" + me + "\"";
        if (Run("cmd.exe", "/d /s /c \"netsh advfirewall firewall delete rule name=\"" + Rule + "\" & netsh advfirewall firewall delete rule name=all dir=in program=\"" + me + "\" & netsh advfirewall firewall add rule name=\"" + Rule + "\" dir=in action=allow" + whose + " protocol=TCP localport=" + Phone.Port + " remoteip=localsubnet profile=any\"", true))
            MessageBox.Show(this, "Done. Scan the code again.", Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
    }
    // For the uninstaller: takes away whatever Windows' firewall noted about this program. Windows asks for that, but only if there is something; with nobody there to ask, it is done only if it may be.
    public static void Forget(string program, bool quiet)
    {
        using (var k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\FirewallRules"))
        {
            if (k == null) return;
            foreach (var name in k.GetValueNames())
            {
                var rule = k.GetValue(name) as string;
                if (rule == null) continue;
                bool ours = Home.ByStore && rule.IndexOf("|Name=" + Rule + "|", StringComparison.OrdinalIgnoreCase) >= 0;
                if (!ours && Environment.ExpandEnvironmentVariables(rule).IndexOf("|App=" + program + "|", StringComparison.OrdinalIgnoreCase) < 0) continue;
                Run("cmd.exe", "/d /s /c \"netsh advfirewall firewall delete rule name=\"" + Rule + "\" & netsh advfirewall firewall delete rule name=all program=\"" + program + "\"\"", !quiet);
                return;
            }
        }
    }
    static bool Run(string tool, string words, bool ask)
    {
        try
        {
            var run = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, tool), words) { UseShellExecute = true, WindowStyle = ProcessWindowStyle.Hidden };
            if (ask) run.Verb = "runas";
            using (var p = Process.Start(run)) return p.WaitForExit(20000) && p.ExitCode == 0;
        }
        catch (Win32Exception) { return false; }                             // Windows asked, and the answer was no
    }
}
