/* Glasswright: everything drawn as glass. The class window (until there is a picture for the class) and the map. */
window.Glass = (function () {
  "use strict";

  function dice(seed) { return function () { seed = (seed + 0x6D2B79F5) | 0; var t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

  function clip(poly, nx, ny, d) {
    var out = [];
    for (var i = 0; i < poly.length; i++) {
      var a = poly[i], b = poly[(i + 1) % poly.length], da = a[0] * nx + a[1] * ny - d, db = b[0] * nx + b[1] * ny - d;
      if (da <= 0) out.push(a);
      if ((da < 0) !== (db < 0) && da !== db) { var t = da / (da - db); out.push([a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])]); }
    }
    return out;
  }

  /* Cuts a sheet of glass into pieces: [{x, y, points}]. The same seed always gives the same pieces. */
  function cut(w, h, size, seed) {
    var r = dice(seed), at = [], out = [];
    for (var j = -1; j < h / size + 1; j++) for (var i = -1; i < w / size + 1; i++)
      at.push([(i + .5 + (r() - .5) * .84 + Math.abs(j % 2) * .5) * size, (j + .5 + (r() - .5) * .84) * size]);
    at.forEach(function (p) {
      var poly = [[0, 0], [w, 0], [w, h], [0, h]];
      for (var k = 0; k < at.length && poly.length; k++) {
        var q = at[k], nx = q[0] - p[0], ny = q[1] - p[1];
        if (q === p || Math.abs(nx) > 3.2 * size || Math.abs(ny) > 3.2 * size) continue;
        poly = clip(poly, nx, ny, (q[0] * q[0] + q[1] * q[1] - p[0] * p[0] - p[1] * p[1]) / 2);
      }
      if (poly.length > 2) out.push({ x: p[0], y: p[1], points: poly.map(function (c) { return c[0].toFixed(1) + "," + c[1].toFixed(1); }).join(" ") });
    });
    return out;
  }

  function mix(a, b, t) {
    t = Math.max(0, Math.min(1, t));
    var s = "#";
    for (var i = 1; i < 7; i += 2) { var x = parseInt(a.substr(i, 2), 16), y = parseInt(b.substr(i, 2), 16); s += ("0" + Math.round(x + (y - x) * t).toString(16)).slice(-2); }
    return s;
  }

  // ---------------------------------------------------------------- class windows
  /* accent, then the glass from top to bottom */
  var CLASSES = {
    HUNTER: ["#e8b45c", "#e2a24a", "#3f7a6a", "#16362f"], DRUID: ["#f0a868", "#d98a4e", "#5d6f4a", "#1c3226"],
    PRIEST: ["#f2d58a", "#f6e6b4", "#8a7cc4", "#2b2a57"], MAGE: ["#8fd0f0", "#bfe6f5", "#4a86b8", "#1c2f5c"],
    WARRIOR: ["#e0b088", "#d9a26f", "#8c5a44", "#3a2222"], PALADIN: ["#f3b6cb", "#f7dfa6", "#c47f98", "#4a2740"],
    ROGUE: ["#f0e07a", "#cdbf62", "#5f6470", "#1e2129"], SHAMAN: ["#8db8f5", "#9fd4d6", "#3e6fa8", "#1a2c50"],
    WARLOCK: ["#c3b0f2", "#b08fd8", "#5e4a8c", "#1f2a2a"]
  };
  function accent(cls) { return (CLASSES[cls] || CLASSES.HUNTER)[0]; }

  var LEAD = 'stroke="#0b0c0e" stroke-linejoin="round" stroke-linecap="round"', THICK = LEAD + ' stroke-width="7"', THIN = LEAD + ' stroke-width="4"';
  function hills(near, far) {
    return '<path d="M0 520Q140 455 270 505T520 480V664H0Z" fill="' + far + '" ' + THICK + '/><path d="M0 590Q180 535 330 575T520 560V664H0Z" fill="' + near + '" ' + THICK + '/>';
  }
  var SCENES = {
    HUNTER: function () {
      var s = '<circle cx="260" cy="200" r="118" fill="#f3dda2" ' + THICK + '/><path d="M260 82v236M142 200h236" ' + THIN + '/>';
      [[60, 470, 1.1], [160, 510, .8], [395, 500, .9], [480, 460, 1.15]].forEach(function (t) {
        for (var i = 0; i < 3; i++) {
          var x = t[0], k = t[2], y = t[1] - 150 * k + i * 62 * k, w = (38 + i * 20) * k;
          s += '<path d="M' + x + " " + (y - 62 * k) + "L" + (x + w) + " " + (y + 34 * k) + "H" + (x - w) + 'Z" fill="' + mix("#2f6b58", "#123029", i / 2.6) + '" ' + THICK + "/>";
        }
      });
      return s + hills("#12332b", "#1d4a3d") +
        '<path d="M108 266L260 470L414 266" fill="none" stroke="#0b0c0e" stroke-width="13"/><path d="M108 266L260 470L414 266" fill="none" stroke="#f4efe2" stroke-width="5"/>' +
        '<path d="M252 150H268V470H252Z" fill="#d79a45" ' + THICK + '/><path d="M260 74L290 152H230Z" fill="#e9eef0" ' + THICK + '/><path d="M260 74V152" ' + THIN + "/>" +
        '<path d="M150 250Q262 176 372 250Q396 268 420 262Q398 292 366 278Q262 214 156 278Q124 292 102 262Q126 268 150 250Z" fill="#a8603a" ' + THICK + '/><path d="M236 196H284V240H236Z" fill="#e2a24a" ' + THICK + "/>" +
        '<path d="M252 400L222 430V500L252 470ZM268 400L298 430V500L268 470Z" fill="#c9503c" ' + THICK + "/>";
    },
    DRUID: function () {
      // a crescent moon behind an old oak
      var s = '<circle cx="260" cy="205" r="150" fill="#33455a" ' + THICK + '/><path d="M330 72A150 150 0 1 0 330 338A118 118 0 1 1 330 72Z" fill="#f6ead0" ' + THICK + "/>" + hills("#1a3324", "#2c4d33");
      s += '<path d="M232 600Q250 500 236 420L176 350L196 336L246 384L252 300H272L276 384L330 332L350 348L288 424Q276 500 296 600Z" fill="#7a5236" ' + THICK + '/><path d="M262 420V590" ' + THIN + "/>";
      [[150, 330, 62], [370, 326, 62], [206, 262, 66], [318, 258, 66], [262, 210, 70], [262, 312, 46]].forEach(function (c, i) {
        s += '<circle cx="' + c[0] + '" cy="' + c[1] + '" r="' + c[2] + '" fill="' + ["#4d7a45", "#3f6b40", "#6b9450", "#5a8748", "#86a858", "#4d7a45"][i] + '" ' + THICK + "/>";
        s += '<path d="M' + c[0] + " " + (c[1] - c[2]) + "V" + (c[1] + c[2]) + "M" + (c[0] - c[2]) + " " + c[1] + "H" + (c[0] + c[2]) + '" ' + THIN + "/>";
      });
      return s;
    },
    PRIEST: function () {
      var s = "", c = 260, m = 235;
      for (var i = 0; i < 24; i++) {
        var a = i * Math.PI / 12, h = Math.PI / 24, R = i % 2 ? 250 : 205;
        s += '<polygon points="' + [[104, a - h], [R, a], [104, a + h]].map(function (p) { return (c + p[0] * Math.cos(p[1])).toFixed(1) + "," + (m + p[0] * Math.sin(p[1])).toFixed(1); }).join(" ") + '" fill="' + (i % 2 ? "#f0c65c" : "#fbeec4") + '" ' + THIN + "/>";
      }
      return s + '<circle cx="260" cy="235" r="108" fill="#fdf6df" ' + THICK + '/><circle cx="260" cy="235" r="78" fill="#8fb4dc" ' + THICK + "/>" +
        '<path d="M260 150C300 215 304 246 260 316C216 246 220 215 260 150Z" fill="#fff8e2" ' + THICK + '/><path d="M260 200C276 232 277 250 260 288C243 250 244 232 260 200Z" fill="#f0b94a" ' + THIN + "/>" +
        '<path d="M236 316H284V500H236Z" fill="#fbf1d2" ' + THICK + '/><path d="M196 500H324L306 540H214Z" fill="#e0aa45" ' + THICK + "/>" + hills("#3a3270", "#4a3f86").replace(/^.*?\/>/, "");
    }
  };
  function plain(c) {      // a star, for classes with no picture yet
    var s = "", at = function (r, k) { var a = k * Math.PI / 8 - Math.PI / 2; return (260 + r * Math.cos(a)).toFixed(1) + " " + (320 + r * Math.sin(a)).toFixed(1); };
    s += '<circle cx="260" cy="320" r="172" fill="' + c[3] + '" ' + THICK + "/>";
    for (var i = 0; i < 16; i += 2) {
      var long = i % 4 === 0 ? 214 : 138;
      s += '<path d="M' + at(0, 0) + "L" + at(62, i - 1) + "L" + at(long, i) + 'Z" fill="' + mix(c[1], "#ffffff", .35) + '" ' + THICK + '/><path d="M' + at(0, 0) + "L" + at(62, i + 1) + "L" + at(long, i) + 'Z" fill="' + c[2] + '" ' + THICK + "/>";
    }
    return s;
  }
  var ARCH = "M4 660V170Q34 34 260 4Q486 34 516 170V660Z";
  var FRAME = '<path d="' + ARCH + '" fill="none" stroke="#0b0c0e" stroke-width="12"/><path d="' + ARCH + '" fill="none" stroke="#6d747c" stroke-width="3"/>';
  function frame() { return '<svg viewBox="0 0 520 664" width="520" height="664">' + FRAME + "</svg>"; }
  /* The arched window. art is the address of a painted picture for the class; without one the scene is drawn here. */
  function classWindow(cls, art) {
    var c = CLASSES[cls] || CLASSES.HUNTER, r = dice(7), w = 520, h = 664, arch = ARCH, s = "";
    if (art) s = '<image href="' + art + '" width="520" height="664" preserveAspectRatio="xMidYMid slice"/>';
    else cut(w, h, 58, 3).forEach(function (p) {
      var t = p.y / h + (r() - .5) * .3;
      s += '<polygon points="' + p.points + '" fill="' + mix(mix(c[1], c[2], t * 1.7), c[3], t * 1.3 - .55) + '" ' + LEAD + ' stroke-width="5"/>';
    });
    return '<svg viewBox="0 0 520 664" width="520" height="664"><defs><radialGradient id="light" cx=".5" cy=".38" r=".75"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".62"/></radialGradient>' +
      '<clipPath id="arch"><path d="' + arch + '"/></clipPath></defs><g clip-path="url(#arch)">' + s + (art ? "" : (SCENES[cls] || plain)(c) + '<rect width="520" height="664" fill="url(#light)"/>') + '</g>' +
      FRAME + '</svg>';
  }

  /* The parts of a painted window that can light up: x, y, width, height within the 520 by 664 window. */
  var PARTS = {
    MAGE: { fire: [91, 198.5, 119.5, 172.5], crystal: [220, 83, 79, 133.5], snow: [297.5, 249, 151.5, 176], owl: [91, 409, 123.5, 173] },
    WARLOCK: { imp: [44, 292.5, 140, 177.5], fire: [187, 233, 147, 251], shard1: [338.5, 361, 149, 57], shard2: [334.5, 262.5, 128, 99], shard3: [312, 181.5, 78, 138] },
    ROGUE: { lantern: [105, 274, 80.5, 145], raven: [314.5, 306.5, 155, 141.5], daggers: [154.5, 191, 210.5, 349] },
    PRIEST: { sun: [0, 0, 262, 613], eclipse: [257.5, 0, 262.5, 613], flame: [236, 214, 48.5, 98.5] },
    SHAMAN: { wolf: [130, 177.5, 320, 289], bolt: [268, 97, 146.5, 178], fire: [56.5, 421, 73.5, 111.5], earth: [171.5, 460, 66, 81], water: [279.5, 461.5, 76.5, 79.5], air: [397, 444, 72, 85.5] },
    PALADIN: { hammer: [198, 222, 124, 247.5], shield: [78, 387.5, 140.5, 248], dove: [357.5, 281, 123.5, 157.5] },
    WARRIOR: { sword: [195, 120, 131, 341.5], shield: [80.5, 413.5, 156.5, 195.5], fire: [286.5, 373, 143.5, 217.5] },
    HUNTER: { wolf: [295, 387.5, 199, 248.5], arrow: [246, 182.5, 27.5, 240] },
    DRUID: { bear: [18.5, 415, 186, 143], cat: [312.5, 419, 199, 137.5], moon: [172.5, 138, 170.5, 182], tree: [14.5, 45.5, 476.5, 571], leaves: [20.5, 171.5, 477, 259] }
  };
  /* The same picture again, only the parts, each laid exactly over itself and shown when it is lit. */
  function parts(cls) {
    var set = PARTS[cls] || {}, name = cls.toLowerCase();
    return Object.keys(set).map(function (k) {
      var b = set[k];
      return '<img class="part" data-part="' + k + '" src="art/' + name + "-" + k + '.webp" style="left:' + b[0] + "px;top:" + b[1] + "px;width:" + b[2] + "px;height:" + b[3] + 'px">';
    }).join("");
  }

  /* What the window does while its owner rests at an inn or in a city: something small that belongs to the painting, in its 520 by 664.
     By a campfire it does the same, with the fire's own light playing up the glass from below.
     Everything moves by itself in the style sheet, and only by fading, sliding or turning. */
  var NIGHTS = {
    ROGUE: [[497, 453, 5, 13], [270, 574, 5, 11], [139, 529, 4, 8], [215, 630, 9, 15], [169, 608, 5, 8], [83, 587, 11, 24]],      // the windows of the town
    MAGE: [[56, 204], [410, 153], [464, 221], [66, 432], [426, 481]], SHAMAN: [[60, 120], [130, 70], [215, 52], [330, 60], [452, 96], [76, 240], [48, 330], [478, 330], [180, 150]]
  };
  // The fire pit and the thorns stand on the floor the warlock's circle is drawn on, so the circle stops where they are.
  var PIT = '<mask id="pit" maskUnits="userSpaceOnUse" x="0" y="0" width="520" height="664"><path fill="#fff" d="M0 0H520V664H0Z"/><path d="M158 440H362L340 521L343 526L340 533L330 531Q325 546 339 562Q347 558 351 565Q351 581 335 583Q311 578 310 543L309 536Q290 546 268 548L270 582L272 598L250 600L249 583L252 548Q230 546 210 536Q209 578 188 583Q169 581 168 568Q172 559 181 562Q195 546 188 532L178 527L180 515L184 513Z"/>' +
    '<path fill="none" stroke="#000" stroke-width="9" d="M78 612Q92 640 112 664M88 624Q124 600 152 621Q176 650 204 639M520 578Q446 590 434 612Q414 642 384 664M434 612Q386 594 352 624Q326 650 310 636"/></mask>';
  function rest(cls, camp) {
    var s = "", r = dice(23), i, n;
    function late(k, of, every) { return ' style="animation-delay:' + (-every * k / of - r()).toFixed(1) + 's"'; }
    function star(x, y, size, k, of) { return '<g transform="translate(' + x + " " + y + ')"><path class="star"' + late(k, of, 5) + ' d="M0-' + size + "Q" + size * .12 + "-" + size * .12 + " " + size + " 0Q" + size * .12 + " " + size * .12 + " 0 " + size + "Q-" + size * .12 + " " + size * .12 + " -" + size + " 0Q-" + size * .12 + "-" + size * .12 + " 0-" + size + 'Z"/></g>'; }
    function embers(x, y, wide, count, name) { for (n = "", i = 0; i < count; i++) n += '<g transform="translate(' + (x + (r() - .5) * wide).toFixed(0) + " " + (y + r() * 14).toFixed(0) + ')"><circle class="' + name + '"' + late(i, count, 6) + ' r="' + (2 + r() * 2).toFixed(1) + '"/></g>'; return n; }
    if (cls === "ROGUE") s = NIGHTS.ROGUE.map(function (w, k) { return '<g transform="translate(' + w[0] + " " + w[1] + ')"><g class="lamp" style="animation-delay:' + (k * .9 + .3).toFixed(1) + 's"><ellipse rx="' + w[2] * 5 + '" ry="' + w[3] * 3 + '" fill="url(#halo)"/><rect x="-' + w[2] + '" y="-' + w[3] + '" width="' + 2 * w[2] + '" height="' + 2 * w[3] + '" rx="' + w[2] * .8 + '" fill="#ffd98a" opacity=".62"/></g></g>'; }).join("");
    else if (cls === "MAGE") s = NIGHTS.MAGE.map(function (w, k) { return star(w[0], w[1], 27, k, 5); }).join("") + embers(150, 210, 60, 5, "ember");
    else if (cls === "SHAMAN") s = NIGHTS.SHAMAN.map(function (w, k) { return star(w[0], w[1], 10 + k * 5 % 9, k, 9); }).join("");
    else if (cls === "WARRIOR") s = '<ellipse cx="357" cy="470" rx="120" ry="110" fill="url(#halo)" class="breath"/>' + embers(357, 440, 80, 9, "ember");
    else if (cls === "PRIEST") s = '<circle cx="260" cy="262" r="120" fill="url(#halo)" class="breath"/>' + embers(260, 530, 200, 8, "mote");
    else if (cls === "HUNTER") for (i = 0; i < 11; i++) s += '<g transform="translate(' + (50 + r() * 300).toFixed(0) + " " + (400 + r() * 190).toFixed(0) + ')"><g class="fly"' + late(i, 11, 9) + '><circle r="13" fill="url(#halo)"/><circle r="2.6" fill="#fffbd0"/></g></g>';
    else if (cls === "PALADIN") { for (i = 0; i < 12; i++) n = (n || "") + '<path transform="rotate(' + i * 30 + ')" d="M-9-118L0-330L9-118Z"/>'; s = '<g transform="translate(260 260)" fill="#fff0c0" opacity=".34"><g class="turn">' + n + "</g></g>"; }
    else if (cls === "WARLOCK") s = PIT + '<g mask="url(#pit)"><g transform="translate(260 588) scale(1 .27)" fill="none" stroke="#b9f58c"><g class="turn"><circle r="205" stroke-width="5" stroke-dasharray="60 14 8 14"/><circle r="172" stroke-width="3"/><path stroke-width="3" d="M0-172L149 86H-149ZM0 172L-149-86H149Z"/></g></g></g>';
    else if (cls === "DRUID") for (i = 0; i < 6; i++) s += '<g transform="translate(' + (70 + i * 72) + ' 0)"><image class="leaf"' + late(i, 6, 12) + ' href="art/druid-leaf.webp" width="34" height="34"/></g>';
    if (camp) s = '<rect class="hearth" width="520" height="664" fill="url(#hearth)"/><rect class="hearth two" width="520" height="664" fill="url(#hearth)"/>' + s + embers(260, 640, 420, 14, "ember");
    return s && '<svg viewBox="0 0 520 664" width="520" height="664"><defs>' + (camp ? '<radialGradient id="hearth" gradientUnits="userSpaceOnUse" cx="260" cy="690" r="520"><stop offset="0" stop-color="#ffb44a" stop-opacity=".56"/><stop offset=".45" stop-color="#ff8a2a" stop-opacity=".17"/><stop offset="1" stop-color="#ff7a20" stop-opacity="0"/></radialGradient>' : "") + '<radialGradient id="halo"><stop offset="0" stop-color="#ffe9a8" stop-opacity=".75"/><stop offset=".4" stop-color="#ffc860" stop-opacity=".28"/><stop offset="1" stop-color="#ffb040" stop-opacity="0"/></radialGradient></defs>' + s + "</svg>";
  }

  /* Worn armour breaks the window, piece by piece and never across the lead: amount goes from 0 (none) to 1. First a piece splits,
     then it shatters from one point, and at the worst some of it has fallen out. The same wear always gives the same breaks. */
  // The pieces of glass in each painted window, in the order they go. Written by tools/panes.py.
  var PANES = {
    DRUID: "315,75 332,87 356,90 361,83 372,81 394,44 395,38 324,38|170,602 164,602 164,606 145,604 140,606 140,612 134,612 133,617 108,626 108,634 116,636 132,648 143,649 158,620 164,618 169,612|116,39 116,45 142,87 154,90 160,86 172,85 179,92 186,92 188,84 184,78 190,73 192,58 185,38|366,567 362,576 362,581 366,582 366,587 370,588 365,590 365,596 374,603 402,604 402,599 398,594 410,583 410,578 388,575 376,568|460,158 440,159 431,174 431,180 437,185 441,196 448,201 461,198|256,618 258,624 276,631 287,630 288,634 298,637 304,637 310,624 308,617 290,606 284,600 278,600 276,602 272,612|328,597 329,609 332,613 338,613 338,616 346,616 356,637 384,634 394,630 394,624 376,614 366,604 358,602 350,604 334,596|306,634 306,640 320,650 326,650 352,640 352,634 345,626 328,618 322,612 318,612 312,618 310,630",
    HUNTER: "400,43 393,44 354,95 354,100 376,122 382,122 436,78 436,72|299,550 272,546 263,542 230,544 192,555 190,562 216,572 220,572 223,569 240,568 240,574 250,574 250,570 255,570 270,562 297,556|48,138 51,151 62,169 60,171 51,170 52,178 58,194 82,216 105,216 114,162 54,138|408,304 386,290 368,295 340,292 311,314 310,320 328,352 334,354 342,354 408,309|115,348 118,368 126,384 122,386 124,399 133,410 145,413 179,408 196,372 194,366 178,354 159,356 138,348|191,47 151,68 151,74 192,128 198,129 220,117 220,110 196,47|362,258 389,283 404,280 430,280 450,268 456,258 460,250 459,242 456,240 435,240 458,224 458,218 368,220|75,252 75,256 79,261 94,270 118,269 133,275 139,275 158,258 152,220 92,218 86,235|428,155 421,156 362,179 368,216 440,216 438,190|112,304 112,310 174,352 205,350 217,324 216,318 194,304 172,282 142,282 125,297|120,43 86,71 84,78 128,114 135,116 160,92 160,87 126,44|442,79 436,79 406,104 406,109 430,148 438,148 476,132 476,127 466,110|114,109 96,136 92,152 152,176 160,176 172,156 172,150 120,109|78,79 44,124 44,132 81,148 90,148 112,110 113,104 84,80|314,419 282,417 261,426 232,431 231,436 256,442 272,450 296,449 300,442 314,430",
    MAGE: "353,620 353,626 358,637 374,644 422,644 436,638 433,628 420,615 382,614|344,123 338,123 337,118 328,118 298,128 294,158 300,174 327,170 330,166 337,166 338,162 352,158 352,144 350,136 347,136 344,130|144,440 119,429 78,436 78,444 71,444 68,457 69,472 74,472 76,476 100,482 105,484 106,488 114,488 126,468 142,453|114,226 105,227 94,234 86,234 86,240 90,242 96,250 81,264 81,271 87,277 104,281 117,257|98,638 100,644 168,644 178,642 180,634 116,618 112,620|183,535 193,535 220,542 223,540 224,532 240,526 240,523 248,520 248,514 240,514 236,510 218,506 207,506 202,516 194,520 185,527|426,519 428,532 436,533 442,540 463,544 466,548 480,550 480,522 464,517 439,516|236,220 230,220 214,233 192,244 190,257 192,258 189,259 189,266 195,280 200,280 229,263 230,258 242,254 241,230|258,627 250,624 246,611 234,611 188,630 186,638 204,638 204,634 212,638 252,638 257,637|116,579 94,584 90,582 90,577 78,577 76,581 72,581 57,592 56,598 50,598 43,606 43,611 102,611 102,596 106,590 116,585|312,594 273,592 274,618 318,616|212,460 216,480 213,499 234,506 248,506 244,468",
    PALADIN: "318,618 318,624 332,639 363,645 388,645 406,652 462,645 480,640 480,634 446,628 418,626 394,617|80,78 80,82 120,122 200,192 206,192 206,187 173,130 128,62|478,120 472,120 408,163 408,168 420,190 439,186 480,169|93,610 86,584 68,585 40,594 40,598 55,606 81,611|120,347 108,329 102,328 26,358 24,364 53,395 58,395 118,354|316,330 316,335 347,390 388,450 394,450 416,435 413,412 397,412 394,408 393,401 380,391 372,376 320,330|190,636 191,642 216,643 254,652 326,640 326,634 313,619 298,616 264,619 230,616 207,618|261,42 268,172 274,172 292,108 302,52|472,262 350,268 350,274 386,284 392,284 394,281 398,286 411,291 456,299 470,280|375,532 376,569 384,576 411,577 426,568 444,564 456,556 471,551 471,546 414,532|59,180 52,218 108,230 174,238 174,232 80,186|212,28 206,28 173,48 173,54 186,83 200,111 226,106|392,452 392,458 412,487 419,487 450,476 473,477 473,472 439,438 416,434|466,350 454,364 452,369 444,378 440,379 440,384 478,410 484,410 501,366 501,362 474,350|235,348 230,348 198,414 198,420 214,426 216,430 214,450 219,450 224,429",
    PRIEST: "62,112 38,184 37,192 90,207 90,112|444,556 449,573 454,610 469,610 474,602 484,568 484,557|456,112 429,112 430,205 434,205 483,184 483,180|79,557 40,557 50,600 56,600 66,588 79,562|191,313 185,312 126,329 95,342 94,386 102,386 117,407 122,407 127,402 136,383 138,381 146,382 194,323|430,354 429,408 438,416 430,428 430,441 466,442 487,379 486,372 436,354|258,47 252,47 192,66 202,107 258,107|100,112 100,116 140,155 206,209 212,209 216,206 201,142 188,112|421,112 332,112 304,174 300,192 312,198 318,198 322,195 348,188 355,182 360,166 366,161 382,156 418,118 421,117|32,275 48,366 54,367 88,354 90,276|430,274 429,350 474,364 489,276|49,199 30,259 28,270 89,270 90,210|89,446 49,447 28,508 28,514 54,528 60,528 76,511 78,492 70,486 74,478 84,474 86,464 90,458|425,207 414,209 346,240 350,258 371,261 388,274 422,272 425,270|90,357 80,358 32,378 32,386 50,442 75,442 80,432 80,424 90,416",
    ROGUE: "194,28 180,30 147,44 119,46 104,50 103,108 152,110 210,107 207,65|283,557 258,558 243,587 243,610 248,618 253,618 286,584 290,576 290,571|40,226 41,254 29,286 28,304 33,309 47,315 57,332 96,329 97,227|353,152 346,169 348,200 346,224 374,241 380,241 395,234 418,238 416,166 386,164 358,152|442,386 442,395 468,420 477,426 483,426 490,406 490,396 486,377 464,376|358,53 338,42 310,34 302,42 286,50 264,56 238,68 212,72 214,106 268,107 272,109 286,107 346,107 352,90|65,562 59,562 38,608 38,616 66,614|166,397 150,407 149,412 145,418 141,447 152,452 167,462 178,467 186,467 200,446 202,435 194,428 180,424 184,414 183,407 173,398|201,228 202,236 209,250 215,256 224,272 227,273 238,298 254,294 258,285 270,276 293,274 306,254 306,249 276,246 242,228 230,226|172,173 158,174 132,183 102,182 102,218 106,224 106,230 136,229 152,236 160,236 174,230 172,204|159,114 160,128 165,149 175,168 189,166 208,158 236,156 266,138 281,136 281,129 274,112|360,56 352,107 365,110 366,108 410,108 417,106 418,91 420,89 420,84 418,82 416,67|102,114 102,180 132,182 158,172 172,171 172,166 160,138 156,113|319,501 319,496 296,452 284,454 273,465 267,462 263,452 256,452 253,460 238,480 238,485 264,502 297,506|96,411 71,414 59,412 40,424 40,438 60,469 86,463 90,460 96,450",
    SHAMAN: "428,86 410,87 388,96 376,122 363,138 366,164 384,186 418,182 444,166 468,160 466,147 444,119|58,545 51,546 38,556 38,562 42,562 29,574 26,580 26,587 32,587 34,584 35,588 63,588 64,576 62,552|88,123 72,138 52,168 50,180 66,188 74,195 94,202 130,202 134,178 122,149 93,123|497,542 482,534 466,532 466,540 457,552 457,576 470,576 476,564 492,556 501,555|52,339 32,378 32,384 53,402 74,414 84,422 89,422 97,418 110,406 131,398 128,384 108,338 85,340|460,302 453,298 406,301 372,319 372,324 386,350 403,370 424,374 448,341|286,584 264,585 254,588 250,592 234,590 234,605 242,614 246,628 276,626 277,616 286,606|356,105 336,102 304,92 262,98 238,114 206,126 210,152 212,156 238,153 264,156 288,148 302,152 325,152 342,138 350,126|256,96 205,78 184,76 144,87 100,90 80,96 79,101 96,125 110,134 118,144 127,144 154,134 226,119 255,102|151,276 140,275 116,279 94,278 80,300 46,327 44,336 64,339 101,338 112,336 134,326 158,320 159,306 152,288|76,198 69,214 54,236 52,252 92,275 118,278 146,274 153,256 152,240 146,227 134,214 131,206 98,204|380,226 374,226 364,242 346,253 342,263 342,276 334,292 334,298 348,310 353,310 365,318 372,318 406,301 392,254 390,236|382,400 378,406 381,457 394,464 399,464 408,452 416,448 427,444 444,445 442,428 430,406 400,406 386,400|203,127 175,129 142,138 124,146 124,151 138,182 142,182 164,194 188,194 193,182 208,162 208,150|167,323 152,322 112,336 119,362 134,396 187,389 183,354",
    WARLOCK: "242,74 242,80 254,96 258,106 270,114 272,118 280,120 320,109 344,107 348,101 353,101 368,71 370,58 356,54 299,50 286,54|316,603 303,592 290,590 270,592 266,598 252,599 250,606 248,608 246,618 261,623 280,620 294,622 296,618 298,621 306,620 312,618|38,216 38,222 30,232 30,244 52,248 60,261 70,266 72,274 103,272 103,257 94,235 74,229 54,216|472,340 470,341 471,364 462,364 462,370 482,380 483,382 492,380 492,366 494,362 494,357 492,356 491,340|212,181 199,192 190,204 182,220 181,238 184,242 212,247 222,256 258,260 262,250 262,234 257,214 260,192 220,180|430,198 424,224 425,234 430,236 430,242 424,251 422,268 464,262 480,253 492,250 488,232 480,222 480,214 460,208 446,200|394,548 395,554 412,565 418,572 456,575 463,572 464,553 434,545|332,194 314,180 306,180 280,190 264,192 259,204 259,216 273,246 296,246 316,238 336,238 343,220 343,214|98,87 98,114 103,118 136,126 138,116 130,107 125,96 112,89|170,490 154,495 149,502 146,520 150,521 154,537 170,536 179,534 177,522 182,515 182,509|181,304 180,324 184,325 176,340 176,346 191,348 198,354 206,356 221,336 221,328 216,315 215,307 202,302|65,156 56,158 42,173 34,196 33,211 40,212 40,200 48,182 56,201 56,214 62,214 75,205 94,198 88,182 78,168|378,442 378,478 397,479 406,462 406,448 402,444 393,444 389,446 388,442|74,276 72,294 72,315 82,321 84,333 96,338 103,338 103,274|326,556 326,560 330,566 336,566 342,562 347,564 350,568 352,575 388,577 412,570 412,566 400,558 382,552 362,550",
    WARRIOR: "134,70 134,76 148,99 154,102 175,102 182,107 190,107 199,99 236,76 236,71 222,58 185,42 172,32 166,32 156,50|284,479 264,490 264,495 273,515 282,525 291,525 291,520 286,513 285,504 296,496 296,490 290,479|448,192 416,192 388,182 364,186 348,209 323,228 323,246 338,250 366,249 380,256 393,252 408,238 421,230 426,222 441,210 448,198|244,312 243,247 239,242 213,242 183,254 158,255 138,263 138,268 147,286 156,296 172,296 192,290 214,306 224,306 238,312|465,76 445,71 410,55 403,55 393,59 378,72 342,79 340,85 357,96 374,98 404,94 426,98 454,92 465,82|350,104 316,114 294,129 276,136 270,142 266,160 267,178 278,180 308,175 318,170 338,166 350,156 364,152 362,140 353,120|159,130 150,160 150,166 158,174 164,177 180,178 212,188 249,188 252,158 249,144 244,136 218,128 184,129 168,127|77,197 80,209 92,226 98,244 122,262 134,264 154,254 184,252 196,246 196,231 172,218 156,198 134,194 98,200|276,310 302,302 326,284 336,289 352,292 369,279 378,262 378,255 365,251 336,252 306,242 278,242 276,252|444,286 444,308 448,321 454,327 466,327 470,320 492,322 494,320 492,310 481,300 474,290|351,96 343,90 334,79 316,74 272,76 262,106 262,121 274,132 280,132 298,125 319,111 351,100|268,76 255,73 241,76 194,106 194,110 214,124 238,132 245,132 258,120 261,104 268,87|250,222 248,192 216,190 194,194 174,193 161,196 162,204 172,216 194,228 200,227 219,231 238,230 246,228|420,100 395,96 376,100 354,100 353,114 364,136 367,151 378,152 389,141 406,136 410,120 420,104|176,400 176,404 179,408 184,408 190,417 196,420 211,419 212,412 224,416 233,412 230,404 204,391 183,389 181,399"
  };
  var shards = {};
  function shatter(points, seed) {           // one piece: where it was struck, the cracks out to the lead, and the shards between them
    var r = dice(seed), P = points.split(" ").map(function (p) { return p.split(",").map(Number); }), cx = 0, cy = 0, n = 7 + Math.floor(r() * 3), a = r() * 7, rays = [], k;
    P.forEach(function (p) { cx += p[0] / P.length; cy += p[1] / P.length; });
    var o = P[Math.floor(r() * P.length)]; cx += (o[0] - cx) * .28; cy += (o[1] - cy) * .28;
    function edge(t) {                       // where a line from the middle meets the lead, and on which side of the piece
      var dx = Math.cos(t), dy = Math.sin(t), best = null;
      P.forEach(function (p, i) {
        var q = P[(i + 1) % P.length], ex = q[0] - p[0], ey = q[1] - p[1], d = dx * ey - dy * ex; if (Math.abs(d) < 1e-6) return;
        var u = ((p[0] - cx) * ey - (p[1] - cy) * ex) / d, v = ((p[0] - cx) * dy - (p[1] - cy) * dx) / d;
        if (u > 0 && v >= 0 && v <= 1 && (!best || u > best.u)) best = { u: u, i: i, x: cx + dx * u, y: cy + dy * u };
      });
      return best;
    }
    for (k = 0; k < n; k++) {
      var t = a + (k + (r() - .5) * .62) * Math.PI * 2 / n, e = edge(t); if (!e) continue;
      var line = [[cx, cy]], bends = 2, b, w = 0;
      for (b = 1; b <= bends; b++) { w = (r() - .5) * .13 * e.u; line.push([cx + (e.x - cx) * b / (bends + 1) - Math.sin(t) * w, cy + (e.y - cy) * b / (bends + 1) + Math.cos(t) * w]); }
      line.push([e.x, e.y]); rays.push({ line: line, i: e.i, t: t });
    }
    return { P: P, rays: rays, facets: rays.map(function (one, k) {
      var two = rays[(k + 1) % rays.length], rim = [], i = one.i, guard = 0, turn = ((two.t - one.t) % (Math.PI * 2) + Math.PI * 2) % (Math.PI * 2), sum = 0;
      P.forEach(function (p, m) { var q = P[(m + 1) % P.length]; sum += p[0] * q[1] - q[0] * p[1]; });
      if (sum > 0) while (i !== two.i && guard++ < 40) { i = (i + 1) % P.length; rim.push(P[i]); } else while (i !== two.i && guard++ < 40) { rim.push(P[i]); i = (i + P.length - 1) % P.length; }
      return { shape: one.line.concat(rim, two.line.slice().reverse()), sides: [one.line, two.line], tone: r(), falls: r(), chip: .22 + r() * .3 };
    }) };
  }
  function way(pts) { return "M" + pts.map(function (p) { return p[0].toFixed(1) + " " + p[1].toFixed(1); }).join("L"); }
  function cracks(amount, cls) {
    if (!PANES[cls] || !(amount > 0)) return "";
    var all = shards[cls] = shards[cls] || PANES[cls].split("|").map(function (p, k) { return shatter(p, 31 * k + cls.length * 7 + 3); }), s = "";
    all.forEach(function (b, k) {
      var share = (amount - k / all.length * .86) / .2, gone = Math.max(0, Math.min(1, (amount - .55 - k * .05) / .3)) * .62; if (share <= 0) return;
      var whole = share > .5, half = Math.floor(b.rays.length / 2), rays = whole ? b.rays : [b.rays[0], b.rays[half]].concat(share > .25 ? [b.rays[1]] : []), dark = "", fine = "", glint = "", lost = "", rim = "";
      b.facets.forEach(function (f, n) {
        if (whole && f.falls < gone) { lost += way(f.shape) + "Z"; f.sides.forEach(function (l) { rim += way(l); }); return; }
        var t = whole ? f.tone : n < half ? .8 : .3;
        s += '<path d="' + way(f.shape) + 'Z" fill="' + (t > .5 ? "#fff" : "#04060a") + '" opacity="' + (Math.abs(t - .5) * (whole ? .5 : .28)).toFixed(3) + '"/>';
        if (whole && f.tone > .42) { var c = f.chip, one = f.sides[0], two = f.sides[1], at = function (l) { var q = l[1], z = l[0]; return [z[0] + (q[0] - z[0]) * c * 2.2, z[1] + (q[1] - z[1]) * c * 2.2]; }; fine += way([at(one), at(two)]); }
      });
      rays.forEach(function (l) { dark += way(l.line); glint += way(l.line.map(function (p) { return [p[0] + .9, p[1] + .9]; })); });
      s += '<path d="' + glint + '" stroke="#fff" stroke-opacity=".62" stroke-width=".9"/><path d="' + dark + '" stroke="#05070b" stroke-opacity=".82" stroke-width="1.25"/>' + (fine ? '<path d="' + fine + '" stroke="#fff" stroke-opacity=".42" stroke-width=".8"/>' : "");
      if (lost) s += '<path d="' + lost + '" fill="url(#beyond)" stroke="#05070b" stroke-width="1"/><path d="' + rim + '" stroke="#dfeaf0" stroke-opacity=".6" stroke-width="1.5"/><path d="' + rim + '" stroke="#05070b" stroke-width=".7" transform="translate(.8 .9)"/>';
    });
    return '<svg viewBox="0 0 520 664" width="520" height="664" fill="none" stroke-linejoin="round" stroke-linecap="round" clip-path="url(#arch)"><defs><linearGradient id="beyond" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="664"><stop stop-color="#1a2230"/><stop offset=".6" stop-color="#0b0f16"/><stop offset="1" stop-color="#050709"/></linearGradient></defs>' + s + "</svg>";
  }

  // ---------------------------------------------------------------- the map
  var SKIES = [["#c9b57c", "#4f7a4c"], ["#a9b98a", "#3f6f78"], ["#d0a878", "#8a6a4c"], ["#9db4c0", "#5a7590"], ["#c8a0a0", "#6e5a80"], ["#b9c08a", "#6d8a58"]];
  /* One zone's glass: each zone gets its own cut and its own two tones, so it looks the same on every visit. */
  function zone(map, w, h) {
    var r = dice(map * 31 + 5), tones = SKIES[map % SKIES.length], bend = r() * 6;
    var pieces = cut(w, h, 46, map * 7 + 1);
    pieces.forEach(function (p) {
      var t = .5 + .35 * Math.sin(p.x / 260 + bend) * Math.cos(p.y / 210 + bend * 2) + (r() - .5) * .3;
      p.fill = mix(tones[0], tones[1], t);
      p.dark = mix(p.fill, "#1a1e25", .7);          // the same glass with no light behind it: not visited yet
    });
    return pieces;
  }

  // ---------------------------------------------------------------- panes, bars and buttons, painted at their exact size
  var grain = (function () {                 // the seeds and streaks in old hand-made glass
    var c = document.createElement("canvas"), g = c.getContext("2d"), r = dice(11), n;
    c.width = c.height = 256;
    for (n = 0; n < 90; n++) {
      g.strokeStyle = r() < .5 ? "rgba(255,255,255," + (.02 + r() * .05) + ")" : "rgba(0,0,0," + (.04 + r() * .08) + ")"; g.lineWidth = .6 + r() * 3;
      var x = r() * 256, y = r() * 256, l = 30 + r() * 90; g.beginPath(); g.moveTo(x, y); g.bezierCurveTo(x + 8 * r(), y + l / 3, x - 8 * r(), y + l / 1.5, x + 6 * r(), y + l); g.stroke();
    }
    for (n = 0; n < 34; n++) { g.fillStyle = "rgba(255,255,255," + (.06 + r() * .14) + ")"; g.beginPath(); g.ellipse(r() * 256, r() * 256, .6 + r(), 1 + r() * 2, .2, 0, 7); g.fill(); }
    return c;
  })();
  function trace(g, pts) { g.beginPath(); pts.forEach(function (p, i) { g[i ? "lineTo" : "moveTo"](p[0], p[1]); }); g.closePath(); }
  /* One piece of glass with light behind it. glow is how much light, from 0 to 1. */
  function piece(g, pts, colour, glow, seed) {
    var xs = pts.map(function (p) { return p[0]; }), ys = pts.map(function (p) { return p[1]; });
    var l = Math.min.apply(0, xs), r = Math.max.apply(0, xs), t = Math.min.apply(0, ys), b = Math.max.apply(0, ys), cx = (l + r) / 2, cy = (t + b) / 2, R = Math.max(r - l, b - t) * .62;
    g.save(); trace(g, pts); g.clip();
    var f = g.createRadialGradient(cx, cy - (b - t) * .12, 0, cx, cy, R);
    f.addColorStop(0, mix(mix(colour, "#0c0e13", .62), mix(colour, "#ffffff", .34), glow)); f.addColorStop(.55, mix(mix(colour, "#0c0e13", .7), colour, glow)); f.addColorStop(1, mix(colour, "#0a0b10", .8 - glow * .42));
    g.fillStyle = f; g.fillRect(l, t, r - l, b - t);
    g.globalAlpha = .55 + glow * .45; g.fillStyle = g.createPattern(grain, "repeat"); g.translate(-(seed * 53 % 256), -(seed * 97 % 256)); g.fillRect(l, t, r - l + 256, b - t + 256);
    g.restore();
  }
  /* Lead, rounded and catching a little light from above. */
  function lead(g, pts, width, open) {
    g.lineJoin = g.lineCap = "round";
    [["#050608", width, 0], ["#30353d", width * .5, -.6], ["#7d858e", Math.max(1, width * .16), -width * .2]].forEach(function (k) {
      g.save(); g.translate(0, k[2]); g.beginPath(); pts.forEach(function (p, i) { g[i ? "lineTo" : "moveTo"](p[0], p[1]); }); if (!open) g.closePath();
      g.strokeStyle = k[0]; g.lineWidth = k[1]; g.stroke(); g.restore();
    });
  }
  function box(x, y, w, h) { return [[x, y], [x + w, y], [x + w, y + h], [x, y + h]]; }
  function sheet(canvas, w, h) { canvas.width = w; canvas.height = h; return canvas.getContext("2d"); }
  function palette(cls) { var c = CLASSES[cls] || CLASSES.HUNTER; return { accent: c[0], top: c[1], mid: c[2], deep: c[3] }; }

  /* A pane: the wall's glass darkened to read on, in a border of small lit pieces, with a jewel at each corner. */
  function pane(canvas, w, h, cls, seed) {
    var g = sheet(canvas, w, h), p = palette(cls), r = dice(seed * 17 + 3), B = h < 120 ? 11 : 20, o = 4, n = 0;
    trace(g, box(o, o, w - 2 * o, h - 2 * o)); g.fillStyle = "rgba(8,10,15,.70)"; g.fill();
    var shade = g.createLinearGradient(0, 0, 0, h); shade.addColorStop(0, "rgba(0,0,0,.5)"); shade.addColorStop(.14, "rgba(0,0,0,0)"); shade.addColorStop(1, "rgba(0,0,0,.22)"); g.fillStyle = shade; g.fill();
    function run(length, place) {              // a side of the border, cut into uneven pieces, alike from both ends
      var at = o + B + 14, end = length - at, count = Math.max(2, Math.round((end - at) / 74)), cuts = [], sum = 0, span = end - at, i;
      for (i = 0; i < count; i++) { cuts.push(.62 + r() * .8); sum += cuts[i]; }
      cuts.forEach(function (c, k) {
        var size = c / sum * span, t = r(), colour = t < .36 ? p.mid : t < .6 ? p.top : t < .78 ? p.accent : mix(p.deep, p.mid, .4);
        var pts = place(at, size); piece(g, pts, colour, .5 + r() * .42, ++n); if (k) lead(g, [pts[0], pts[3]], 5, true); at += size;
      });
    }
    run(w, function (a, s) { return [[a, o], [a + s, o], [a + s, o + B], [a, o + B]]; });
    run(w, function (a, s) { return [[a, h - o - B], [a + s, h - o - B], [a + s, h - o], [a, h - o]]; });
    run(h, function (a, s) { return [[o, a], [o, a + s], [o + B, a + s], [o + B, a]]; });
    run(h, function (a, s) { return [[w - o - B, a], [w - o - B, a + s], [w - o, a + s], [w - o, a]]; });
    lead(g, box(o, o, w - 2 * o, h - 2 * o), 8); lead(g, box(o + B, o + B, w - 2 * (o + B), h - 2 * (o + B)), 6);
    [[1, 1, o, o], [-1, 1, w - o, o], [-1, -1, w - o, h - o], [1, -1, o, h - o]].forEach(function (k) {
      function at(list) { return list.map(function (q) { return [k[2] + k[0] * q[0], k[3] + k[1] * q[1]]; }); }
      var C = B + 20, plate = at([[0, 0], [C, 0], [C, C * .35], [C * .35, C], [0, C]]), gem = at([[12, 3], [23, 12], [12, 23], [3, 12]].map(function (q) { return [(q[0] + 2) * C / 40, (q[1] + 2) * C / 40]; }));
      piece(g, plate, p.deep, .5, ++n); lead(g, plate, 6); piece(g, gem, p.accent, 1, ++n); lead(g, gem, 4);
    });
  }

  /* The wall behind everything: the painted glass, in the class's colours and brightest where the light comes from. */
  function wall(canvas, w, h, cls, picture, lamp, painting, side, above, plain) {
    var g = sheet(canvas, w, h), p = palette(cls), f, pw = w - 2 * side, ph = h - 2 * above;
    // The picture keeps its shape. Room left over around it is filled with its own edges, turned over, so no join shows.
    function spread(g, picture) {
      var rim = (side || above) && (!painting || picture === plain) ? 12 : 0;          // the outermost rows of the glass are darker, and would draw a line at each turn
      for (var i = -Math.ceil(side / pw); i <= Math.ceil(side / pw); i++) for (var j = -Math.ceil(above / ph); j <= Math.ceil(above / ph); j++) {
        g.save(); g.translate(side + (i % 2 ? i + 1 : i) * pw, above + (j % 2 ? j + 1 : j) * ph); g.scale(i % 2 ? -1 : 1, j % 2 ? -1 : 1); g.drawImage(picture, rim, rim, picture.naturalWidth - 2 * rim, picture.naturalHeight - 2 * rim, 0, 0, pw, ph); g.restore();
      }
    }
    if (painting && plain && (side > 200 || above > 200)) {      // a painting goes over into the plain glass, for a chest standing on its head would look odd
      var over = document.createElement("canvas"), o; over.width = w; over.height = h; o = over.getContext("2d"); spread(o, picture); o.globalCompositeOperation = "destination-in";
      [[w, side, 1, 0], [h, above, 0, 1]].forEach(function (e) {
        if (e[1] <= 200) return;
        var m = o.createLinearGradient(0, 0, e[2] * w, e[3] * h); [[e[1] - 120, 0], [e[1] + 60, 1], [e[0] - e[1] - 60, 1], [e[0] - e[1] + 120, 0]].forEach(function (s) { m.addColorStop(s[0] / e[0], "rgba(0,0,0," + s[1] + ")"); }); o.fillStyle = m; o.fillRect(0, 0, w, h);
      });
      spread(g, plain); g.fillStyle = "rgba(6,8,14,.45)"; g.fillRect(0, 0, w, h); g.drawImage(over, 0, 0);
    } else spread(g, picture);
    g.globalCompositeOperation = "color"; g.fillStyle = mix(p.mid, p.deep, .3);
    if (painting) {                          // a painting brings its own light: the class only touches the quiet glass on its left
      f = g.createLinearGradient(w * .4, 0, w * .66, 0); f.addColorStop(0, g.fillStyle); f.addColorStop(1, g.fillStyle + "00"); g.fillStyle = f;
      g.globalAlpha = .4; g.fillRect(0, 0, w, h); g.globalAlpha = 1; g.globalCompositeOperation = "source-over"; return;
    }
    g.globalAlpha = .55; g.fillRect(0, 0, w, h);
    g.globalCompositeOperation = "color-dodge"; g.globalAlpha = 1;
    f = g.createRadialGradient(lamp, h * .46, 60, lamp, h * .46, 1250); f.addColorStop(0, mix(p.accent, "#000000", .52)); f.addColorStop(.4, mix(p.mid, "#000000", .64)); f.addColorStop(1, "#000000");
    g.fillStyle = f; g.fillRect(0, 0, w, h); g.globalCompositeOperation = "source-over";
  }

  /* The wall of a panel that stands upright, 720 by 2560: plain glass all the way, and on some pages a painting cut to its subject that goes over into it. */
  function upright(canvas, w, h, cls, plain, painting, cut, side, above, window) {
    var g = sheet(canvas, w, h), p = palette(cls), f, n, high = plain.naturalHeight - 24, from = (plain.naturalWidth - w) / 2;
    for (n = 0; n * high < h; n++) { g.save(); g.translate(0, (n % 2 ? n + 1 : n) * high); g.scale(1, n % 2 ? -1 : 1); g.drawImage(plain, from, 12, w, high, 0, 0, w, high); g.restore(); }      // turned over at each end, so no join shows
    if (painting) { g.fillStyle = "rgba(6,8,14,.45)"; g.fillRect(0, 0, w, h); }
    g.globalCompositeOperation = "color"; g.globalAlpha = painting ? .4 : .55; g.fillStyle = mix(p.mid, p.deep, .3); g.fillRect(0, 0, w, h);
    g.globalAlpha = 1;
    if (!painting || window) {
      var y = above + (window ? 680 : 1180);
      g.globalCompositeOperation = "color-dodge"; f = g.createRadialGradient(w / 2, y, 60, w / 2, y, 1250); f.addColorStop(0, mix(p.accent, "#000000", .52)); f.addColorStop(.4, mix(p.mid, "#000000", .64)); f.addColorStop(1, "#000000"); g.fillStyle = f; g.fillRect(0, 0, w, h);
    }
    g.globalCompositeOperation = "source-over";
    if (!painting) return;
    var over = document.createElement("canvas"), o, k = cut[1], top = above + cut[3] - cut[2] * k, end = above + Math.min(cut[4], cut[3] + (painting.naturalHeight - cut[2]) * k); over.width = w; over.height = h; o = over.getContext("2d"); o.imageSmoothingQuality = "high";
    o.drawImage(painting, side - cut[0] * k, top, painting.naturalWidth * k, painting.naturalHeight * k); o.globalCompositeOperation = "destination-in"; f = o.createLinearGradient(0, 0, 0, h);
    (cut[5] ? [[above + cut[5], 0], [above + cut[5] + 150, 1]] : top > 0 ? [[top, 0], [top + 90, 1]] : [[0, 1]]).concat([[end - 190, 1], [end, 0]]).forEach(function (s) { f.addColorStop(Math.max(0, Math.min(1, s[0] / h)), "rgba(0,0,0," + s[1] + ")"); }); o.fillStyle = f; o.fillRect(0, 0, w, h);
    g.drawImage(over, 0, 0);
  }

  /* A long bar of glass pieces, lit up to value; the pieces after that up to extra are half lit and carry a stroke across. */
  function bar(canvas, w, h, cls, value, extra, count) {
    var g = sheet(canvas, w, h), p = palette(cls), r = dice(count * 7 + 1), i, step = (w - 8) / count;
    g.fillStyle = "#06070a"; g.fillRect(0, 0, w, h);
    for (i = 0; i < count; i++) {
      var x = 4 + i * step, lean = i && i < count ? 5 : 0, next = i < count - 1 ? 5 : 0, pts = [[x + lean, 4], [x + step + next, 4], [x + step - next, h - 4], [x - lean, h - 4]];
      var here = value * count - i, soon = extra * count - i, tone = mix(p.accent, p.top, r() * .7);
      piece(g, pts, mix(p.deep, p.mid, r() * .5), .06, i + 1);
      if (soon > 0) { g.save(); g.beginPath(); g.rect(x - 6, 0, soon >= 1 ? step + 12 : step * soon + 6, h); g.clip(); piece(g, pts, p.mid, .42, i + 1); g.strokeStyle = "rgba(255,255,255,.34)"; g.lineWidth = 2; trace(g, pts); g.clip(); g.beginPath(); for (var k = -h; k < step + h; k += 11) { g.moveTo(x + k, h); g.lineTo(x + k + h * .6, 0); } g.stroke(); g.restore(); }
      if (here > 0) { g.save(); g.beginPath(); g.rect(x - 6, 0, here >= 1 ? step + 12 : step * here + 6, h); g.clip(); piece(g, pts, tone, .95, i + 1); g.restore(); }
      if (i) lead(g, [pts[0], pts[3]], 5, true);
    }
    var shine = g.createLinearGradient(0, 0, 0, h); shine.addColorStop(0, "rgba(255,255,255,.05)"); shine.addColorStop(.28, "rgba(255,255,255,.26)"); shine.addColorStop(.42, "rgba(255,255,255,0)"); shine.addColorStop(1, "rgba(0,0,0,.42)");
    g.fillStyle = shine; g.fillRect(0, 0, w, h);
    if (value > 0 && value < 1) { var v = 4 + value * (w - 8); g.fillStyle = "#fffbe8"; g.shadowColor = "#fff2c0"; g.shadowBlur = 12; g.fillRect(v - 2, 3, 4, h - 6); g.shadowBlur = 0; }
    lead(g, box(3, 3, w - 6, h - 6), 6);
  }

  /* A pointed window for the page buttons. */
  function lancet(canvas, w, h, cls, on, seed) {
    var g = sheet(canvas, w, h), p = palette(cls), r = dice(seed * 29 + 2), m = 5, pts = [], i;
    for (i = 0; i <= 20; i++) { var t = i / 20, x = t * 2 - 1; pts.push([m + t * (w - 2 * m), m + 26 * Math.pow(Math.abs(x), 1.7)]); }
    pts.push([w - m, h - m], [m, h - m]);
    g.save(); trace(g, pts); g.clip();
    cut(w, h, 46, seed + 40).forEach(function (q) {
      var k = q.points.split(" ").map(function (c) { return c.split(",").map(Number); });
      piece(g, k, on ? mix(mix(p.mid, p.top, r() * .6), p.deep, q.y / h * .55) : mix(p.deep, p.mid, r() * .6), on ? .62 + r() * .25 : .1 + r() * .1, seed + q.x);
      trace(g, k); g.strokeStyle = "#07080b"; g.lineWidth = 3.5; g.stroke();
    });
    var f = g.createLinearGradient(0, 0, 0, h); f.addColorStop(.42, "rgba(5,6,9,0)"); f.addColorStop(.8, "rgba(5,6,9,.88)"); g.fillStyle = f; g.fillRect(0, 0, w, h); g.restore();
    lead(g, pts, 9);
    if (on) { g.save(); trace(g, pts); g.strokeStyle = p.accent; g.lineWidth = 3; g.shadowColor = p.accent; g.shadowBlur = 12; g.stroke(); g.restore(); }
  }

  // A small slip of leaded glass with its corners cut, like the corners of the frames. Dark where figures stand on it.
  function slip(canvas, w, h, cls, on, seed, dark) {
    var g = sheet(canvas, w, h), p = palette(cls), r = dice(seed * 31 + 3), m = 4, c = Math.min(14, h * .24), pts = [[m + c, m], [w - m - c, m], [w - m, m + c], [w - m, h - m - c], [w - m - c, h - m], [m + c, h - m], [m, h - m - c], [m, m + c]];
    g.save(); trace(g, pts); g.clip(); g.fillStyle = "#0b0e13"; g.fillRect(0, 0, w, h);
    cut(w, h, dark ? 58 : 44, seed + 40).forEach(function (q) {
      var k = q.points.split(" ").map(function (c) { return c.split(",").map(Number); });
      piece(g, k, on ? mix(mix(p.mid, p.top, r() * .5), p.deep, .25) : mix(p.deep, p.mid, r() * .6), on ? .6 + r() * .2 : dark ? .05 + r() * .05 : .16 + r() * .12, seed + q.x);
      trace(g, k); g.strokeStyle = "#07080b"; g.lineWidth = 3; g.stroke();
    });
    g.fillStyle = on ? "rgba(5,6,9,.34)" : dark ? "rgba(5,6,9,.6)" : "rgba(5,6,9,.42)"; g.fillRect(0, 0, w, h); g.restore();
    lead(g, pts, 7);
    if (on || dark) { g.save(); trace(g, pts); g.strokeStyle = p.accent; g.lineWidth = on ? 3 : 2; if (on) { g.shadowColor = p.accent; g.shadowBlur = 9; } g.stroke(); g.restore(); }
  }

  return { slip: slip, accent: accent, palette: palette, parts: parts, cracks: cracks, rest: rest, frame: frame, classWindow: classWindow, zone: zone, wall: wall, upright: upright, pane: pane, bar: bar, lancet: lancet, mix: mix };
})();
