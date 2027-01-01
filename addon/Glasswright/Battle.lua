-- Glasswright: the battleground you are in. Who holds what, the score, where your team is, and everybody's figures once it is over.
-- All of it is what the game tells any add-on. It hides everybody's kills, damage and healing until the match has ended, and the words
-- of its announcements too, so what happened last is worked out from what changed.
local ADDON, LL = ...
local Num, Text, True, Ask = LL.Num, LL.Text, LL.True, LL.Ask
local floor, min, max = math.floor, math.min, math.max

-- The four of Forever, by the number of the place: a short name, its map, how long a base takes to fall, and the numbers of the game's own counters.
local PLACES = {
  [489] = { kind = "wsg", map = 1460, take = 60, caps = { A = 1891, H = 1892 } },
  [529] = { kind = "ab", map = 1461, take = 61, bar = 7467 },
  [2997] = { kind = "dk", map = 2524, take = 60, bar = 7467, row = 7860 },
  [30] = { kind = "av", map = 1459, take = 301 },
}
-- A place on the map has one picture for each way it can stand: "A" and "H" hold it, "a" and "h" are taking it, "0" is nobody's.
local PICTURES = {}
local function pictures(what, none, a, A, h, H)
  for state, n in pairs({ ["0"] = none, a = a, A = A, h = h, H = H }) do if n then PICTURES[n] = { what, state } end end
end
pictures("grave", 8, 4, 15, 14, 13)
pictures("tower", nil, 9, 11, 12, 10)
for _, first in ipairs({ 16, 21, 26, 31, 36, 136, 141, 146, 151 }) do pictures("base", first, first + 1, first + 2, first + 3, first + 4) end
pictures("base", 207, 208, 205, 209, 206)
pictures("base", 212, 213, 210, 214, 211)
pictures("base", 217, 218, 215, 219, 216)
local FALLEN = { [1352] = true, [1355] = true, [1380] = true, [1389] = true, [1362] = true, [1377] = true, [1405] = true, [1528] = true }      -- towers that have burned down, by the number of the mark

