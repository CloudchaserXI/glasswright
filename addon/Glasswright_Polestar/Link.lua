-- Glasswright: Polestar link. Copyright (C) 2026 CloudchaserXI. Licensed under the GNU GPL, version 3 only (see LICENSE).
--
-- Once a second, reads where Polestar's arrow is pointing, and in each new zone who offers what there, and passes both
-- to Glasswright. It changes nothing in Polestar, unless you use the optional Touch buttons to point its arrow. Nav, Codex
-- and Engine are Polestar's own internals and may change with an update; if they do, Glasswright shows no guide or no
-- townsfolk and its Connection page says so.
local last, placesFor, tries, again, told = nil, nil, 0, 0, nil

local function polestar(part) return type(Polestar) == "table" and Polestar[part] or nil end
local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a = pcall(fn, ...)
  if ok then return a end
end
local function share(x, y)                                     -- Polestar uses 0 to 100
  x, y = tonumber(x), tonumber(y)
  if not (x and y) then return nil end
  if x > 1 or y > 1 then x, y = x / 100, y / 100 end
  return x, y
end

-- Some of Polestar's places are written for an older drawing of the map (f is "e"), and it can turn them into the present one.
local function spot(map, s)
  local x, y = tonumber(s.x or s[2]), tonumber(s.y or s[3])
  local maps = s.f == "e" and x and y and polestar("Compat")
  if type(maps) == "table" and type(maps.MapToWorld) == "function" and type(maps.WorldToMap) == "function" then
    local ok, land, a, b = pcall(maps.MapToWorld, map, x, y, s.f)
    if ok and land then
      local fine, mx, my = pcall(maps.WorldToMap, land, a, b, map)
      if fine and mx and my and mx >= 0 and my >= 0 and mx <= 100 and my <= 100 then return mx / 100, my / 100 end
    end
  end
  return share(x, y)
end

local function target()
  local nav = polestar("Nav")
  local t = nav and ask(nav.GetTarget)
  if type(t) ~= "table" then return nil end
  local map = tonumber(t.map)
  local x, y = spot(map, t)
  if not (map and x and y) then return nil end
  return { name = "Polestar", map = map, x = x, y = y, label = t.label, quest = tonumber(t.quest) }
end

local ROLES = { "repair", "innkeeper", "banker", "auctioneer", "flightmaster", "stablemaster", "weapon", "trainer", "vendor" }
local CLASSES = { "druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior" }
local function othersOnly(title)                               -- a class trainer who teaches only some other class
  title = type(title) == "string" and title:lower() or ""
  local mine = (select(2, UnitClass("player")) or ""):lower()
  for _, class in ipairs(CLASSES) do if title:find("^" .. class) then return class ~= mine end end
  return false
end
-- Work that takes a while is done a little each frame: whoever does it calls pause() as they go.
local SLICE = 2                                                -- milliseconds a frame
local began, spent, steps = 0, 0, 0
local function pause()
  if not coroutine.running() then return end
  local clock = debugprofilestop
  steps = steps + 1
  if clock then
    local used = clock() - began
    if used < SLICE then return end
    spent = spent + used
  elseif steps % 40 ~= 0 then return end
  coroutine.yield()
end
local function work()                                          -- the same for Polestar's route planner, which wants to know the time it has used
  pause()
  return spent + (debugprofilestop and debugprofilestop() - began or 0)
end

-- Who does what, everywhere: Polestar is asked once for each trade, and what it says is kept. When it draws up a list anew
-- (some people only trade once you have done a quest for them), so do we.
local books = {}
local function world(s)
  local maps = polestar("Compat")
  if type(maps) ~= "table" or type(maps.MapToWorld) ~= "function" then return nil end
  return maps.MapToWorld(s.map or s[1], s.x or s[2], s.y or s[3], s.f)
end
-- Polestar's menu of nearby services sends nobody to these, though they may well stand on the map: a shop both sides share that is
-- on the other side's ground, a rare trader who roams, and the two caravan traders of Desolace.
local CAPITALS = { [1453] = "A", [1455] = "A", [1457] = "A", [1454] = "H", [1456] = "H", [1458] = "H" }
local function theirs(shared, side, map, c, wx, wy)
  if not shared then return false end
  if CAPITALS[map] and CAPITALS[map] ~= side then return true end
  local nav = polestar("Nav")
  local danger = type(nav) == "table" and nav.danger
  return type(danger) == "table" and ask(danger.NearEnemyGround, c, wx, wy, side == "A" and "Alliance" or "Horde") and true or false
