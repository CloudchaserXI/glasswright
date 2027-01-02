/* Glasswright: the panel. Reads the helper on this PC a few times a second and draws the pages.
   It only shows information, unless Touch buttons are switched on in the helper: then a button can ask the helper to press one key. */
(function () {
  "use strict";
  var VERSION = "1.4.0", PROTOCOL = 2, ADDONS = "1.4.0";       // the last version in which the add-ons themselves changed
  var MAP_W = 1554, MAP_H = 1036, VIEW_W, VIEW_H;            // the game's maps are 3 wide to 2 high
  function id(n) { return document.getElementById(n); }
  var USED = false; try { USED = Object.keys(localStorage).some(function (k) { return k.indexOf("glasswright:") === 0; }); } catch (e) {}     // has this panel been here before?
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return "&#" + c.charCodeAt(0) + ";"; }); }
  function put(n, html) { var e = id(n); if (e.shown !== html) { e.shown = html; e.innerHTML = html; } }     // redraw only what changed

  // The same panel comes in two editions. iCUE shows it on an Edge. The helper serves it as a page of its own for any other screen, and there
  // it keeps its own settings and, on a screen of the usual shape, uses the tall layout.
  // A phone or tablet at home gets the same page through an address of its own, which starts with its key. There the pages may scroll.
  var PHONE = (/^\/[0-9a-f]{32}(?=\/)/.exec(location.pathname) || [""])[0], DEMO = window.glasswrightDemo, FEED = DEMO ? "demo" : (PHONE || "http://127.0.0.1:47841") + "/glasswright";      // DEMO: the one to try on the website, with invented characters and no helper
  var ALONE = !!PHONE || location.port === "47841" || /[?&]companion/.test(location.search), tall = null, lean = false, wide = false, upright = false, TAP = PHONE || DEMO ? "click" : "pointerdown";      // where a page scrolls, a finger put down may only be the start of that

  // ---------------------------------------------------------------- settings
  // iCUE makes each setting a global by name, and does not always say when one changes, so they are read afresh every time.
  function setting(name, standard) {
    if (ALONE) { var mine = store("glasswright:settings") || {}; return name in mine ? mine[name] : standard; }
    try { var v = (0, eval)("typeof " + name + " === 'undefined' ? undefined : " + name); return v === undefined || v === null || v === "" ? standard : v; }
    catch (e) { return standard; }
  }
  function on(name) { var v = setting(name, true); return v === true || v === "true" || v === 1; }

  // ---------------------------------------------------------------- words and numbers
  var number = function (n) { return Math.round(n).toLocaleString("en-GB"); };
  function money(copper) {
    var c = Math.abs(Math.round(copper)), g = Math.floor(c / 10000), s = Math.floor(c / 100) % 100, sign = copper < 0 ? "\u2212" : "";
    var parts = g ? [[number(g), "g"], [s, "s"]] : [[s, "s"], [c % 100, "c"]];
    return sign + (parts.filter(function (p) { return p[0] !== 0; }).map(function (p) { return p[0] + p[1]; }).join(" ") || "0c");
  }
  function span(seconds) {
    var m = Math.floor(seconds / 60), h = Math.floor(m / 60);
    return h ? h + "h " + ("0" + m % 60).slice(-2) + "m" : m ? m + "m" : "Under 1m";
  }
  function table(text) { return text ? text.split("\n").map(function (l) { return l.split("\t"); }) : []; }
  // A picture from the player's own game, or a gem of glass until there is one.
  var MOODS = { mood1: "M13 28Q20 20 27 28", mood2: "M13 25.5H27", mood3: "M12 23.5Q20 32 28 23.5" };
  function pic(n) { n = String(n || "").replace("i:", ""); if (MOODS[n]) return '<i class="pic own"><svg viewBox="0 0 40 40" fill="none" stroke-linecap="round"><circle cx="20" cy="20" r="14.5" fill="var(--a)" stroke="#07080b" stroke-width="3"/><path d="' + MOODS[n] + '" stroke="#07080b" stroke-width="3"/><circle cx="15" cy="16.5" r="2.1" fill="#07080b"/><circle cx="25" cy="16.5" r="2.1" fill="#07080b"/></svg></i>';
    if (/^art:/.test(n)) return '<i class="pic own"><img src="art/' + n.slice(4) + '.webp"></i>'; if (n === "wolf" || n === "imp") return '<i class="pic beast"><img src="art/' + (n === "wolf" ? "hunter-wolf" : "warlock-imp") + '.webp"></i>'; return '<i class="pic">' + (+n ? '<img src="' + FEED + "/art/" + (+n) + (DEMO ? ".jpg" : "") + '">' : "") + "</i>"; }
  document.addEventListener("error", function (e) { if (e.target.closest && e.target.closest(".pic,#face,#pins image")) e.target.remove(); }, true);
  function row(picture, name, value, note, count, low) { return '<div class="r">' + (picture === null ? "" : pic(picture)) + (count > 1 ? '<span class="many"><u>' + esc(name) + "</u><em>\u00d7" + count + "</em></span>" : "<span>" + esc(name) + "</span>") + (note ? "<small>" + esc(note) + "</small>" : "") + (low ? LOW(low) : "") + "<b>" + esc(value) + "</b></div>"; }
  function LOW(word) { return '<span class="tag low">' + (word === true ? "LOW" : word) + "</span>"; }
  function rows(list) { return list.map(function (r) { return row(null, r[0], r[1]); }).join(""); }
  // What to say in an empty box. If the add-on could not read that part (its letter is given), it says that instead.
  var faults = {}, slips = {};
  function none(text, part) { return '<div class="empty">' + (part && faults[part] ? "Not available" : text) + "</div>"; }
  // Draws one part of a page. If it fails, only its own boxes go blank and the rest carries on.
  function part(name, boxes, fn) {
    try { fn(); delete slips[name]; }
    catch (e) { if (!slips[name]) console.error(name, e); slips[name] = true; boxes.forEach(function (n) { put(n, none("Not available")); }); }
  }
  var SLOTS = ["", "Head", "Neck", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Ring", "Ring", "Trinket", "Trinket", "Back", "Main hand", "Off hand", "Ranged"];

  // ---------------------------------------------------------------- what the helper last said
  var feed = null, failures = 0, page = null, chosen = null, was = "", questPage = 0, repPage = 0;

  // Glass is painted once for each size, class and value, and only again when one of them changes.
  var cls = "HUNTER";
  function painted(canvas, key, paint) { if (canvas.painted !== key) { canvas.painted = key; paint(); } }
  var glass = new Image();
  glass.onload = function () { panes(); };
  // Pages with a painting of their own. Until it has loaded, or if it is missing, they stand on the plain glass.
  var scenes = {};
  function pictures() {
  scenes = {}; var from = tall || upright ? "art/tall/" : "art/", mine = scenes;
  glass.src = (lean ? "art/tall/" : from) + "glass.jpg";
  if (!lean) ["quests", "bags", "crafting", "session"].forEach(function (p) {
    var i = new Image();
    i.onload = function () { if (scenes !== mine) return; scenes[p] = i; id(p).querySelectorAll(".glow,#hourglass").forEach(function (e) { e.style.visibility = "visible"; }); draw(); };
    i.src = from + "page-" + p + ".jpg";
  });
  }
  // On an Edge that stands upright each painting is cut to its subject: the left of the cut, the size it is drawn at, a height in the painting, where that comes on the panel, and where it has gone over into plain glass. Where the painting stands under the text, the last figure is where it begins to come out of the glass.
  var CUTS = { quests: [1196, .62, 200, 1772, 2700, 1716], bags: [850, .52, 330, 1890, 2700, 1796], crafting: [1230, .5414, 130, 1774, 2700, 1706], session: [933, 1, 365, 1672, 2900, 1576], up: [1185, 1.45, 695, 1290, 2420] };
  function panes() {
    var wall = id("wall"), lamp = page === "character" ? (tall ? 700 : 460) : 1360, scene = !statusOpen && !settingsOpen && !newsOpen && scenes[page];
    var whole = glass.complete && glass.naturalWidth > 0;      // a picture knows its size before all of it has arrived, and drawn then it would stay empty
    if (lean) { if (whole) { var ww = parseInt(id("stage").style.width, 10), wh = parseInt(id("stage").style.height, 10), past = Math.min(0, (ww - wh * 16 / 9) / 2);      // the glass covers the screen, and what is past its sides is not seen
      painted(wall, [cls, ww, wh].join(), function () { (wall.again = function (c, picture) { Glass.wall(c, ww, wh, cls, picture, ww / 2, false, past, past < 0 ? 0 : (wh - ww * 9 / 16) / 2, null); })(wall, glass); }); } }
    else if (upright) { if (whole) { var cut = scene && CUTS[up ? "up" : page], where = [720 + 2 * side, 2560 + 2 * above, side, above]; painted(wall, [cls, page === "character", cut ? scene.src + cut : "", where].join(), function () { (wall.again = function (c, picture, plain) { Glass.upright(c, where[0], where[1], cls, cut ? plain : picture, cut && picture, cut, where[2], where[3], page === "character"); })(wall, cut ? scene : glass, glass); wall.from = [(cut ? scene : glass).src, glass.src]; }); } }
    else if (scene || whole) painted(wall, [cls, lamp, scene ? page : "", (scene || glass).src, !!whole, side, above].join(), function () { var room = [2560 + 2 * side, (tall ? 1440 : 720) + 2 * above, side, above], both = whole; (wall.again = function (c, picture, plain) { Glass.wall(c, room[0], room[1], cls, picture, lamp + room[2], !!scene, room[2], room[3], plain); })(wall, scene || glass, both ? glass : null); wall.from = [(scene || glass).src, glass.src]; });
    [].forEach.call(document.querySelectorAll(".p"), function (p, n) {
      var w = p.offsetWidth, h = p.offsetHeight, c = p.querySelector("canvas.pane");
      if (!w) return;
      if (!c) { c = document.createElement("canvas"); c.className = "pane"; p.insertBefore(c, p.firstChild); }
      painted(c, [cls, w, h].join(), function () { Glass.pane(c, w, h, cls, n + 1); });
    });
  }
  // How brightly the thing that glows in a page's painting burns, from 0 to 1. Always an extra to words or a number.
  function glow(p, v) {
    var g = id(p).querySelector(".glow").children, use = on("lightUp");
    g[0].style.opacity = use ? 1 - v : 0; g[1].style.opacity = use ? v : 0;
  }
  function glassBar(canvas, value, extra, count) {
    var w = canvas.offsetWidth, h = canvas.offsetHeight;
    if (w) painted(canvas, [cls, w, h, value.toFixed(3), extra.toFixed(3), count].join(), function () { Glass.bar(canvas, w, h, cls, value, extra, count); });
  }
  function bars(where) { [].forEach.call(where.querySelectorAll("canvas[data-v]"), function (c) { glassBar(c, +c.dataset.v, 0, +c.dataset.n); }); }

  // ---------------------------------------------------------------- the rail
  var PAGES = [["character", "Character", "showCharacter"], ["map", "Map", "showMap"], ["quests", "Quests", "showQuests"], ["bags", "Bags", "showBags"], ["crafting", "Crafting", "showCrafting"], ["session", "Session", "showSession"]];
  function rail() {
    var open = PAGES.filter(function (p) { return on(p[2]); });
    if (!open.length) open = [PAGES[0]];
    function has(k) { return open.some(function (p) { return p[0] === k; }); }
    // once on arriving and once on leaving, so a page picked by hand stays put
    var now = !feed || !feed.live ? "" : (feed.vendor || feed.bank) && on("bagsAtVendor") ? "bags" : feed.taxi && on("mapInFlight") || inDungeon() && on("dungeonInside") || inBattle() && on("battleInside") ? "map" : "";
    if (now !== was) { was = now; page = now && has(now) ? now : chosen; }
    if (up) page = "session"; else if (!has(page)) page = has(setting("firstPage", "character")) ? setting("firstPage", "character") : open[0][0];
    if (!has(chosen)) chosen = page;
    put("rail", open.map(function (p) {
      return '<button data-page="' + p[0] + '"' + (p[0] === page ? ' class="on"' : "") + '><canvas></canvas><img src="art/tab-' + p[0] + '.webp"><span>' + p[1] + "</span></button>";
    }).join(""));
    [].forEach.call(id("rail").children, function (b, n) {
      var c = b.firstChild, w = b.offsetWidth, h = b.offsetHeight;
      painted(c, [cls, w, h].join(), function () { Glass.lancet(c, w, h, cls, b.className === "on", n + 1); });
    });
  }
  id("rail").addEventListener("pointerdown", function (e) {
    var b = e.target.closest("button");
    if (b) { page = chosen = b.dataset.page; statusOpen = settingsOpen = false; if (newsOpen) read(); draw(); }
  });

  // ---------------------------------------------------------------- touch buttons
  // Optional, and off until switched on in the helper. The numbers are the add-on's (Touch.lua). A button shows only if it works for this player.
  var BAGS = [[1, "Open bags"], [2, "Tidy bags"]], WAYS = [[3, "Repairs", "repair", "Repairs", "repair"], [4, "Vendor", "vendor", "Vendor", "vendor"], [5, "Auctioneer", "auction", "Auction house", "auctioneer"], [6, "Innkeeper", "inn", "Inn", "innkeeper"], [7, "Class trainer", "trainer", "mine", "class trainer"], [8, "Stable", "stable", "Stable", "stable master"], [9, "Mailbox", "mail", "", "mailbox"], [10, "Bank", "bank", "Bank", "bank"]];
  var answer = {}, asking = 0;
  function touchable(n) {
    if (!feed || !feed.touch || !feed.touchAddon || !feed.live) return false;
    var t = table(feed.blocks.H).filter(function (h) { return h[0] === "touch"; })[0];
    return !!t && (t[2] || "").split(" ").indexOf(String(n)) >= 0;
  }
  function button(n, name, picture, far) {
    if (!touchable(n)) return "";
    return '<button class="touch' + (feed.combat ? " off" : "") + '" data-press="' + n + '">' + (picture || "") + "<span>" + esc(answer[n] || name) + (far && !answer[n] ? "<small>" + far + "</small>" : "") + "</span></button>";
  }
  id("stage").addEventListener("pointerdown", function (e) {
    var b = e.target.closest("[data-press]"), n = b && +b.dataset.press;
    if (!n) return;
    e.stopPropagation();
    if (Date.now() - asking < 1000) return;            // one touch, one key
    if (n > 2) { aim = null; picked1 = n === 11 ? null : { n: String(n), led: !!lead }; if (listAt) listAt = Date.now(); }                             // led somewhere else now, or back to the guide
    asking = Date.now(); answer[n] = "\u2026"; draw();
    fetch(FEED + "/press/" + n, { method: "POST", headers: { "X-Glasswright": "1" } }).then(function (r) { return r.json(); })
      .then(function (d) { return d.said === "ok" ? "\u2713" : d.said; }, function () { return "No answer"; })
      .then(function (said) { answer[n] = said; draw(); setTimeout(function () { delete answer[n]; draw(); }, said === "\u2713" ? 1200 : 3000); });
  }, true);

  // ---------------------------------------------------------------- the line across the top of every page
  function title(name) { return name.charAt(0) + name.slice(1).toLowerCase(); }
  // Polestar's step: which way it lies and how far, on this map or, for another zone, worked out on the continent.
  function nextStep(b) {
    var Z = table(b.Z)[0] || [], g = on("usePolestar") ? feed.guide : null, east = 0, south = 0, yards;
    if (!g) return null;
    yards = g.yards;
    if (g.map === feed.map) {
      if (feed.hasPosition) { east = (g.x - feed.x) * (+Z[8] || 1.5); south = (g.y - feed.y) * (+Z[9] || 1); if (+Z[8]) yards = Math.hypot(east, south); }
    } else if (Z[10] && Z[11] && (feed.worldX || feed.worldY)) { east = (Z[10] - feed.worldX) * 1.5; south = Z[11] - feed.worldY; }
    var zone = g.map !== feed.map && Z[6] || "", way = east || south ? direction(east, south) : "";
    return { by: Z[4] || "Next step", title: Z[5] || "Marked on the map", zone: zone, east: east, south: south, yards: yards,
      say: g.map === feed.map && yards !== null && yards < 10 ? "Here" : [yards === null ? "" : number(yards) + " yd", way].filter(Boolean).join(" ") };
  }
  // Why the numbers stand still, if they do.
  function stopped() {
    if (failures >= 3) return PHONE ? "Can't reach your PC" : "Cloudchaser Addons has stopped";
    if (!feed || feed.live) return "";
    if (/^Switched off/.test(feed.status)) return "Glasswright is " + feed.status.replace("S", "s");
    return "Paused: " + (/not running/.test(feed.status) ? "WoW is not running" : /is starting/.test(feed.status) ? "WoW is starting" : /minimised/.test(feed.status) ? "WoW is minimised" : /^Cannot read/.test(feed.status) ? "the screen is locked" : "WoW is covered or loading");
  }
  var FULL = !!document.documentElement.requestFullscreen;      // an iPhone has none: there it is opened from the home screen instead
  function head(b) {
    var who = table(b.I)[0] || [], need = +who[4] || 0, wait = +who[7] || 0, Q = table(b.Q).filter(function (q) { return q[4]; }), ready = Q.filter(function (q) { return q[2] === "1"; }).length;
    function fact(name, value) { return '<div class="fact"><small>' + name + "</small><b>" + esc(value) + "</b></div>"; }
    function clockFact() { var t = ticking(); return page === "session" || t.is === "set" ? "" : t.is === "done" ? '<div class="tag">\u231b TIME\u2019S UP</div>' : fact(t.is === "held" ? "Timer stopped" : "Session", clockOf(t.left)); }
    var short = page === "character" && !(lean && wide) && !upright, pause = stopped(), flying = flight(b);
    id("head").classList.toggle("short", short);
    var html = '<div class="name">' + esc(who[0]) + '</div><div class="who">Level ' + feed.level + (short ? "" : '<span class="more"> ' + esc(title(cls)) + "</span>") + '</div><div class="xp' + (pause ? " paused" : "") + '"><canvas></canvas><span></span>' + (pause ? '<em id="notice">' + pause + "</em>" : "") + "</div>" +
      fact("Gold", money(feed.copper)) + (short ? "" : fact("Quests", faults.Q ? "\u2013" : ready ? Q.length + ", " + ready + " ready" : Q.length)) + (flying && page !== "map" ? fact(flying.known ? "Landing" + (short || !flying.place ? "" : '<span class="more">: ' + esc(flying.place) + "</span>") : "Flight", flying.known ? flying.say : flying.place || "On the way") : "") + clockFact() + fact("Hearth" + (short || !who[6] ? "" : '<span class="more">: ' + esc(who[6]) + "</span>"), wait > 60 ? span(wait) : "Ready") + (feed.mail ? '<div class="post"><i><img src="art/mark-mail.webp" alt=""></i>New mail</div>' : "") + (trouble().length ? '<div class="tag" data-status>\u26a0 STATUS</div>' : "") + (feed.newer && store("glasswright:told") !== feed.newer && !(feed.waiting && feed.combat) ? '<div class="tag" data-update>\u2b06 ' + (feed.waiting ? "UPDATE READY: CLOSE THE GAME" : esc(feed.newer) + " IS OUT") + "</div>" : "") + (page === "bags" ? BAGS.map(function (o) { return button(o[0], o[1]); }).join("") : "") + (saved ? '<div class="tag" data-saved>' + saved + "</div>" : "") + (feed.combat ? "" : '<button class="do shoot" data-picture aria-label="Save a picture">' + CAMERA + "</button>") + (ALONE ? '<button class="do" data-settings>\u2699</button>' + (FULL ? '<button class="do" data-full>\u26f6</button>' : "") : "");
    var box = id("head").querySelector(".in") || id("head").appendChild(document.createElement("div"));
    if (box.shown !== html) { box.shown = html; box.innerHTML = html; box.fits = null; }
    snug(box);
    var xp = feed.xp / 100, words = need ? Math.floor(feed.xp) + "%" + (feed.rested > 0 ? ", rested " + Math.round(feed.rested) + "%" : "") : "Highest level", say = box.querySelector(".xp span");
    if (say.textContent !== words) say.textContent = words;
    glassBar(box.querySelector(".xp canvas"), need ? xp : 1, need ? Math.min(1, xp + feed.rested / 100) : 1, 20);
  }

  // On a phone or tablet with room for two columns the header is one row. Where that is too much, the lesser words go first, then the bar
  // gets shorter, and only then do the figures take a row of their own. The buttons never leave the first row.
  function snug(box) {
    var two = lean && wide, key = two + id("stage").style.width + upright, last = box.lastElementChild;
    if (box.fits === key) return;
    box.fits = key;
    ["in", "in trim", "in trim tight", "in split"].some(function (c) {
      box.className = c;
      if (upright && box.querySelector(".touch")) box.className += " handy";      // the two buttons for the bags take the place of the level
      if (upright) return ![].some.call(box.querySelectorAll(".fact,.tag,.post"), function (e, n, all) { return e.offsetTop > all[0].offsetTop + all[0].offsetHeight - 4; });
      return !two || last.offsetTop < box.firstChild.offsetTop + box.firstChild.offsetHeight;
    });
  }

  // ---------------------------------------------------------------- the flight you are on
  // The add-on notes when it began and how long it takes; how long is left is worked out here. A flight taken before was timed, any other is a guess.
  function inDungeon() { var E = feed && feed.blocks && table(feed.blocks.E)[0]; return !!E && E[2] === "1"; }
  function flight(b) {
    var F = feed.taxi && table(b.F)[0];
    if (!F || !F[3]) return feed.taxi ? { place: "", zone: "", say: "In flight", done: 0 } : null;
    var all = +F[1], gone = (feed.clock || Date.now() / 1000) - F[0], left = Math.max(0, Math.round(all - gone)), at = F[3].split(/,\s*/), sure = F[2] === "1";
    if (all && !sure) { left = guess(F, all - gone); all = gone + left; }
    return { place: at[0], zone: at[1] || "", names: at, x: F[4], y: F[5], known: !!all, done: all ? Math.max(0, Math.min(1, gone / all)) : 0,
      say: !all ? "In flight" : left < 3 ? "Any moment" : (sure ? "" : "~") + Math.floor(left / 60) + ":" + ("0" + Math.floor(left % 60)).slice(-2) };
  }
  // A way not flown before is a guess, kept between the yards still to go and a way with bends in it. The clock doesn't jump when the guess
  // turns out wrong: it runs a little slower or faster, so that it comes out with the landing.
  var air = {};
  function guess(F, left) {
    var now = feed.clock || Date.now() / 1000, key = F[0] + F[3], far = F[4] && +F[6] && (feed.worldX || feed.worldY) ? Math.hypot((F[4] - feed.worldX) * F[6], (F[5] - feed.worldY) * F[7]) / 30 : null;
    left = far !== null ? Math.min(Math.max(left, far), far * 1.8 + 3) : Math.max(0, left);
    if (air.key !== key || now < air.at || now - air.at > 15) air = { key: key, left: left };
    else if (left > 0) air.left -= (now - air.at) * Math.min(3, Math.pow(air.left / left, 2));
    else air.left = 0;
    air.at = now;
    return air.left = Math.max(air.left, left / 2);           // never less than half of what it should be
  }

  // ---------------------------------------------------------------- the game's day and night on the glass
  // A light stands behind the glass and moves across it with the hour; at night it is the moon, and the glass goes dim. Decoration only.
  function sky(b) {
    var Y = table(b && b.Y)[0], box = id("sky"), stage = id("stage").style, use = !!Y && (Y[0] !== "" || Y[1] !== "") && on("dayAndNight"), key, h, night, across;
    if (use) {
      h = Y[0] === "" ? (Y[1] === "0" ? 0 : 12) : ((Math.floor((feed.clock || Date.now() / 1000) / 60) + +Y[0]) % 1440) / 60;
      night = h < 5 || h >= 21 ? 1 : h < 7 ? (7 - h) / 2 : h < 18 ? 0 : (h - 18) / 3;
      if (Y[1] === "1") night = Math.min(night, .4); else if (Y[1] === "0") night = Math.max(night, .6);      // the game's own word on it goes before the hour
      across = night > .5 ? (h + 6) % 24 / 12 : (h - 6) / 12; across = Math.max(.02, Math.min(.98, across));
    }
    key = use ? night.toFixed(2) + " " + across.toFixed(2) : "off";
    if (box.key === key) return;
    box.key = key; box.style.display = use ? "" : "none";
    stage.setProperty("--night", use ? night.toFixed(2) : 0);
    if (use) { box.firstChild.style.left = across * 100 + "%"; box.firstChild.style.top = 62 - Math.sin(across * Math.PI) * 52 + "%"; box.firstChild.className = night > .5 ? "moon" : ""; }
  }

  // ---------------------------------------------------------------- Character
  var ROLES = {
    melee: [["attack", "Attack power"], ["crit", "Critical chance"], ["strength", "Strength"], ["agility", "Agility"]],
    ranged: [["ranged", "Ranged power"], ["rangedcrit", "Critical chance"], ["agility", "Agility"], ["armour", "Armour"]],
    caster: [["spell", "Spell damage"], ["spellcrit", "Critical chance"], ["intellect", "Intellect"], ["spirit", "Spirit"]],
    healer: [["healing", "Healing power"], ["spellcrit", "Critical chance"], ["intellect", "Intellect"], ["spirit", "Spirit"]],
    tank: [["armour", "Armour"], ["stamina", "Stamina"], ["dodge", "Dodge"], ["parry", "Parry"], ["block", "Block"]]
  };
  var USUAL = { HUNTER: "ranged", WARRIOR: "melee", ROGUE: "melee", PALADIN: "melee", DRUID: "melee", PRIEST: "healer", SHAMAN: "caster", MAGE: "caster", WARLOCK: "caster" };
  var POWER = { MANA: "Mana", RAGE: "Rage", ENERGY: "Energy", FOCUS: "Focus" }, PERCENT = { crit: 1, rangedcrit: 1, spellcrit: 1, dodge: 1, parry: 1, block: 1 };
  var windowFor = null;
  function classArt() {
    // Breaks run behind the parts that light up, so those stay whole. The Priest's halves fill the window, so there they run in front.
    var lights = '<div id="parts">' + Glass.parts(cls) + "</div>", breaks = '<div id="cracks"></div>';
    if (windowFor === cls) return;
    var mine = windowFor = cls;
    var tones = Glass.palette(cls), stage = id("stage").style;
    stage.setProperty("--a", tones.accent); stage.setProperty("--m", tones.mid); stage.setProperty("--d", tones.deep);
    var art = new Image();                  // a painted window, if there is one for this class
    art.onload = function () { if (windowFor === mine) { id("window").innerHTML = Glass.classWindow(cls, art.src) + '<div id="dusk"></div>' + (cls === "PRIEST" ? lights + breaks : breaks + lights) + '<div id="rest"></div>' + Glass.frame() + '<div id="resting" class="plate">Resting</div>'; draw(); } };
    id("window").innerHTML = Glass.classWindow(cls) + '<div id="cracks"></div>';
    if (/^[A-Z]+$/.test(cls)) art.src = "art/class-" + cls.toLowerCase() + ".jpg";
  }

  // What you are doing, as a name and as the part of the window that lights. Druid out of any form is the tree.
  var FORMS = { 1: ["Cat form", "cat"], 2: ["Tree of Life", "tree"], 3: ["Travel form", "leaves"], 4: ["Aquatic form", "leaves"], 5: ["Bear form", "bear"], 8: ["Dire bear form", "bear"],
    27: ["Flight form", "leaves"], 29: ["Flight form", "leaves"], 16: ["Ghost wolf", "wolf"], 17: ["Battle stance", "sword"], 18: ["Defensive stance", "shield"], 19: ["Berserker stance", "fire"], 30: ["Stealthed", "raven"] };
  for (var moonkin = 31; moonkin < 36; moonkin++) FORMS[moonkin] = ["Moonkin form", "moon"];
  FORMS[28] = ["Shadowform", "eclipse"];
  var TOTEMS = [["fire", "Fire"], ["earth", "Earth"], ["water", "Water"], ["air", "Air"]];
  var FULL_QUIVER = 1000;                    // arrows at which the arrow in the window is at its brightest
  var last = { form: 0, totems: 0, spot: "", since: Date.now() };
  // The game says a fire is near from about 100 yards off, so it counts once you sit by it or have stood still for a few seconds.
  function campfire(row) {
    var spot = feed.map + " " + feed.x + " " + feed.y;
    if (spot !== last.spot) { last.spot = spot; last.since = Date.now(); }
    return !!row && row[1] === "1" && !feed.combat && !feed.taxi && !feed.dead && (row[2] === "1" || Date.now() - last.since > 4000);
  }
  function campLeft(row) {                   // the minutes left of what the camp gave you
    var left = row ? (+row[3] || 0) - (feed.clock || Date.now() / 1000) : 0;
    return left > 0 ? Math.ceil(left / 60) : 0;
  }
  function campDue(row) {                    // what to say while the minute by the fire runs, and nothing once it is long over
    var due = row && row[4] && row[4] !== "0" ? Math.ceil(+row[4] - (feed.clock || Date.now() / 1000)) : -99;
    return due > 0 ? "Camp buffs in " + Math.floor(due / 60) + ":" + ("0" + due % 60).slice(-2) : due > -12 ? "Camp buffs any moment" : "";
  }
  // The name to show, and how brightly each part burns from 0 to 1. lit is null when there is nothing to say, which leaves the window as painted.
  function doing(T, camp) {
    if (feed.form !== 255) last.form = feed.form || 0;         // 255: the game would not say just now
    if (feed.totems !== 255) last.totems = feed.totems || 0;
    var form = FORMS[last.form], name = form ? form[0] : "", row = {}, buff = {}, lit = {};
    T.forEach(function (r) { row[r[0]] = r; if (r[0] === "buff") buff[r[1]] = r[2] === "1" ? 1 : 0; });
    if (cls === "DRUID") lit[form ? form[1] : "tree"] = 1;
    else if (cls === "WARRIOR") { if (!form) lit = null; else lit[form[1]] = 1; }
    else if (cls === "HUNTER") {
      if (!row.petstate) lit = null;
      else { lit.wolf = row.petstate[1] !== "here" || (row.mood && row.mood[1] === "1") ? 0 : 1; lit.arrow = row.ammo ? Math.min(1, row.ammo[1] / FULL_QUIVER) : 0; }
    }
    else if (cls === "PALADIN") { if (!row.aura) lit = null; else { name = row.aura[2]; lit[row.aura[1]] = 1; } }
    else if (cls === "ROGUE") { lit.raven = last.form === 30 ? 1 : 0; lit.lantern = 1 - lit.raven; lit.daggers = row.poison && row.poison[1] === "1" ? 1 : 0; }
    else if (cls === "PRIEST") { lit.eclipse = last.form === 28 ? 1 : 0; lit.sun = 1 - lit.eclipse; lit.flame = buff.flame; }
    else if (cls === "SHAMAN") { lit.wolf = last.form === 16 ? 1 : 0; lit.bolt = buff.bolt; TOTEMS.forEach(function (t, i) { lit[t[0]] = last.totems >> i & 1; }); }
    else if (cls === "MAGE") { lit.owl = buff.owl; lit.snow = buff.snow; lit.crystal = buff.crystal; lit.fire = feed.resting || camp ? 1 : 0; }
    else if (cls === "WARLOCK") { var n = row.shards ? +row.shards[2] : 0; lit.imp = row.petstate && row.petstate[1] === "here" ? 1 : 0; lit.fire = buff.fire; [1, 2, 3].forEach(function (i) { lit["shard" + i] = n >= i ? 1 : 0; }); }
    return { name: name, lit: lit };
  }
  var DARK = { tree: .66 }, BRIGHT = { raven: 1.75 };          // the tree fills its window, so it never goes far down; the raven is painted near black
  function lightWindow(lit) {
    if (!on("lightUp")) lit = null;
    id("window").classList.toggle("lit", !!lit);
    [].forEach.call(id("window").querySelectorAll(".part"), function (e) {
      var v = lit ? lit[e.dataset.part] || 0 : null, half = e.dataset.part === "sun" || e.dataset.part === "eclipse", f = "none", low = DARK[e.dataset.part] || .4, high = BRIGHT[e.dataset.part] || 1.1;
      if (lit) f = "brightness(" + (low + (high - low) * v).toFixed(2) + ") saturate(" + (.5 + .5 * v).toFixed(2) + ")" +
        (v && !half ? " drop-shadow(0 0 5px rgba(255,246,216," + (v * v).toFixed(2) + ")) drop-shadow(0 0 16px rgba(255,233,168," + (v * v).toFixed(2) + "))" : "");
      if (e.light !== f) e.light = e.style.filter = f;
    });
  }

  function character(b) {
    var I = table(b.I), stats = {}, bag = table(b.B)[0] || [];
    I.slice(1).forEach(function (r) { stats[r[0]] = r[1]; });
    var T = table(b.T), campRow = T.filter(function (r) { return r[0] === "camp"; })[0], camp = campfire(campRow), left = campLeft(campRow), now = doing(T, camp), condition = bag[7] ? +bag[7] : null;
    part("Window", [], function () { lightWindow(now.lit);
    var easy = (!!feed.resting || camp) && on("lightUp");
    if (id("rest")) { put("rest", easy ? Glass.rest(cls, camp) : ""); put("resting", !camp ? "Resting" : left ? "Camp buffs: " + left + " min" : campDue(campRow) || "By the campfire"); id("resting").classList.toggle("fire", camp); id("resting").style.display = easy ? "block" : ""; }
    if (id("cracks")) put("cracks", condition !== null && on("showCracks") ? Glass.cracks(Math.min(1, (90 - condition) / 80), cls) : ""); });

    part("Supplies", ["tile"], function () {
      var pet = T.some(function (r) { return r[0] === "pet"; });
      put("tileTitle", "<span>" + (pet ? "Companion" : "Supplies") + "</span>");
      var say = { line: function (r) { return [r[1], r[2]]; }, mood: function (r) { return ["Mood", ["", "Unhappy", "Content", "Happy"][+r[1]] || "\u2013"]; }, petfood: function (r) { return ["Pet food", r[1]]; },
        pet: function (r) { return [r[1] || r[3] || "Pet", "Level " + r[2]]; }, petstate: function (r) { return ["Pet", r[1] === "dead" ? "Dead" : "Away"]; }, poison: function (r) { return ["Weapon poison", r[1] === "1" ? "On" : "None"]; }, ammo: function (r) { return [r[2] || "Ammunition", number(+r[1])]; }, item: function (r) { return [r[1], r[2]]; }, shards: function (r) { return [r[1], r[2]]; }, buff: function (r) { return [r[3], r[2] === "1" ? "On" : "Off"]; },
        food: function (r) { return ["Food and drink", r[1]]; }, potions: function (r) { return ["Potions", r[1]]; }, bandages: function (r) { return ["Bandages", r[1]]; } };
      if (cls === "MAGE") {                    // only one armour can be on, so they share a line
        var coat = T.filter(function (r) { return r[0] === "buff" && r[1] !== "owl"; }), worn = coat.filter(function (r) { return r[2] === "1"; })[0];
        T = T.filter(function (r) { return coat.indexOf(r) < 0; });
        if (coat.length) T.splice(1, 0, ["line", "Armour spell", worn ? worn[3] : "None", (worn || coat[0])[4]]);
      }
      if (cls === "SHAMAN") T.unshift(["line", "Totems", TOTEMS.filter(function (t, i) { return last.totems >> i & 1; }).map(function (t) { return t[1]; }).join(", ").replace("Fire, Earth, Water, Air", "All four") || "None", "art:shaman-earth"]);
      var shape = { DRUID: ["Form", "None"], WARRIOR: ["Stance", "None"], PALADIN: ["Aura", "None"], ROGUE: ["Stealth", "Off"], PRIEST: ["Form", "None"] }[cls], aura = T.filter(function (r) { return r[0] === "aura"; })[0];
      if (shape) T.unshift(["line", shape[0], cls === "ROGUE" && now.name ? "On" : now.name.replace(/ (form|stance)$/, "") || shape[1], aura ? aura[3] : FORMS[last.form] ? "art:" + cls.toLowerCase() + "-" + FORMS[last.form][1].replace("leaves", "leaf") : ""]);
      if (left) T.unshift(["line", "Camp buffs", left + " min", "art:mage-fire"]);
      T = T.filter(function (r) { return say[r[0]] && !(r[0] === "petstate" && r[1] === "here"); });
      // What is running out carries the word LOW. Bags and gear have a line of their own only where there is room, but always when they are low.
      var few = { ammo: function (r) { return r[1] < (feed.level < 40 ? 200 : 400); }, petfood: function (r) { return r[1] < 5; }, mood: function (r) { return +r[1] < 3 && "FEED"; } };
      var full = feed.slots > 0 && feed.free < 6, torn = bag[5] && +bag[6] < 30;
      if (full || torn) T = T.slice(0, 8 - !!full - !!torn);
      if (full || T.length < 7) T.push(["line", "Bag space", feed.free + " of " + feed.slots, "art:tab-bags", full]);
      if (bag[5] && (torn || T.length < 6)) T.push(+bag[6] < 100 ? ["line", "Most worn: " + (SLOTS[+bag[5]] || "gear").toLowerCase(), bag[6] + "%", "art:mark-repair", torn] : ["line", "Gear", "No wear", "art:mark-repair"]);
      put("tile", T.slice(0, 8).map(function (r) {
        var p = r[0] === "line" ? r[3] : r[r.length - 1], s = say[r[0]](r);
        return row(/^(i|art):/.test(p) ? p : r[0] === "mood" ? "mood" + r[1] : r[0] === "pet" && cls === "HUNTER" ? (r[3] === "Wolf" ? "wolf" : 0) : r[0] === "pet" ? "imp" : r[0] === "petstate" ? (cls === "HUNTER" ? "wolf" : "imp") : r[0] === "poison" ? "art:rogue-daggers" : 0, s[0], s[1], "", 0, r[0] === "line" ? r[4] : few[r[0]] && few[r[0]](r));
      }).join("") || none("Nothing yet", "T")); });

    part("Stats", ["stats"], function () {
      var role = setting("role", "auto"), list = [["health", "Health"], ["power", POWER[stats.powertype] || "Power"]].concat(ROLES[role] || ROLES[USUAL[cls]] || ROLES.melee);
      put("stats", rows(list.filter(function (s) { return stats[s[0]]; }).map(function (s) { return [s[1], PERCENT[s[0]] ? stats[s[0]] + "%" : number(+stats[s[0]])]; })) || none("Nothing yet", "I")); });

    part("Gear", ["gear"], function () {
      var G = {};
      table(b.G).forEach(function (g) { if (g[0]) G[g[0]] = g; });
      var worn = [1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18].map(function (slot) { return G[slot]; }).filter(Boolean), deep = Math.max(6, Math.ceil(worn.length / 2));
      id("gear").style.setProperty("--n", deep); id("gear").className = deep < 9 ? "roomy" : "";
      put("gearNote", condition === null ? "" : condition + "%" + (bag[8] ? ", repairs " + money(+bag[8]) : ""));
      put("gear", !worn.length ? none("Nothing worn", "G") : worn.map(function (g) {
        return '<div class="g">' + pic(g[2]) + '<div><span class="cutoff">' + SLOTS[+g[0]] + "</span>" + (g[1] === "" ? '<small class="cutoff">' + esc(g[3]) + "</small>" : '<div class="wear"><i style="width:' + g[1] + '%"></i></div>') + "</div>" + (g[1] !== "" && +g[1] < 30 ? LOW(true) : "") + "<b>" + (g[1] === "" ? "" : g[1] + "%") + "</b></div>";
      }).join("")); });
  }

  // ---------------------------------------------------------------- Map
  var ROLE = { vendor: ["vendor", "Vendor", "vendors"], repair: ["repair", "Repairs", "vendors"], banker: ["bank", "Bank", "services"], auctioneer: ["auction", "Auction house", "services"], stablemaster: ["stable", "Stable", "services"],
    innkeeper: ["inn", "Inn", "services"], trainer: ["trainer", "Trainer", "trainers"], weapon: ["fight", "Weapon trainer", "trainers"], flightmaster: ["flight", "Flight", "flights"] };
  // What a vendor sells, worked out from the title the game gives them. A title that says nothing known stays a plain sack.
  var GOODS = [
    ["armour", /armou?r|harness/i], ["ammo", /arrow|bullet|ammun|fletch|bowyer|gunsmith|\bbows?\b|\bguns?\b/i], ["reagent", /reagent|alchem|potion|herb|poison|shady/i],
    ["food", /food|drink|baker|bread|butcher|meat|fruit|cook|bartend|barkeep|innkeep|barmaid|\bwine|\bale\b|brew|fish(?!ing)|mushroom|cheese|grocer|\bpies?\b|waitress|tavern|vintner|spirits/i],
    ["trade", /suppl|trade goods|tradesm|blacksmith|leatherwork|tailor|engineer|enchant|mining|skinn|fishing|first aid|cloth\b|leather goods|inscri|scribe|jewel|\bgems?\b/i],
    ["armour", /shield|mail\b|plate|cloth(ier|ing)|leather|robe|tabard/i], ["weapon", /weapon|blade|sword|axe|mace|stave|staff|dagger|polearm|\bwands?\b|hammer|two-hand|\barms\b|thrown|knife|knives/i]];
  function goods(kind, title) {               // whoever repairs keeps the picture of what they sell, if that is known
    var found = GOODS.filter(function (g) { return g[1].test(title || ""); })[0];
    return !found || kind === "repair" && /^(master )?blacksmith$/i.test(title) ? kind : found[0];
  }
  // Trainers nobody of this class could use are left out, and so are those of a third main profession. Anyone the titles do not settle is shown.
  var CLASSES = ["druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior"], MAIN = [["leatherworking", /leatherwork/i], ["skinning", /skinn/i], ["blacksmithing", /blacksmith|(armou?r|weapon) ?(smith|crafter)/i],
    ["tailoring", /tailor/i], ["engineering", /engineer/i], ["alchemy", /alchem/i], ["enchanting", /enchant/i], ["mining", /mining|miner\b/i], ["herbalism", /herbal/i]];
  function teachesMe(title, skills) {
    var of = /pet trainer/i.test(title) ? "hunter" : /portal/i.test(title) ? "mage" : /demon trainer/i.test(title) ? "warlock" : CLASSES.filter(function (c) { return new RegExp("\\b" + c, "i").test(title); })[0];
    if (of) return of === cls.toLowerCase();
    var craft = MAIN.filter(function (m) { return m[1].test(title); })[0], mine = MAIN.filter(function (m) { return skills.indexOf(m[0]) >= 0; });
    return !craft || mine.length < 2 || mine.indexOf(craft) >= 0;
  }
  var LAYERS = [["guide", "guide", "Guide"], ["flights", "flight", "Flights"], ["vendors", "vendor", "Vendors"], ["trainers", "trainer", "Trainers"], ["services", "inn", "Services"]];
  var FOOT = [16.5, 97];                       // where the pole of the flag meets the ground, in its 104 px picture
  function mark(kind) {
    var size = kind === "guide" ? 62 : kind === "town" || kind === "quest" ? 54 : 48, k = size / 104;
    return '<image href="art/mark-' + kind + '.webp" width="' + size + '" height="' + size + '" x="' + (kind === "guide" ? -FOOT[0] * k : -size / 2) + '" y="' + (kind === "guide" ? -FOOT[1] * k : -size / 2) + '"/>';
  }
  function icon(kind) { return '<img class="ico" src="art/mark-' + kind + '.webp">'; }
  var pen = document.createElement("canvas").getContext("2d"), glassMap = null, pieces = [], been = {}, beenKey = "";
  function store(key, value) {
    try { if (value === undefined) return JSON.parse(localStorage.getItem(key) || "null"); localStorage.setItem(key, JSON.stringify(value)); } catch (e) {}
    return null;
  }
  function zoneGlass(map, who) {
    var key = "glasswright:" + who + ":" + map;
    if (beenKey === key) return;
    beenKey = key;
    if (glassMap !== map) { glassMap = map; pieces = Glass.zone(map, MAP_W, MAP_H); }
    been = {};
    (store(key) || []).forEach(function (n) { been[n] = 1; });
    id("glass").innerHTML = '<svg viewBox="0 0 ' + MAP_W + " " + MAP_H + '">' + pieces.map(function (p, n) {
      return '<polygon points="' + p.points + '"' + ' fill="' + (been[n] ? p.fill : p.dark) + '"/>';
    }).join("") + "</svg>";
  }
  function light(x, y) {                    // the pieces around you light up, and stay lit
    var changed = false, shapes = id("glass").firstChild.children;
    pieces.forEach(function (p, n) {
      if (been[n] || Math.hypot(p.x - x, p.y - y) > 62) return;
      been[n] = 1; changed = true;
      shapes[n].setAttribute("fill", p.fill);
    });
    if (changed) store(beenKey, Object.keys(been).map(Number));
  }
  // The game's own map, put together from its pieces. Until every piece of the ground is here the glass stands in for it.
  function assemble(A, done) {               // calls done with the finished picture, or with nothing while a piece of the ground is missing
    var head = A[0], W = +head[1], H = +head[2], tw = +head[3], th = +head[4], jobs = [], across = Math.ceil(W / tw);
    A[1][1].split(",").forEach(function (f, n) { jobs.push({ f: f, x: n % across * tw, y: Math.floor(n / across) * th, r: W, b: H, base: true }); });
    A.slice(2).forEach(function (r) {      // an explored part, in 256 pieces from its own top left
      var x = +r[1], y = +r[2], w = +r[3], h = +r[4], cols = Math.ceil(w / 256);
      r[5].split(",").forEach(function (f, n) { jobs.push({ f: f, x: x + n % cols * 256, y: y + Math.floor(n / cols) * 256, r: x + w, b: y + h }); });
    });
    Promise.all(jobs.map(function (j) {
      return new Promise(function (done) {
        var i = new Image();
        i.onload = function () { j.i = i; done(); }; i.onerror = function () { done(); };
        i.crossOrigin = "anonymous"; i.src = FEED + "/art/" + j.f;
      });
    })).then(function () {
      if (jobs.some(function (j) { return j.base && !j.i; })) return done(null);
      var c = document.createElement("canvas"), g = c.getContext("2d");
      c.width = W; c.height = H;
      jobs.forEach(function (j) {
        if (!j.i) return;
        var w = Math.min(j.i.width, j.r - j.x), h = Math.min(j.i.height, j.b - j.y);
        if (w > 0 && h > 0) g.drawImage(j.i, 0, 0, w, h, j.x, j.y, w, h);
      });
      done(c, !jobs.some(function (j) { return !j.i; }));
    });
  }
  // A map that was drawn once is remembered: what it is made of for good, and the last few pictures for as long as the panel runs.
  // Coming to a new one, the last map stays up under the new zone's name until the new one is whole. The glass is for when no picture comes.
  var HOLD = 12000, land = { key: "", ready: false, again: 0 }, atlas = store("glasswright:atlas") || {}, shelf = [];
  function remember(text, name) {
    var was = atlas[feed.map];
    if (was && was.a === text && (was.n === name || !name)) return;
    delete atlas[feed.map]; atlas[feed.map] = { a: text, n: name || was && was.n || "" };
    var all = Object.keys(atlas); if (all.length > 80) delete atlas[all[0]];
    store("glasswright:atlas", atlas);
  }
  function realMap(text, wanted, name) {
    var A = table(text), head = A[0] || [], here = +head[0] === feed.map, ours = here && A[1] && A[1][0] === "base", now = Date.now(), kept;
    if (ours) remember(text, name);
    if (!wanted) { land.key = ""; land.ready = land.held = false; land.map = null; }
    else {
      if (land.map !== feed.map) {
        kept = shelf.filter(function (s) { return s.map === feed.map; })[0];
        land.map = feed.map; land.since = now; land.none = false; land.key = kept ? kept.text : ""; land.ready = !!kept; land.drawn = ""; land.again = 0; land.told = false;
        if (kept) land.picture = kept.picture;
      }
      var use = ours ? text : (atlas[feed.map] || {}).a;
      if (use && (land.key !== use || (land.ready !== true && (now > land.again || (ours && !land.told))))) { land.key = use; land.again = now + 20000; land.told = !!ours; paint(use, ours ? A : table(use)); }
      land.held = !land.ready && !land.none && !(here && !ours) && now - land.since < HOLD;
    }
    id("land").classList.toggle("realmap", !!land.ready);
    put("nomap", !wanted || land.ready || land.held ? "" : esc(noPicture()));
  }
  // The add-on came by itself, from CurseForge say, and is newer than this page.
  function outrun() { var said = table(feed.blocks.H).filter(function (h) { return h[0] === "addon"; })[0]; return !!said && higher(said[1], VERSION); }
  // Why the plain glass is up although the game's own map was asked for.
  function noPicture() {
    var art = feed.pictures || "";
    return /not on this PC/.test(art) ? "The game hasn't downloaded this map yet" : art ? "The game's map files can't be read: Session, Connection says why" : "";
  }
  function paint(text, A) {
    var map = land.map;
    assemble(A, function (picture, whole) {
      if (picture && whole) shelf = [{ map: map, text: text, picture: picture }].concat(shelf.filter(function (s) { return s.map !== map; })).slice(0, 4);
      if (land.key !== text) return;
      if (!picture) { land.none = land.told; return draw(); }      // an older helper gives a map only once the game has named it
      land.picture = picture; land.drawn = "";
      land.ready = whole || "part";
      draw();
    });
  }
  // Only what is in view is drawn, straight from the game's picture at the screen's own size: enlarging a finished picture would blur it.
  function showLand(left, top, z) {
    var c = id("real"), k = (+id("stage").style.zoom || 1) * (window.devicePixelRatio || 1), w = Math.round(VIEW_W * k), h = Math.round(VIEW_H * k), key = [left, top, z, w, h].join();
    if (land.held) return;
    c.style.display = land.ready ? "block" : "none";
    if (!land.ready || land.drawn === key) return;
    land.drawn = key;
    if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
    var g = c.getContext("2d");
    g.clearRect(0, 0, w, h); g.imageSmoothingQuality = "high";
    g.drawImage(land.picture, left * k, top * k, MAP_W * z * k, MAP_H * z * k);
  }
  // ---------------------------------------------------------------- where the map is looked at from
  var look = { zoom: +store("glasswright:zoom") || (ALONE ? 1.6 : 1), follow: true, x: 0, y: 0, aside: [0, 0] }, layers = store("glasswright:layers") || { guide: true, flights: true, vendors: true, trainers: false, services: true };
  var aim = null, town = null, townNear = false, townTouched = 0, pressed = null, mapSince = 0, mapDrawn = 0, townZone = null, moving = null, middle = 0;
  // Near the edge of a map you would be under a button, a name or the small map. The map then moves a little past its own edge, by degrees,
  // so that nothing jumps: how far to move for someone at this place on the screen.
  function aside(x, y) {
    var ROOM = 34, EASE = 60, dx = 0, dy = 0;
    function near(v, from, to) { return Math.max(0, 1 - Math.max(0, from - ROOM - v, v - to - ROOM) / EASE); }
    plates.forEach(function (p) {
      if (p[0] === "world") dx -= Math.max(0, x + ROOM - p[1]) * near(y, p[2], p[4]);
      if (p[0] === "zoom") dx += Math.max(0, p[3] + ROOM - x) * near(y, p[2], p[4]);
    });
    plates.forEach(function (p) {
      if (p[0] === "where" || p[0] === "spot") dy = Math.max(dy, Math.max(0, p[4] + ROOM - y) * near(x + dx, p[1], p[3]));
      if (p[0] === "layers") dy -= Math.max(0, y + ROOM - p[2]) * near(x + dx, p[1], p[3]);
    });
    return [dx, dy];
  }
  var plates = [];
  function lay() {                           // where those lie, looked up once for each full drawing
    plates = ["where", "spot", "zoom", "layers", "world"].map(function (n) { var e = id(n); return [n, e.offsetLeft, e.offsetTop, e.offsetLeft + e.offsetWidth, e.offsetTop + e.offsetHeight]; })
      .filter(function (p) { return p[3] > p[1] && !(p[0] === "world" && id("world").classList.contains("big")); });
  }
  function fitView(x, y) {
    var z = look.zoom = Math.max(look.zoom, tall || lean || upright ? VIEW_H / MAP_H : 0), w = VIEW_W / z / 2, h = VIEW_H / z / 2;
    if (look.follow) { look.x = x; look.y = y; }
    look.x = w * 2 > MAP_W ? MAP_W / 2 : Math.max(w, Math.min(MAP_W - w, look.x));
    middle = h * 2 > MAP_H ? VIEW_H / 2 : VIEW_H / 2 - 32;          // of the part above the buttons
    look.y = h * 2 > MAP_H ? MAP_H / 2 : Math.max(middle / z, Math.min(MAP_H - (VIEW_H - middle) / z, look.y));
    if (look.follow) look.aside = aside(VIEW_W / 2 + (x - look.x) * z, middle + (y - look.y) * z);
    look.x -= look.aside[0] / z; look.y -= look.aside[1] / z;
    var left = look.left = +(VIEW_W / 2 - look.x * z).toFixed(2), top = look.top = +(middle - look.y * z).toFixed(2), glass = id("glass").firstChild;
    id("land").style.transform = "translate(" + left + "px," + top + "px)";
    if (glass.wide !== z) { glass.wide = z; glass.setAttribute("width", MAP_W * z); glass.setAttribute("height", MAP_H * z); }
    showLand(left, top, z);
    id("follow").className = look.follow ? "on" : "";
  }
  // The game says where you are about four times a second. Between two of those the map glides, so nothing jumps.
  var seen = null, gliding = false, lastFrame = 0;
  function sight() {
    var now = performance.now(), s = seen;
    if (!feed || !feed.hasPosition) { seen = null; return; }
    if (!s || s.map !== feed.map || Math.hypot(feed.x - s.x, feed.y - s.y) > .04) { seen = { map: feed.map, x: feed.x, y: feed.y, f: feed.facing, to: [feed.x, feed.y, feed.facing], pace: 300, at: now }; return; }
    if (s.to[0] === feed.x && s.to[1] === feed.y && s.to[2] === feed.facing) return;
    if (now - s.at < 900) s.pace = s.pace * .75 + Math.max(150, now - s.at) * .25;
    s.at = now; s.from = [s.x, s.y, s.f]; s.to = [feed.x, feed.y, feed.facing];
    if (!gliding && page === "map") { gliding = true; requestAnimationFrame(glide); }
  }
  function glide(now) {
    var s = seen, k, turn;
    if (!s || !s.from || page !== "map") { gliding = false; if (s) { s.x = s.to[0]; s.y = s.to[1]; s.f = s.to[2]; } return; }
    if (now - lastFrame >= 30) {
      lastFrame = now; k = Math.max(0, Math.min(1, (now - s.at) / (s.pace * 1.35)));
      turn = ((s.to[2] - s.from[2]) % 360 + 540) % 360 - 180;
      s.x = s.from[0] + (s.to[0] - s.from[0]) * k; s.y = s.from[1] + (s.to[1] - s.from[1]) * k; s.f = s.from[2] + turn * Math.min(1, k * 1.35);
      if (!land.held && s.map === glassMap && id("marks").base) shift();
      if (k >= 1) { gliding = false; return; }
    }
    requestAnimationFrame(glide);
  }
  function shift() {                         // between two full drawings only what moves is moved: the ground, the marks as one, the lines to you, and you
    var box = id("marks"), svg = box.firstChild, me, dx, dy;
    fitView(seen.x * MAP_W, seen.y * MAP_H);
    if (!svg) return;
    me = at(seen.x, seen.y); dx = look.left - box.base[0]; dy = look.top - box.base[1];
    svg.querySelector(".ground").setAttribute("transform", "translate(" + dx.toFixed(2) + " " + dy.toFixed(2) + ")");
    [].forEach.call(svg.querySelectorAll("[data-way]"), function (g) { var w = ways[g.dataset.way]; if (w) relay(g, laid(w[0].concat([[me[0] - dx, me[1] - dy]]), w[1])); });
    svg.lastChild.setAttribute("transform", "translate(" + me[0].toFixed(2) + " " + me[1].toFixed(2) + ") rotate(" + (-seen.f).toFixed(1) + ")");
  }
  function at(px, py) { return [VIEW_W / 2 + (px * MAP_W - look.x) * look.zoom, middle + (py * MAP_H - look.y) * look.zoom]; }
  id("zoom").addEventListener("pointerdown", function (e) {
    var by = e.target.dataset.zoom;
    if (by === undefined) return;
    if (+by) { look.zoom = Math.max(.52, Math.min(3, look.zoom * by)); store("glasswright:zoom", look.zoom); } else look.follow = true;
    draw();
  });
  id("layers").addEventListener("pointerdown", function (e) {
    var b = e.target.closest("button");
    if (b) { layers[b.dataset.layer] = !layers[b.dataset.layer]; store("glasswright:layers", layers); draw(); }
  });
  id("world").addEventListener("pointerdown", function () { this.classList.toggle("big"); draw(); });
  id("view").addEventListener("pointerdown", function (e) {
    if (inDungeon() || inBattle()) return;
    if (e.target.closest("button,#world") || e.isPrimary === false) return;
    // A town opens on a finger put down and lifted in one place, never on the first touch alone: that may be the start of a drag, or of a swipe between iCUE's pages.
    var t = e.target.closest("[data-town]");
    pressed = t && Date.now() - mapSince > 1500 ? { town: t.dataset.town, id: e.pointerId, x: e.clientX, y: e.clientY, at: Date.now() } : null;
    try { this.setPointerCapture(e.pointerId); } catch (_) { }       // the marks are redrawn under the finger, so the map itself follows it
    moving = { x: e.clientX, y: e.clientY, k: id("view").getBoundingClientRect().width / VIEW_W || 1 };
  });
  id("view").addEventListener("pointermove", function (e) {
    if (!moving || e.isPrimary === false) return;
    var dx = e.clientX - moving.x, dy = e.clientY - moving.y;
    if (pressed && Math.abs(e.clientX - pressed.x) + Math.abs(e.clientY - pressed.y) > 14) pressed = null;
    if (Math.abs(dx) + Math.abs(dy) > 260) { moving.x = e.clientX; moving.y = e.clientY; return; }      // a stray reading from the touch layer
    if (!moving.going && Math.abs(dx) + Math.abs(dy) < 8) return;
    moving.going = true; moving.x = e.clientX; moving.y = e.clientY; look.follow = false;
    look.x -= dx / moving.k / look.zoom; look.y -= dy / moving.k / look.zoom; draw();
  });
  ["pointerup", "pointercancel", "pointerleave"].forEach(function (t) { id("view").addEventListener(t, function (e) {
    var p = pressed; moving = pressed = null;
    if (t !== "pointerup" || !p || p.id !== e.pointerId || Math.abs(e.clientX - p.x) + Math.abs(e.clientY - p.y) > 14 || Date.now() - p.at > 1000) return;
    if (/^quest:/.test(p.town)) {
      var ids = p.town.slice(6).split(",");
      if (ids.length === 1) { bunch = null; open(ids[0]); }
      else { bunch = bunch && bunch[0] === ids[0] && !one ? null : ids; one = town = aim = null; id("nearList").scrollTop = 0; draw(); if (lean && bunch) id("near").scrollIntoView({ block: "nearest", behavior: "smooth" }); }
      return draw();
    }
    one = bunch = null; town = town === p.town ? null : p.town; townNear = false; townTouched = Date.now(); aim = null; lone = true;
    draw(); if (lean && town) id("town").scrollIntoView({ block: "nearest", behavior: "smooth" });
  }); });

  // One quest, whole: from its mark on the map or its line in the list. A second tap closes it.
  var one = null, lone = false, bunch = null, lead = null, auto = null, listAt = 0, picked1 = null;      // lead: the quest the guide is on; auto: that one while the column shows it by itself; bunch: the quests of one spot, when their shared mark was tapped
  function open(q) { one = one === q ? null : q; town = aim = null; id("one").scrollTop = 0; }
  (function () {                              // a finger that moves scrolls the list, one that doesn't opens the quest under it
    var put1 = null;
    id("nearList").addEventListener("pointerdown", function (e) { var r = e.target.closest("[data-quest]"); put1 = r && e.isPrimary !== false ? { q: r.dataset.quest, x: e.clientX, y: e.clientY, at: Date.now() } : null; });
    id("nearList").addEventListener("pointermove", function (e) { if (put1 && Math.abs(e.clientX - put1.x) + Math.abs(e.clientY - put1.y) > 14) put1 = null; });
    id("nearList").addEventListener("pointercancel", function () { put1 = null; });
    id("nearList").addEventListener("pointerup", function () { var p = put1; put1 = null; if (p && Date.now() - p.at < 1000) { open(p.q); draw(); } });
  })();
  id("one-box").addEventListener(TAP, function (e) { if (e.target.closest("[data-list]")) { listAt = Date.now(); e.stopPropagation(); draw(); } });
  id("near").addEventListener(TAP, function (e) { if (e.target.closest("[data-all]")) { bunch = null; draw(); } });
  id("one-box").addEventListener(TAP, function (e) { if (e.target.closest("[data-shut]")) { one = aim = null; draw(); } });
  // The game's words for a quest come for those on the map you are on. They don't change, so what has been read is kept, the last sixty.
  var tales = store("glasswright:words") || [], wordsOf = null;
  function told2(id) {
    if (wordsOf !== feed.blocks.O) {
      wordsOf = feed.blocks.O; var now = table(wordsOf).filter(function (r) { return r[1] || r[4]; });
      if (now.length) { tales = now.concat(tales.filter(function (w) { return !now.some(function (r) { return r[0] === w[0]; }); })).slice(0, 60); store("glasswright:words", tales); }
    }
    return tales.filter(function (r) { return r[0] === id; })[0] || [];
  }
  function whole1(q, away, zone) {
    var done = q[2] === "1", x = told2(q[0]);
    put("oneMark", icon(done ? "handin" : "quest")); put("oneName", esc(q[4]));
    put("one", '<p class="facts1"><b>Level ' + esc(q[1]) + (hard(+q[1]) ? " " + hard(+q[1]) : "") + "</b>" + (q[8] ? '<span class="tag">' + esc(q[8].toUpperCase()) + "</span>" : "") + (away ? "<em>" + esc(away.say) + "</em>" : "") + "</p>" +
      (q[7] || "").split("|").filter(Boolean).map(function (o) { var m = /^(.)(\d+)\s*\/\s*(\d+)\s+(.*)$/.exec(o), ok = o.charAt(0) === "+"; return '<div class="ob' + (ok ? " past" : "") + '"><i>' + (ok ? "\u2713" : "\u25cb") + "</i><span>" + esc(m ? m[4] : o.slice(1)) + "</span>" + (m ? "<b>" + m[2] + " of " + m[3] + "</b>" : "") + "</div>"; }).join("") +
      (x[1] ? "<p>" + esc(x[1]) + "</p>" : "") + (x[2] || q[9] ? '<h3>Hand in</h3><p>' + esc(x[2] || q[9]) + "</p>" : "") + (x[3] ? "<h3>Reward</h3><p>" + esc(x[3]) + "</p>" : "") + (x[4] ? "<h3>Story</h3><p>" + esc(x[4]) + "</p>" : ""));
  }

  function direction(dx, dy) { return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][Math.round((Math.atan2(dx, -dy) * 180 / Math.PI + 360) / 45) % 8]; }
  function sameLand(a, n) { return (a + " ").indexOf(n + " ") === 0 || (n + " ").indexOf(a + " ") === 0 || a.replace(/ (Vale|Mountains|Forest|Hills|Marsh)$/, "") === n; }      // a flight's "Stranglethorn" is the map's "Stranglethorn Vale"
  function endsIn(q, zone) {                 // the log files a quest under where it began; the game's map or its own words say where it ends
    if (q[2] !== "1" || !zone) return false;
    var name = " " + zone.toLowerCase().replace(/^the /, "") + " ";
    return q[9] ? q[9] === zone : (q[7] || "").split("|").some(function (o) { return !/\d+\s*\/\s*\d+/.test(o) && (" " + o.toLowerCase().replace(/[.,;:!?()]/g, " ") + " ").indexOf(name) >= 0; });
  }
  function progress(q, zone) {
    if (q[2] === "1") return "Hand in" + (q[9] && q[9] !== zone ? ": " + q[9] : "");
    return (q[7] || "").split("|").filter(function (o) { return o.charAt(0) === "-"; }).map(function (o) { return o.slice(1); }).join(", ") || "Level " + q[1];
  }

  var worldKey = "";
  function worldMap(b, Z, guide, flying) {           // the whole continent in the corner; a tap makes it large and back
    var W = table(b.W), shown = W[1] && W[1][0] === "base" && setting("mapStyle", "real") === "real", box = id("world"), dot = box.lastChild;
    if (!shown) { box.style.display = "none"; worldKey = ""; return; }
    if (worldKey !== b.W) {
      worldKey = b.W; box.style.display = "none";
      assemble(W, function (picture) { if (worldKey !== b.W) return; if (!picture) { setTimeout(function () { worldKey = ""; }, 20000); return; } var c = box.firstChild; c.width = picture.width; c.height = picture.height; c.getContext("2d").drawImage(picture, 0, 0); box.style.display = "block"; });
    }
    dot.style.display = feed.worldX || feed.worldY ? "" : "none";
    // Small, it shows the land and leaves out most of the sea to either side. Large, it is whole. The two lands lie alike on their maps.
    var x = feed.worldX, y = feed.worldY, land = /^141[45]$/.test(W[0][0]) && !box.classList.contains("big");
    box.classList.toggle("crop", land);
    if (land) { x = (x - .3) / .44; y = (y - .033) / .934; }
    dot.style.left = x * 100 + "%"; dot.style.top = y * 100 + "%";
    var to = box.children[1], known = flying && flying.x && flying.y;      // where the flight lands
    to.style.display = known ? "block" : "";
    if (known) { x = +flying.x; y = +flying.y; if (land) { x = (x - .3) / .44; y = (y - .033) / .934; } to.style.left = x * 100 + "%"; to.style.top = y * 100 + "%"; }
  }

  // Who and what is marked in a zone is remembered for each character, so a zone seen before has its marks at once. A list
  // that ends in "more" is only the nearest few, sent ahead of the rest.
  var folk = {}, folkOf = "";
  function known(kind, text, who, b) {
    var key = "glasswright:folk:" + who, live = parseInt(text, 10) === feed.map, short = /\nmore$/.test(text || ""), mine, all;
    if (!who || !feed.map) return live ? text : "";
    if (folkOf !== key) { folkOf = key; folk = store(key) || {}; }
    if (kind === "S" && !/(^|\n)link\t/.test(b.H || "")) return live ? text : "";
    mine = folk[feed.map] || {};
    if (!live) return mine[kind] || "";
    if (short) return mine[kind] || text;
    if (mine[kind] !== text) {
      mine[kind] = text; delete folk[feed.map]; folk[feed.map] = mine;
      all = Object.keys(folk); if (all.length > 40) delete folk[all[0]];
      store(key, folk);
    }
    return text;
  }
  // What a button says under its name: how far Polestar's own choice is, or that it would have you use the Hearthstone. An
  // add-on from before this block gives nothing to go by but the people of this zone.
  function way(b, word) {
    var D = table(b.D), head = D[0] || [], w = D.slice(1).filter(function (r) { return r[0] === word; })[0], bound = (table(b.I)[0] || [])[6];
    if (!w) return "";
    if (w[3] === "1") return "Hearth to " + esc(bound || w[4]);
    if (w[1] === "" || !(feed.worldX || feed.worldY)) return esc(w[4]);
    return number(Math.hypot((w[1] - feed.worldX) * head[1], (w[2] - feed.worldY) * head[2])) + " yd";
  }

  function map(b) {
    var fight = inBattle(), inside = fight || inDungeon();
    if (id("map").classList.contains("battle") !== fight) { id("map").classList.toggle("battle", fight); id("map").classList.remove("over"); id("plan").firstChild.key = ""; }
    if (!inside || fight) id("where").classList.remove("low"), id("plan").style.marginLeft = "";
    if (!inside) id("where").classList.remove("right");
    if (id("map").classList.contains("inside") !== inside) { id("map").classList.toggle("inside", inside); id("mapBox").style.height = ""; id("mapBox").key = ""; }
    if (fight) return battle(b);
    if (inside) return dungeon(b);
    if (!lean) { VIEW_W = upright ? 624 : tall ? 1732 : 1376; VIEW_H = upright ? 812 : tall ? 1242 : 522; }
    var Z = table(b.Z)[0] || [], who = (table(b.I)[0] || [])[0] || "", placed = feed.hasPosition && !!feed.map;
    var fresh = +Z[0] === feed.map, S = table(known("S", b.S, who, b)), M = table(known("M", b.M, who, b)), polestar = on("usePolestar"), guide = polestar ? feed.guide : null;      // names and lists arrive a moment after the numbers
    if (townZone !== feed.map) { townZone = feed.map; town = aim = pressed = null; mapSince = Date.now(); look.follow = true; }
    if (Date.now() - mapDrawn > 3000) mapSince = Date.now();
    mapDrawn = Date.now();
    var across = +Z[8] || 0, down = +Z[9] || 0;
    if (lean) {                              // the map takes most of the screen, and the lists follow below it or stand beside it
      id("mapBox").style.height = Math.max(wide ? 380 : 560, Math.round(id("map").clientHeight * (wide ? 1 : .7)) - 16) + "px";
      VIEW_W = id("view").clientWidth; VIEW_H = id("view").clientHeight;
    }
    function away(x, y) {                    // "340 yards east"
      var dx = x - feed.x, dy = y - feed.y, far = Math.hypot(dx * across, dy * down);
      if (!placed || !across) return { far: Math.hypot(dx * 1.5, dy), say: placed ? direction(dx * 1.5, dy) : "" };
      return { far: far, say: far < 10 ? "Here" : number(far) + " yd " + direction(dx * across, dy * down) };
    }
    // everyone and everything worth a mark: kind, name, small print, x, y, layer
    var spots = [], skills = table(b.P).filter(function (r) { return r[0] === "skill"; }).map(function (r) { return r[1].toLowerCase(); });
    if (polestar && +S[0] === feed.map) S.slice(1).forEach(function (s) {
      var r = ROLE[s[0]], sells = r && r[2] === "vendors";
      if (r && (s[0] !== "trainer" || teachesMe(s[2] || "", skills))) spots.push({ kind: sells ? goods(r[0], s[2]) : r[0], role: r[1], name: s[1], note: (s[2] || r[1]) + (s[0] === "repair" && s[2] ? ", repairs" : ""), x: +s[3], y: +s[4], layer: r[2] });
    });
    var told = spots.some(function (s) { return s.kind === "flight"; });
    if (M[0] && +M[0][0] === feed.map) M.slice(1).forEach(function (m) {
      if (m[0] === "flight" ? !told : true) spots.push({ kind: m[0] === "flight" ? "flight" : "town", role: m[0] === "flight" ? "Flight" : "Place", name: m[1], note: m[0] === "flight" ? "Flight" : "", x: +m[2], y: +m[3], layer: m[0] === "flight" ? "flights" : "names", solo: true });
    });

    // A step in another zone lies well off the edge of this map.
    var next = nextStep(b), afar = null;
    if (next && guide.map !== feed.map && (next.east || next.south)) {
      var off = Math.hypot(next.east, next.south), yd = next.yards || 5000;
      afar = { zone: next.zone, x: feed.x + next.east / off * yd / (across || 1500), y: feed.y + next.south / off * yd / (down || 1000) };
    }
    id("land").style.display = placed ? "" : "none";
    id("world").small = /^141[45]\t/.test(b.W || "") ? (tall ? [276, 374] : [190, 254]) : tall ? [422, 290] : [290, 200];
    if (!placed) id("real").style.display = "none";
    put("where", placed ? esc(fresh ? Z[1] : (atlas[feed.map] || {}).n || "\u2026") + (fresh && Z[2] && Z[2] !== Z[1] ? "<small>" + esc(Z[2]) + "</small>" : "") : feed.instance ? "Inside" + (fresh ? " " + esc(Z[1]) : "") : "No map here");
    id("spot").style.display = placed ? "" : "none";
    if (!placed) put("nomap", feed.instance && outrun() ? "Your add-on is newer than this page. Close the game and Glasswright updates itself" : "");
    if (placed) put("spot", (feed.x * 100).toFixed(1) + ", " + (feed.y * 100).toFixed(1));
    var all = table(b.Q).filter(function (q) { return q[4]; }).map(function (q) {      // each place carries the number of its map, and is left out on any other
      q = q.slice(); if (q[5] === "" || !q[10] || +q[10] === feed.map) return q;
      q[5] = q[6] = ""; return q; }), near = !fresh ? [] : all.filter(function (q) { return q[2] === "1" && q[9] ? q[9] === Z[1] : q[5] !== "" || q[3] === Z[1] || endsIn(q, Z[1]); });
    // The quest the guide's step is for, if it is for one. The game marks the middle of its area and the guide one exact spot, so the mark goes to the guide's.
    lead = guide && !feed.taxi && Z[12] && all.filter(function (q) { return q[0] === Z[12]; })[0] || null;
    if (lead && guide.map === feed.map) { lead[5] = String(guide.x); lead[6] = String(guide.y); if (near.indexOf(lead) < 0 && !(lead[2] === "1" && lead[9] && lead[9] !== Z[1])) near.push(lead); }
    near.forEach(function (q) { q.away = q[5] !== "" && placed ? away(+q[5], +q[6]) : null; });
    near.sort(function (p, q) { return !p.away - !q.away || (p.away ? p.away.far - q.away.far : q[2] - p[2] || p[1] - q[1]); });      // nearest first, and last those the game gives no spot for
    var told1 = one && all.filter(function (q) { return q[0] === one; })[0]; if (!told1) one = null;
    if (told1 && told1[5] !== "" && told1 !== lead) aim = { x: +told1[5], y: +told1[6], name: told1[4] };
    // With nothing else open, the column shows that quest and changes with the guide. The button under it swaps in the list, for half a minute after the last
    // touch or as long as it shows a way. Anything that is no quest, a flight, and no guide at all leave the list where it always was.
    if (picked1 && !lead) picked1.off = true; else if (picked1 && picked1.off) { picked1 = null; listAt = 0; }      // back from where you had yourself led
    if (Date.now() - listAt > 30000 && !aim) listAt = 0;
    auto = !told1 && !town && !aim && !listAt ? lead : null; if (auto) told1 = auto;
    if (placed) {
      zoneGlass(feed.map, who);
      light(feed.x * MAP_W, feed.y * MAP_H);
      var place = fresh && Z[1] || (atlas[feed.map] || {}).n || "";
      realMap(b.A, setting("mapStyle", "real") === "real", fresh ? Z[1] : "");
      if (!seen) sight();
      lay(); fitView(seen.x * MAP_W, seen.y * MAP_H);
      put("marks", marks(spots, guide, near, afar, landing(b, M))); id("marks").base = [look.left, look.top];
      put("arrive", land.held ? esc(place) : "");
    } else { put("marks", ""); id("marks").base = null; land.held = false; }
    id("view").classList.toggle("held", !!land.held);
    put("layers", LAYERS.filter(function (l) { return l[0] === "guide" ? polestar && (!!guide || table(b.H).some(function (h) { return h[0] === "link"; })) : spots.some(function (s) { return s.layer === l[0]; }); }).map(function (l) {
      return '<button data-layer="' + l[0] + '"' + (layers[l[0]] ? ' class="on"' : "") + ">" + icon(l[1]) + l[2] + "<i>" + (layers[l[0]] ? "\u2713" : "") + "</i></button>"; }).join(""));
    var flying = flight(b);
    worldMap(b, Z, guide, flying);

    if (flying) {
      put("guide", "<h2>" + (flying.known ? "Landing" : "Flight") + (flying.place ? '<small class="cutoff">' + esc(flying.place) + "</small>" : "") + '</h2><div class="air"><b></b>' + (flying.known ? "<canvas></canvas>" : "") + "</div>");
      var air = id("guide").querySelector(".air"); if (air.firstChild.textContent !== flying.say) air.firstChild.textContent = flying.say;
      if (flying.known) glassBar(air.lastChild, Math.round(flying.done * 100) / 100, 0, 12);
      near = !flying.names ? near : all.filter(function (q) { return flying.names.some(function (n) { return n.length > 3 && (q[2] === "1" && q[9] ? sameLand(q[9], n) : (q[3] + " ").indexOf(n + " ") === 0 || endsIn(q, n)); }); });
    }
    else put("guide", next ? "<h2>" + esc(next.by) + '<small class="cutoff">' + esc(next.say) + "</small></h2><b>" + esc(next.title) + (next.zone ? " <small>in " + esc(next.zone) + "</small>" : "") + "</b>" : "<h2>Next step</h2>" + none("No guide running"));
    if (bunch) { var those = near.filter(function (q) { return bunch.indexOf(q[0]) >= 0; }); if (flying || those.length < 2) bunch = null; else near = those; }
    put("nearName", bunch ? "On this spot" : flying && flying.names ? "Quests there" : "Quests here"); put("nearNote", near.length || "");
    id("near").classList.toggle("bunch", !!bunch);
    put("nearList", (near.map(function (q) {
      return '<div class="r' + (q[0] === one ? " on" : "") + '" data-quest="' + esc(q[0]) + '">' + icon(q[2] === "1" ? "handin" : "quest") + '<div class="two"><b>' + esc(q[4]) + "</b><small class=\"cutoff\">" + esc(progress(q, Z[1])) + "</small></div>" + (q.away ? "<em>" + (q.away.far < 10 ? "Here" : number(q.away.far) + " yd") + "</em>" : "") + "</div>"; }).join("") || none("None in this zone", "Q")));
    id("map").classList.toggle("leading", !!auto); put("toList", WAYS.some(function (w) { return touchable(w[0]); }) ? "Guide me to" : "Nearest places");
    id("map").classList.toggle("reading", !!told1); if (told1) whole1(told1, told1[5] !== "" && placed && away(+told1[5], +told1[6]), Z[1]);
    setTimeout(further, 0);

    // the nearest of each kind, or everyone in the town that was tapped; a tap here draws the way on the map
    function aimed(s) { return !!aim && aim.x === s.x && aim.y === s.y && aim.name === s.name; }
    if (aim && away(aim.x, aim.y).far < 12) { aim = null; listAt = 0; }      // you are there
    var here = town ? spots.filter(function (s) { return s.town === town; }) : [], best = {}, list;
    if (here.length === 1 && lone) { lone = false; aim = { x: here[0].x, y: here[0].y, name: here[0].name }; }      // one person alone: the way there is drawn at once
    spots.forEach(function (s) { s.away = away(s.x, s.y); });
    // the list closes by itself once you have left that town, or a minute after the last touch unless it is showing you the way
    if (here.length) {
      var gap = Math.min.apply(null, here.map(function (s) { return s.away.far; }));
      if (gap < 100) townNear = true;
      if (townNear && gap > 200 || !aim && Date.now() - townTouched > 60000) { town = aim = null; here = []; }
    }
    if (here.length) list = here;
    else {
      spots.forEach(function (s) {
        (s.role === "Repairs" ? ["Repairs", "Vendor"] : [s.role]).forEach(function (role) {        // whoever repairs also buys and sells
          if (!best[role] || aimed(s) || s.away.far < best[role].away.far && !aimed(best[role])) best[role] = { role: role, kind: role === "Vendor" ? "vendor" : role === "Repairs" ? "repair" : s.kind, name: s.name, teaches: s.kind === "trainer" && s.note, x: s.x, y: s.y, away: s.away };      // a trainer goes by what is taught: a fishing trainer is not your class's
        });
      });
      list = Object.keys(best).map(function (role) { return best[role]; });
    }
    var shown = list.slice(0, lean ? 20 : 7);
    if (!here.length) shown.sort(function (p, q) { return p.away.far - q.away.far; });
    // with Touch buttons on, the list becomes buttons that point Polestar's own arrow
    spots.forEach(function (s) { if (s.kind === "trainer" && s.note.toLowerCase().indexOf(cls.toLowerCase()) >= 0 && (!best.mine || s.away.far < best.mine.away.far)) best.mine = s; });
    var older = b.D === undefined, ways = here.length || !polestar ? [] : WAYS.filter(function (w) { return touchable(w[0]); });

    if (ways.length) aim = null;      // the list that could take the line away again is not there
    if (ways.length) put("town", "<h2>Guide me to</h2><div class=\"ways\">" + ways.map(function (w) {
      return button(w[0], w[1], icon(w[2]), older ? best[w[3]] ? number(best[w[3]].away.far) + " yd" : "" : way(b, w[4])); }).join("") + "</div>" + (lead ? '<button class="touch" data-quest-back>Back to the quest</button>' : button(11, "Back to the guide")));
    if (ways.length) [].forEach.call(id("town").querySelectorAll("[data-press]"), function (e) { e.classList.toggle("lit", !lead && !!picked1 && e.dataset.press === picked1.n && !!guide); });
    else put("town", "<h2>" + (here.length === 1 ? here[0].role : here.length ? "In this town" : "Nearest") + '</h2><div class="rows">' + (shown.map(function (s) {
      return '<div class="r' + (aimed(s) ? " on" : "") + '" data-aim="' + esc([s.x, s.y, s.name].join("|")) + '">' + icon(s.kind) + '<div class="two"><b>' + esc(here.length ? s.name : s.role === "Place" ? s.name : s.teaches || s.role) + "</b><small>" + esc(here.length === 1 ? s.note + (s.away.say ? ", " + s.away.say : "") : here.length ? s.note : s.away.say) + "</small></div></div>";
    }).join("") || none("Nothing marked here", polestar ? "S" : "M")) + "</div>" + (here.length ? '<button class="touch" data-back>\u2039 Back</button>' : lead ? '<button class="touch" data-quest-back>Back to the quest</button>' : ""));
  }
  id("town").addEventListener(TAP, function (e) {
    townTouched = Date.now(); if (listAt) listAt = Date.now();
    if (e.target.closest("[data-quest-back]")) { listAt = 0; aim = null; return draw(); }
    if (e.target.closest("[data-back]")) { town = aim = null; return draw(); }
    var r = e.target.closest("[data-aim]");
    if (!r) return;
    var a = r.dataset.aim.split("|"), next = { x: +a[0], y: +a[1], name: a.slice(2).join("|") };
    aim = aim && aim.x === next.x && aim.y === next.y && aim.name === next.name ? null : next;
    draw();
  });

  // In the air: the way you have come, and the line to where you land if that is on this map. The guide waits until you are down.
  var flown = [];
  function landing(b, M) {
    if (!feed.taxi) { flown = []; return null; }
    if (flown.zone !== feed.map) { flown = []; flown.zone = feed.map; }
    var last = flown[flown.length - 1], F = table(b.F)[0] || [], to = (F[3] || "").split(/,\s*/)[0];
    if (!last || Math.hypot(feed.x - last[0], feed.y - last[1]) > .004) flown.push([feed.x, feed.y]);
    if (flown.length > 400) flown.shift();
    return { to: M[0] && +M[0][0] === feed.map && to && M.slice(1).filter(function (m) { return m[0] === "flight" && (m[1] === F[3] || m[1].split(/,\s*/)[0] === to); })[0] };
  }
  // The ways are laid in leaded glass, pane by pane, cut from the painted windows. Ahead of you the panes are lit and each ends in a point, the way to go;
  // where you have been they are dark, narrower and straight. They are laid from the end that stands still, so they don't crawl as you move.
  var ways = [], GLASS = {w:  1968, h:  192, k:  3, m:  5, cells: [["lit", 26, 6, 0, 126, 69], ["lit", 20, 6, 132, 108, 69], ["lit", 29, 6, 246, 135, 69], ["lit", 22, 6, 387, 114, 69], ["lit", 18, 6, 507, 102, 69], ["lit", 27, 6, 615, 129, 69], ["dim", 23, 2, 750, 99, 57], ["dim", 28, 2, 855, 114, 57], ["dim", 19, 2, 975, 87, 57], ["dim", 26, 2, 1068, 108, 57], ["bead", 26, 0, 1182, 78, 78], ["bead", 26, 0, 1266, 78, 78], ["bead", 26, 0, 1350, 78, 78], ["you", 64, 0, 1434, 192, 192], ["on", 48, 0, 1632, 144, 144], ["land", 60, 0, 1782, 180, 180]]}, glassDefs = "", pane = {};
  GLASS.cells.forEach(function (c, n) { var k = GLASS.k; (pane[c[0]] = pane[c[0]] || []).push([n, c[1], c[2], c[4] / k, c[5] / k]);
    glassDefs += '<symbol id="pane' + n + '" viewBox="' + c[3] + " 0 " + c[4] + " " + c[5] + '"><image href="art/path.webp" width="' + GLASS.w + '" height="' + GLASS.h + '"/></symbol>'; });
  function sized(name) { return Math.max(.6, Math.min(1.8, (+setting(name, 100) || 100) / 100)); }      // the two sliders: your arrow, and the lines with what stands at their end
  function bit(p, x, y, turn, back, big, far) { return '<use href="#pane' + p[0] + '" width="' + p[3].toFixed(1) + '" height="' + p[4].toFixed(1) + '" transform="translate(' + x.toFixed(1) + " " + y.toFixed(1) + ") rotate(" + turn.toFixed(1) + ") scale(" + (big * (far || 1)).toFixed(3) + " " + big.toFixed(2) + ") translate(" + -back + " " + (-p[4] / 2).toFixed(1) + ')"/>'; }
  function arrow() { var c = GLASS.cells[pane.you[0][0]], u = 27 * sized("arrowSize"); return '<svg x="' + -u + '" y="' + -u + '" width="' + 2 * u + '" height="' + 2 * u + '" viewBox="' + c[3] + " 0 " + c[4] + " " + c[5] + '"><image href="art/path.webp" width="' + GLASS.w + '" height="' + GLASS.h + '"/></svg>'; }
  function laid(pts, kind) {
    var at = [0], n, all, out = [], d = 0, k = 0, set = pane[kind], big = sized("lineSize");
    for (n = 1; n < pts.length; n++) at.push(at[n - 1] + Math.hypot(pts[n][0] - pts[n - 1][0], pts[n][1] - pts[n - 1][1]));
    all = at[at.length - 1] - (kind === "lit" ? 26 * sized("arrowSize") : 0); if (all < 6) return [];
    function spot(d) { for (var i = 1; i < pts.length - 1 && at[i] < d; i++); var q = (d - at[i - 1]) / (at[i] - at[i - 1] || 1); return [pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * q, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * q]; }
    if (kind === "bead") { for (d = 14 + 16 * sized("arrowSize"); d < all - 22; d += 19 * big, k++) { var b = spot(d), p = set[k % set.length]; out.push(bit(p, b[0], b[1], 0, p[3] / 2, big)); } return out; }
    for (; d < all - 1; k++) {
      var p = set[(kind === "lit" ? [0, 1, 2, 4, 3, 5, 1, 0, 4, 2] : [0, 1, 2, 3, 1, 0, 3, 2])[k % (kind === "lit" ? 10 : 8)]], long = p[1] * big, end = all - d - long < 10 * big ? all : d + long, a = spot(d), e = spot(end);
      // laid from the landing, so a lit pane's point lies at the near end of its stretch: it is turned to face the way you go
      out.push(kind === "lit" ? bit(p, e[0], e[1], Math.atan2(a[1] - e[1], a[0] - e[0]) * 180 / Math.PI, GLASS.m + p[2], big, (end - d) / long) : bit(p, a[0], a[1], Math.atan2(e[1] - a[1], e[0] - a[0]) * 180 / Math.PI, GLASS.m, big, (end - d) / long)); d = end;
    }
    return out;
  }
  function relay(g, now) {                   // while you move, only the panes beside you change; the rest stay as they lie
    var was = g.was || [], same = 0;
    while (same < was.length && was[same] === now[same]) same++;
    if (same === was.length && same === now.length) return;
    while (g.childNodes.length > same) g.removeChild(g.lastChild);
    if (same < now.length) g.insertAdjacentHTML("beforeend", now.slice(same).join(""));
    g.was = now;
  }
  function marks(spots, guide, quests, afar, air) {
    ways = [];
    function lay(pts, kind) { ways.push([pts, kind]); s += '<g data-way="' + (ways.length - 1) + '" data-kind="' + kind + '">' + laid(pts.concat([[x, y]]), kind).join("") + "</g>"; }
    function edge(to, inside) {                  // the last point in view on the way there
      var dx = to[0] - x, dy = to[1] - y, k = 1;
      [[dx, x, VIEW_W], [dy, y, VIEW_H]].forEach(function (a) { if (a[0]) k = Math.min(k, ((a[0] > 0 ? a[2] - inside : inside) - a[1]) / a[0]); });
      k = Math.max(0, k); return [x + dx * k, y + dy * k];
    }
    var list = [], s = "", flag = "", goal = null, me = at(seen.x, seen.y), x = me[0], y = me[1];
    function way(to, dash) {
      lay([to], dash === "1 14" ? "bead" : "lit");
    }
    if (air) {
      guide = afar = null;
      if (flown.length) lay(flown.map(function (p) { return at(p[0], p[1]); }), "dim");
      if (air.to) { goal = at(+air.to[2], +air.to[3]); way(goal, "4 15"); flag = bit(pane.land[0], goal[0], goal[1], 0, 30, sized("lineSize")); }
    }
    var g = guide && guide.map === feed.map && layers.guide && at(guide.x, guide.y), beyond = null;
    if (g && (g[0] < 0 || g[1] < 0 || g[0] > VIEW_W || g[1] > VIEW_H)) { beyond = g; g = null; }
    if (g) { goal = g; way(g, "20 12"); 
      // Close by and below you, the flag would stand on the line and hide it, so it stands beside the end instead.
      var near = !lead && Math.hypot(g[0] - x, g[1] - y) < 150 && g[1] > y, aside = near ? 26 : 0;
      flag = "<g transform=\"translate(" + (g[0] + aside).toFixed(0) + " " + g[1].toFixed(0) + ")\">" + mark("guide") + "</g>" + (near ? '<circle cx="' + g[0].toFixed(0) + '" cy="' + g[1].toFixed(0) + '" r="8" fill="#fff6da" stroke="#0b0c0e" stroke-width="4"/>' : ""); }
    else if (afar && layers.guide) {
      beyond = at(afar.x, afar.y);
      if (beyond[0] > 26 && beyond[1] > 40 && beyond[0] < VIEW_W - 26 && beyond[1] < VIEW_H - 26) {      // next door, and close enough to be on this map: a flag stands there
        goal = beyond; beyond = null; way(goal, "20 12");
        flag = "<g transform=\"translate(" + goal[0].toFixed(0) + " " + goal[1].toFixed(0) + ")\">" + mark("guide") + "</g>";
      }
    }
    if (aim) { var t = at(aim.x, aim.y); way(t, "1 14"); }
    // Quests that would lie on top of each other share one mark with their number, which opens their list. One to hand in leads.
    var spots1 = [];
    quests.slice().sort(function (a, b) { return (lead && b[0] === lead[0] || 0) - (lead && a[0] === lead[0] || 0) || (b[2] === "1") - (a[2] === "1"); }).forEach(function (q) {
      if (q[5] === "") return;
      var p = at(+q[5], +q[6]), g = spots1.filter(function (m) { return Math.hypot(m[2] - p[0], m[3] - p[1]) < 32; })[0];
      if (g) { g[4] += "," + q[0]; g[5]++; } else spots1.push([q[2] === "1" ? "handin" : "quest", q[4], p[0], p[1], "quest:" + q[0], 1]);
    });
    list = list.concat(spots1);
    function ringed1(key) { return !!key && (/^quest:/.test(key) ? key.slice(6).split(",").some(function (q) { return one ? q === one : bunch ? q === bunch[0] : !!auto && q === auto[0]; }) : !one && key === town); }
    // people who would sit on top of each other share one house, which opens their list
    var groups = [];
    spots.forEach(function (o) {
      var p = at(o.x, o.y), g;
      o.town = null;
      if (o.layer !== "names" && !layers[o.layer]) return;
      if (o.kind === "flight") { o.town = o.name + o.x; return list.push([o.kind, "", p[0], p[1], o.town]); }
      if (o.solo) return list.push([o.kind, o.name, p[0], p[1]]);
      g = groups.filter(function (k) { return Math.hypot(k.p[0] - p[0], k.p[1] - p[1]) < 46; })[0];
      if (g) g.all.push(o); else groups.push({ p: p, all: [o] });
    });
    groups.forEach(function (g) {
      var key = g.all[0].name + g.all[0].x;
      g.all.forEach(function (o) { o.town = key; });
      var place = g.all.length > 1 && list.filter(function (m) { return m[0] === "town" && !m[4] && Math.hypot(m[2] - g.p[0], m[3] - g.p[1]) < 70; })[0];
      if (place) { place[2] = g.p[0]; place[3] = g.p[1]; place[4] = key; place[5] = g.all.length; return; }      // the town's own mark opens its list
      // all of a kind keep their own mark, and only a mixed group is a house; either way the number says how many are there
      var kind = g.all.every(function (o) { return o.kind === g.all[0].kind; }) ? g.all[0].kind : g.all.every(function (o) { return o.layer === "vendors"; }) ? "vendor" : "town";
      list.push([kind, "", g.p[0], g.p[1], key, g.all.length]);
    });
    // Nothing is marked half behind a button or the small map; it shows once the map has moved, and the lists have it meanwhile.
    var covers = [[0, 0, id("where").offsetWidth + 26, 140], [VIEW_W - 190, 0, VIEW_W, 70], [0, VIEW_H - 76, id("layers").offsetWidth + 26, VIEW_H], [VIEW_W - id("world").small[0], VIEW_H - id("world").small[1], VIEW_W, VIEW_H]];
    if (lean || upright) covers = ["where", "spot", "zoom", "layers", "world"].map(function (n) { var e = id(n); return [e.offsetLeft - 8, e.offsetTop - 8, e.offsetLeft + e.offsetWidth + 8, e.offsetTop + e.offsetHeight + 8]; });
    function clear(l, t, r, b) { return !covers.some(function (c) { return l < c[2] && r > c[0] && t < c[3] && b > c[1]; }); }
    // One that lies right on the edge is drawn just inside it, whole.
    list = list.filter(function (m) {
      if (m[2] < 0 || m[3] < 0 || m[2] > VIEW_W || m[3] > VIEW_H) return false;
      m[2] = Math.max(26, Math.min(VIEW_W - 38, m[2])); m[3] = Math.max(26, Math.min(VIEW_H - 32, m[3]));
      return clear(m[2] - 22, m[3] - 22, m[2] + 22, m[3] + 22); });
    // A quest stands beside anyone it would hide or be hidden by, and is drawn on top.
    var asks = list.filter(isQuest), others = list.filter(function (m) { return !isQuest(m); });
    function isLead(m) { return !!lead && !!g && /^quest:/.test(m[4] || "") && m[4].slice(6).split(",").indexOf(lead[0]) >= 0; }
    function isQuest(m) { return m[0] === "handin" || m[0] === "quest"; }
    asks.forEach(function (q) {
      var o = others.filter(function (m) { return Math.hypot(m[2] - q[2], m[3] - q[3]) < 38; })[0];
      if (o) { var dx = q[2] - o[2], dy = q[3] - o[3], far = Math.hypot(dx, dy); if (far < 1) { dx = -1; dy = 0; far = 1; } if (isLead(q)) { o[2] = q[2] - dx / far * 40; o[3] = q[3] - dy / far * 40; return; } q[2] = o[2] + dx / far * 40; q[3] = o[3] + dy / far * 40; }
    });
    // Somewhere out of view: the way stops short of the edge and the buttons in an arrowhead, with the name of the zone it leads to.
    var tag = null;
    if (beyond && x > 0 && y > 0 && x < VIEW_W && y < VIEW_H) {
      var end = edge(beyond, 24), long = Math.hypot(end[0] - x, end[1] - y), ux = (end[0] - x) / long, uy = (end[1] - y) / long, far = 0, step, last = 0;
      for (step = 50; step <= long; step += 4) {
        if (clear(x + ux * step - 20, y + uy * step - 20, x + ux * step + 20, y + uy * step + 20)) last = step; else if (last > 70) break;
      }
      far = last || Math.max(50, long);
      goal = [x + ux * far, y + uy * far];
      way([goal[0] - ux * 8, goal[1] - uy * 8], "20 12");
      flag = '<g class="onward">' + bit(pane.on[0], goal[0], goal[1], Math.atan2(uy, ux) * 180 / Math.PI, 24, sized("lineSize")) + "</g>";
      pen.font = "800 26px Alegreya, 'Segoe UI', sans-serif";
      var wide = afar && afar.zone ? pen.measureText(afar.zone).width : 0;
      if (wide) [1, -1].some(function (side) {
        var from = side > 0 ? goal[0] + 30 : goal[0] - 30 - wide, box = [from, goal[1] - 16, from + wide, goal[1] + 16];
        if (box[0] < 6 || box[2] > VIEW_W - 6 || !clear(box[0], box[1], box[2], box[3]) || list.some(function (m) { return box[0] < m[2] + 24 && box[2] > m[2] - 24 && box[1] < m[3] + 24 && box[3] > m[3] - 24; })) return false;
        tag = box;
        flag += '<g transform="translate(' + goal[0].toFixed(0) + " " + goal[1].toFixed(0) + ')"><text x="' + 30 * side + '" y="9"' + (side < 0 ? ' text-anchor="end"' : "") + ">" + esc(afar.zone) + "</text></g>";
        return true;
      });
    }

    // The game's own map has the names of towns written on it already.
    // Names go to the right of their mark, or the left if that is taken, or are left off. Earlier marks have first pick.
    var taken = list.map(function (m) { return [m[2] - 24, m[3] - 24, m[2] + 24, m[3] + 24]; });
    taken = taken.concat([[x - 30, y - 30, x + 30, y + 30]], covers, tag ? [tag] : []);
    pen.font = "800 26px Alegreya, 'Segoe UI', sans-serif";
    // A name keeps off the ways if it can.
    function crossed(box) { return ways.some(function (w) { var p = w[0].concat([[x, y]]); return p.some(function (to, n) { if (!n) return false; var f = p[n - 1], steps = Math.ceil(Math.hypot(to[0] - f[0], to[1] - f[1]) / 8) || 1, i, cx, cy;
      for (i = 0; i <= steps; i++) { cx = f[0] + (to[0] - f[0]) * i / steps; cy = f[1] + (to[1] - f[1]) * i / steps; if (cx > box[0] - 10 && cx < box[2] + 10 && cy > box[1] - 8 && cy < box[3] + 8) return true; } return false; }); }); }
    var top = "", under;
    list.forEach(function (m) {
      under = s; s = "";
      var w = pen.measureText(m[1]).width, text = "";
      if (m[1] && !(m[0] === "town" && land.ready)) [1, -1, 2, -2].some(function (side, turn) {
        side = side > 0 ? 1 : -1;
        var ringed = ringed1(m[4]) ? 14 : 0, from = side > 0 ? m[2] + 28 + ringed : m[2] - 28 - ringed - w, box = [from, m[3] - 16, from + w, m[3] + 16];
        if (box[0] < 6 || box[2] > VIEW_W - 6 || taken.some(function (t) { return box[0] < t[2] && box[2] > t[0] && box[1] < t[3] && box[3] > t[1]; }) || turn < 2 && crossed(box)) return false;
        taken.push(box);
        text = '<text x="' + (29 + ringed) * side + '" y="9"' + (side < 0 ? ' text-anchor="end"' : "") + ">" + esc(m[1]) + "</text>";
        return true;
      });
      s += '<g transform="translate(' + m[2].toFixed(1) + " " + m[3].toFixed(1) + ')"' + (m[4] ? ' data-town="' + esc(m[4]) + '"' : "") + ">" + (m[4] ? '<circle r="32" fill="transparent"/>' : "") + (ringed1(m[4]) ? '<circle r="31" stroke="#0b0c0e" stroke-width="9"/><circle r="31" stroke="#fff6da" stroke-width="4"/>' : "") + (goal && !isLead(m) && Math.hypot(goal[0] - m[2], goal[1] - m[3]) < 24 ? "" : mark(m[0]) + (m[5] > 1 ? '<g class="many"><rect x="' + (m[5] > 9 ? 3 : 8) + '" y="6" width="' + (m[5] > 9 ? 32 : 24) + '" height="24" rx="6"/><text x="' + (m[5] > 9 ? 19 : 20) + '" y="25">' + m[5] + "</text></g>" : "")) + text + "</g>";
      if (isQuest(m)) { top += s; s = under; } else s = under + s;
    });
    s += lead && g && lead[2] === "1" ? flag + top : top + flag;      // the flag stands in the target, and behind the tick of one to hand in
    // You: an arrow the way you face (the game counts turns anticlockwise from north), or a ring if it does not say.
    s = '<g class="ground">' + s + '</g><g class="you" transform="translate(' + x.toFixed(1) + " " + y.toFixed(1) + ") rotate(" + (-seen.f).toFixed(1) + ')" fill="#fff" stroke="#101215" stroke-width="6" stroke-linejoin="round">' +
      (feed.hasFacing ? bit(pane.you[0], 0, 0, 0, 32, .85 * sized("arrowSize")) : '<circle r="16"/>') + "</g>";
    return '<svg width="' + VIEW_W + '" height="' + VIEW_H + '" fill="none">' + glassDefs + s + "</svg>";
  }

  // ---------------------------------------------------------------- Quests
  function hard(level) {                     // the game says this with a colour; here it is a shape and a word
    var d = level - feed.level;
    return d >= 5 ? "\u25b2\u25b2 very hard" : d >= 3 ? "\u25b2 hard" : level <= feed.level - 5 - Math.floor(feed.level / 10) ? "\u25bd easy" : "";
  }
  function card(q, place) {
    var done = q[2] === "1", level = hard(+q[1]);
    return '<div class="q' + (done ? " done" : "") + '">' + (done ? icon("handin") : "") + '<div class="t"><b>' + esc(q[4]) + (upright ? "</b>\u00a0<small>" : "</b> <small>") + esc(q[1]) + (level ? " " + (upright ? level.replace(/ /g, "\u00a0") : level) : "") + "</small>" + (q[8] && !(place !== undefined && q[8] === "Dungeon") ? ' <span class="tag">' + esc(q[8].toUpperCase()) + "</span>" : "") + (place ? ' <small>' + esc(place) + "</small>" : "") + (done && q[9] ? ' <small class="end">\u2192 ' + esc(q[9]) + "</small>" : "") + "</div>" +
      (done ? "" : (q[7] || "").split("|").filter(Boolean).map(function (o, n, all) { return "<small" + (o.charAt(0) === "+" && all.some(function (p) { return p.charAt(0) !== "+"; }) ? ' class="past">' : ">") + (o.charAt(0) === "+" ? "\u2713 " : "\u25cb ") + esc(upright ? o.slice(1).replace(/ (\d+\/\d+)$/, "\u00a0$1") : o.slice(1)) + "</small>"; }).join("")) + "</div>";
  }
  function quests(b) {
    var all = table(b.Q).filter(function (q) { return q[4]; }), zone = (table(b.Z)[0] || [])[1], groups = {}, order = [], log = id("log");
    var ready = all.filter(function (q) { return q[2] === "1"; });
    all.forEach(function (q) { if (q[2] === "1") return; if (!groups[q[3]]) { groups[q[3]] = []; order.push(q[3]); } groups[q[3]].push(q); });
    order.sort(function (p, q) { return (q === zone) - (p === zone) || (p < q ? -1 : 1); });
    var key = [b.Q, !!faults.Q, zone, feed.level, tall, lean, upright, !!(document.fonts && document.fonts.check("800 26px Alegreya"))].join("\u0001"), list = [];
    if (ready.length) list.push(["Ready to hand in \u00b7 " + ready.length, ready]);
    order.forEach(function (z) { list.push([esc(z || "Other") + (z === zone ? upright ? " \u25c6\u00a0here" : " \u25c6 here" : "") + (upright ? "\u00a0\u00b7\u00a0" : " \u00b7 ") + groups[z].length, groups[z]]); });
    if (log.key !== key + (upright && log.clientHeight) && log.clientWidth) {
      log.key = key + (upright && log.clientHeight); log.shown = "";
      log.pages = list.length ? layOut(log, list) : null;
      if (!log.pages) { id("log-box").style.width = ""; put("log", none("Your quest log is empty", "Q")); }
    }
    var count = log.pages ? log.pages.length : 1;
    questPage %= count;
    if (log.pages) put("log", log.pages[questPage]);
    var next = nextStep(b);
    put("step", next ? icon("guide") + "<b>" + esc(next.title) + "</b><small>" + esc([next.say, next.zone && "in " + next.zone].filter(Boolean).join(" ")) + "</small>" : "");
    glow("quests", ready.length ? 1 : 0);           // the lantern is lit when a quest is ready to hand in
    id("more").style.display = count > 1 ? "block" : ""; id("more").textContent = questPage + 1 + " of " + count + " \u25b8";
  }
  id("more").addEventListener(TAP, function () { questPage++; draw(); });
  // The log is laid out by hand, and a group that runs on into the next column is not named twice. It takes the least room that holds
  // every quest: more of the painting shows with few of them, and with a full log the page is all log and the cards draw in.
  var ROOM = [[1420, 3, 1], [1884, 4, 1], [2348, 5, 1], [2348, 5, .92], [2348, 6, .86], [2348, 6, .78]], TALL = [1.4, 1.3, 1.2, 1.1, 1, .92, .85], UPRIGHT = [[0, 1, 1.25], [0, 1, 1.12], [0, 1, 1], [0, 1, .92], [0, 2, .92], [0, 2, .85], [0, 2, .78]];
  function layOut(log, list) {
    if (lean) {                              // here the page scrolls, so it is one list
      id("log-box").style.width = ""; log.style.setProperty("--q", 1); log.classList.remove("dense");
      return ["<div>" + list.map(function (g) { return "<h3>" + g[0] + "</h3>" + g[1].map(function (q) { return card(q); }).join(""); }).join("") + "</div>"];
    }
    var tries = upright ? UPRIGHT : tall ? TALL.map(function (q) { return [0, 2, q]; }) : ROOM, best = null;
    tries.some(function (t) {
      id("log-box").style.width = t[0] ? t[0] + "px" : "";
      log.style.setProperty("--q", t[2]); log.style.setProperty("--columns", t[1]); log.classList.toggle("dense", t[2] < .9);
      log.innerHTML = "<div>" + list.map(function (g) { return "<h3>" + g[0] + "</h3>" + g[1].map(function (q) { return card(q); }).join(""); }).join("") + "</div>";
      var high = log.clientHeight, cells = [].slice.call(log.firstChild.children);
      function tallness(e) { var c = getComputedStyle(e); return e.offsetHeight + parseFloat(c.marginTop) + parseFloat(c.marginBottom); }
      function fill(high) { var n = 0, columns = [], used = 0; list.forEach(function (g) {
        var head = tallness(cells[n]), html = cells[n++].outerHTML;
        g[1].forEach(function (q, i) {
          var need = tallness(cells[n]), fresh = !columns.length || used + need + (i ? 0 : head) > high + parseFloat(getComputedStyle(cells[n]).marginBottom);      // the last card's gap may hang over
          if (fresh) { columns.push(""); used = 0; }
          if (!i) { columns[columns.length - 1] += html; used += head; }
          columns[columns.length - 1] += cells[n++].outerHTML; used += need;
        });
      }); return columns; }
      var columns = fill(high);
      if (upright && t[1] > 1 && columns.length === t[1]) for (var low = 0, top = high; top - low > 6;) {      // both columns end at about the same height
        var half = (low + top) / 2, even = fill(half);
        if (even.length > t[1]) low = half; else { top = half; columns = even; }
      }
      best = [];
      for (var c = 0; c < columns.length; c += t[1]) best.push(columns.slice(c, c + t[1]).map(function (h) { return "<div>" + h + "</div>"; }).join(""));
      return best.length === 1;
    });
    log.innerHTML = "";
    return best;
  }

  // ---------------------------------------------------------------- The map, in a dungeon
  // The dungeon's own map with its bosses on it, the quests for it, and what each boss drops. The drops are the add-on's own list, with
  // those you have seen first.
  var wasDown = null, wasOn = 0, bossPicked = null, bossPage = null, floorPicked = null, lootOf = "", placeOf = "", plans = {}, QUALITY = { 1: "Common", 2: "Uncommon", 3: "Rare", 4: "Epic", 5: "Legendary" };
  function plan(floor) {                     // the picture of a floor, once it is here
    var key = floor.from, p = plans[key], now = Date.now();
    if (p && (p.picture || now < p.again)) return p;
    p = plans[key] = { picture: null, again: now + 20000 };
    function got(c) { p.picture = c; p.none = !c; draw(); }
    if (/^[\d,]+$/.test(key)) assemble([["", 1002, 668, 256, 256], ["base", key]], got);
    else {                                   // a map that belongs to another add-on, of which only a part is used
      var i = new Image();
      i.onload = function () { var c = document.createElement("canvas"); c.width = Math.round(i.width * floor.right); c.height = Math.round(i.height * floor.bottom); c.getContext("2d").drawImage(i, 0, 0); got(c); };
      i.onerror = function () { got(null); };
      i.crossOrigin = "anonymous"; i.src = FEED + "/art/" + key.replace("Interface/", "").split("/").map(encodeURIComponent).join("/") + (DEMO ? ".jpg" : "");
    }
    return p;
  }
  function face(o) { return FEED + "/art/" + o.face + (DEMO ? ".png" : ""); }
  function pins(list, picked, w, h, plates, part) {        // a number for each, as in the list, or a tick once it is down, on its portrait. One the game has no portrait of has crossed swords in the same frame
    var faces = list.some(function (o) { return o.face; }), size = (tall ? 27 : upright ? 16 : 20) * (faces ? 1.45 : 1), gap = upright && faces ? size * 2.7 : size * 2 + 3, at = list.map(function (o) { return { o: o, x: o.x * w, y: o.y * h }; }), n, i, k;
    for (n = 0; n < 30; n++) for (i = 0; i < at.length; i++) for (k = i + 1; k < at.length; k++) {      // no two on top of each other
      var dx = at[k].x - at[i].x, dy = at[k].y - at[i].y, far = Math.hypot(dx, dy), push = (gap - far) / 2;
      if (push <= 0) continue;
      if (far < .5) { dx = 1; dy = 0; far = 1; }
      at[i].x -= dx / far * push; at[i].y -= dy / far * push; at[k].x += dx / far * push; at[k].y += dy / far * push;
      if (part) [at[i], at[k]].forEach(inside);
    }
    function inside(p) { var edge = size * 1.4 + 4; p.x = Math.max(part[0] + edge, Math.min(part[0] + part[2] - edge, p.x)); p.y = Math.max(edge, Math.min(h - edge, p.y)); }
    if (part) at.forEach(inside);
    at.sort(function (p, q) { return (p.o === picked) - (q.o === picked); });
    pen.font = "800 26px Alegreya, 'Segoe UI', sans-serif";
    var over = "";                            // numbers and names go on last, so that no neighbour's portrait hides one
    return '<svg width="' + w + '" height="' + h + '">' + at.map(function (p) {
      p.x = Math.max(size + 4, Math.min(w - size - 4, p.x)); p.y = Math.max(size + 4, Math.min(h - size - 4, p.y));
      var on = p.o === picked, wide = pen.measureText(p.o.name).width, at = size + 13;
      // The name goes to the first side of its mark where it fits and no plate covers it: right, left, above, below.
      var spot = [[at, 9, "start", 0], [-at, 9, "end", -wide], [0, -size - 14, "middle", -wide / 2], [0, size + 32, "middle", -wide / 2]], clear = on && spot.filter(function (t) {
        var l = p.x + t[3] + (t[2] === "middle" ? 0 : t[0]), y = p.y + t[1];
        return l > 2 && l + wide < w - 2 && y > 24 && y < h - 6 && !(plates || []).some(function (q) { return l < q[2] && l + wide > q[0] && y - 24 < q[3] && y + 6 > q[1]; });
      })[0] || spot[2];
      var is = (on ? " on" : "") + (p.o.down ? " down" : "") + '" data-boss="' + esc(p.o.id) + '" transform="translate(' + p.x.toFixed(1) + " " + p.y.toFixed(1) + ')">';
      over += '<g class="over' + is + (faces ? '<g class="tag" transform="translate(' + (size * .72).toFixed(1) + " " + (size * .72).toFixed(1) + ') scale(.62)"><circle r="' + size + '" class="disc"/>' : "") +
        (p.o.down ? '<path class="tick" transform="scale(' + size / 20 + ')" d="M-9 0L-3 7L10 -8"/>' : '<text y="' + (size * .42).toFixed(1) + '" class="no"' + (faces ? ' style="font-size:' + size * 1.2 + 'px"' : "") + ">" + p.o.n + "</text>") + (faces ? "</g>" : "") +
        (on ? '<text class="name" x="' + clear[0] + '" y="' + clear[1] + '" text-anchor="' + clear[2] + '">' + esc(p.o.name) + "</text>" : "") + "</g>";
      return '<g class="pin' + is + '<circle r="' + (size + 8) + '" class="reach"/>' + (on ? '<circle r="' + (size + 6) + '" class="ring"/>' : "") + '<circle r="' + size + '" class="disc"/>' +
        (p.o.face ? '<image href="' + face(p.o) + '" x="' + (-1.81 * size).toFixed(1) + '" y="' + -size + '" width="' + 4 * size + '" height="' + 2 * size + '" preserveAspectRatio="none"/><circle r="' + size + '" class="edge"/>' : faces ? '<image class="plain" href="art/mark-fight.webp" x="' + -size + '" y="' + -size + '" width="' + 2 * size + '" height="' + 2 * size + '"/><circle r="' + size + '" class="edge"/>' : "") + "</g>";
    }).join("") + over + "</svg>";
  }
  function thing(r) { return { id: r[1], name: r[2], quality: +r[3], picture: r[4], what: r[5], level: +r[6] || 0, seen: +r[7] || 0 }; }
  function corners(list, left, top, w, h, view) {        // upright: the name goes to the corner where it hides nobody, the floor to one of the others
    var taken = null, W = view.clientWidth, H = view.clientHeight;
    [["where", ["", "right", "low", "low right"]], ["floor", ["", "right"]]].forEach(function (e) {
      var box = id(e[0]), wide = box.offsetWidth + 56, high = box.offsetHeight + 52, best = null;
      e[1].forEach(function (c, i) {
        var right = /right/.test(c), low = e[0] === "floor" || /low/.test(c), spot = (low ? "low" : "") + right;
        var n = list.filter(function (o) { var x = o.x * w - left, y = o.y * h + top; return (right ? W - x : x) < wide && (low ? H - y : y) < high; }).length + (spot === taken ? 99 : 0);
        if (!best || n < best.n) best = { n: n, c: c, spot: spot };
      });
      taken = best.spot; box.classList.toggle("right", /right/.test(best.c)); box.classList.toggle("low", /low/.test(best.c));
    });
  }
  function dungeon(b) {
    var E = table(b.E), head = E[0] || [], sub = (table(b.Z)[0] || [])[2] || "", list = [], floors = [], boss = null, wing = "", down;
    E.slice(1).forEach(function (r) {
      if (r[0] === "floor") floors.push({ name: r[1], from: r[2], right: +r[3] || 1, bottom: +r[4] || 1 });
      else if (r[0] === "wing") wing = r[1];
      else if (r[0] === "boss") list.push(boss = { n: list.length + 1, id: r[1], name: r[2], down: r[3] === "1", times: +r[4] || 0, floor: +r[5] || 0, x: r[6] ? +r[6] : NaN, y: +r[7], face: +r[8] || 0, wing: wing, items: [] });
      else if (r[0] === "item" && boss) boss.items.push(thing(r));
    });
    // All that they drop comes on its own; what you have seen is in the first list already.
    var J = table(b.J), of = [], shared = false;
    if ((J[0] || [])[0] === head[0]) J.slice(1).forEach(function (r) {
      if (r[0] !== "item") { of = list.filter(function (o) { return r[1].split(",").indexOf(o.id) >= 0; }); shared = r[0] === "shared"; }
      else of.forEach(function (o) {
        if (o.items.some(function (i) { return i.id === r[1]; })) return;
        var i = thing(r); i.shared = shared; o.items.push(i);
      });
    });
    if (placeOf !== head[0]) { placeOf = head[0]; bossPicked = bossPage = floorPicked = null; wasDown = null; wasOn = 0; }
    down = list.filter(function (o) { return o.down; }).length;
    // What you tapped stays until another boss falls or you come to another floor. Then the page is with you again.
    var fallen = list.filter(function (o) { return o.down; }).map(function (o) { return o.id; });
    var fresh = wasDown ? fallen.filter(function (i) { return wasDown.indexOf(i) < 0; }) : [];
    if (fresh.length && fresh.indexOf(bossPicked) < 0) bossPicked = bossPage = floorPicked = null;
    wasDown = fallen;
    // The game says which part you are in, by name but not where. Failing that, it is the floor of the boss you are up to.
    var here = sub ? floors.map(function (f) { return f.name; }).indexOf(sub) + 1 : 0, told = +head[4] || 0, hall;
    if (told && floors[told - 1]) here = told;
    hall = (floors[here - 1] || {}).name;
    if (head[0] === "229" && head[3] === "Upper spire" && here < 6 && !told) here = 0, hall = null;      // the way up to the top has the name of a floor of the lower spire
    if (here && wasOn && here !== wasOn) bossPicked = bossPage = floorPicked = null;
    if (here) wasOn = here;
    // A boss with no spot of its own is still on the floor of its wing, where that has only one.
    var single = {};
    list.forEach(function (o) { if (o.wing && o.floor) single[o.wing] = single[o.wing] && single[o.wing] !== o.floor ? -1 : o.floor; });
    list.forEach(function (o) { o.on = o.floor || single[o.wing] > 0 && single[o.wing] || 0; });
    var local = list.filter(function (o) { return here && (o.on === here || o.wing && o.wing === hall); }), side = (local[0] || {}).wing || head[3], mine = list.filter(function (o) { return o.wing && o.wing === side; });
    if (!mine.length) mine = list;
    // Not every boss is there each time, so the next one comes after the last that fell. When the last of them all is down, he stays.
    function up(l) { var left = l.filter(function (o) { return !o.down; }), fell = l.reduce(function (n, o) { return o.down ? o.n : n; }, 0); return left.filter(function (o) { return o.n > fell; })[0] || left[0]; }
    var end = mine[mine.length - 1], next = end && end.down ? end : up(local) || up(mine);
    boss = list.filter(function (o) { return o.id === bossPicked; })[0] || next;
    var n = floorPicked || bossPicked && boss && boss.on || here || boss && (boss.on || (list.filter(function (o) { return o.on && o.wing === boss.wing; })[0] || {}).on) || 1;
    if (n > floors.length) n = 1;
    var floor = floors[n - 1], view = id("view"), w, h;
    if (lean) id("mapBox").style.height = floor ? Math.round((id("mapBox").clientWidth - 48) / 1.5) + 48 + "px" : "auto";
    w = view.clientWidth; h = view.clientHeight;
    // Upright, the map is drawn larger and loses its sides, as far as every boss of the floor stays on it.
    var part = null;
    if (upright && floor) {
      var xs = list.filter(function (o) { return o.floor === n && o.x >= 0; }).map(function (o) { return o.x; }), from = xs.length ? Math.min.apply(null, xs) : .5, to = xs.length ? Math.max.apply(null, xs) : .5, shown = w;
      w = Math.round(Math.max(w, Math.min(h * 1.5, (w - 80) / Math.max(.01, to - from)))); h = Math.round(w / 1.5);
      part = [Math.round(Math.max(0, Math.min(w - shown, (from + to) / 2 * w - shown / 2))), 0, shown];
    }
    else if (w > h * 1.5) w = Math.round(h * 1.5); else h = Math.round(w / 1.5);

    put("where", esc(head[1] || "Dungeon") + (list.length ? "<small>" + down + " of " + list.length + " down</small>" : ""));
    id("floor").style.display = floors.length > 1 ? "block" : "";
    id("floor").textContent = (floor && floor.name ? floor.name + "  " : "") + n + " of " + floors.length + " \u25b8"; id("floor").next = n % floors.length + 1;
    id("bosses").style.display = floor ? "none" : "";
    id("plan").style.display = floor ? "" : "none";
    var picture = floor && plan(floor);
    put("nomap", !floor ? "" : picture.none ? esc(noPicture()) : "");
    if (floor) {
      var c = id("plan").firstChild, key = [floor.from, w, h, !!picture.picture].join();
      id("plan").style.width = w + "px"; id("plan").style.height = h + "px"; id("plan").style.marginLeft = part ? -part[0] + "px" : "";
      if (c.key !== key) {
        c.key = key; c.width = w; c.height = h;
        if (picture.picture) { c.getContext("2d").imageSmoothingQuality = "high"; c.getContext("2d").drawImage(picture.picture, 0, 0, w, h); }
      }
      // The name and the floor keep to whichever side hides nobody.
      if (part) corners(list.filter(function (o) { return o.floor === n && o.x >= 0; }), part[0], (view.clientHeight - h) / 2, w, h, view);
      else [["where", 0], ["floor", 1]].forEach(function (e) {
        var box = id(e[0]), wide = box.offsetWidth + 40, high = box.offsetHeight + 36, left = (view.clientWidth - w) / 2, top = (view.clientHeight - h) / 2;
        function hid(right) { return list.filter(function (o) { var x = o.x * w + left, y = o.y * h + top; return o.floor === n && (right ? view.clientWidth - x : x) < wide && (e[1] ? view.clientHeight - y : y) < high; }).length; }
        box.classList.toggle("right", hid(false) > hid(true));
      });
      put("pins", pins(list.filter(function (o) { return o.floor === n && o.x >= 0; }), boss, w, h, [id("where"), id("floor")].map(function (e) { var l = e.offsetLeft - (part ? -part[0] : (view.clientWidth - w) / 2), t = e.offsetTop - (view.clientHeight - h) / 2; return [l - 4, t - 4, l + e.offsetWidth + 4, t + e.offsetHeight + 4]; }), part));
    } else {                                 // the game has no map of the dungeons that are new in Forever
      put("bosses", list.slice(0, lean ? 99 : tall ? 24 : 12).map(function (o) {
        return '<div class="r' + (o === boss ? " on" : "") + (o.down ? " down" : "") + '" data-boss="' + esc(o.id) + '">' + icon(o.down ? "done" : "fight") + '<div class="two"><b>' + esc(o.name) + "</b><small>" + beaten(o) + "</small></div></div>";
      }).join("") || none("Bosses are listed as you meet them", "E"));
    }

    // Everybody's name across the top. A wing begins a page of its own, and the page with the boss you are up to comes first.
    var room = upright ? 12 : 8, pages = [], last = null;
    if (lean) pages = [list];
    else {
      list.forEach(function (o) { if (!pages.length || o.wing !== last) pages.push([]); pages[pages.length - 1].push(o); last = o.wing; });
      if (pages.length > 1 || list.length > room) room = upright ? 11 : 7;
      pages = [].concat.apply([], pages.map(function (p) { var parts = []; for (var i = 0; i < p.length; i += room) parts.push(p.slice(i, i + room)); return parts; }));
    }
    var at = bossPage === null ? Math.max(0, pages.map(function (p) { return p.indexOf(boss) >= 0; }).indexOf(true)) : bossPage % Math.max(1, pages.length);
    dungeon.at = at;
    put("names", (pages[at] || []).map(function (o, i, all) {
      return (lean && o.wing && (!i || all[i - 1].wing !== o.wing) ? "<h3>" + esc(o.wing) + "</h3>" : "") + '<button data-boss="' + esc(o.id) + '" class="' + (o === boss ? "on" : "") + (o.down ? " down" : "") + '"><u>' + (o.down ? "\u2713" : o.n) + '</u><span class="cutoff">' + esc(o.name) + "</span></button>";
    }).join("") + (pages.length > 1 ? '<button data-more><span class="cutoff">' + esc(pages[at][0].wing ? pages[at][0].wing + "  " : "") + (at + 1) + " of " + pages.length + " \u25b8</span></button>" : ""));

    var items = boss ? boss.items : [], whose = boss ? boss.id : "", fresh = lootOf !== whose;
    lootOf = whose;
    put("lootOf", boss ? esc(boss.name) : "Drops"); put("face", boss && boss.face ? '<img src="' + face(boss) + '">' : boss && list.some(function (o) { return o.face; }) ? '<img class="plain" src="art/mark-fight.webp">' : "");
    put("lootNote", boss ? beaten(boss) : "");
    put("loot", items.map(function (i) {
      return '<div class="r">' + pic(i.picture) + '<div class="two"><b>' + esc(i.name || "\u2026") + "</b><small>" + esc([i.shared && "Shared", QUALITY[i.quality], i.what, i.level > 1 ? "level " + i.level : ""].filter(Boolean).join(", ")) + "</small></div>" + (i.seen ? "<b>" + (i.seen > 1 ? "Seen \u00d7" + i.seen : "Seen") + "</b>" : "") + "</div>";
    }).join("") || none(!boss ? "" : head[2] === "1" && !J.length && !DEMO ? "Its drops are on their way" : "No drops known yet", "E"));

    if (fresh) id("loot").scrollTop = 0;

    // The quests the log files under this dungeon, and no others. The log can call a place by another name than the game's own.
    var Q = table(b.Q).filter(function (q) { return q[4] && same(q[3], head); });
    Q.sort(function (p, q) { return q[2] - p[2] || p[1] - q[1]; });
    put("dqNote", Q.length || "");
    put("dq", Q.map(function (q) { return card(q, ""); }).join("") || none("None for this dungeon in your log", "Q"));
    further();
  }
  // Both lists move under a finger. An arrow beside the heading says there is more, and does the same for a tap.
  var LISTS = { nearList: "moreNear", one: "moreOne", loot: "moreLoot", dq: "moreQuests", endUs: "moreUs", endThem: "moreThem" };
  function further() {
    Object.keys(LISTS).forEach(function (n) {
      var box = id(n), rest = lean ? 0 : box.scrollHeight - box.clientHeight, end = box.scrollTop >= rest - 4;
      id(LISTS[n]).style.display = rest > 4 ? "block" : ""; put(LISTS[n], (/^(dq|nearList|one)$/.test(n) ? "" : end ? "Top " : "More ") + (end ? "\u25b4" : "\u25be"));
      box.classList.toggle("below", rest > 4 && !end);
    });
  }
  Object.keys(LISTS).forEach(function (n) {
    var box = id(n), held = null;
    id(LISTS[n]).addEventListener(TAP, function () { box.scrollTop = box.classList.contains("below") ? box.scrollTop + box.clientHeight * .9 : 0; further(); });
    box.addEventListener("scroll", further);
    box.addEventListener("pointerdown", function (e) {
      if (lean || e.isPrimary === false) return;
      held = { y: e.clientY, k: box.getBoundingClientRect().height / box.clientHeight || 1 };
      try { box.setPointerCapture(e.pointerId); } catch (_) { }
    });
    box.addEventListener("pointermove", function (e) {
      if (!held || e.isPrimary === false) return;
      var dy = e.clientY - held.y; held.y = e.clientY;
      if (Math.abs(dy) < 260) box.scrollTop -= dy / held.k;      // a longer jump is a stray reading from the touch layer
    });
    ["pointerup", "pointercancel"].forEach(function (k) { box.addEventListener(k, function () { held = null; }); });
  });
  function same(filed, head) {
    function bare(t) { return String(t || "").toLowerCase().replace(/^the /, "").replace(/[\s'\u2019:-]/g, ""); }
    var a = bare(filed), b = head[0] === "109" ? "sunkentemple" : bare(head[1]), c = bare(head[1]);
    return !!a && [b, c].some(function (d) { return d && (a.indexOf(d) >= 0 || d.indexOf(a) >= 0); });
  }
  function beaten(o) { return (o.down ? "Down" : "Not yet") + (o.times ? ", beaten " + (o.times === 1 ? "once" : o.times === 2 ? "twice" : o.times + " times") : ""); }
  id("floor").addEventListener(TAP, function (e) { e.stopPropagation(); floorPicked = this.next; draw(); });
  id("map").addEventListener(TAP, function (e) {
    if (e.target.closest("[data-more]")) { bossPage = dungeon.at + 1; return draw(); }
    var r = e.target.closest("[data-boss]"), pin = r && r.closest("#pins");
    if (!r) return;
    bossPicked = r.dataset.boss; bossPage = pin || r.closest("#bosses") ? null : dungeon.at; if (!pin) floorPicked = null;
    draw();
    if (pin && lean && !wide) id("loot-box").scrollIntoView({ block: "nearest", behavior: "smooth" });
  });

  // ---------------------------------------------------------------- The map, in a battleground
  // The game's own map with who holds what, where your team is, and the score. Ours is always a pale disc with a dark letter, theirs a dark
  // square with a pale one, and the words say it too. Nobody's kills are known until the match is over, for the game hides them: then the whole table shows.
  var VIEWS = { ab: [.48, .435, 1.2], dk: [.515, .527, 1.5] };      // what part of the map the fight is on: its middle, and how much larger
  var RATE = { ab: [0, 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30], dk: [0, 1, 1.5, 2, 25] };      // points a second for each number of bases held
  var FLAG_WORTH = [75, 75, 85, 100, 200], SIDE = { A: "Alliance", H: "Horde" };
  function battleRow() { return feed && feed.blocks && table(feed.blocks.V)[0] || []; }
  function inBattle() { return !!battleRow()[0]; }
  function countdown(s) { s = Math.max(0, Math.ceil(s)); return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2); }
  function shield(state, letter, size) {     // the mark of a place, of any size
    var L = function (fill, big) { return letter ? '<text x="24" y="' + (24 + big * .345).toFixed(1) + '" style="font-size:' + big + "px;fill:" + fill + '">' + esc(letter) + "</text>" : ""; };
    var s = state === "us" ? '<circle cx="24" cy="24" r="20" class="pale"/>' + L("#14181f", 27)
      : state === "them" ? '<rect x="5" y="5" width="38" height="38" class="dark"/>' + L("#fffaf0", 27)
      : state === "down" ? '<rect x="6" y="6" width="36" height="36" class="dark gone"/><path d="M13 13L35 35M35 13L13 35" class="cross"/>'
      : state === "taking" || state === "losing" ? '<path d="M24 1L47 24L24 47L1 24Z" class="dark"/><path d="M24 4L44 24L24 44Z" class="half"/><circle cx="24" cy="24" r="14.500" class="dark thin"/>' + L("#fffaf0", 21)
      : '<circle cx="24" cy="24" r="19" class="dark nobody"/>' + L("#fffaf0", 24);
    return '<svg class="shield" viewBox="0 0 48 48" width="' + size + '" height="' + size + '">' + s + "</svg>";
  }
  var BANNER = '<path d="M9 3V49" stroke="#0b0c0e" stroke-width="9"/><path d="M9 3V49" stroke="#fff6da" stroke-width="4"/><path d="M11 5H38L30 15L38 25H11Z" ';
  function banner(us) { return BANNER + (us ? 'fill="#fff6da" stroke="#0b0c0e" stroke-width="3"' : 'fill="#14181f" stroke="#fff6da" stroke-width="3"') + ' stroke-linejoin="round"/>'; }
  // How it ends if everything stays as it is: who gets there first, when, and what the other has by then.
  function course(kind, us, them, max, mine, theirs) {
    var rate = RATE[kind], a = rate[mine] || 0, h = rate[theirs] || 0, ta = a ? (max - us) / a : Infinity, th = h ? (max - them) / h : Infinity, left = Math.min(ta, th);
    if (!isFinite(left)) return null;
    return { win: ta < th, even: ta === th, left: left, other: Math.min(max, Math.floor((ta < th ? them + h * left : us + a * left) / (kind === "ab" ? 10 : 1)) * (kind === "ab" ? 10 : 1)) };
  }
  // What changed, in words. The add-on sends what, who and where, because the game's own announcements are hidden in a match.
  function happened(r, side) {
    var us = r[3] === side, we = us ? "We" : "They", flag = r[4] === "N";
    return { attack: we + " attacked " + r[4], took: we + " took " + r[4], kept: we + " kept " + r[4], won: we + " won", down: r[4] + " destroyed", score: we + " scored",
      flag: flag ? we + " have the flag" : us ? "We took their flag" : "They took our flag", free: flag ? we + " lost the flag" : us ? "We no longer have their flag" : "They no longer have our flag" }[r[2]] || "";
  }
  function ranked(list, at, me) { return list.filter(function (r) { return +r[at] > +me[at]; }).length + 1; }
  function nth(n) { return n + (n % 100 > 10 && n % 100 < 14 ? "th" : ["th", "st", "nd", "rd"][n % 10] || "th"); }
  function battle(b) {
    var V = table(b.V), head = V[0], kind = head[0], side = head[3] === "A" ? "A" : "H", other = side === "A" ? "H" : "A", U = table(b.U), now = feed.clock || Date.now() / 1000;
    var state = head[2], began = +head[4] || 0, alive = null, points = [], flags = [], foes = [], late = [], score = null, letters = {};
    V.slice(1).forEach(function (r) {
      if (r[0] === "point") points.push({ name: r[1], x: +r[2], y: +r[3], held: r[4], until: +r[5] || 0, what: r[6], home: r[7] });
      else if (r[0] === "flag") flags.push({ whose: r[1], state: r[2], by: r[3], holder: r[4], since: +r[5] || 0 });
      else if (r[0] === "foe") foes.push([r[1], +r[2]]);
      else if (r[0] === "late") late.push([+r[1], happened(r, side)]);
    });
    var live = +(U[0] || [])[0] === +head[11] ? U.slice(1) : [], mates = [], carried = [];
    live.forEach(function (r) {
      if (r[0] === "score") score = { us: +r[side === "A" ? 1 : 2], them: +r[side === "A" ? 2 : 1], max: +r[3] };
      else if (r[0] === "alive") alive = r[1] + " of " + r[2];
      else if (r[0] === "flag") carried.push([r[1], +r[2], +r[3]]);
      else if (r[0] === "team") for (var i = 0; i + 3 < r[1].length; i += 4) { var n = [0, 1, 2, 3].map(function (k) { return r[1].charCodeAt(i + k) - 35; }); mates.push([(n[0] * 90 + n[1]) / 8099, (n[2] * 90 + n[3]) / 8099]); }
    });
    // Where there are many, the towers are numbered and the graveyards lettered, from north to south; otherwise a place goes by its first letter.
    var many = points.length > 6, count = { tower: 0, grave: 0 };
    if (many) points.sort(function (p, q) { return p.y - q.y; });
    points.forEach(function (p) {
      p.state = p.held === side ? "us" : p.held === other ? "them" : p.held === side.toLowerCase() ? "taking" : p.held === other.toLowerCase() ? "losing" : p.held === "x" ? "down" : p.held === "0" ? "nobody" : "unknown";
      if (many && p.what in count) p.letter = p.what === "tower" ? String(++count.tower) : String.fromCharCode(65 + count.grave++);
      var all = p.name.toUpperCase().replace(/[^0-9A-Z\u00c0-\uffff]/g, "");
      for (var i = 0; i < all.length && !p.letter; i++) if (!letters[all[i]]) p.letter = all[i];
      p.letter = p.letter || "\u2022"; letters[p.letter] = true;
      p.left = p.until ? p.until - now : 0;
      p.hot = p.state === "taking" || p.state === "losing";
      p.short = many && p.name.replace(/ (Graveyard|Bunker)$/, "").replace(/^(Stormpike|Frostwolf) (?=Aid |Relief )/, "").replace(/^(Dun Baldar|Iceblood|West Frostwolf|East Frostwolf) Tower$/, "$1") || p.name;
    });
    id("map").classList.toggle("over", state === "over" && !!b.X);
    if (state === "over" && b.X) { part("Battlegrounds", ["endUs", "endThem", "foes"], function () { ending(b, head, side, score); }); return further(); }

    // ------------------------------------------------ the map
    var view = id("view"), w, h;
    if (lean) id("mapBox").style.height = Math.round((id("mapBox").clientWidth - 48) / 1.5) + 48 + "px";
    w = view.clientWidth; h = view.clientHeight;
    if (w > h * 1.5) w = Math.round(h * 1.5); else h = Math.round(w / 1.5);
    put("where", esc(head[1]) + "<small>" + (state === "wait" ? "" : began ? countdown(now - began) : "") + '</small><em class="tag beta">BETA</em>');
    id("plan").style.display = ""; id("bosses").style.display = "none"; id("floor").style.display = "";
    var fresh = feed.map === +head[11];
    if (fresh) realMap(b.A, true, (table(b.Z)[0] || [])[1]);
    var c = id("plan").firstChild, me = feed.hasPosition && fresh ? [feed.x, feed.y] : null, v = VIEWS[kind] || [.5, .5, 1], picture = fresh && land.ready && land.picture;
    function px(x) { return (x - v[0]) * w * v[2] + w / 2; }
    function py(y) { return (y - v[1]) * h * v[2] + h / 2; }
    if (me && (px(me[0]) < 10 || px(me[0]) > w - 10 || py(me[1]) < 10 || py(me[1]) > h - 10)) v = [.5, .5, 1];      // further out than that: the whole map
    var k = (+id("stage").style.zoom || 1) * (window.devicePixelRatio || 1), key = ["battle", feed.map, w, h, v.join(), k, land.ready].join();
    id("plan").style.width = w + "px"; id("plan").style.height = h + "px";
    if (c.key !== key) {
      c.key = key; c.width = Math.round(w * k); c.height = Math.round(h * k);
      var g = c.getContext("2d"); g.imageSmoothingQuality = "high";
      if (picture) g.drawImage(picture, px(0) * k, py(0) * k, w * v[2] * k, h * v[2] * k);
    }
    var plate = id("where"), wide = plate.offsetWidth + 46;      // the name keeps to whichever side hides nobody
    function hid(right) { return points.filter(function (p) { var x = px(p.x); return (right ? w - x : x) < wide && py(p.y) < (upright ? 126 : 96); }).length; }
    plate.classList.toggle("right", hid(false) > hid(true));
    put("pins", grounds(points, carried, flags, side, px, py, w, h, many, me));
    // Everybody keeps a dot of their own, which glides from one reading to the next.
    var box = id("mates");
    while (box.children.length > mates.length) box.removeChild(box.lastChild);
    while (box.children.length < mates.length) box.appendChild(document.createElement("i"));
    mates.forEach(function (m, i) { var e = box.children[i], jump = !e.at || Math.hypot(e.at[0] - m[0], e.at[1] - m[1]) > .1; e.at = m; e.style.transition = jump ? "none" : ""; e.style.transform = "translate(" + px(m[0]).toFixed(1) + "px," + py(m[1]).toFixed(1) + "px)"; e.style.visibility = px(m[0]) < 0 || px(m[0]) > w || py(m[1]) < 0 || py(m[1]) > h ? "hidden" : ""; });
    var you = id("me");
    you.style.display = me ? "" : "none";
    if (me) { you.style.transform = "translate(" + px(me[0]).toFixed(1) + "px," + py(me[1]).toFixed(1) + "px)"; put("me", '<svg viewBox="-40 -40 80 80" width="64" height="64">' + (feed.hasFacing ? '<g transform="rotate(' + (-feed.facing).toFixed(0) + ')">' + arrow() + "</g>" : '<circle r="16" fill="#fff" stroke="#101215" stroke-width="7"/>') + "</svg>"); }

    // ------------------------------------------------ the score and who holds what
    var WORDS = { us: "Ours", them: "Theirs", taking: "Being taken by us", losing: "Being taken by them", down: "Destroyed", nobody: "Nobody's", unknown: "\u2013" }, SHORT = { taking: "Taking it", losing: "Losing it" };
    function tile(p, size, small) { return '<div class="held' + (p.hot ? " hot" : "") + '">' + shield(p.state, p.letter, size) + '<div class="two"><b>' + esc(p.short) + "</b><small>" + (small && SHORT[p.state] || WORDS[p.state]) + "</small></div>" + (p.hot && p.until ? "<b>" + countdown(p.left) + "</b>" : "") + "</div>"; }
    function bar(name, who, n) {
      return '<div class="side"><div><b>' + name + "</b><small>" + SIDE[who] + "</small></div>" + (score.max <= 5 ? '<div class="caps">' + [0, 1, 2, 3, 4].slice(0, score.max).map(function (i) { return "<i" + (i < n ? ' class="on">\u2713' : ">") + "</i>"; }).join("") + "</div>" : '<canvas data-v="' + Math.min(1, n / score.max) + '" data-n="20"></canvas>') +
        (score.max <= 5 && n === score.max - 1 ? '<em class="tag">ONE MORE WINS</em>' : score.max > 5 ? "<strong>" + number(n) + "</strong>" : "") + "</div>";
    }
    var html = "", held = { us: 0, them: 0 };
    points.forEach(function (p) { if (held[p.state] !== undefined) held[p.state]++; });
    if (score && score.max) {
      html += bar("Us", side, score.us) + bar("Them", other, score.them);
      if (RATE[kind]) {
        var c1 = state === "live" && !points.some(function (p) { return p.state === "unknown"; }) && course(kind, score.us, score.them, score.max, held.us, held.them), need = 0, all = points.length, top = number(score.max);
        for (var i = 1; i <= all && !need; i++) { var t = course(kind, score.us, score.them, score.max, i, all - i); if (t && t.win) need = i; }
        html += '<div class="facts">' + [["On course", !c1 ? "\u2013" : c1.even ? "Level" : c1.win ? "Win " + top + " to " + number(c1.other) : "Lose " + number(c1.other) + " to " + top], ["Ends in", c1 ? countdown(c1.left) : "\u2013"], ["To win", need ? "Hold " + need + (need > 1 ? " bases" : " base") : "\u2013"]]
          .map(function (f) { return "<div><small>" + f[0] + "</small><b>" + f[1] + "</b></div>"; }).join("") + "</div>";
      }
    }
    if (kind === "wsg") html += '<div class="flags">' + [side, other].map(function (whose) {
      var f = flags.filter(function (o) { return o.whose === whose; })[0] || { state: "", by: "" }, mine = whose === side;
      return '<div class="held' + (mine && f.state === "away" ? " hot" : "") + '"><svg viewBox="-4 0 48 52" width="74" height="80">' + banner(mine) + '</svg><div class="two"><b>' + (mine ? "Our flag" : "Their flag") + "</b><small>" + (f.state === "away" ? (mine ? "Taken" : "Carried") + (f.by ? " by " + esc(f.by) : mine ? " by them" : " by us") : f.state === "free" ? "Not taken" : "\u2013") + "</small></div>" + (f.state === "away" && f.since ? "<b>" + countdown(now - f.since) + "</b>" : "") + "</div>"; }).join("") + "</div>";
    else if (points.some(function (p) { return p.what === "tower"; })) {
      var towers = points.filter(function (p) { return p.what === "tower"; }), graves = points.filter(function (p) { return p.what === "grave"; });
      html += [[other, "Their towers"], [side, "Our towers"]].map(function (s) {
        var t = towers.filter(function (p) { return p.home === s[0]; }).sort(function (p, q) { return p.y - q.y; });
        return t.length ? "<h3>" + s[1] + "<small>" + t.filter(function (p) { return p.state !== "down"; }).length + " of " + t.length + ' standing</small></h3><div class="holds small">' + t.map(function (p) { return tile(p, 40, true); }).join("") + "</div>" : ""; }).join("");
      if (graves.length) html += "<h3>Graveyards<small>" + graves.filter(function (p) { return p.state === "us"; }).length + " ours, " + graves.filter(function (p) { return p.state === "them"; }).length + ' theirs</small></h3><div class="holds small four">' + graves.sort(function (p, q) { return p.y - q.y; }).map(function (p) { return tile(p, 40, true); }).join("") + "</div>";
    } else if (points.length) {
      html += '<div class="holds">' + points.slice().sort(function (p, q) { return q.hot - p.hot; }).map(function (p) { return tile(p, 56); }).join("");
      flags.filter(function (f) { return f.whose === "N"; }).forEach(function (f) {
        var us = f.holder === side, worth = f.state === "away" && FLAG_WORTH[held[us ? "us" : "them"]];
        html += '<div class="held"><svg viewBox="-4 0 48 52" width="56" height="58">' + banner(f.state !== "away" || us) + '</svg><div class="two"><b>Flag</b><small>' + (f.state === "away" ? (us ? "Ours" : "Theirs") + (f.by ? ", " + esc(f.by) : "") : "Nobody has it") + "</small></div>" + (worth ? "<b>+" + worth + "</b>" : "") + "</div>"; });
      html += "</div>";
    }
    put("score", html || none("The match is being read", "V"));
    bars(id("score"));

    // ------------------------------------------------ you, them, and what happened last
    // The dead come back in waves, 31.5 seconds apart. Counted on from the last one known, that holds for a few minutes.
    var due = head[5] ? +head[5] - now : null, sure = head[6] === "1" && due > -1, dead = !!feed.dead;
    if (due !== null && !sure) due = due < -180 || state !== "live" ? null : due < 0 ? 31.5 - -due % 31.5 : due;
    html = state === "wait" && began > now ? '<div class="big"><b>' + countdown(began - now) + "</b><span>to the start</span></div>" : dead && sure ? '<div class="big"><b>' + countdown(due) + "</b><span>to your respawn</span></div>" : "";
    html += '<div class="facts four">' + [["Next respawn", due === null ? "\u2013" : (sure ? "" : "~") + countdown(due)], ["Team alive", alive || "\u2013"], ["Honour kills", head[7] === "" ? "\u2013" : head[7]], ["Your deaths", head[8] === "" ? "\u2013" : head[8]]].slice(html ? 1 : 0).map(function (f) { return "<div><b>" + f[1] + "</b><small>" + f[0] + "</small></div>"; }).join("") + "</div>";
    foes.sort(function (p, q) { return q[1] - p[1] || (p[0] < q[0] ? -1 : 1); });
    html += "<h3>Against you<small>" + (foes.reduce(function (n, f) { return n + f[1]; }, 0) || "") + '</small></h3><div class="foes">' + (foes.map(function (f) { return "<div><b>" + f[1] + "</b>" + esc(title(f[0])) + "</div>"; }).join("") || none("Nobody seen yet")) + "</div>";
    html += '<h3>Latest</h3><div class="late">' + (late.sort(function (p, q) { return q[0] - p[0]; }).slice(0, lean ? 8 : upright ? 9 : tall ? 5 : 4).map(function (l) { return "<div><time>" + (began && l[0] >= began ? countdown(l[0] - began) : "") + '</time><span class="cutoff">' + esc(l[1]) + "</span></div>"; }).join("") || none("Nothing yet")) + "</div>";
    put("foes", html);
  }
  // The places on the map. A name goes to whichever side of its mark is free, and is left off if none is.
  function grounds(points, carried, flags, side, px, py, w, h, many, me) {
    var size = (many ? 32 : 46) * (tall ? 1.4 : 1), letters = Math.round((many ? 21 : 25) * (tall ? 1.3 : 1)), over = "", s = "", plate = id("where"), turned = plate.classList.contains("right"), taken = [[turned ? w - plate.offsetWidth - 24 : 0, 0, turned ? w : plate.offsetWidth + 24, upright ? plate.offsetHeight + 8 : 66]];
    pen.font = "800 " + letters + "px Alegreya, 'Segoe UI', sans-serif";
    points.forEach(function (p) { p.px = px(p.x); p.py = py(p.y); var r = size / 2 + (p.hot ? 7 : 1); taken.push([p.px - r, p.py - r, p.px + r, p.py + r]); });
    if (me) taken.push([px(me[0]) - 20, py(me[1]) - 20, px(me[0]) + 20, py(me[1]) + 20]);
    var poles = carried.map(function (f) { var p = [px(f[1]), py(f[2])]; taken.push([p[0] - 8, p[1] - 46, p[0] + 34, p[1] + 4]); return p; });
    function label(x, y, off, text, soft) {
      var wide = pen.measureText(text).width, tries = [[off, 0], [-off - wide, 0], [-wide / 2, off + 9], [-wide / 2, -off - 9]];
      tries.some(function (t) {
        var l = x + t[0], m = y + t[1], box = [l - 3, m - 13, l + wide + 3, m + 13];
        if (box[0] < 4 || box[2] > w - 4 || box[1] < 4 || box[3] > h - 4 || taken.some(function (o) { return box[0] < o[2] && box[2] > o[0] && box[1] < o[3] && box[3] > o[1]; })) return false;
        taken.push(box); over += '<text class="name" x="' + l.toFixed(1) + '" y="' + (m + 8).toFixed(1) + '"' + ' style="font-size:' + letters + 'px">' + esc(text) + "</text>"; return true;
      });
    }
    points.slice().sort(function (p, q) { return p.hot - q.hot; }).forEach(function (p) {
      s += '<g transform="translate(' + p.px.toFixed(1) + " " + p.py.toFixed(1) + ')">' + (p.hot ? '<circle r="' + (size / 2 + 6) + '" class="alarm"/>' : "") + '<g transform="translate(' + -size / 2 + " " + -size / 2 + ')">' + shield(p.state, p.letter, size) + "</g></g>";
    });
    points.slice().sort(function (p, q) { return q.hot - p.hot; }).forEach(function (p) { var left = p.hot && p.until ? countdown(p.left) : ""; if (!many || left) label(p.px, p.py, size / 2 + (p.hot ? 12 : 6), many ? left : p.name + (left ? "  " + left : "")); });
    carried.forEach(function (f, i) {
      var p = poles[i], of = flags.filter(function (o) { return o.whose === f[0]; })[0], mine = f[0] === "N" ? of && of.holder === side : f[0] === side;
      s += '<g transform="translate(' + (p[0] - 9).toFixed(1) + " " + (p[1] - 46).toFixed(1) + ')">' + banner(mine) + "</g>";
      if (of && of.by) label(p[0], p[1] - 24, 36, of.by);
    });
    return '<svg width="' + w + '" height="' + h + '">' + s + over + "</svg>";
  }
  // Everybody, once the match is over: both teams, yours on the left, and how you did beside them.
  function ending(b, head, side, score) {
    var X = table(b.X), other = side === "A" ? "H" : "A", info = X[0] || [], goals = { wsg: "Flags", ab: "Bases" }[head[0]] || "Goals", all = X.slice(1), me = all.filter(function (r) { return r[9] === "1"; })[0];
    function team(box, name, who, n) {
      var list = all.filter(function (r) { return r[2] === who; }).sort(function (p, q) { return q[3] - p[3] || q[6] - p[6]; });
      put(box + "Name", name + "<small>" + SIDE[who] + (n === null ? "" : ", " + number(n)) + "</small>");
      put(box, list.map(function (r) { return '<div class="line' + (r === me ? " me" : "") + '"><span class="cutoff">' + (r === me ? "\u25b6 " : "") + esc(r[0]) + "</span><small>" + esc(title(r[1])) + "</small>" + r.slice(3, 9).map(function (v) { return "<b>" + (v === "" ? "\u2013" : number(+v)) + "</b>"; }).join("") + "</div>"; }).join("") || none("The game gave no table", "X"));
      put(box + "Top", ["Player", "", "Kills", "Deaths", "Hon. kills", "Damage", "Healing", goals].map(function (t) { return "<span>" + t + "</span>"; }).join(""));
    }
    team("endUs", "Us", side, score && score.us); team("endThem", "Them", other, score && score.them);
    var won = head[12], word = won === side ? "Victory" : won === other ? "Defeat" : won === "draw" ? "Draw" : "Over", mine = all.filter(function (r) { return r[2] === side; }), rows = [["Match time", head[13] ? countdown(+head[13]) : "\u2013"]];
    function rank(at, text) { rows.push([text, number(+me[at]) + ", " + nth(ranked(mine, at, me)) + " of " + mine.length]); }
    if (me) { if (me[3] !== "") rank(3, "Your kills"); if (me[4] !== "") rows.push(["Your deaths", me[4]]); if (+me[7] > +me[6]) rank(7, "Your healing"); else if (me[6] !== "") rank(6, "Your damage"); }
    if (info[0]) rows.push(["Honour earned", number(+info[0])]);
    put("foes", '<div class="big"><b class="word">' + word + "</b><span>" + esc(head[1]) + '</span><em class="tag beta">BETA</em></div>' + (score ? '<div class="final"><b>' + number(score.us) + "</b> to <b>" + number(score.them) + "</b></div>" : "") + '<div class="rows">' + rows.map(function (r) { return row(null, r[0], r[1]); }).join("") + "</div>");
  }

  // ---------------------------------------------------------------- Bags
  // Each kind of thing once, under the game's own categories. Those are numbers, so this works in every language.
  // Ammunition is with the equipment, which is where the game wears it. Junk has its own list on the right.
  var picked = null, GROUPS = ["Consumables", "Quest", "Equipment", "Crafting", "Miscellaneous"], GROUP = { 0: 0, 8: 0, 12: 1, 2: 2, 4: 2, 6: 2, 11: 2, 3: 3, 5: 3, 7: 3, 9: 3 };
  // Every way to set the groups out in their order, side by side where there is room, each up to six rows deep and never narrower than its name. The lowest wins.
  function setOut(counts, across, least) {
    var best = null;
    (function next(g, x, deep, shelves, at) {
      if (g === counts.length) {
        var all = shelves.concat(deep), cost = all.reduce(function (a, r) { return a + r; }, 0) + all.length * .45;
        if (!best || cost < best.cost - .001) best = { cost: cost, shelves: all, at: at };
        return;
      }
      for (var r = 1, last = 0; r <= 6; r++) {
        var c = Math.ceil(counts[g] / r), from = x ? x + .5 : 0, wide = Math.max(c, least[g]);
        if (c > across || c === last) continue;
        last = c;
        if (from + wide <= across) next(g + 1, from + wide, Math.max(deep, r), shelves, at.concat([[from, shelves.length, c]]));
        if (x) next(g + 1, wide, r, shelves.concat(deep), at.concat([[0, shelves.length + 1, c]]));
      }
    })(0, 0, 0, [], []);
    return best;
  }
  // What came in lately. The game sends what you carry, never what you just picked up, so each list is held against the one before.
  // Not new: what is there at the start, anything while the bank is open, and a list that fills up again after coming in half empty.
  var FRESH = 15 * 60000, came = null, cameSaved = 0, bankUntil = 0;
  function pickups(b) {
    var rows = table(b.B).slice(1).filter(function (r) { return r[0]; }), who = (table(b.I)[0] || []).slice(0, 2).join(), now = Date.now(), have = {}, changed = false;
    if (!feed.live || !who || !rows.length) return;
    rows.forEach(function (r) { have[r[0]] = +r[1] || 1; });
    if (!came) came = store("glasswright:pickups");
    if (!came || came.who !== who || now - came.at > FRESH) { came = { who: who, at: now, since: now, had: {}, low: {}, got: [] }; changed = true; }
    if (feed.bank) bankUntil = now + 12000;
    var quiet = now < bankUntil || now - came.since < 30000, loading = rows.length < Object.keys(came.had).length * .6;
    rows.forEach(function (r) {
      var more = have[r[0]] - (came.had[r[0]] || 0);
      if (more <= 0) return;
      if (!quiet && r[2] !== "0") {
        var old = came.got.filter(function (g) { return g[0] === r[0]; })[0];
        came.got = [[r[0], (old ? old[1] : 0) + more, now]].concat(came.got.filter(function (g) { return g !== old; })).slice(0, 40);
      }
      came.had[r[0]] = have[r[0]]; changed = true;
    });
    // fewer than before is believed once it has lasted: ten seconds, or a minute when much of the list is missing
    Object.keys(came.had).forEach(function (k) {
      var left = have[k] || 0;
      if (left >= came.had[k]) { delete came.low[k]; return; }
      if (!came.low[k]) came.low[k] = now;
      if (now - came.low[k] < (loading ? 60000 : 10000)) return;
      delete came.low[k]; changed = true;
      if (left) came.had[k] = left; else delete came.had[k];
      came.got.forEach(function (g) { if (g[0] === k) g[1] = Math.min(g[1], left); });
    });
    came.got = came.got.filter(function (g) { return g[1] > 0 && now - g[2] < FRESH; });
    came.at = now;
    if (changed || now - cameSaved > 10000) { cameSaved = now; store("glasswright:pickups", came); }
  }
  function bags(b) {
    var B = table(b.B), h = B[0] || [], items = B.slice(1).filter(function (r) { return r[0]; }), filled = 0;
    glow("bags", feed.slots ? Math.min(1, feed.free / feed.slots * 2.5) : 1);      // the chest dims as the bags fill
    var one = picked && items.filter(function (r) { return r[0] === picked; })[0];
    put("picked", one ? esc(one[0]) + (+one[3] ? ", " + money(+one[3]) + (+one[1] > 1 ? " for " + (+one[1]).toLocaleString("en-GB") : "") : "") : "");
    // The free and total figures are for the ordinary bags. The add-on lists a reagent bag's things too, so whatever is over is in there.
    items.forEach(function (r) { filled += (r[6] || r[1]).split(",").length; });
    var over = filled - (feed.slots - feed.free);
    put("free", (feed.free < 6 ? LOW(true) : "") + "<b>" + feed.free + "</b> free of " + feed.slots + (over > 0 ? "<small>" + over + (over > 1 ? " items" : " item") + " in your reagent bag</small>" : ""));
    var groups = GROUPS.map(function (name, n) {
      return { name: name, items: items.filter(function (r) { var g = GROUP[r[5]]; return r[2] !== "0" && (g === undefined ? 4 : g) === n; }).sort(function (p, q) { return (q[5] === "6") - (p[5] === "6") || p[5] - q[5] || (p[0] < q[0] ? -1 : 1); }) };
    }).filter(function (g) { return g.items.length; });
    // the largest squares that let everything fit
    var wide = id("grid").clientWidth, high = id("grid").clientHeight, title = tall ? 44 : 34, size = 96, set = null, top = 0, tops = [];
    if (lean) { var across = Math.max(1, Math.round(wide / 95)); size = Math.floor((wide + 7) / across) - 7; }
    else for (; size >= 34; size -= 2) {
      set = setOut(groups.map(function (g) { return g.items.length; }), (wide + 7) / (size + 7), groups.map(function (g) { return (g.name.length * 13 + 8) * (tall ? 1.28 : 1) / (size + 7); }));
      if (set && set.shelves.reduce(function (a, r) { return a + title + r * (size + 7) + 6; }, -13) <= high) break;
    }
    if (set) set.shelves.forEach(function (r) { tops.push(top); top += title + r * (size + 7) + 6; });
    put("grid", groups.map(function (g, n) {
      var at = set && set.at[n];
      return '<div class="kind"' + (at ? ' style="left:' + Math.round(at[0] * (size + 7)) + "px;top:" + tops[at[1]] + 'px"' : "") + "><h3>" + g.name + '</h3><div style="grid-template-columns:repeat(' + (at ? at[2] : across) + "," + size + "px);grid-auto-rows:" + size + 'px">' + g.items.map(function (r) {
        return '<i class="pic' + (r[0] === picked ? " on" : "") + '" data-item="' + esc(r[0]) + '">' + pic(r[4]).replace(/^<i class="pic">|<\/i>$/g, "") + (+r[1] > 1 ? "<b>" + (+r[1]).toLocaleString("en-GB") + "</b>" : "") + "</i>";
      }).join("") + "</div></div>";
    }).join("") || none("Empty", "B"));
    var junk = items.filter(function (r) { return r[2] === "0"; }), bill = h[8] ? 1 : 0, got = (came ? came.got : []).map(function (g) { var r = items.filter(function (i) { return i[0] === g[0]; })[0]; return r && [r, Math.min(g[1], +r[1]), g[2]]; }).filter(Boolean);
    // Seven lines between the two lists on the Edge. Junk and the repair bill keep at least three of them; what New leaves goes to junk.
    var room = lean ? 40 : upright ? 10 : 7, want = junk.length + bill || 1, below = lean || tall ? room : Math.min(want, Math.max(upright ? 5 : 3, room - Math.max(1, got.length))), above = lean || tall ? room : room - below;
    function some(list, n, line) { var cut = list.length > n ? Math.max(0, n - 1) : n; return list.slice(0, cut).map(line).join("") + (list.length > cut ? row(null, "and " + (list.length - cut) + " more", "") : ""); }
    put("fresh", some(got, above, function (g) { var m = Math.floor((Date.now() - g[2]) / 60000); return row(g[0][4], g[0][0], "+" + g[1], m ? m + " min" : "Now"); }) || none("Nothing in the last 15 minutes", "B"));
    // Only junk is ever called fit to sell: the rest may be a tool, a quest's, or wanted for a trade.
    put("junk", "Junk" + (junk.length ? "<small>" + (+h[3] ? "sells for " + money(+h[3]) : "worth nothing") + "</small>" : ""));
    put("worth", some(junk, below - bill, function (r) { return row(r[4], r[0], +r[3] ? money(+r[3]) : "", "", +r[1]); }) + (bill ? row("art:mark-repair", "Repair bill", money(+h[8])) : "") || none("None", "B"));
    id("fresh").style.flexGrow = lean || tall ? "" : Math.max(1, above); id("worth").style.flexGrow = lean || tall ? "" : Math.max(1, below);
  }
  id("grid").addEventListener(TAP, function (e) { var i = e.target.closest("[data-item]"); picked = i && i.dataset.item !== picked ? i.dataset.item : null; draw(); });

  // ---------------------------------------------------------------- Crafting
  function crafting(b) {
    var P = table(b.P), skills = P.filter(function (r) { return r[0] === "skill"; }), make = P.filter(function (r) { return r[0] === "make"; });
    put("skills", skills.slice(0, 5).map(function (r) {
      return '<div class="skill">' + pic(r[4]) + "<b>" + esc(r[1]) + '</b><canvas data-v="' + (+r[3] ? r[2] / r[3] : 0) + '" data-n="12"></canvas><b>' + r[2] + " / " + r[3] + "</b></div>"; }).join("") || none("No professions yet", "P"));
    bars(id("skills"));
    var unread = skills.filter(function (r) { return r[5] !== "1" && r[1]; }).map(function (r) { return r[1]; });
    glow("crafting", make.length ? 1 : 0);          // the fire burns when there is something to make
    id("make").style.setProperty("--rows", Math.max(5, Math.ceil(Math.min(tall ? 14 : 10, make.length) / 2)));
    var near = P.filter(function (r) { return r[0] === "near"; }), room = lean ? 60 : tall ? 14 : 10, rows = Math.ceil(make.length / 2), lines = lean ? 8 : tall ? 7 : 5;
    if (upright) { room = 12; lines = 12; rows = make.length; near = near.slice(0, Math.max(0, lines - rows - 1)); }      // one column here
    else near = near.slice(0, Math.max(0, Math.min(rows >= lines ? 0 : (lines - rows - (rows ? 1 : 0)) * 2, room)));
    put("make", make.slice(0, make.length > room ? room - 1 : room).map(function (r) { return '<div class="r" style="max-height:none">' + pic(r[3]) + '<div class="two"><b' + (r[1].length > 22 ? ' class="long"' : "") + ">" + esc(r[1]) + "</b>" + (r[4] === "1" ? "<small>\u25b2 skill-up</small>" : "") + "</div><b>\u00d7" + r[2] + "</b></div>"; }).join("") +
      (make.length > room ? '<div class="r" style="max-height:none"><span>and ' + (make.length < 24 ? make.length - room + 1 + " more" : "more") + "</span></div>" : "") +
      (near.length ? "<h3>Short of one thing</h3>" + near.map(function (r) { return '<div class="r" style="max-height:none">' + pic(r[3]) + '<div class="two"><b' + (r[1].length > 22 ? ' class="long"' : "") + ">" + esc(r[1]) + "</b><small>needs " + esc(r[2]) + (r[4] === "1" ? " \u25b2" : "") + "</small></div></div>"; }).join("") : "") ||
      none(unread.length && unread.length === skills.length ? "Open each profession once" : "Nothing from what you carry", "P"));
  }

  // ---------------------------------------------------------------- Session
  var STANDING = ["", "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honoured", "Revered", "Exalted"];
  var DIARY = { zone: ["guide", "Entered "], level: ["trainer", "Reached level "], quest: ["done", "Handed in "], enter: ["fight", "Entered "], leave: ["fight", "Left "], death: ["fight", "Died in "] };
  // The sand in the hourglass runs down as you near the next level. Sizes are those of tests/cut_scene.py.
  var UPPER = [[290, 250, 710], [380, 240, 722], [440, 246, 712], [490, 258, 697], [550, 300, 655], [620, 355, 605], [700, 420, 540], [760, 455, 510], [806, 468, 494]];
  var LOWER = [[860, 466, 498], [890, 432, 532], [950, 370, 595], [1020, 305, 655], [1100, 262, 700], [1190, 240, 726], [1250, 250, 716], [1300, 290, 680], [1335, 360, 610]];
  function inside(rows, y) {                 // the left and right of the glass at a height
    for (var i = 1; i < rows.length - 1 && rows[i][0] < y; i++);
    var p = rows[i - 1], q = rows[i], k = (y - p[0]) / (q[0] - p[0]);
    return [p[1] + (q[1] - p[1]) * k, p[2] + (q[2] - p[2]) * k];
  }
  function level(rows, share) {              // how high the sand stands when it fills this share of a bulb
    var all = 0, y, w, need, last = rows[rows.length - 1][0];
    for (y = rows[0][0]; y < last; y += 5) { w = inside(rows, y); all += w[1] - w[0]; }
    need = all * share;
    for (y = last - 5; y > rows[0][0] && need > 0; y -= 5) { w = inside(rows, y); need -= w[1] - w[0]; }
    return y;
  }
  var still = true;                          // no sand falls unless the timer runs
  function pour(done) {
    done = Math.round(done * 100) / 100;
    var a = level(UPPER, .8 * (1 - done)), b = level(LOWER, .8 * done), u = inside(UPPER, a), l = inside(LOWER, b), s = "";
    function image(name, x, y, w, h, more) { return '<image href="art/' + name + '.webp" x="' + x.toFixed(1) + '" y="' + y.toFixed(1) + '" width="' + w.toFixed(1) + '" height="' + h.toFixed(1) + '" preserveAspectRatio="none"' + (more || "") + "/>"; }
    function body(y, end, name) { return '<clipPath id="' + name + '"><rect y="' + y + '" width="960" height="' + (end - y) + '"/></clipPath>' + image("sand", 0, 0, 960, 1560, ' clip-path="url(#' + name + ')"'); }
    // The surface and the hill are painted at one width and drawn at the width of the glass where they lie.
    function lid(name, x, y, left, tip, across, w, h) { var k = (x[1] - x[0]) / across; return image(name, x[0] - left * k, y - tip * k, w * k, h * k); }
    if (done < 1 && !still) {
      var foot = done > .02 ? b - 118 * (l[1] - l[0]) / 487 : 1330;
      s += '<clipPath id="run"><rect y="780" width="960" height="' + (foot - 780) + '"/></clipPath>' + image("sand-run", 462, 795, 40, 540, ' clip-path="url(#run)"');
    }
    if (done < 1) {
      s += body(a, 833, "sandA") + lid("sand-top", u, a, 8, 48, 439, 456, 96);
    }
    if (done > .02) s += body(b, 1345, "sandB") + lid("sand-hill", l, b, 8, 134, 487, 504, 207);
    put("hourglass", s);
  }
  // The session timer. It goes by the clock and is kept on this screen, so a reload, a locked phone or a sleeping PC changes nothing.
  var timer = store("glasswright:timer") || { len: 0, end: 0, left: null };
  function lengths() { return [+setting("timer1", 25), +setting("timer2", 45), +setting("timer3", 90)]; }
  function ticking() {                        // how it stands: set, run, held or done, and the seconds left
    var now = Date.now() / 1000, len = timer.len || lengths()[1];
    if (timer.end) { var l = timer.end - now; return l > 0 ? { is: "run", left: l, len: len } : { is: "done", left: 0, len: len }; }
    return timer.left !== null ? { is: "held", left: timer.left, len: len } : { is: "set", left: len * 60, len: len };
  }
  function clockOf(s) { s = Math.ceil(s); var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60; return (h ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + s % 60).slice(-2); }
  // The controls are panes of leaded glass, and the painted hourglass is one too: a tap on it starts and stops the sand.
  function timerBox(t) {
    var at = new Date((timer.end || 0) * 1000), hour = ("0" + at.getHours()).slice(-2) + ":" + ("0" + at.getMinutes()).slice(-2), L = lengths(), box = id("timer-box");
    function b(what, text, c) { return '<button data-timer="' + what + '" class="gl ' + (c || "") + '"><canvas></canvas><span>' + text + "</span></button>"; }
    put("timer-box", "<h2>Session timer</h2><p>" + { set: "Tap the hourglass <br class=w>to start", run: "Ends at " + hour + "<br>Tap the hourglass <br class=w>to pause", held: "Paused<br>Tap the hourglass <br class=w>to carry on", done: "" }[t.is] + "</p>" +
      (t.is === "set" ? L.map(function (n) { return b(n, n + " min" + (n === t.len ? " \u2713" : ""), n === t.len ? "slip on" : "slip"); }).join("") :
      b("reset", '<svg viewBox="0 0 24 24"><path d="M12 4A8 8 0 1 0 20 12H16.9A4.9 4.9 0 1 1 12 7.1V11L19 5.6L12 0Z"/></svg>Reset', "slip")));
    var said = t.is === "done" ? "Time’s up" : clockOf(t.left); put2(said);
    box.className = t.is; id("turn").className = (lean ? "p " : "") + t.is; stained(box);
    var sand = id("hourglass"), turn = id("turn"); if (lean) { if (sand.parentNode !== turn) { turn.appendChild(sand); turn.appendChild(id("plate")); } } else if (sand.parentNode === turn) { turn.parentNode.insertBefore(sand, turn); turn.parentNode.insertBefore(id("plate"), turn); }
    id("session").classList.toggle("up", up); if (up) {
      var back = PAGES.filter(function (p) { return p[0] === (before || "session"); })[0][1].toLowerCase();
      put("up", "<h1>Time’s up</h1><p>" + t.len + ' minutes</p><div>' + b("away", before && before !== "session" ? "Back to " + (before === "character" ? "your character" : before === "map" ? "the map" : "your " + back) : "Done", "act on") + b("more", "Another " + t.len, "act") + "</div>"); stained(id("up")); }
  }
  // The time stands on the base of the painted hourglass, engraved in its metal plate: one straight line of figures of equal width, so nothing moves but the figure that changes.
  // Words are cut smaller than figures, to stay inside the plate.
  function put2(said) { var size = /[a-z]/.test(said) ? 116 : 152, up = (152 - size) * .32; put("figures", [["cut-lip", 1625], ["cut-ink", 1620]].map(function (k) { return '<text class="' + k[0] + '" x="489" y="' + (k[1] - up).toFixed(0) + '" style="font-size:' + size + 'px">' + said + "</text>"; }).join("")); }
  function stained(box) { [].forEach.call(box.querySelectorAll(".gl"), function (e, n) { var c = e.firstChild, w = e.offsetWidth, h = e.offsetHeight, lit = e.classList.contains("on"); if (w) painted(c, [cls, w, h, lit].join(), function () { Glass[e.classList.contains("slip") ? "slip" : "lancet"](c, w, h, cls, lit, n + 5); }); }); }
  // When the sand runs out the Session page comes up over whatever is open and stays until it is tapped away. A fight is never covered: there
  // the header says so, and the page comes up when the fight is over.
  var up = false, before = null, upSince = 0, answered = timer.end && timer.end < Date.now() / 1000 - 3600 ? timer.end : 0;
  function timeUp() {
    var now = ticking().is === "done" && answered !== timer.end && !feed.combat;
    if (now && !up) { up = true; before = page; upSince = Date.now(); statusOpen = settingsOpen = false; }
    if (up) page = "session";
  }
  function away1(to) { answered = timer.end; timer = { len: timer.len, end: 0, left: null }; store("glasswright:timer", timer); up = false; page = chosen = to || before || "session"; }
  id("stage").addEventListener("pointerdown", function (e) {
    if (!up) return;
    e.stopPropagation(); e.preventDefault();
    if (Date.now() - upSince < 800) return;      // a tap already on its way is not an answer
    var b = e.target.closest("[data-timer]"), tab = e.target.closest("[data-page]"), len = timer.len;
    if (b && b.dataset.timer === "more") { away1(); timer = { len: len, end: Date.now() / 1000 + len * 60, left: null }; store("glasswright:timer", timer); } else away1(tab && tab.dataset.page);
    draw();
  }, true);
  id("session").addEventListener(TAP, function (e) {
    var b = e.target.closest("[data-timer]"), t = ticking(), now = Date.now() / 1000, w;
    if (!b) return;
    w = b.dataset.timer; if (w === "glass") w = t.is === "run" ? "stop" : t.is === "done" ? "reset" : "start";
    if (+w) timer = { len: +w, end: 0, left: null };
    else if (w === "start") timer = { len: t.len, end: now + t.left, left: null };
    else if (w === "stop") timer = { len: t.len, end: 0, left: t.left };
    else timer = { len: t.len, end: 0, left: null };
    store("glasswright:timer", timer); draw();
  });
  function session(b) {
    var t = ticking(); timerBox(t);
    still = t.is !== "run"; pour(1 - t.left / (t.len * 60));
    id("status").textContent = "Connection " + (trouble().length ? "\u26a0" : "\u2713");
    part("Session", ["totals"], function () {
      var N = (table(b.N)[0] || []).map(Number), need = +(table(b.I)[0] || [])[4] || 0, played = N[0] || 0, rate = played >= 300 ? N[1] / played : 0;     // a rate from under five minutes is noise
      var left = need * (1 - feed.xp / 100), list = [["Played", b.N ? span(played) : "\u2013"], ["Gold made", b.N ? money(N[2]) : "\u2013"]];
      if (need) list.push(["XP an hour", rate ? number(rate * 3600) : "\u2013"], ["Next level in", rate ? span(left / rate) : "\u2013"]);
      list.push(["Quests done", b.N ? N[3] : "\u2013"], ["Deaths", b.N ? N[4] : "\u2013"], ["Frame rate", feed.live ? feed.fps : "\u2013"], ["Delay", feed.live ? feed.delay + " ms" : "\u2013"]);
      put("totals", list.map(function (t) { return '<div class="tot"><b>' + esc(t[1]) + "</b><small>" + t[0] + "</small></div>"; }).join("")); });
    part("Diary", ["diary"], function () { put("diary", table(b.L).filter(function (l) { return DIARY[l[1]]; }).slice(lean ? -40 : tall ? -16 : -10).reverse().map(function (l) {
      var d = new Date(l[0] * 1000), k = DIARY[l[1]];
      return '<div class="r"><time>' + ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2) + "</time>" + icon(k[0]) + "<span>" + k[1] + esc(l[2]) + "</span>" + (l[3] ? "<small>" + l[3] + " min</small>" : "") + "</div>"; }).join("") || none("Nothing yet", "L")); });
    part("Reputation", ["reps"], function () {
      var R = table(b.R).filter(function (r) { return r[0]; }), size = lean ? 200 : tall ? 14 : 16, count = Math.max(1, Math.ceil(R.length / size));
      repPage %= count;
      id("moreRep").style.display = count > 1 ? "block" : ""; id("moreRep").textContent = repPage + 1 + " of " + count + " \u25b8";
      id("reps").style.setProperty("--columns", !tall && !lean && R.length > 8 ? 2 : 1);
      id("reps").style.setProperty("--figures", Math.max.apply(null, [0].concat(R.map(function (r) { return +r[1] === 8 || !+r[3] ? 0 : (number(+r[2]) + " / " + number(+r[3])).length; }))));      // every bar the same length, so that they compare
      if (upright) id("reps").style.setProperty("--deep", R.length > 8 ? Math.max(5, Math.ceil(Math.min(size, R.length - repPage * size) / 2)) : 8);      // two columns of the same length
      put("reps", R.slice(repPage * size, repPage * size + size).map(function (r) {
        return '<div class="rep"><span class="cutoff">' + esc(r[0]) + "</span><b>" + (STANDING[+r[1]] || "") + '</b><div class="bar"><canvas data-v="' + (+r[1] === 8 || !+r[3] ? 1 : r[2] / r[3]) + '" data-n="12"></canvas><small>' + (+r[1] === 8 || !+r[3] ? "" : number(+r[2]) + " / " + number(+r[3])) + "</small></div></div>"; }).join("") || none("Nobody knows you yet", "R"));
      bars(id("reps")); });
  }
  id("status").addEventListener(TAP, function (e) { e.stopPropagation(); statusOpen = true; draw(); });
  id("moreRep").addEventListener(TAP, function () { repPage++; draw(); });
  // The helper opens the download page on this PC. The note in the header has then done its work; Connection keeps saying it.
  id("stage").addEventListener("pointerdown", function (e) {
    if (e.target.closest("[data-edge]")) return void fetch(FEED + "/edge", { method: "POST", headers: { "X-Glasswright": "1" } }).catch(function () { });
    if (!e.target.closest("[data-update]") || !feed) return;
    e.stopPropagation(); store("glasswright:told", feed.newer); draw();
    if (feed.waiting && !e.target.closest("button")) return;           // the note in the header is only put away
    fetch(FEED + "/update", { method: "POST", headers: { "X-Glasswright": "1" } }).catch(function () { });
  }, true);

  // ---------------------------------------------------------------- how each piece is doing
  // The same page waits for the first reading and, later, opens from the header when something needs a look.
  var statusOpen = false;
  var PARTS = { I: "Character", T: "Supplies", G: "Gear", B: "Bags", Q: "Quests", O: "Quest text", P: "Professions", R: "Reputation", Z: "Zone", M: "Places", S: "Townsfolk", A: "Map picture", W: "World map", N: "Session", L: "Diary", E: "Dungeons", V: "Battlegrounds", U: "Team positions", X: "Final table", F: "Flight", Y: "Game clock", recipes: "Recipes", place: "Position", you: "Your numbers", way: "Way to the step", form: "Form", speed: "Frame rate", frame: "Live numbers" };
  function higher(a, b) {                               // is version a the higher one?
    a = String(a).split("."); b = String(b).split(".");
    for (var i = 0; i < 3; i++) if (+a[i] !== +b[i]) return +a[i] > +b[i];
    return false;
  }
  // One row for each piece: its name, "ok", "note" or "bad", and a few words.
  function standing() {
    var b = feed && feed.blocks || {}, H = {}, broken = Object.keys(slips), list = [], seen = !!feed && !!feed.protocol, same = seen && feed.protocol === PROTOCOL;
    table(b.H).forEach(function (h) { if (h[0] !== "fault") H[h[0]] = h; });
    Object.keys(faults).forEach(function (f) { var n = PARTS[f] || f; if (broken.indexOf(n) < 0) broken.push(n); });
    var helper = !!feed && failures < 3, game = H.game, link = H.link;
    // The pieces are updated one by one, so say which has been left behind.
    var addon = H.addon && H.addon[1], best = [helper && feed.helper, addon, VERSION].filter(Boolean).sort(function (x, y) { return higher(x, y) ? 1 : -1; }).pop();
    // The add-ons keep their number until there is something new in them, so any since ADDONS will do.
    function behind(v) { return higher(best, v) && !(v === addon && !higher(ADDONS, v)) ? ["note", v + ", older than the rest (" + best + "): update it"] : ["ok", v]; }
    list.push(["Helper"].concat(helper ? /^Switched off/.test(feed.status) ? ["bad", "Glasswright is switched off: tick Use Glasswright in the plane icon's menu"] : behind(feed.helper) : ["bad", PHONE ? "Can't reach your PC. Is it on, and is this on the same Wi-Fi?" : "Not running: open it, or get it at cloudchaserxi.com/glasswright"]));
    var state = helper ? feed.status || "" : "";
    list.push(["Game", !helper ? "note" : /not running|minimised|Cannot read/.test(state) ? "bad" : /is starting/.test(state) ? "note" : game && +game[2] > +game[3] ? "note" : "ok",
      !helper ? "Unknown" : /not running/.test(state) ? "Not found: start World of Warcraft: Forever, or restart it if it's open" : /is starting/.test(state) ? "Starting: its window isn't up yet" : /minimised/.test(state) ? "Minimised: the game is open but hidden, so bring its window back up" : /Cannot read/.test(state) ? state : (game && game[1] || "Running") + (game && +game[2] > +game[3] ? ", newer than tested" : "")]);
    var playing = helper && !/not running|is starting/.test(state);
    list.push(["Add-on", !seen ? (playing ? "bad" : "note") : !same ? "bad" : helper && feed.live && addon && behind(addon)[0] === "ok" ? "ok" : "note", !seen ? (playing ? "Not seen: log in. Already in? Tick it under AddOns, and keep the game's corner uncovered" : helper ? "Waiting for the game" : "Unknown") : !same ? (feed.protocol > PROTOCOL ? "Newer than this panel: update the panel" : "Older than this panel: update the add-on") : (addon ? behind(addon)[1] : "") + (helper && feed.live ? "" : /not running|is starting|minimised/.test(state) || !helper ? ", waiting for the game" : ", but its line can't be read. Log in, or uncover the game's corner")]);
    list.push(["Polestar", !on("usePolestar") || !link ? "note" : link[3] === "1" ? "ok" : "bad", !on("usePolestar") ? "Switched off" : !link ? !seen ? "Optional add-on, waiting for the game" : "Optional add-on, not in use" : link[3] === "1" ? link[2] || "Linked" : (link[2] + " has changed: link needs an update").trim()]);
    if (helper && !PHONE) list.push(["Touch buttons", feed.touch && seen && !feed.touchAddon ? "bad" : feed.touch ? "ok" : "note", !feed.touch ? "Off" : seen && !feed.touchAddon ? "On, but the Touch add-on is missing: install it or tick it under AddOns" : "On, at your own risk"]);
    var art = feed && feed.pictures || "";
    list.push(["Pictures", !helper ? "note" : !art ? "ok" : /not on this PC/.test(art) ? "note" : "bad", !helper ? "Unknown" : !art ? "From your game" : /not on this PC/.test(art) ? "Some not downloaded yet" : "Cannot read the game's files: " + art]);
    list.push(["Panel"].concat(broken.length ? ["bad", "Not available: " + broken.join(", ")] : behind(VERSION)));
    if (helper && outdated()) list.push(["Edge Panel", "note", "New settings are waiting in iCUE: import it once more", "Show me the file", "edge"]);
    if (helper && feed.newer) list.push(["Update", "note"].concat(feed.waiting && playing ? [feed.newer + " is ready. Close the game and it updates itself"] : feed.waiting ? [feed.newer + " is here", "Update now"] : [feed.newer + " is out", "Download page"]));
    return list;
  }
  // A helper that carries the pages with it can hand over newer ones than these (see boot.js). Once is enough: if it does not take, it waits ten minutes.
  function renew() {
    if (!feed.edge || !(ALONE ? feed.helper !== VERSION : higher(feed.helper, VERSION)) || feed.combat) return;
    var last = store("glasswright:renewed") || 0;
    if (Date.now() - last < 600000 && last <= Date.now()) return;
    store("glasswright:renewed", Date.now()); location.reload();
  }
  // Almost everything reaches an imported Edge Panel by itself. Two things stay as they were imported: its settings in iCUE and the starter in boot.js.
  // Only when a version brings new ones is a new import asked for: put the newest setting's name here, and the starter's number if that had to change.
  var NEWEST = "arrowSize", STARTER = 0;
  function outdated() {
    function has(name) { return !!document.head.querySelector('meta[name="x-icue-property"][content="' + name + '"]'); }      // the page's head is still the imported one
    return !ALONE && !DEMO && !!feed && !!feed.edge && ((window.glasswrightStarter || 0) < STARTER || has("showMap") && !has(NEWEST));
  }
  function importNote(ready) {
    var up = ready && !statusOpen && !settingsOpen && !feed.combat && outdated() && store("glasswright:imported") !== NEWEST + STARTER;
    id("again").style.display = up ? "flex" : "none";
    if (up) put("again", "<h2>Import this panel once more</h2><div class=\"both\"><div><p>Glasswright updates its pages by itself. This version also has new settings for iCUE, and those only come with a new import:</p><ul><li>How large your arrow and the line are on the map</li><li>Your own three times for the session timer</li></ul><p>Until then everything works, in the usual sizes and times.</p></div><div>" +
      '<div class="how"><i>1</i><span>Tap <b>Show me the file</b>. A folder opens on your PC with the file selected.</span></div><div class="how"><i>2</i><span>Drag that file into the iCUE window.</span></div><div class="act"><button data-edge>Show me the file</button><button data-later>Not now</button></div></div></div>');
    return up;
  }
  id("again").addEventListener(TAP, function (e) { if (!e.target.closest("[data-later]")) return; store("glasswright:imported", NEWEST + STARTER); e.stopPropagation(); draw(); });
  function trouble() { return standing().filter(function (p) { return p[1] === "bad"; }); }
  function setup(ready) {
    var SIGN = { ok: "\u2713", note: "\u2013", bad: "\u2717" };
    put("setup", "<h2>" + (ready ? "Connection" : "Glasswright is waiting") + (ready ? "<button data-status>Close</button>" : ALONE && FULL ? "<button data-full>Full screen</button>" : "") + "</h2>" + standing().concat(ready || !ALONE || PHONE ? [] : [["This window", "note", "Drag it to your second monitor. On a Xeneon Edge, close it and drag the Edge Panel into iCUE"].concat(feed && feed.edge ? ["Show me the file", "edge"] : [])]).map(function (p) {
      return '<div class="step ' + p[1] + '"><i>' + SIGN[p[1]] + "</i><b>" + p[0] + "</b><span>" + esc(p[2]) + "</span>" + (p[3] ? '<button class="do" data-' + (p[4] || "update") + ">" + p[3] + "</button>" : "") + "</div>"; }).join(""));
  }
  id("stage").addEventListener("pointerdown", function (e) { if (e.target.closest("[data-status]")) { statusOpen = !statusOpen; draw(); } });

  // ---------------------------------------------------------------- what is new
  // Comes up by itself once after an update, never in a fight and never for someone who has only just arrived. Under Session it can be opened again.
  var NEWS = [["1.4.0","2 January 2027",["Map: Quests here runs nearest first, with the distance on each row, and scrolls. Tap a quest, or any mark on the map, to open it: what to do, where to hand it in, the reward and the story.","Map: a question mark is a quest to hand in, as in the game. A target is a quest still to do. Several on one spot share one mark with their number. Tap it for the list.","Map: with Polestar, the right column shows the quest it is leading you to. Guide me to brings back the list of places.","Map: the way to your next step and your flight path are made of stained glass now. You can set how large your arrow and the line are.","Session: a timer. Pick a time and tap the hourglass to start it, and again to pause. When it runs out, the Session page comes up and stays until you tap it away.","Session: reputation shows its figures.","Bags: your items are in groups, and what is new stands above the junk.","Character and Bags: LOW stands beside ammunition, pet food, bag space and gear when they run short.","Flights: the estimate for a flight you have not taken before is closer.","Xeneon Edge: import the panel into iCUE once more for the timer and size settings. The panel tells you itself whenever that is needed."]],["1.3.1","2 January 2027",["Helper: Microsoft Defender flagged the 1.3.0 set-up file as a trojan (Sabsik.FL.A!ml). 1.3.1 is the same program built afresh, and it passed a Defender scan before release. If Defender blocked 1.3.0 for you, leave that copy blocked and download 1.3.1."]],["1.3.0","1 January 2027",["Battlegrounds (beta): walk into one and the Map page becomes the match, as it does in a dungeon. It shows who holds what, the score and how it is likely to end, the flags, where your team is, and the next respawn. When it is over, both teams' table comes up. It opens by itself, unless you switch that off. It has not been played in a real match yet, so a part may stay blank or be wrong. Tell me what you see: after a match, type /glasswright battle and send me what it prints.","Flights: a flight you have not taken before has a running countdown too, such as ~1:20. The ~ says it is an estimate. From the second time on it is exact.","Dungeons: on a phone, the name of the boss you picked no longer hides behind the dungeon's name or the floor button.","Helper: with two World of Warcraft games open, it reads Forever's.","Helper: Start with Windows in the plane's menu shows no tick when you have switched it off in Task Manager or Windows' settings. Ticking it there switches it back on.","Helper: Check for updates answers in a small window of its own. Before, the answer was a Windows pop-up, which Windows can keep quiet.","Helper: after a game update, new pictures come up without closing and opening the helper."]],["1.2.2","1 January 2027",["Updates: the add-on tells you in the game's chat when the helper on your PC is missing or too old for it, and what to do. It says so once a day at most, when you log in. For this the helper keeps one small folder in the game, Glasswright_Helper, with nothing in it but its version number. Uninstalling takes it away.","Dungeons: Gyth gets his tick when Warchief Rend Blackhand falls. Before, he was ticked only if you looted him or had his body targeted.","Dungeons: a boss you tapped lets go when another one falls or you come to another floor. Before, the map stayed on his floor until you left.","Dungeons: where the game says which floor you are on, the map follows you there.","Dungeons: a boss that falls is ticked at once, even if the fight goes on."]]];       // from CHANGELOG.md, by tools/news.py
  var newsOpen = false, newsOf = 0, newsSeen = store("glasswright:news") || (USED ? "0" : VERSION);
  if (newsSeen === VERSION) store("glasswright:news", VERSION);
  function read() { newsOpen = false; newsSeen = VERSION; store("glasswright:news", VERSION); }
  function news(ready) {
    id("again").style.display = "none";
    if (ready && !DEMO && !newsOpen && !statusOpen && !settingsOpen && higher(VERSION, newsSeen)) { newsOf = 0; newsOpen = true; }
    var up = newsOpen && ready && !feed.combat, box = id("news"), n = NEWS[newsOf];
    box.style.display = up ? "flex" : "none";
    if (!up) return false;
    put("news", "<h2>What's new in " + n[0] + (n[1] ? "<small>" + n[1] + "</small>" : "") + "<span>" + NEWS.map(function (v, i) { return '<button data-version="' + i + '"' + (i === newsOf ? ' class="on"' : "") + ">" + v[0] + "</button>"; }).join("") + "</span><button>Close</button></h2><ul>" +
      n[2].map(function (t) { var c = /^([A-Z][^:.,]{2,24}): (.)(.*)$/.exec(t); return "<li>" + (c ? "<b>" + esc(c[1]) + "</b> " + esc(c[2].toUpperCase() + c[3]) : esc(t)) + "</li>"; }).join("") + "</ul>");
    var list = box.lastChild, key = [newsOf, tall, lean, upright, box.clientHeight, !!(document.fonts && document.fonts.check("26px Alegreya"))].join();
    if (list.localName !== "ul" || list.fitted === key) return true;
    list.fitted = key; list.style.fontSize = "";
    // As large as the page has room for.
    for (var size = tall ? 46 : 36; !lean && size >= 20; size--) { list.style.fontSize = size + "px"; if (list.scrollWidth <= list.clientWidth + 1 && list.scrollHeight <= list.clientHeight + 1) break; }
    return true;
  }
  id("stage").addEventListener(TAP, function (e) {
    var v = e.target.closest("[data-version]");
    if (v) newsOf = +v.dataset.version;
    else if (e.target.closest("[data-news]")) { newsOf = 0; newsOpen = true; }
    else if (e.target.closest("#news")) read();
    else return;
    e.stopPropagation(); draw();
  }, true);

  // ---------------------------------------------------------------- the settings page, for the edition without iCUE
  // Made from the same list in index.html that iCUE makes its own from.
  var settingsOpen = false, words = function (t) { return t.replace(/tr\('([^']*)'\)/g, "$1"); };
  function settingsPage() {
    id("settings").style.display = settingsOpen ? "flex" : "none";
    if (!settingsOpen) return;
    var all = {};
    [].forEach.call(document.querySelectorAll('meta[name="x-icue-property"]'), function (m) {
      var d = m.dataset, standard = d.default.replace(/'/g, "");
      all[m.content] = { name: words(d.label), kind: d.type, standard: d.type === "switch" ? standard === "true" : standard, choices: [] };
      if (d.type === "slider") for (var n = +d.min; n <= +d.max; n += 20) all[m.content].choices.push([String(n), n + "%"]);      // here a tap moves on by a fifth
      (d.values || "").replace(/'key':'([^']*)','value':tr\('([^']*)'\)/g, function (x, key, value) { all[m.content].choices.push([key, value]); });
    });
    settingsPage.all = all;
    put("settings", "<h2>Settings<button data-settings>Close</button></h2><div class=\"all\">" + JSON.parse(id("x-icue-groups").textContent).map(function (g) {
      return "<h3>" + esc(words(g.title)) + "</h3>" + g.properties.map(function (p) {
        var s = all[p], v = setting(p, s.standard), text = s.kind === "switch" ? (v ? "\u2713 On" : "Off") : s.choices.filter(function (c) { return c[0] === v; })[0][1];
        return '<button class="set' + (v ? "" : " off") + '" data-set="' + p + '"><span>' + esc(s.name) + "</span><b>" + esc(text) + "</b></button>"; }).join(""); }).join("") + "</div>");
  }
  id("settings").addEventListener("click", function (e) {
    var b = e.target.closest("[data-set]");
    if (!b) return;
    var name = b.dataset.set, s = settingsPage.all[name], v = setting(name, s.standard), mine = store("glasswright:settings") || {}, keys = s.choices.map(function (c) { return c[0]; });
    mine[name] = s.kind === "switch" ? !v : keys[(keys.indexOf(v) + 1) % keys.length];      // a tap moves on to the next choice
    store("glasswright:settings", mine); draw();
  });
  id("stage").addEventListener("click", function (e) {
    if (e.target.closest("[data-settings]")) { settingsOpen = !settingsOpen; draw(); }
    if (e.target.closest("[data-full]")) { if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen(); }
  });

  // ---------------------------------------------------------------- a picture of the panel
  // The panel draws itself again, with every picture and letter packed inside, and the helper keeps it under Pictures. A phone keeps its own.
  var saved = "", saving = false, HOME = ALONE || DEMO ? "" : "http://127.0.0.1:47841/", CAMERA = '<img src="art/mark-camera.webp" alt="">';
  function packed(url) {                     // a file as text that can stand inside a page
    return fetch(url).then(function (r) { if (!r.ok) throw new Error(url); return r.blob(); }).then(function (f) {
      return new Promise(function (done, failed) { var r = new FileReader(); r.onload = function () { done(r.result); }; r.onerror = failed; r.readAsDataURL(f); }); });
  }
  function address(src) { return /^art\//.test(src) ? HOME + src : src; }
  function loaded(src, open) { return new Promise(function (done, failed) { var i = new Image(); if (open) i.crossOrigin = "anonymous"; i.onload = function () { done(i); }; i.onerror = failed; i.src = src; }); }
  function flat(canvas) {                    // iCUE's own copy of the pictures can't be read back, so there the wall is painted once more from the helper's
    try { return Promise.resolve(canvas.toDataURL()); }
    catch (e) {
      if (canvas.id !== "wall" || !canvas.again || !canvas.from) return Promise.resolve("");
      return Promise.all(canvas.from.map(function (src) { return loaded(HOME + src.slice(src.lastIndexOf("art/")), true); })).then(function (p) { var c = document.createElement("canvas"); canvas.again(c, p[0], p[1]); return c.toDataURL(); });
    }
  }
  function picture() {
    var stage = id("stage"), w = parseInt(stage.style.width, 10) || 2560, h = parseInt(stage.style.height, 10) || 720, copy = stage.cloneNode(true), jobs = [], css = "", scale = lean ? 2 : 1, files = {};
    var from = stage.querySelectorAll("canvas"), to = copy.querySelectorAll("canvas"), shown = document.querySelector(".page.on");
    function file(url) { return files[url] = files[url] || packed(url).catch(function () { return ""; }); }
    if (lean && shown) h = id("head").offsetHeight + 24 + shown.scrollHeight;
    [].forEach.call(from, function (c, n) {
      if (!c.width || !c.offsetWidth) return void (to[n].style.display = "none");
      jobs.push(flat(c).then(function (data) {
        var i = document.createElement("img"), s = getComputedStyle(c);
        i.id = c.id; i.className = c.className; i.src = data;
        i.setAttribute("style", "position:" + (s.position === "static" ? "relative" : s.position) + ";display:block;margin:0;filter:none;left:" + s.left + ";top:" + s.top + ";width:" + (c.id === "wall" ? "100%" : c.offsetWidth + "px") + ";height:" + (c.id === "wall" ? "100%;object-fit:cover" : c.offsetHeight + "px") + ";grid-area:" + s.gridArea.replace(/"/g, "'"));
        if (!data) i.style.visibility = "hidden";
        to[n].parentNode.replaceChild(i, to[n]);
      }));
    });
    [].forEach.call(copy.querySelectorAll(".do,[data-saved],#zoom,.page:not(.on),#setup,#settings,#news" + (lean ? ",nav" : "")), function (e) { if (e.className !== "touch") e.remove(); });
    [].forEach.call(copy.querySelectorAll("img[src],image[href]"), function (e) {
      var name = e.hasAttribute("href") ? "href" : "src", src = e.getAttribute(name);
      if (!/^data:/.test(src)) jobs.push(file(address(src)).then(function (data) { if (data) e.setAttribute(name, data); else e.remove(); }));
    });
    jobs.push(fetch(HOME + "styles/main.css").then(function (r) { return r.text(); }).then(function (text) {
      var urls = (text.match(/url\([^)]*\)/g) || []).filter(function (u, n, all) { return all.indexOf(u) === n; });
      return Promise.all(urls.map(function (u) { return file(HOME + u.slice(4, -1).replace("../", "")).then(function (data) { text = text.split(u).join("url(" + data + ")"); }); })).then(function () { css = text; });
    }));
    copy.style.zoom = ""; copy.style.left = copy.style.top = "0"; copy.style.width = w + "px"; copy.style.height = h + "px";
    return Promise.all(jobs).then(function () {
      var page = '<svg xmlns="http://www.w3.org/2000/svg" width="' + w * scale + '" height="' + h * scale + '" viewBox="0 0 ' + w + " " + h + '"><foreignObject width="' + w + '" height="' + h + '"><div xmlns="http://www.w3.org/1999/xhtml"><style>' +
        css.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "#rest{animation:none}#stage.lean .page{overflow:visible;flex:none}</style>" + new XMLSerializer().serializeToString(copy) + "</div></foreignObject></svg>";
      return loaded("data:image/svg+xml;charset=utf-8," + encodeURIComponent(page));
    }).then(function (i) { return new Promise(function (done) { setTimeout(function () { done(i); }, 250); }); })      // the letters inside take a moment
      .then(function (i) {
        var c = document.createElement("canvas"); c.width = w * scale; c.height = h * scale; c.getContext("2d").drawImage(i, 0, 0, c.width, c.height);
        return new Promise(function (done) { c.toBlob(done, "image/png"); });
      });
  }
  id("stage").addEventListener(TAP, function (e) {
    if (!e.target.closest("[data-picture]") || saving) return;
    saving = true; saved = "SAVING"; draw();
    picture().then(function (file) {
      if (PHONE || DEMO) { var a = document.createElement("a"); a.href = URL.createObjectURL(file); a.download = "Glasswright.png"; document.body.appendChild(a); a.click(); a.remove(); setTimeout(function () { URL.revokeObjectURL(a.href); }, 60000); return "SAVED"; }
      return new Response(file).arrayBuffer().then(function (bytes) { return fetch(FEED + "/picture", { method: "POST", headers: { "X-Glasswright": "1" }, body: bytes }); }).then(function (r) { return r.json(); }).then(function (d) { return d.said === "ok" ? "SAVED IN PICTURES" : "NOT SAVED"; });
    }).catch(function (x) { console.error(x); return "NOT SAVED"; }).then(function (said) { saving = false; saved = said; draw(); setTimeout(function () { saved = ""; draw(); }, 3500); });
  });

  var DRAW = { character: character, map: map, quests: quests, bags: bags, crafting: crafting, session: session };
  var BOXES = { character: ["tile", "stats", "gear"], map: ["guide", "near", "town", "loot", "dq", "score", "foes"], quests: ["log"], bags: ["grid", "fresh", "worth"], crafting: ["skills", "make"], session: ["totals", "diary", "reps"] };
  function draw() {
    var b = feed && feed.blocks, ready;
    faults = {};
    if (b) table(b.H).forEach(function (h) { if (h[0] === "fault") faults[h[1]] = true; });
    ready = !!(b && (b.I || faults.I) && (b.Z || faults.Z) && feed.protocol === PROTOCOL);
    if (ready) cls = (table(b.I)[0] || [])[1] || cls;
    classArt();
    part("Game clock", [], function () { sky(b); });
    if (ready) timeUp();
    rail();
    settingsPage();
    var fresh = news(ready) || importNote(ready), pages = ready && !statusOpen;
    PAGES.forEach(function (p) { id(p[0]).classList.toggle("on", pages && !settingsOpen && !fresh && p[0] === page); });
    id("setup").style.display = pages || settingsOpen || fresh ? "none" : "flex";
    id("head").style.display = pages && !settingsOpen && !fresh ? "" : "none";
    if (fresh) return panes();
    if (!pages || settingsOpen) { setup(ready); return panes(); }
    part("Pickups", [], function () { pickups(b); });
    part("Header", [], function () { head(b); });
    part(PAGES.filter(function (p) { return p[0] === page; })[0][1], BOXES[page], function () { DRAW[page](b); });
    whole();
    panes();
  }
  // A name too long for its place is set a little smaller, then on two lines, before any of it is cut.
  function whole() {
    var fonts = !!(document.fonts && document.fonts.check("800 26px Alegreya"));
    [].forEach.call(document.querySelectorAll(".page.on .r span, .page.on .cutoff, .page.on .two b, .page.on .two small, .page.on .many u, #step b"), function (e) {
      var key = [e.textContent, fonts, tall, upright, lean && e.clientWidth].join("\u0001"), st = e.style;
      if (e.fitted === key || e.querySelector("u") || !e.clientWidth) return;
      e.fitted = key;
      st.fontSize = st.whiteSpace = st.lineHeight = st.display = st.webkitLineClamp = st.webkitBoxOrient = "";
      if (e.scrollWidth <= e.clientWidth) return;
      var size = parseFloat(getComputedStyle(e).fontSize), fits = e.clientWidth / e.scrollWidth;
      st.fontSize = size * Math.max(.78, fits * .96) + "px";      // a little to spare: the widths are told in whole pixels
      if (fits > .79 || e.closest("h2")) return;
      st.whiteSpace = "normal"; st.lineHeight = "1"; st.display = "-webkit-box"; st.webkitLineClamp = 2; st.webkitBoxOrient = "vertical";
      var row = e.closest("#near .r"), roomy = Math.min(size * .92, row ? (row.clientHeight - e.previousSibling.offsetHeight - 5) / 2 : e.parentNode.clientHeight / 2.15);       // larger again where the row is tall enough for two lines of it
      if (roomy > size * .78) { st.fontSize = roomy + "px"; if (e.scrollHeight > e.clientHeight + 2) st.fontSize = size * .78 + "px"; }
    });
  }

  // ---------------------------------------------------------------- fitting the screen, and the clock
  // iCUE gives a panel a little less height than the Edge has, so the room is a touch wider than the panel's own shape: the glass fills it.
  var side = 0, above = 0;
  // At its own size nothing is scaled at all, which keeps the text sharp. Some Edges run one row short, at 2560 by 719: that counts as full size.
  // A phone's camera cut-out, round corners and home bar: the glass runs under them, everything else keeps clear.
  var rim = null;
  function rims() {
    if (DEMO || !PHONE) return [0, 0, 0, 0];
    if (!rim) {
      rim = document.body.appendChild(document.createElement("div"));
      rim.style.cssText = "position:fixed;left:0;top:0;visibility:hidden;pointer-events:none;padding:env(safe-area-inset-top,0px) env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)";
      if (window.ResizeObserver) new ResizeObserver(function () { fit(); draw(); }).observe(rim, { box: "border-box" });
    }
    var s = getComputedStyle(rim);
    return [s.paddingTop, s.paddingRight, s.paddingBottom, s.paddingLeft].map(function (v) { return parseFloat(v) || 0; });
  }
  function fit() {
    var edge = rims(), w = DEMO ? DEMO.room.clientWidth : window.innerWidth, h = DEMO ? DEMO.room.clientHeight : window.innerHeight, flows = DEMO ? DEMO.shape === "phone" : !!PHONE && (w < 1280 || h > w), shape = !flows && (DEMO ? DEMO.shape === "monitor" : ALONE && w / h < 2.6);
    var stands = !flows && !DEMO && w / h < .36; if (stands) shape = false;      // an Edge turned upright: 720 by 2560, or the 696 by 2536 that iCUE may give
    if (shape !== tall || flows !== lean || stands !== upright) {
      tall = shape; lean = flows; upright = stands; id("stage").classList.toggle("upright", upright); id("mapBox").style.height = ""; VIEW_W = upright ? 624 : tall ? 1732 : 1376; VIEW_H = upright ? 812 : tall ? 1242 : 522;
      id("stage").classList.toggle("tall", tall); id("stage").classList.toggle("lean", lean); pictures();
    }
    if (lean) {                              // the words at a size to read in the hand, and as many columns as there is room for
      var clear = w - edge[1] - edge[3], small = Math.min(.54, clear / 640), st = id("stage").style;
      wide = clear / small >= 1300; st.padding = edge.map(function (v) { return Math.ceil(v / small) + "px"; }).join(" "); id("stage").classList.toggle("wide", wide);
      side = above = 0; st.zoom = small; st.width = Math.round(w / small) + "px"; st.height = Math.round(h / small) + "px"; st.left = st.top = "0";
      st.setProperty("--side", "0px"); st.setProperty("--above", "0px");
      return;
    }
    var W = upright ? 720 : 2560, H = upright ? 2560 : tall ? 1440 : 720, s = Math.min((w - 2 * Math.max(edge[1], edge[3])) / W, (h - 2 * Math.max(edge[0], edge[2])) / H) || 1, stage = id("stage").style;
    stage.padding = "";
    stage.zoom = Math.abs(s - 1) < .004 ? "" : s;
    var over = Math.max(0, (w / s - W) / 2), under = Math.max(0, (h / s - H) / 2);
    side = Math.min(W, Math.ceil(over)); above = Math.min(2 * H, Math.ceil(under));
    stage.width = W + 2 * side + "px"; stage.height = H + 2 * above + "px";
    stage.setProperty("--side", side + "px"); stage.setProperty("--above", above + "px");
    stage.left = over - side + "px"; stage.top = under - above + "px";      // in the middle of what is left over
  }
  window.addEventListener("resize", function () { fit(); draw(); });
  if (ALONE && !DEMO) document.title = "Glasswright";
  fit();

  function ask() {
    var stop = new AbortController(), late = setTimeout(function () { stop.abort(); }, 2000);
    (DEMO ? DEMO.reading() : fetch(FEED, { cache: "no-store", signal: stop.signal })).then(function (r) { if (PHONE && r.status === 403) location.reload(); return r.json(); })      // no longer let in: the helper says what to do
      .then(function (d) { feed = d; failures = 0; renew(); sight(); }, function () { failures++; })
      .then(function () {
        clearTimeout(late);
        try { draw(); } catch (e) { console.error(e); }
        setTimeout(ask, failures ? 2000 : page === "map" && feed.live ? 200 : 500);
      });
  }
  if (DEMO) DEMO.again = function () { fit(); chosen = page; draw(); };
  draw();
  ask();
})();