local fight                               -- the match you are in; nil outside one
local function book() GlasswrightDB = GlasswrightDB or {} return GlasswrightDB end
local function other(side) return side == "A" and "H" or "A" end
local function kills() return Num((Ask(GetPVPSessionStats))) end
local function told(what, who, name)      -- what happened last: the newest six
  local l = fight.late
  l[#l + 1] = { time(), what, who, name }
  if #l > 6 then table.remove(l, 1) end
end
-- What the game gave in this match and what it kept back, for the record below: "yes" once it has, "hidden" if it only ever hid it.
local function note(what, v)
  local g = fight.got
  if LL.Hidden(v) then g[what] = g[what] or "hidden" elseif v ~= nil and v ~= false and v ~= "" then g[what] = "yes" end
  return v
end
-- Each piece on its own: one that the game refuses is left out, the rest goes on, and the record says what it was.
local function piece(what, fn, ...)
  local r = { pcall(fn, ...) }
  if r[1] then return unpack(r, 2, 4) end
  if fight then fight.slips[what] = Text(r[2]):sub(1, 120) end
end
local function widget(fn, id) return C_UIWidgetManager and Ask(C_UIWidgetManager[fn], id) or nil end

-- ------------------------------------------------------------------ going in and out
function LL.EnterBattle()
  local _, kind = Ask(IsInInstance)
  local name, _, _, _, _, _, _, map = Ask(GetInstanceInfo)
  map = Num(map)
  if Text(kind) ~= "pvp" or not map then
    if fight then LL.KeepBattle() fight = nil book().battle = nil end
    for _, part in ipairs({ "V", "U", "X" }) do LL.Want(part, 0.3) end
    return
  end
  if fight and fight.number == map then return end
  local at, side = PLACES[map] or { kind = "other", take = 60 }, Num((Ask(GetBattlefieldArenaFaction)))
  fight = { number = map, kind = at.kind, at = at, name = Text(name), late = {}, was = {}, got = {}, slips = {}, odd = {}, most = 0, till = {}, free = {}, names = {}, deaths = 0, hk = kills(),
    side = side == 1 and "A" or side == 0 and "H" or Text((Ask(UnitFactionGroup, "player"))) == "Alliance" and "A" or "H", first = true }
  local kept = book().battle               -- the interface was reloaded in the middle of it
  if kept and kept.number == map and time() - (kept.seen or 0) < 120 then fight.deaths, fight.hk, fight.start, fight.wave = kept.deaths or 0, kept.hk or fight.hk, kept.start, kept.wave
    fight.got, fight.slips, fight.odd, fight.most, fight.kept = kept.got or {}, kept.slips or {}, kept.odd or {}, kept.most or 0, kept.kept
  end
  book().battle = { number = map }
  LL.Want("V", 0.3, true) LL.Want("U", 0.5, true)
end

-- Where the match is: 1 and 2 are before the start, 3 is the match, 5 is over.
local function stage()
  local s = Num(note("match state", (Ask(C_PvP and C_PvP.GetActiveMatchState))))
  if fight.ended then return "over" end
  return (s == 4 or s == 5) and "over" or (s == 1 or s == 2) and "wait" or "live"
end
local function begun(now)
  local f = fight
  if f.stage == "live" and not f.start then
    local gone = Num(note("match clock", (Ask(C_PvP and C_PvP.GetActiveMatchDuration))))
    f.start = f.gates and math.abs(f.gates - now) < 5 and f.gates or gone and now - floor(gone) or nil
  end
end

-- ------------------------------------------------------------------ who holds what
local function places(now)
  local f, out, odd = fight, {}, 0
  local ids = f.map and Ask(C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap, f.map)
  note("places", ids)
  for _ in pairs(f.odd) do odd = odd + 1 end
  for _, id in ipairs(type(ids) == "table" and not LL.Hidden(ids) and ids or {}) do
    local p = not LL.Hidden(id) and Ask(C_AreaPoiInfo.GetAreaPOIInfo, f.map, id)
    if LL.Hidden(p) then p = nil end
    local name = type(p) == "table" and Text(p.name) or ""
    local is = name ~= "" and PICTURES[Num(p.textureIndex) or 0] or nil
    if name ~= "" and FALLEN[id] then is = { "tower", "x" } end
    local picture = name ~= "" and Num(p.textureIndex)
    if picture and (not is or is[2] == "0") and not f.odd[name .. " " .. picture] and odd < 12 then f.odd[name .. " " .. picture] = true odd = odd + 1 end      -- to learn the numbers we don't know
    local before = f.was[name]
    if not is and before then is = { before[1], "?" } end        -- one that was there a moment ago: better no word on it than a wrong one
    local x, y
    if is and not LL.Hidden(p.position) and type(p.position) == "table" then x, y = Ask(p.position.GetXY, p.position) end
    x, y = Num(x), Num(y)
    if x and y then
      local state = is[2]
      if not before or before[2] ~= state then
        local taking = state == "a" or state == "h"
        f.till[name] = taking and before and not f.first and now + f.at.take or nil       -- one under way when you came in: nobody can say how long it has left
        if before and not f.first and state ~= "?" and before[2] ~= "?" then
          if taking then told("attack", state:upper(), name)
          elseif state == "x" then told("down", "", name)
          elseif state ~= "0" then told(before[3] == state and "kept" or "took", state, name) end
        end
        f.was[name] = { is[1], state, (taking or state == "?") and before and before[3] or state }
      end
      out[#out + 1] = { name, x, y, state, f.till[name] or "", is[1], y < 0.5 and "A" or "H" }        -- Alterac's Alliance has the north
    end
  end
  return out
end

-- The flags: who has one and since when. The game doesn't tell one on the ground from one at home, so that is only "free".
local function flag(whose, holder, now)
  local f = fight
  local before = f.free[whose]
  if not before then f.free[whose] = { holder = holder } return end
  if before.holder == holder then
    if holder and before.by == "" and f.grab and now - f.grab[1] < 4 and f.grab[2] == holder then before.by = f.grab[3] end
    return
  end
  if holder then
    local by = f.grab and now - f.grab[1] < 4 and f.grab[2] == holder and f.grab[3] or ""
    f.free[whose] = { holder = holder, since = now, by = by }
    note("a flag taken", true)
    told("flag", holder, whose == "N" and "N" or "")
  else
    f.free[whose] = {}
    told("free", before.holder, whose == "N" and "N" or "")
  end
end
local function score(now)
  local f = fight
  local s
  if f.at.bar then
    local w = widget("GetDoubleStatusBarWidgetVisualizationInfo", f.at.bar)
    local a, h, top = w and Num(note("score", w.leftBarValue)), w and Num(w.rightBarValue), w and Num(w.leftBarMax)
    if a and h and top and top > 0 then s = { a, h, top } end
  elseif f.at.caps then
    s = {}
    for i, side in ipairs({ "A", "H" }) do
      local w = widget("GetIconAndTextWidgetVisualizationInfo", f.at.caps[side])
      local n, top = (w and Text(note("score", w.text)) or ""):match("(%d+)%s*/%s*(%d+)")
      if not n then s = nil break end
      s[i], s[3] = tonumber(n), tonumber(top)
      local state = Num(note("who has a flag", w.state))
      if state then flag(other(side), state == 2 and side or nil, now) end
    end
  end
  if f.at.row then
    local w, has = widget("GetDoubleStateIconRowVisualizationInfo", f.at.row), nil
    for side, list in pairs({ A = w and w.leftIcons, H = w and w.rightIcons }) do
      for _, i in ipairs(type(list) == "table" and list or {}) do if not LL.Hidden(i.state2Tooltip) and Text(i.state2Tooltip) == "" and Num(i.iconState) == 1 then has = side end end      -- the one without a second line is the flag
    end
    if w then note("who has a flag", w.leftIcons) flag("N", has, now) end
  end
  if s and f.score and not f.first then
    for i, side in ipairs({ "A", "H" }) do if f.at.caps and s[i] > f.score[i] or f.at.row and s[i] - f.score[i] > 50 then told("score", side, "") end end
  end
  f.score = s or f.score
  return f.score
end

-- ------------------------------------------------------------------ the blocks
-- "V": the match. What kind, its name, "wait", "live" or "over", your side, when it began or will, one moment at which the dead came or come back, 1 if the
-- game says so for you now, your honour kills and deaths, then two left empty, the winner, and how long it took. Then "point": a name, where it is,
-- how it stands, until when, what it is, and whose ground; "flag": whose, "away" or "free", by whom, on which side, since when; "foe": a class and how many;
-- "late": when, what happened, who did it, and where.
function LL.builders.V()
  local f = fight
  if not f then return LL.SetBlock("V", {}) end
  local now = time()
  f.map = f.at.map or Num((Ask(C_Map and C_Map.GetBestMapForUnit, "player"))) or f.map
  f.stage = piece("stage", stage) or "live"
  piece("clock", begun, now)
  if f.stage == "over" and not f.won then
    local w = Num(note("winner", (Ask(C_PvP and C_PvP.GetActiveMatchWinner))))
    if w == nil then w = f.ended end
    if w == 0 or w == 1 then told("won", w == 1 and "A" or "H", "") end
    f.won, f.took = w == 1 and "A" or w == 0 and "H" or w and "draw" or "", f.start and now - f.start or ""
    LL.Want("X", 0.5, true)
  end
  local all = piece("places", places, now) or {}
  piece("score", score, now)
  local dead = True(Ask(UnitIsDeadOrGhost, "player"))
  local left = dead and Num(note("respawn", (Ask(GetAreaSpiritHealerTime)))) or 0
  if left > 0 then
    local wave = now + left + 0.5                 -- the game counts in whole seconds
    if not f.sure or math.abs(wave - (f.wave or 0)) > 1 then f.wave = wave end
  end
  f.sure = dead and left > 0
  local hk = kills()
  note("honour kills", hk)
  if hk and not f.hk then f.hk = hk end
  local out = { LL.Row(f.kind, f.name, f.stage, f.side, f.stage == "wait" and (f.gates or "") or f.start or "", f.wave or f.start and f.start + 33 or "", f.sure and 1 or 0,
    hk and f.hk and max(0, hk - f.hk) or "", f.deaths, "", "", f.map or "", f.won or "", f.took or "") }
  for _, p in ipairs(all) do out[#out + 1] = LL.Row("point", p[1], ("%.4f"):format(p[2]), ("%.4f"):format(p[3]), p[4], p[5], p[6], p[7]) end
  for _, whose in ipairs({ "A", "H", "N" }) do
    local o = f.free[whose]
    if o then out[#out + 1] = LL.Row("flag", whose, o.holder and "away" or "free", o.by or "", o.holder or "", o.since or "") end
  end
  local foes = {}
  for class, n in pairs(f.foes or {}) do foes[#foes + 1] = { class, n } end
  table.sort(foes, function(p, q) return p[1] < q[1] end)
  for _, c in ipairs(foes) do out[#out + 1] = LL.Row("foe", c[1], c[2]) end
  for _, l in ipairs(f.late) do out[#out + 1] = LL.Row("late", l[1], l[2], l[3], l[4]) end
  f.first = nil
  local keep = book().battle
  if keep then keep.seen, keep.deaths, keep.hk, keep.start, keep.wave, keep.got, keep.slips, keep.odd, keep.most, keep.kept = now, f.deaths, f.hk, f.start, f.wave, f.got, f.slips, f.odd, f.most, f.kept end
  LL.SetBlock("V", out, true)
end

-- "U": what changes all the time, so it is short. The map's number; "score": Alliance, Horde, and what wins; "alive": how many of your team, of how many;
-- "flag": whose, and where; "team": where everybody else is, four letters each, two across and two down, counted in nineties from "#".
local function two(v) v = max(0, min(8099, floor(v * 8099 + 0.5))) return string.char(35 + floor(v / 90), 35 + v % 90) end
function LL.builders.U()
  local f = fight
  if not f then return LL.SetBlock("U", {}) end
  local map = f.map or f.at.map
  local out, alive, all, team, unsure = { LL.Row(map) }, 0, 0, {}, false
  local s = piece("score", score, time())
  if s then out[#out + 1] = LL.Row("score", s[1], s[2], s[3]) end
  piece("team", function() for i = 1, min(40, Num((Ask(GetNumGroupMembers))) or 0) do
    local who = "raid" .. i
    if True(Ask(UnitExists, who)) then
      all = all + 1
      local gone = Ask(UnitIsDeadOrGhost, who)
      local dead = True(gone)
      if LL.Hidden(gone) then unsure = true end
      if not dead then alive = alive + 1 end
      if map and not dead and not True(Ask(UnitIsUnit, who, "player")) and f.stage ~= "over" then
        local p = Ask(C_Map and C_Map.GetPlayerMapPosition, map, who)
        local x, y
        if type(p) == "table" then x, y = Ask(p.GetXY, p) end
        if x ~= nil and LL.Hidden(x) then note("team places", x) end
        x, y = Num(x), Num(y)
        if x and y and (x ~= 0 or y ~= 0) then note("team places", true) team[#team + 1] = two(x) .. two(y) end
      end
    end
  end end)
  f.most = max(f.most, #team)
  if all > 0 and not unsure then note("team alive", true) out[#out + 1] = LL.Row("alive", alive, all) end
  local horde = Num((Ask(GetFileIDFromPath, "Interface\\WorldStateFrame\\HordeFlag")))
  piece("flags", function() for i = 1, map and Num((Ask(GetNumBattlefieldFlagPositions))) or 0 do
    local x, y, picture = Ask(C_PvP and C_PvP.GetBattlefieldFlagPosition, i, map)
    if LL.Hidden(x) then note("flag places", x) end
    x, y, picture = Num(x), Num(y), Num(picture)
    if x and y and (x ~= 0 or y ~= 0) then
      note("flag places", true)
      local away = f.free.A and f.free.A.holder and "A" or "H"
      if f.free.A and f.free.A.holder and f.free.H and f.free.H.holder and picture and horde then away = picture == horde and "H" or "A" end
      out[#out + 1] = LL.Row("flag", f.at.caps and away or "N", ("%.4f"):format(x), ("%.4f"):format(y))
    end
  end end)
  if #team > 0 then out[#out + 1] = LL.Row("team", table.concat(team)) end
  LL.SetBlock("U", out, true)
end

-- Everybody in the match, as far as the game says: names, classes and sides always, the figures only once it is over.
local function everybody(each)
  for i = 1, Num((Ask(GetNumBattlefieldScores))) or 0 do
    local p = Ask(C_PvP and C_PvP.GetScoreInfo, i)
    if not LL.Hidden(p) and type(p) == "table" then
      local side = Num(p.faction)
      if side == 0 or side == 1 then each(p, side == 1 and "A" or "H", Text(p.name):gsub("%-.*$", "")) end
    end
  end
end
local function roll()
  local foes, names = {}, {}
  everybody(function(p, side, name)
    if name ~= "" then names[name] = side end
    local class = Text(p.classToken)
    if side ~= fight.side and class ~= "" then foes[class] = (foes[class] or 0) + 1 end
  end)
  if next(names) then note("who is against you", next(foes)) fight.foes, fight.names = foes, names end
end

-- "X": the table at the end. Your honour; then for each player a name, class, side, kills, deaths, honour kills, damage, healing, what they did for the match, and 1 if it is you.
function LL.builders.X()
  local f = fight
  if not f or f.stage ~= "over" then return LL.SetBlock("X", {}) end
  local out, mine, open = { "" }, "", false
  local me = Text((Ask(UnitName, "player")))
  piece("end table", everybody, function(p, side, name)
    local goals
    note("end table", p.killingBlows)
    for _, s in ipairs(not LL.Hidden(p.stats) and type(p.stats) == "table" and p.stats or {}) do local v = Num(s.pvpStatValue) if v then goals = (goals or 0) + v end end
    local own = name == me and side == f.side
    if own then mine = Num(p.honorGained) or "" f.table = Num(p.honorableKills) end
    if Num(p.killingBlows) then open = true end
    out[#out + 1] = LL.Row(name, Text(p.classToken), side, Num(p.killingBlows) or "", Num(p.deaths) or "", Num(p.honorableKills) or "", Num(p.damageDone) or "", Num(p.healingDone) or "", goals or "", own and 1 or 0)
  end)
  f.asked = (f.asked or 0) + 1
  if not open then                         -- the figures come a moment after the end, if they come at all
    LL.KeepBattle()
    if f.asked < 40 then Ask(RequestBattlefieldScoreData) LL.Want("X", 1.5, true) end
    return
  end
  if f.asked < 4 then LL.Want("X", 2, true) end      -- the last of them may still be on the way
  out[1] = LL.Row(mine, f.name)
  LL.SetBlock("X", out, true)
  LL.KeepBattle()
end

-- ------------------------------------------------------------------ when it is looked at
local looked, asked = 0, 0
function LL.WatchBattle()
  if not fight or GetTime() - looked < 1 then return end
  looked = GetTime()
  fight.beat = not fight.beat
  LL.Want("V", 0, true)
  if fight.beat then LL.Want("U", 0, true) end
  if looked - asked >= 10 then asked = looked Ask(RequestBattlefieldScoreData) piece("who is against you", roll) end
end
function LL.BattleDeath() if fight and fight.stage ~= "over" then fight.deaths = fight.deaths + 1 LL.Want("V", 0, true) end end

LL.battleEvents = {
  AREA_POIS_UPDATED = function() if fight then LL.Want("V", 0, true) end end,
  PVP_MATCH_COMPLETE = function(won) if fight then fight.ended = Num(won) or -1 Ask(RequestBattlefieldScoreData) LL.Want("V", 0, true) end end,
  START_TIMER = function(kind, left) if fight and Num(kind) == 0 and Num(left) then fight.gates = time() + floor(Num(left) + 0.5) LL.Want("V", 0, true) end end,
}
-- The game's "blocked" popup never comes from reading, and this is all reading. Should one ever name this add-on in a match, the record has it.
local function blocked(who, what) if fight and Text(who) == ADDON then fight.slips.blocked = Text(what):sub(1, 120) end end
LL.battleEvents.ADDON_ACTION_BLOCKED, LL.battleEvents.ADDON_ACTION_FORBIDDEN = blocked, blocked
-- Who picked a flag up is only in the announcement, and the game may hide that.
local function announced(side)
  return function(words)
    if not fight then return end
    note("announcements", words)
    if Text(words) == "" then return end
    for name, of in pairs(fight.names) do if of == side and #name > 2 and Text(words):find(name, 1, true) then note("carrier's name", true) fight.grab = { time(), side, name } return LL.Want("V", 0.2, true) end end
  end
end
LL.battleEvents.CHAT_MSG_BG_SYSTEM_ALLIANCE, LL.battleEvents.CHAT_MSG_BG_SYSTEM_HORDE = announced("A"), announced("H")

-- ------------------------------------------------------------------ the record
-- What the game gave in each of the last five matches, kept with this add-on's settings on this PC. Nobody's name is in it. /glasswright battle prints the newest.
local PARTS = { "match state", "match clock", "score", "places", "who has a flag", "flag places", "announcements", "carrier's name", "team places", "team alive", "respawn", "honour kills", "who is against you", "winner", "end table" }
function LL.KeepBattle()
  local f, db = fight, book()
  if not f then return end
  local got, slips, odd = {}, {}, {}
  for _, what in ipairs(PARTS) do got[#got + 1] = what .. " " .. (f.got[what] or "no") end
  for what, err in pairs(f.slips) do slips[#slips + 1] = what .. ": " .. err end
  for what in pairs(f.odd) do odd[#odd + 1] = what end
  table.sort(slips) table.sort(odd)
  local version, build = Ask(GetBuildInfo)
  local hk = kills()
  local r = { at = f.kept and f.kept.at or time(), place = f.name, glasswright = LL.VERSION, game = Text(version) .. " " .. Text(build), stage = f.stage or "", minutes = f.start and floor((time() - f.start) / 60) or "", got = got,
    dots = f.most, kills = { hk and f.hk and hk - f.hk or "", f.table or "" }, slips = slips, pictures = odd }
  db.battles = type(db.battles) == "table" and db.battles or {}
  if f.kept and db.battles[#db.battles] and db.battles[#db.battles].at == f.kept.at then db.battles[#db.battles] = r else db.battles[#db.battles + 1] = r end
  while #db.battles > 5 do table.remove(db.battles, 1) end
  f.kept = { at = r.at }
end
function LL.BattleWords()
  LL.KeepBattle()
  local all = book().battles
  local r = type(all) == "table" and all[#all]
  if not r then return { "no battleground yet." } end
  local yes, no, hid = {}, {}, {}
  for _, line in ipairs(r.got) do
    local what, how = line:match("^(.*) (%a+)$")
    local to = how == "yes" and yes or how == "hidden" and hid or no
    to[#to + 1] = what
  end
  local function list(t) return #t > 0 and table.concat(t, ", ") or "nothing" end
  return { ("%s, %s, version %s, game %s, %s minutes."):format(r.place, date and date("%d %b %Y %H:%M", r.at) or r.at, r.glasswright, r.game, r.minutes),
    "got " .. list(yes) .. ".", "hidden " .. list(hid) .. ". Not seen " .. list(no) .. ".",
    ("most team dots %s, honour kills %s counted and %s in the table."):format(r.dots, r.kills[1] == "" and "none" or r.kills[1], r.kills[2] == "" and "none" or r.kills[2]),
    "picture numbers " .. list(r.pictures) .. ". Faults " .. list(r.slips) .. "." }
end
