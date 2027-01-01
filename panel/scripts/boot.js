/* Glasswright: starts the panel. The one iCUE imported keeps the version it came with, but the helper on this PC carries the pages too.
   If the helper's are newer, the Edge Panel shows those, so it need not be imported again for every update. */
(function () {
  "use strict";
  var VERSION = "1.2.0", HELPER = "http://127.0.0.1:47841/", FILES = ["index.html", "styles/main.css", "scripts/glass.js", "scripts/main.js"];
  function higher(a, b) {
    a = String(a).split("."); b = String(b).split(".");
    for (var i = 0; i < 3; i++) if (+a[i] !== +b[i]) return +a[i] > +b[i];
    return false;
  }
  function own() {
    ["scripts/glass.js", "scripts/main.js"].forEach(function (name) { var s = document.createElement("script"); s.async = false; s.src = name; document.body.appendChild(s); });
  }
  function get(name, wait) {
    var stop = new AbortController(), late = setTimeout(function () { stop.abort(); }, wait);
    return fetch(HELPER + name, { cache: "no-store", signal: stop.signal }).then(function (r) {
      if (!r.ok) throw new Error(name);
      return r.text();
    }).then(function (t) { clearTimeout(late); return t; });
  }
  function theirs(files) {
    var page = new DOMParser().parseFromString(files[0], "text/html"), base = document.createElement("base"), style = document.createElement("style");
    if (!page.getElementById("stage")) throw new Error("not the panel");
    [].forEach.call(page.querySelectorAll("script"), function (s) { s.remove(); });
    base.href = HELPER; style.textContent = files[1];                  // from here on every picture and font comes from the helper too
    document.head.insertBefore(base, document.head.firstChild);
    [].forEach.call(document.querySelectorAll('link[rel="stylesheet"]'), function (l) { l.remove(); });
    document.head.appendChild(style);
    document.body.innerHTML = page.body.innerHTML;
    files.slice(2).forEach(function (code) { var s = document.createElement("script"); s.textContent = code; document.body.appendChild(s); });
  }
  // The Companion comes from the helper in the first place.
  if (location.port === "47841" || /^\/[0-9a-f]{32}\//.test(location.pathname) || /[?&]companion/.test(location.search)) return own();
  // Half a second first: roll quickly through the pages of an Edge and a page that has already gone by has loaded nothing.
  setTimeout(function () { get("glasswright", 1200).then(function (t) {
    var feed = JSON.parse(t);
    if (!feed.edge || !higher(feed.helper, VERSION)) return null;
    return Promise.all(FILES.map(function (f) { return get(f, 5000); }));
  }).catch(function () { return null; }).then(function (files) {
    try { if (files) return theirs(files); } catch (e) { console.error(e); }
    own();
  }); }, 500);
})();