end
local function roams(id, npc, stands)
  if id == 12245 or id == 12246 then return true end
  if not (npc.rare or npc.rareSpawn) then return false end
  local n, a, b, land = 0, 0, 0, nil
  for _, e in ipairs(stands) do
    if e.c then
      if land and land ~= e.c then return true end
      land, n, a, b = e.c, n + 1, a + e.wx, b + e.wy
    end
  end
  for _, e in ipairs(stands) do if e.c and (e.wx - a / n) ^ 2 + (e.wy - b / n) ^ 2 > 10000 then return true end end
  return false
end
local function book(role)
  local codex, kept = polestar("Codex"), books[role]
  if role == "mailbox" then
    if kept and #kept > 0 or type(codex.Each) ~= "function" or type(codex.Object) ~= "function" then return kept or {} end
    local side, list = UnitFactionGroup("player") == "Alliance" and "A" or "H", {}
    local ids = {}
    codex.Each("object", function(id) ids[#ids + 1] = id end)
    for _, id in ipairs(ids) do
      pause()
      local o = codex.Object(id)
      if o and o.mailbox and o.faction and o.faction:find(side, 1, true) then
        for _, s in ipairs(o.spawns or {}) do
          local c, wx, wy = world(s)
          if c and not theirs(o.faction == "AH", side, s.map, c, wx, wy) then list[#list + 1] = { id = id, map = s.map, z = s.z, c = c, wx = wx, wy = wy, name = "" } end
          pause()
        end
      end
    end
    books[role] = list
    return list
  end
  local ids = codex.WithRole(role)
  if kept and kept.ids == ids then return kept end
  local side, list = UnitFactionGroup("player") == "Alliance" and "A" or "H", { ids = ids }
  pause()
  for _, id in ipairs(ids or {}) do
    local npc = codex.Npc(id)
    local f = type(npc) == "table" and (npc.faction or "")
    -- neutral townsfolk have no side written down, and serve both
    if f and (f == "" or f:find(side, 1, true)) and (npc.instance or "") == "" then
      local stands = {}
      for _, s in ipairs(npc.spawns or {}) do
        local c, wx, wy = world(s)
        stands[#stands + 1] = { id = id, name = npc.name or "", sub = npc.subName, map = s.map or s[1], x = s.x or s[2], y = s.y or s[3], f = s.f, z = s.z, c = c, wx = wx, wy = wy,
          shut = f == "" and npc.faction ~= nil or c and theirs(f == "AH", side, s.map or s[1], c, wx, wy) }
        pause()
      end
      local off = roams(id, npc, stands)
      for _, e in ipairs(stands) do e.shut = e.shut or off list[#list + 1] = e end
    end
    pause()
  end
  books[role] = list
  return list
end
local function places(map)
  local list, seen = {}, {}
  for _, role in ipairs(ROLES) do
    for i, s in ipairs(book(role)) do
      if s.map == map and not seen[s.id] and #list < 250 and not (role == "trainer" and othersOnly(s.sub)) then      -- one row a person, under the handiest thing they do
        local x, y = spot(map, s)
        if x then seen[s.id] = true list[#list + 1] = { role, s.name, s.sub, x, y } end
        pause()
      elseif i % 64 == 0 then pause() end
    end
  end
  return list
end

local function version()
  local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  return ask(get, "Polestar", "Version") or ""
end
-- Is everything this link reads still where it was?
local function fine()
  local nav, codex = polestar("Nav"), polestar("Codex")
  return type(nav) == "table" and type(nav.GetTarget) == "function" and type(codex) == "table" and type(codex.WithRole) == "function" and type(codex.Npc) == "function"
end

-- For the optional Touch buttons: does what Polestar's own menu of nearby services does, or gives the arrow back to its guide.
local SERVICE = { repair = "repair", vendor = "vendor", auctioneer = "auction", innkeeper = "innkeeper", ["class trainer"] = "class", ["stable master"] = "stable", mailbox = "mailbox", bank = "bank" }
local function services()
  local nav = polestar("Nav")
  local menu = type(nav) == "table" and nav.nearby
  return type(menu) == "table" and type(menu.Find) == "function" and type(menu.Go) == "function" and menu or nil
end
local function guiding(what)
  local nav, menu = polestar("Nav"), services()
  if what == "back" then return type(nav) == "table" and (nav.ReleaseTarget or nav.ClearTarget) or nil end
  return menu and SERVICE[what] and function() return menu.Go(SERVICE[what]) and (menu.Find(SERVICE[what])) or nil end or nil
end

-- What each of those buttons would lead to, by the rules of that same menu: of the six nearest it takes the quickest to reach
-- without the Hearthstone, and turns to the stone only for a trip of three minutes or more that it shortens by at least two. The
-- menu works that out in one go and holds up the game while it does, so the same is done here with Polestar's route planner,
-- one button at a time and a little each frame. Never in a fight or on a flight, and again only after a new zone, some
-- distance, or a change to the Hearthstone.
local WAYS = { "repair", "vendor", "auctioneer", "innkeeper", "class trainer", "stable master", "mailbox", "bank" }
local TRADE = { ["stable master"] = "stablemaster", bank = "banker" }
local MOVED, JUMPED, AGAIN, TIMED, STEP = 60, 500, 30, 6, 7      -- yards, yards, seconds, places, yards a second on foot
local found, asked, shown, waitFor, job, stone, zone, entered = {}, {}, "", 0, nil, nil, nil, 0
local function keep(what, r)
  if type(r) ~= "table" then r = {} end
  -- the place in the world itself: its spot on the map may be written for an older drawing of that map
  found[what] = tonumber(r.map) and tonumber(r.c) and tonumber(r.wx) and tonumber(r.wy) and { what, tonumber(r.map), tonumber(r.c), tonumber(r.wx), tonumber(r.wy), r.via == "hearth" } or nil
end
local function tell()
  local list, key = {}, {}
  for _, what in ipairs(WAYS) do
    local w = found[what]
    if w then list[#list + 1] = w key[#key + 1] = table.concat({ w[1], w[2], w[3], w[4], w[5], tostring(w[6]) }, "|") end
  end
  key = table.concat(key, "\n")
  if key ~= shown then shown = key Glasswright.SetWays(list) end
end
local function stoneNow()                                      -- where the Hearthstone goes, and whether it is ready
  local start, lasts = 0, 0
  if C_Container and C_Container.GetItemCooldown then
    local ok, s, d = pcall(C_Container.GetItemCooldown, 6948)
    if ok then start, lasts = tonumber(s) or 0, tonumber(d) or 0 end
  end
  return tostring(ask(GetBindLocation)) .. (lasts > 60 and start + lasts > GetTime() and " later" or " ready")
end
local function near(list, c, a, b, skip)                       -- the ones worth timing: on this side of the sea first, then by distance
  local nearest, best = {}, {}
  for i, e in ipairs(list) do
    if e.c and not e.shut and not skip[e.id] then
      local away, group, had = (e.wx - a) ^ 2 + (e.wy - b) ^ 2, e.c == c and 1 or 2, nearest[e.id]
      local twice = had and had.e.map ~= e.map and had.e.c == e.c and (e.wx - had.e.wx) ^ 2 + (e.wy - had.e.wy) ^ 2 <= 2500      -- one person drawn on two maps: the first counts
      if not twice and (not had or group < had.group or group == had.group and away < had.away) then nearest[e.id] = { e = e, group = group, away = away } end
    end
    if i % 64 == 0 then pause() end
  end
  local function before(p, q)
    if p.group ~= q.group then return p.group < q.group end
    if p.away ~= q.away then return p.away < q.away end
    return p.e.id < q.e.id
  end
  local n = 0
  for _, had in pairs(nearest) do
    local at = #best + 1
    while at > 1 and before(had, best[at - 1]) do at = at - 1 end
    if at <= TIMED then table.insert(best, at, had) best[TIMED + 1] = nil end
    n = n + 1
    if n % 64 == 0 then pause() end
  end
  return best
end
local function worth(without, with)                            -- is it a trip for the Hearthstone?
  local nav = polestar("Nav")
  return with ~= nil and (not without or without >= (nav.HEARTH_MIN_TRIP or 180) and without - with >= (nav.HEARTH_MARGIN or 120))
end
local function trainer()                                       -- your class trainer: Polestar keeps its own choice, and its menu goes by that
  local engine = polestar("Engine")
  local t = type(engine) == "table" and ask(engine.NearestClassTrainer)
  if type(t) ~= "table" then return nil end
  local c, wx, wy = world(t)
  return c and { map = t.map, x = t.x, y = t.y, f = t.f, z = t.z, c = c, wx = wx, wy = wy } or nil
end
local function choose(what)
  local nav, maps = polestar("Nav"), polestar("Compat")
  local c, a, b = maps.GetPlayerWorldPosition()
  if not (c and a and b) then return nil end
  local function trip(e, home)                                 -- seconds to get there, with the Hearthstone or without
    pause()
    local s
    if home then s = nav.EstimateTravelCooperative(nil, e, work) else s = nav.EstimateTravel(nil, e, false, true, work) end
    return s or e.c == c and ((e.wx - a) ^ 2 + (e.wy - b) ^ 2) ^ 0.5 / STEP or nil, s      -- its own word last: nothing, if it knows no way
  end
  local mine = what == "class trainer" and trainer()
  if mine then
    pause()
    mine.via = worth(select(2, trip(mine)), select(2, trip(mine, true))) and "hearth" or nil
    return mine
  end
  local skip = {}
  if what == "vendor" then                                     -- a trainer who also sells, or someone who only sells mounts, is not a shop
    for _, id in ipairs(polestar("Codex").WithRole("trainer")) do skip[id] = true end
    for id in pairs(nav.nearby.MOUNT_VENDORS or {}) do skip[id] = true end
  end
  local best = near(book(what == "class trainer" and "class:" .. (select(2, UnitClass("player")) or "") or TRADE[what] or what), c, a, b, skip)
  local function quickest(home)
    local pick, least
    for _, had in ipairs(best) do
      local s = trip(had.e, home)
      if s and (not least or s < least) then pick, least = had.e, s end
    end
    return pick, least
  end
  local e, without = quickest(false)
  local via
  if not without or without >= (nav.HEARTH_MIN_TRIP or 180) then
    local other, with = quickest(true)
    if other and worth(without, with) then e = other end
    e = e or best[1] and best[1].e
    if e and worth(select(2, trip(e)), select(2, trip(e, true))) then via = "hearth" end
  end
  return e and { map = e.map, c = e.c, wx = e.wx, wy = e.wy, via = via } or nil
end
local function able()
  local nav, maps, codex = polestar("Nav"), polestar("Compat"), polestar("Codex")
  return type(maps) == "table" and type(maps.MapToWorld) == "function" and type(maps.GetPlayerWorldPosition) == "function"
    and type(nav.EstimateTravelCooperative) == "function" and type(nav.EstimateTravel) == "function" and services() ~= nil
end

-- How long any one frame was held up, for /glasswright: at first, and since.
local pace = { first = 0, since = 0, rest = 0, questions = 0 }
local function timed(kind, fn, ...)
  local clock = debugprofilestop
  local from = clock and clock() or 0
  local ok, a = pcall(fn, ...)
  if clock then
    local took = clock() - from
    if took > (pace[kind] or 0) then pace[kind] = took Glasswright.SetPace(pace) end
  end
  return ok, a
end
local function start(j, fn, ...)
  local args, n = { ... }, select("#", ...)
  j.run, spent, steps, job = coroutine.create(function() return fn(unpack(args, 1, n)) end), 0, 0, j
end
local function onward()                                        -- one more slice of whatever is being worked out
  began = debugprofilestop and debugprofilestop() or 0
  local ok, answer = coroutine.resume(job.run)
  if coroutine.status(job.run) ~= "dead" then return end
  local was = job
  job = nil
  was.done(ok and answer or nil)
end
local function here()
  local map = ask(Glasswright.Here)                             -- between two zones, the last one
  return map
end
local function ways()                                          -- the next question, if there is one
  if not (Glasswright.HasTouch and Glasswright.HasTouch()) or not able() then return end      -- only the buttons need it
  local map = here()
  local a, b = UnitPosition("player")
  a, b = tonumber(a), tonumber(b)
  if not (map and a and b) then return end                     -- inside a dungeon the game gives no position
  local now, holds = GetTime(), stoneNow()
  if holds ~= stone then stone = holds for _, was in pairs(asked) do was.map = nil end end
  if map ~= zone then zone, entered = map, now end
  -- Asking Polestar for its class trainer can't be spread over frames, so that waits until you stand still, or have been in the
  -- zone a while. It knows of one a town, so there is no need to ask again round every corner.
  local still = not GetUnitSpeed or (tonumber(ask(GetUnitSpeed, "player")) or 0) == 0
  local pick, first, left, gone = nil, false, 0, false
  for _, what in ipairs(WAYS) do
    local was = asked[what]
    local far = was and ((was.a - a) ^ 2 + (was.b - b) ^ 2) ^ 0.5 or 0
    if far > JUMPED and found[what] then found[what] = nil gone = true end       -- you are somewhere else entirely: that answer is worth nothing
    if what == "class trainer" and not still and (was and was.map == map or now - entered < 30) then      -- not now
    elseif not was or was.map ~= map then left = left + 1 if not first then pick, first = what, true end
    elseif not first and (far > (what == "class trainer" and 5 * MOVED or MOVED) or (not found[what] and now - was.at > AGAIN)) and (not pick or was.at < asked[pick].at) then pick = what end
  end
  if gone then tell() end
  if not pick or UnitOnTaxi and ask(UnitOnTaxi, "player") then return end        -- in the air there is nothing to choose; it asks again once you land
  asked[pick] = { map = map, a = a, b = b, at = now }
  local shout = not first or left == 1 or left == 5            -- in a new zone they are told in two lots, not eight
  start({ what = pick, done = function(answer)
    keep(pick, answer)
    pace.questions = pace.questions + 1
    waitFor = first and 0.1 or 0.5
    if shout then tell() end
  end }, choose, pick)
end
local seen, lookIn = nil, 0                                    -- the map you are on, looked up four times a second
local function turn(elapsed)
  waitFor, lookIn = waitFor - elapsed, lookIn - elapsed
  if not told or InCombatLockdown() then
    if job and job.what then asked[job.what] = nil job = nil end                 -- who is where can wait; a question asked before the fight cannot
    return
  end
  if lookIn <= 0 then seen, lookIn = here(), 0.25 end
  local map = seen
  if job and job.map and job.map ~= map then job = nil end      -- already in the next zone
  if map and map ~= placesFor and not (job and job.map) then
    if job and job.what then asked[job.what] = nil end
    if GetTime() < tries then return end
    start({ map = map, done = function(list)
      if list and #list > 0 then again = 0 else again = again + 1 books = {} tries = GetTime() + 1 end      -- Polestar may still be opening its books
      if again == 0 or again >= 4 then
        placesFor, again = map, 0
        Glasswright.SetPlaces(map, list or {})
      end
    end }, places, map)
  end
  if job then timed(pace.questions < #WAYS and "first" or "since", onward) return end
  if waitFor > 0 then return end
  waitFor = 0.25
  timed("rest", ways)
end
function Glasswright.CanGuide(what) return type(guiding(what)) == "function" end
function Glasswright.GuideTo(what)
  local go = guiding(what)
  local place = go and ask(go)
  if what == "back" or type(place) ~= "table" then return end
  -- The arrow is on its way: the button says the same place, and works out again in a moment how you get there.
  local c, wx, wy = world(place)
  local was = found[what]
  local same = was and c == was[3] and wx == was[4] and wy == was[5]
  keep(what, { map = place.map, c = c, wx = wx, wy = wy, via = same and was[6] and "hearth" or nil })
  if not same then asked[what] = nil end
  tell()
end

local function check()
  local ok = fine()
  if ok ~= told then told = ok Glasswright.SetLink("Polestar", version(), ok) end
  local t = target()
  local now = t and table.concat({ t.map, t.x, t.y, tostring(t.label), tostring(t.quest) }, "|") or ""
  if now ~= last then last = now Glasswright.SetGuide(t) end
end

local since = 0
local clock = CreateFrame("Frame")
clock:SetScript("OnUpdate", function(_, elapsed)
  since = since + elapsed
  pcall(turn, elapsed)
  if since < 1 then return end
  since = 0
  if not timed("rest", check) and told ~= false then told = false Glasswright.SetLink("Polestar", version(), false) end
end)
-- Polestar's lists of people come in a file of their own, which takes a moment to open: done here, the loading screen covers it.
clock:RegisterEvent("PLAYER_ENTERING_WORLD")
clock:SetScript("OnEvent", function(self)
  self:UnregisterEvent("PLAYER_ENTERING_WORLD")
  local codex = polestar("Codex")
  if type(codex) == "table" and not InCombatLockdown() and codex.IsLoaded and not ask(codex.IsLoaded) then timed("loading", ask, codex.Load) end
end)
