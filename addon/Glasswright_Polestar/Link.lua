-- Glasswright: Polestar link. Copyright (C) 2026 CloudchaserXI. Licensed under the GNU GPL, version 3 only (see LICENSE).
--
-- Once a second, reads where Polestar's arrow is pointing, and in each new zone who offers what there, and passes both
-- to Glasswright. It changes nothing in Polestar, unless you use the optional Touch buttons to point its arrow. Nav, Codex
-- and GoTo are Polestar's own internals and may change with an update; if they do, Glasswright shows no guide or no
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
  return { name = "Polestar", map = map, x = x, y = y, label = t.label }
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
          local new = c ~= nil
          for _, e in ipairs(list) do if new and e.c == c and (e.wx - wx) ^ 2 + (e.wy - wy) ^ 2 <= 2500 then new = false end end      -- two in one spot count once
          if new then list[#list + 1] = { id = #list + 1, map = s.map, z = s.z, c = c, wx = wx, wy = wy, name = "" } end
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
      for _, s in ipairs(npc.spawns or {}) do
        local c, wx, wy = world(s)
        list[#list + 1] = { id = id, name = npc.name or "", sub = npc.subName, map = s.map or s[1], x = s.x or s[2], y = s.y or s[3], f = s.f, z = s.z, c = c, wx = wx, wy = wy }
      end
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

-- For the optional Touch buttons: points Polestar's own arrow at the nearest of a kind, or back at its guide.
local function guiding(what)
  local nav, go = polestar("Nav"), polestar("GoTo")
  if what == "back" then return type(nav) == "table" and (nav.ReleaseTarget or nav.ClearTarget) or nil end
  if type(go) ~= "table" or type(go.Search) ~= "function" or type(go.Go) ~= "function" then return nil end
  return function() local found = ask(go.Search, what) if type(found) == "table" and found[1] then ask(go.Go, found[1]) end return found end
end

-- What each of those buttons would lead to. Polestar goes by the quickest trip and not by whoever stands nearest: of the 18
-- nearest it times each one, walking, flying and the Hearthstone all counted. Its own search does that in one go and holds up the
-- game while it does, so the same is done here with its route planner, one button at a time and a little each frame. Never
-- in a fight or on a flight, and again only after a new zone, some distance, or a change to the Hearthstone.
local WAYS = { "repair", "vendor", "auctioneer", "innkeeper", "class trainer", "stable master", "mailbox", "bank" }
local TRADE = { ["stable master"] = "stablemaster", bank = "banker" }
local MOVED, JUMPED, AGAIN, TIMED, STEP = 60, 500, 30, 18, 7     -- yards, yards, seconds, places, yards a second on foot
local found, asked, shown, waitFor, job, stone = {}, {}, "", 0, nil, nil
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
local function near(list, spots, c, a, b, skip)                -- the ones worth timing: on this side of the sea first, then by distance
  local nav, transit = polestar("Nav"), polestar("Transit")
  local ends, best, nearest, order, apart = {}, {}, {}, {}, false
  ends[1] = type(nav.BoundInn) == "function" and nav.BoundInn() or nil
  for _, l in ipairs(type(transit) == "table" and type(transit.Landings) == "function" and transit.Landings() or {}) do ends[#ends + 1] = l end
  for i, e in ipairs(list) do
    if e.c and not skip[e.id] then
      local away, group, key = (e.wx - a) ^ 2 + (e.wy - b) ^ 2, e.c == c and 1 or 2, "npc:" .. e.id
      local had = nearest[key]
      local twice = had and had.e.map ~= e.map and had.e.c == e.c and (e.wx - had.e.wx) ^ 2 + (e.wy - had.e.wy) ^ 2 <= 2500      -- one person drawn on two maps
      if not had or not twice and (group < had.group or group == had.group and away < had.away) then
        nearest[key] = { e = e, group = group, away = away }
        if spots then order[#order + 1] = nearest[key] end
      end
    end
    if i % 64 == 0 then pause() end
  end
  if not spots then for _, had in pairs(nearest) do order[#order + 1] = had end end
  for i, had in ipairs(order) do
    for _, l in ipairs(ends) do
      if l.c == had.e.c and l.wx and (l.wx - had.e.wx) ^ 2 + (l.wy - had.e.wy) ^ 2 <= 62500 then had.quick = true apart = apart or had.group == 2 end
    end
    if i % 64 == 0 then pause() end
  end
  -- Someone by your inn, or where a teleport lands, over the sea: Polestar then puts those before the ones here, by a rule that can
  -- go round in circles, so only the same sort over the same list ends where it does.
  if apart then
    table.sort(order, function(p, q)
      if p.group ~= q.group then
        if p.quick ~= q.quick then return p.quick == true end
        return p.group < q.group
      end
      if p.away ~= q.away then return p.away < q.away end
      return p.e.name < q.e.name
    end)
    for i = 1, math.min(TIMED, #order) do best[i] = order[i] end
    pause()
    return best, ends[1]
  end
  for i, had in ipairs(order) do
    local at = #best + 1
    while at > 1 and (had.group < best[at - 1].group or had.group == best[at - 1].group and had.away < best[at - 1].away) do at = at - 1 end
    if at <= TIMED then table.insert(best, at, had) best[TIMED + 1] = nil end
    if i % 64 == 0 then pause() end
  end
  return best, ends[1]
end
local function choose(what)
  local nav, maps = polestar("Nav"), polestar("Compat")
  local c, a, b = maps.GetPlayerWorldPosition()
  if not (c and a and b) then return nil end
  local skip = {}
  if what == "vendor" then                                     -- a trainer who also sells, or someone who only sells mounts, is not a shop
    for _, id in ipairs(polestar("Codex").WithRole("trainer")) do skip[id] = true end
    for id in pairs(type(nav.nearby) == "table" and nav.nearby.MOUNT_VENDORS or {}) do skip[id] = true end
  end
  local role = what == "class trainer" and "class:" .. (select(2, UnitClass("player")) or "") or TRADE[what] or what
  local best, inn = near(book(role), role == "mailbox", c, a, b, skip)
  local pick, quickest
  for _, had in ipairs(best) do
    pause()
    local e = had.e
    local s = nav.EstimateTravelCooperative(nil, e, work) or had.group == 1 and had.away ^ 0.5 / STEP or nil
    if s and (not quickest or s < quickest or s == quickest and e.name < pick.e.name) then pick, quickest = had, s end
  end
  if not pick then return best[1] and best[1].e end
  local e, via = pick.e, nil
  if inn and not (pick.group == 1 and pick.away ^ 0.5 <= (quickest + 15) * STEP) then
    pause()
    local without = nav.EstimateTravel(nil, e, false, true, work)
    if not without or quickest + 5 < without then via = "hearth" end
  end
  return { map = e.map, c = e.c, wx = e.wx, wy = e.wy, via = via }
end
local function able()
  local nav, maps, codex = polestar("Nav"), polestar("Compat"), polestar("Codex")
  return type(maps) == "table" and type(maps.MapToWorld) == "function" and type(maps.GetPlayerWorldPosition) == "function"
    and type(nav.EstimateTravelCooperative) == "function" and type(nav.EstimateTravel) == "function"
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
  local map = C_Map and ask(C_Map.GetBestMapForUnit, "player")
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
  local pick, first, left, gone = nil, false, 0, false
  for _, what in ipairs(WAYS) do
    local was = asked[what]
    local far = was and ((was.a - a) ^ 2 + (was.b - b) ^ 2) ^ 0.5 or 0
    if far > JUMPED and found[what] then found[what] = nil gone = true end       -- you are somewhere else entirely: that answer is worth nothing
    if not was or was.map ~= map then left = left + 1 if not first then pick, first = what, true end
    elseif not first and (far > MOVED or (not found[what] and now - was.at > AGAIN)) and (not pick or was.at < asked[pick].at) then pick = what end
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
local function turn(elapsed)
  waitFor = waitFor - elapsed
  if not told or InCombatLockdown() then
    if job and job.what then asked[job.what] = nil job = nil end                 -- who is where can wait; a question asked before the fight cannot
    return
  end
  local map = here()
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
  local answer = go and ask(go)
  if what ~= "back" and answer then keep(what, answer[1]) tell() end
end

local function check()
  local ok = fine()
  if ok ~= told then told = ok Glasswright.SetLink("Polestar", version(), ok) end
  local t = target()
  local now = t and table.concat({ t.map, t.x, t.y, tostring(t.label) }, "|") or ""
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
