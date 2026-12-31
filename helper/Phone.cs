// Cloudchaser Addons: Glasswright on a phone or tablet at home. Off until you switch it on in its window.
//
// It has a door of its own, apart from the one this PC uses (Server.cs), and it only shows: nothing that arrives here can press a key,
// start an update or open a file. A device gets in with a key of its own, which it is given when it scans the code on the PC's screen.
// The code works only while that window is open. Callers from outside the home network are turned away.
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

public static class Phone
{
    public const int Port = 47842;
    public sealed class Device { public string Lock, Name, Since; public DateTime Seen; }

    static readonly object One = new object();
    static readonly List<Device> devices = new List<Device>();
    static string note;                                            // the file that keeps the switch and the devices
    static bool on;
    static string code;                                            // what the picture on the screen says, or null while it is not up
    static TcpListener listener;
    static Func<string> json;
    static Func<int, byte[]> art;

    public static bool On { get { lock (One) return on; } }
    public static List<Device> Devices { get { lock (One) return new List<Device>(devices); } }

    public static void Start(string folder, Func<string> feed, Func<int, byte[]> pictures)
    {
        json = feed; art = pictures; note = Path.Combine(folder, "phones and tablets.txt");
        lock (One)
        {
            devices.Clear(); on = false;
            string[] lines;
            try { if (!File.Exists(note)) return; lines = File.ReadAllLines(note); } catch (Exception e) { if (!Usual(e)) throw; return; }
            foreach (var line in lines)
            {
                var c = line.Split('\t');
                if (c.Length == 3) devices.Add(new Device { Lock = c[0], Name = c[1], Since = c[2] }); else if (line == "on") on = true;
            }
            if (on) try { Listen(); } catch (SocketException) { }      // its window says so, and tries again
        }
    }
    static bool Usual(Exception e) { return e is IOException || e is UnauthorizedAccessException; }
    static void Save()
    {
        var s = new StringBuilder(on ? "on\r\n" : "off\r\n");
        foreach (var d in devices) s.Append(d.Lock).Append('\t').Append(d.Name).Append('\t').Append(d.Since).Append("\r\n");
        try { File.WriteAllText(note, s.ToString()); } catch (Exception e) { if (!Usual(e)) throw; }      // it holds until the program closes
    }

    // Says what is wrong, or null.
    public static string Switch(bool to)
    {
        lock (One)
        {
            if (to && listener == null) try { Listen(); } catch (SocketException) { return "Another program is using port " + Port + "."; }
            if (!to) Close();
            on = to; Save();
            return null;
        }
    }
    public static bool Listening { get { lock (One) return listener != null; } }
    public static void Stop() { lock (One) Close(); }
    static void Close() { code = null; if (listener != null) { var l = listener; listener = null; l.Stop(); } }
    public static void Remove(Device d) { lock (One) { devices.RemoveAll(x => x.Lock == d.Lock); Save(); } }

    // The code for the picture. Asked for as the window opens, and thrown away as it closes.
    public static string Show() { lock (One) return code = Random(5); }
    public static void Hide() { lock (One) code = null; }

    static string Random(int bytes)
    {
        var b = new byte[bytes];
        using (var r = RandomNumberGenerator.Create()) r.GetBytes(b);
        return Hex(b);
    }
    static string Hex(byte[] b) { return BitConverter.ToString(b).Replace("-", "").ToLowerInvariant(); }
    static string LockOf(string key) { using (var s = SHA256.Create()) return Hex(s.ComputeHash(Encoding.ASCII.GetBytes(key))); }      // the file keeps this, never the key

