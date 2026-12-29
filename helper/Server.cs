// Glasswright helper: hands the latest reading to the panel, and the panel itself to a second screen, on this PC only.
using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

public static class Server
{
    public const int Port = 47841;

    static TcpListener listener;
    public static void Stop() { if (listener != null) try { listener.Stop(); } catch (SocketException) { } }

    public static void Start(Func<string> json, Func<int, byte[]> art, Func<int, string> press, Action update)
    {
        listener = new TcpListener(IPAddress.Loopback, Port);     // loopback: other devices cannot connect
        listener.Start();
        var t = new Thread(() =>
        {
            while (true)
            {
                TcpClient client;
                try { client = listener.AcceptTcpClient(); } catch (SocketException) { Thread.Sleep(200); continue; }     // a caller that hung up
                catch (InvalidOperationException) { return; }                // stopped
                ThreadPool.QueueUserWorkItem(_ => { try { using (client) Answer(client, json, art, press, update); } catch { } });
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    // Websites open in a browser on this PC are turned away. A panel in iCUE has no web address of its own.
    static bool Welcome(string origin)
    {
        Uri u;
        if (origin == null || !Uri.TryCreate(origin, UriKind.Absolute, out u)) return true;
        return !u.Scheme.StartsWith("http") || Local(u.Host);
    }
    static bool Local(string host) { return host == "127.0.0.1" || host == "localhost"; }

    // The second-screen edition: the files in the "panel" folder beside this program, and nothing outside it.
    static readonly string Folder = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "panel");
    static readonly Regex Name = new Regex(@"^(/[a-z0-9_-]+)*/[a-z0-9_-]+\.(html|css|js|jpg|png|webp|woff2)$", RegexOptions.IgnoreCase);
    public static bool HasPanel { get { return File.Exists(Path.Combine(Folder, "index.html")); } }
    static byte[] Page(string path, out string type)
    {
        type = null;
        if (path == "/") path = "/index.html";
        if (!Name.IsMatch(path)) return null;                         // so no "..", drive or odd character gets this far
        string file = Path.Combine(Folder, path.Substring(1).Replace('/', Path.DirectorySeparatorChar));
        if (!File.Exists(file)) return null;
        switch (Path.GetExtension(file).ToLowerInvariant())
        {
            case ".html": type = "text/html; charset=utf-8"; break;
            case ".css": type = "text/css; charset=utf-8"; break;
            case ".js": type = "text/javascript; charset=utf-8"; break;
            case ".jpg": type = "image/jpeg"; break;
            case ".woff2": type = "font/woff2"; break;
            default: type = "image/" + Path.GetExtension(file).Substring(1).ToLowerInvariant(); break;
        }
        return File.ReadAllBytes(file);
    }

    static void Answer(TcpClient client, Func<string> json, Func<int, byte[]> art, Func<int, string> press, Action update)
    {
        client.ReceiveTimeout = client.SendTimeout = 3000;
        var stream = client.GetStream();
        var buffer = new byte[8192];
        int n = 0;
        while (n < buffer.Length)
        {
            int got = stream.Read(buffer, n, buffer.Length - n);
            if (got <= 0) break;
            n += got;
            if (Encoding.ASCII.GetString(buffer, 0, n).Contains("\r\n\r\n")) break;
        }
        var lines = Encoding.ASCII.GetString(buffer, 0, n).Split(new[] { "\r\n" }, StringSplitOptions.None);
        var request = lines[0].Split(' ');
        string origin = null, host = "";
        bool asked = false;
        foreach (var line in lines)
        {
            if (line.StartsWith("Origin:", StringComparison.OrdinalIgnoreCase)) origin = line.Substring(7).Trim();
            if (line.StartsWith("Host:", StringComparison.OrdinalIgnoreCase)) host = line.Substring(5).Trim().Split(':')[0].ToLowerInvariant();
            if (line.StartsWith("X-Glasswright:", StringComparison.OrdinalIgnoreCase)) asked = true;       // a plain form or link on a website cannot send this
        }
        string status = "404 Not Found", kind = "application/json; charset=utf-8", keep = "no-store";
        var body = new byte[0];
        bool allowed = Welcome(origin) && Local(host);
        if (!allowed) status = "403 Forbidden";
        else if (request[0] == "OPTIONS") status = "204 No Content";
        else if (request[0] == "GET" && request.Length > 1)
        {
            string path = request[1].Split('?')[0];
            int file;
            string type;
            byte[] page = Page(path, out type);
            if (page != null) { status = "200 OK"; body = page; kind = type; keep = "no-cache"; }
            else if (path == "/glasswright") { status = "200 OK"; body = Encoding.UTF8.GetBytes(json()); }
            else if (path.StartsWith("/glasswright/art/") && int.TryParse(path.Substring("/glasswright/art/".Length), out file))
            {
                var picture = art(file);
                if (picture != null) { status = "200 OK"; body = picture; kind = "image/png"; keep = "max-age=86400"; }
            }
        }
        else if (request[0] == "POST" && request.Length > 1 && asked && request[1].StartsWith("/glasswright/press/"))
        {
            int button;
            if (int.TryParse(request[1].Substring("/glasswright/press/".Length), out button)) { status = "200 OK"; body = Encoding.UTF8.GetBytes("{\"said\":\"" + press(button) + "\"}"); }
        }
        else if (request[0] == "POST" && request.Length > 1 && asked && request[1] == "/glasswright/update") { update(); status = "200 OK"; body = Encoding.UTF8.GetBytes("{\"said\":\"ok\"}"); }
        var head = "HTTP/1.1 " + status + "\r\nContent-Type: " + kind + "\r\nContent-Length: " + body.Length
            + "\r\nCache-Control: " + keep + "\r\nConnection: close\r\n";
        if (allowed) head += "Access-Control-Allow-Origin: " + (origin ?? "*") + "\r\nAccess-Control-Allow-Private-Network: true\r\nAccess-Control-Allow-Headers: X-Glasswright\r\nVary: Origin\r\n";
        var headBytes = Encoding.ASCII.GetBytes(head + "\r\n");
        stream.Write(headBytes, 0, headBytes.Length);
        stream.Write(body, 0, body.Length);
    }
}
