// Cloudchaser Addons: hands the latest reading to the panel, and the panel itself to a second screen, on this PC only.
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
    const string GuideHome = "https://cloudchaserxi.com";

    static TcpListener listener;
    public static void Stop() { if (listener != null) try { listener.Stop(); } catch (SocketException) { } }

    public static void Start(Func<string> json, Func<int, byte[]> art, Func<int, string> press, Action update, Action edge = null, Func<string> guide = null)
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
                ThreadPool.QueueUserWorkItem(_ => { try { using (client) Answer(client, json, art, press, update, edge, guide); } catch { } });
            }
        });
        t.IsBackground = true;
        t.Start();
    }

    // Websites open in a browser on this PC are turned away. A panel in iCUE has no web address of its own.
    // One page may ask for one thing: the Quill & Compass guide, for the line that fills it in ("/quill").
    static bool Welcome(string origin, string path)
    {
        if (path == "/quill" && origin == GuideHome) return true;
        Uri u;
        if (origin == null || !Uri.TryCreate(origin, UriKind.Absolute, out u)) return true;
        return !u.Scheme.StartsWith("http") || Local(u.Host);
    }
    static bool Local(string host) { return host == "127.0.0.1" || host == "localhost"; }

    // The second-screen edition: the files in the "panel" folder beside this program, and nothing outside it.
    static readonly string Folder = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "panel");
    static readonly Regex Name = new Regex(@"^(/[a-z0-9_-]+)*/[a-z0-9_-]+\.(html|css|js|jpg|png|svg|webp|woff2)$", RegexOptions.IgnoreCase);
    public static Func<string, byte[]> Inside;                      // where the same files come from when they travel inside the program
    public static bool HasPanel { get { return Inside != null || File.Exists(Path.Combine(Folder, "index.html")); } }
    public static byte[] Page(string path, out string type)
    {
        type = null;
        if (path == "/") path = "/index.html";
        if (!Name.IsMatch(path)) return null;                         // so no "..", drive or odd character gets this far
        string file = Path.Combine(Folder, path.Substring(1).Replace('/', Path.DirectorySeparatorChar));
        byte[] page = Inside != null ? Inside(path.Substring(1)) : File.Exists(file) ? File.ReadAllBytes(file) : null;
        if (page == null) return null;
        switch (Path.GetExtension(file).ToLowerInvariant())
        {
            case ".html": type = "text/html; charset=utf-8"; break;
            case ".css": type = "text/css; charset=utf-8"; break;
            case ".js": type = "text/javascript; charset=utf-8"; break;
            case ".svg": type = "image/svg+xml"; break;
            case ".jpg": type = "image/jpeg"; break;
            case ".woff2": type = "font/woff2"; break;
            default: type = "image/" + Path.GetExtension(file).Substring(1).ToLowerInvariant(); break;
        }
        return page;
    }

    // The lines of what was asked, up to the empty one.
    public static string[] Request(Stream stream) { byte[] rest; return Request(stream, out rest); }
    static string[] Request(Stream stream, out byte[] rest)
    {
        var buffer = new byte[8192];
        int n = 0;
        while (n < buffer.Length)
        {
            int got = stream.Read(buffer, n, buffer.Length - n);
            if (got <= 0) break;
            n += got;
            if (Encoding.ASCII.GetString(buffer, 0, n).Contains("\r\n\r\n")) break;
        }
        string text = Encoding.ASCII.GetString(buffer, 0, n);
        int end = text.IndexOf("\r\n\r\n");
        rest = new byte[end < 0 ? 0 : n - end - 4];                     // the beginning of what was sent along
        Array.Copy(buffer, n - rest.Length, rest, 0, rest.Length);
        return (end < 0 ? text : text.Substring(0, end + 4)).Split(new[] { "\r\n" }, StringSplitOptions.None);
    }
    // What was sent along, whole, or null if it is too much or does not all come.
    static byte[] Along(Stream stream, byte[] rest, int length)
    {
        if (length < rest.Length || length > Album.Most) return null;
        var all = new byte[length];
        int n = rest.Length;
        Array.Copy(rest, all, n);
        while (n < length)
        {
            int got = stream.Read(all, n, length - n);
            if (got <= 0) return null;
            n += got;
        }
        return all;
    }

    static void Answer(TcpClient client, Func<string> json, Func<int, byte[]> art, Func<int, string> press, Action update, Action edge = null, Func<string> guide = null)
    {
        client.ReceiveTimeout = client.SendTimeout = 3000;
        var stream = client.GetStream();
        byte[] rest;
        var lines = Request(stream, out rest);
        var request = lines[0].Split(' ');
        string origin = null, host = "";
        bool asked = false;
        int length = 0;
        foreach (var line in lines)
        {
            if (line.StartsWith("Origin:", StringComparison.OrdinalIgnoreCase)) origin = line.Substring(7).Trim();
            if (line.StartsWith("Host:", StringComparison.OrdinalIgnoreCase)) host = line.Substring(5).Trim().Split(':')[0].ToLowerInvariant();
            if (line.StartsWith("Content-Length:", StringComparison.OrdinalIgnoreCase)) int.TryParse(line.Substring(15).Trim(), out length);
            if (line.StartsWith("X-Glasswright:", StringComparison.OrdinalIgnoreCase)) asked = true;       // a plain form or link on a website cannot send this
        }
        string status = "404 Not Found", kind = "application/json; charset=utf-8", keep = "no-store";
        var body = new byte[0];
        bool allowed = Welcome(origin, request.Length > 1 ? request[1] : "") && Local(host);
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
            else if (path == "/quill" && guide != null) { status = "200 OK"; body = Encoding.UTF8.GetBytes(guide()); }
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
        else if (request[0] == "POST" && request.Length > 1 && asked && request[1] == "/glasswright/edge" && edge != null) { edge(); status = "200 OK"; body = Encoding.UTF8.GetBytes("{\"said\":\"ok\"}"); }
        else if (request[0] == "POST" && request.Length > 1 && asked && request[1] == "/glasswright/picture")
        {
            string kept = null;
            try { kept = Album.Keep(Along(stream, rest, length), DateTime.Now); } catch (IOException) { } catch (UnauthorizedAccessException) { }
            status = "200 OK"; body = Encoding.UTF8.GetBytes(kept == null ? "{\"said\":\"no\"}" : "{\"said\":\"ok\",\"name\":\"" + kept + "\"}");
        }
        var head = "HTTP/1.1 " + status + "\r\nContent-Type: " + kind + "\r\nContent-Length: " + body.Length
            + "\r\nCache-Control: " + keep + "\r\nConnection: close\r\n";
        if (allowed) head += "Access-Control-Allow-Origin: " + (origin ?? "*") + "\r\nAccess-Control-Allow-Private-Network: true\r\nAccess-Control-Allow-Headers: X-Glasswright\r\nVary: Origin\r\n";
        var headBytes = Encoding.ASCII.GetBytes(head + "\r\n");
        stream.Write(headBytes, 0, headBytes.Length);
        stream.Write(body, 0, body.Length);
    }
}