    // This PC's address at home: the network card that leads to the router, not a VPN or a virtual one.
    public static string Address()
    {
        string second = null;
        foreach (var card in NetworkInterface.GetAllNetworkInterfaces())
        {
            if (card.OperationalStatus != OperationalStatus.Up || card.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
            var at = card.GetIPProperties();
            bool out4 = false;
            foreach (var g in at.GatewayAddresses) if (g.Address.AddressFamily == AddressFamily.InterNetwork && !g.Address.Equals(IPAddress.Any)) out4 = true;
            bool wire = card.NetworkInterfaceType == NetworkInterfaceType.Ethernet || card.NetworkInterfaceType == NetworkInterfaceType.GigabitEthernet || card.NetworkInterfaceType == NetworkInterfaceType.Wireless80211;
            foreach (var a in at.UnicastAddresses)
            {
                if (a.Address.AddressFamily != AddressFamily.InterNetwork || !AtHome(a.Address)) continue;
                if (out4 && wire) return a.Address.ToString();
                if (out4 || wire) second = second ?? a.Address.ToString();
            }
        }
        return second;
    }
    public static bool AtHome(IPAddress a)
    {
        if (a.IsIPv4MappedToIPv6) a = a.MapToIPv4();
        if (a.AddressFamily != AddressFamily.InterNetwork) return false;
        var b = a.GetAddressBytes();
        return b[0] == 10 || b[0] == 127 || b[0] == 192 && b[1] == 168 || b[0] == 172 && b[1] >= 16 && b[1] < 32 || b[0] == 169 && b[1] == 254;
    }

    static void Listen()
    {
        var mine = new TcpListener(IPAddress.Any, Port);
        mine.Start(20);
        listener = mine;
        var t = new Thread(() =>
        {
            while (true)
            {
                TcpClient client;
                try { client = mine.AcceptTcpClient(); }
                catch (SocketException) { lock (One) if (listener != mine) return; Thread.Sleep(200); continue; }
                catch (InvalidOperationException) { return; }               // switched off
                ThreadPool.QueueUserWorkItem(_ => { try { using (client) Answer(client); } catch { } });
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    static string Kind(string agent)
    {
        if (agent.Contains("iPhone")) return "iPhone";
        if (agent.Contains("iPad")) return "iPad";
        if (agent.Contains("Android")) return agent.Contains("Mobile") ? "Android phone" : "Android tablet";
        if (agent.Contains("Macintosh")) return "iPad or Mac";              // an iPad says it is a Mac
        return agent.Contains("Windows") ? "Windows PC" : "Another device";
    }

    const string Looks = "<!DOCTYPE html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Glasswright</title><body style=\"margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#0d0f13;color:#f7f2e6;font:20px/1.45 system-ui,sans-serif;text-align:center\"><p id=\"p\" style=\"max-width:17em;padding:24px\">";
    const string Again = "Scan the code again. On your PC, right-click the plane by the clock and choose Phone or tablet.";
    // The key is given to a page that asks for it, not to whoever only looks at the address: a camera app may do that by itself.
    const string Join = Looks + "Connecting\u2026</p><script>fetch(location.pathname,{method:'POST'}).then(function(r){if(!r.ok)throw 0;return r.text()}).then(function(k){location.replace('/'+k+'/')}).catch(function(){document.getElementById('p').textContent='" + Again + "'})</script>";
    // For a phone's home screen: its own icon, and no browser bars where the phone allows that.
    const string HomeScreen = "<meta name=\"apple-mobile-web-app-capable\" content=\"yes\"><meta name=\"mobile-web-app-capable\" content=\"yes\"><meta name=\"apple-mobile-web-app-status-bar-style\" content=\"black\"><meta name=\"apple-mobile-web-app-title\" content=\"Glasswright\"><link rel=\"apple-touch-icon\" href=\"resources/window.png\"></head>";

    static void Answer(TcpClient client)
    {
        client.ReceiveTimeout = client.SendTimeout = 5000;
        if (!AtHome(((IPEndPoint)client.Client.RemoteEndPoint).Address)) return;
        var stream = client.GetStream();
        var lines = Server.Request(stream);
        var first = lines[0].Split(' ');
        if (first.Length < 2) return;
        string host = "", agent = "", path = first[1].Split('?')[0];
        foreach (var line in lines)
        {
            if (line.StartsWith("Host:", StringComparison.OrdinalIgnoreCase)) host = line.Substring(5).Trim();
            if (line.StartsWith("User-Agent:", StringComparison.OrdinalIgnoreCase)) agent = line.Substring(11);
        }
        string status = "403 Forbidden", kind = "text/html; charset=utf-8", keep = "no-store";
        var body = Encoding.UTF8.GetBytes(Looks + Again + "</p>");
        // Asked for by its own number, so a website that borrows this address under a name of its own gets nothing.
        if (host == ((IPEndPoint)client.Client.LocalEndPoint).Address + ":" + Port)
        {
            var parts = path.Split(new[] { '/' }, 3);                    // "", the key or "join", and the rest
            if (parts.Length == 3 && parts[1] == "join")
            {
                bool right;
                lock (One) right = code != null && parts[2] == code;
                if (right && first[0] == "GET") { status = "200 OK"; body = Encoding.UTF8.GetBytes(Join); }
                else if (right && first[0] == "POST")
                {
                    string key = Random(16);
                    lock (One) { devices.Add(new Device { Lock = LockOf(key), Name = Kind(agent), Since = DateTime.Now.ToString("d MMM, HH:mm", System.Globalization.CultureInfo.InvariantCulture), Seen = DateTime.UtcNow }); Save(); }
                    status = "200 OK"; kind = "text/plain"; body = Encoding.ASCII.GetBytes(key);
                }
            }
            else if (parts.Length == 3 && first[0] == "GET" && Known(parts[1]))
            {
                string rest = "/" + parts[2], type;
                int file;
                var page = Server.Page(rest, out type);
                status = "200 OK";
                if (page != null)
                {
                    body = page; kind = type; keep = "no-cache";
                    if (rest == "/" || rest == "/index.html") body = Encoding.UTF8.GetBytes(Encoding.UTF8.GetString(page).Replace("</head>", HomeScreen));
                }
                else if (rest == "/glasswright") { body = Encoding.UTF8.GetBytes(json()); kind = "application/json; charset=utf-8"; }
                else
                {
                    var picture = rest.StartsWith("/glasswright/art/") && int.TryParse(rest.Substring("/glasswright/art/".Length), out file) ? art(file) : null;
                    if (picture != null) { body = picture; kind = "image/png"; keep = "private, max-age=86400"; }
                    else { status = "404 Not Found"; body = new byte[0]; }
                }
            }
        }
        var head = Encoding.ASCII.GetBytes("HTTP/1.1 " + status + "\r\nContent-Type: " + kind + "\r\nContent-Length: " + body.Length + "\r\nCache-Control: " + keep
            + "\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nCross-Origin-Resource-Policy: same-origin\r\nConnection: close\r\n\r\n");
        stream.Write(head, 0, head.Length);
        stream.Write(body, 0, body.Length);
    }

    static bool Known(string key)
    {
        if (key.Length != 32) return false;
        string its = LockOf(key);
        lock (One) foreach (var d in devices) if (d.Lock == its) { d.Seen = DateTime.UtcNow; return true; }
        return false;
    }
}
