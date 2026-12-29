-- Glasswright: Polestar link. Copyright (C) 2026 CloudchaserXI. Licensed under the GNU GPL, version 3 only (see LICENSE).
--
-- Once a second, reads where Polestar's arrow is pointing, and in each new zone who offers what there, and passes both
-- to Glasswright. It changes nothing in Polestar, unless you use the optional Touch buttons to point its arrow. Nav, Codex
-- and GoTo are Polestar's own internals and may change with an update; if they do, Glasswright shows no guide or no
-- townsfolk and its Connection page says so.
local last, placesFor, tries, told = nil, nil, 0, nil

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
local function places(map)
  local codex = polestar("Codex")
  if not (codex and codex.WithRole and codex.Npc) then return nil end
  if codex.IsLoaded and not ask(codex.IsLoaded) then ask(codex.Load) end
  local side, list, seen = UnitFactionGroup("player") == "Alliance" and "A" or "H", {}, {}
  for _, role in ipairs(ROLES) do
    for _, id in ipairs(ask(codex.WithRole, role) or {}) do
      local npc = not seen[id] and ask(codex.Npc, id)          -- one row a person, under the handiest thing they do
      local f = type(npc) == "table" and (npc.faction or "")
      -- neutral townsfolk have no side written down, and serve both
      if f and (f == "" or f == "AH" or f == side) and (npc.instance or "") == "" and not (role == "trainer" and othersOnly(npc.subName)) then
        for _, s in ipairs(npc.spawns or {}) do
          local x, y
          if (s.map or s[1]) == map then x, y = spot(map, s) end
          if x and #list < 250 then
            seen[id] = true
            list[#list + 1] = { role, npc.name, npc.subName, x, y }
            break
          end
        end
      end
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

-- What each of those buttons would lead to, by asking Polestar the very question the button asks. It weighs walking, flying
-- and the Hearthstone, so this is its choice and not simply whoever stands nearest. One question at a time, a little each
-- frame, never in a fight, and again only after a new zone, some distance, or a change to the Hearthstone.
local WAYS = { "repair", "vendor", "auctioneer", "innkeeper", "class trainer", "stable master", "mailbox", "bank" }
local MOVED, JUMPED, AGAIN, SLICE = 60, 500, 30, 2             -- yards, yards, seconds, milliseconds a frame
local found, asked, shown, slowest, waitFor, job, stone = {}, {}, "", 0, 0, nil, nil
local function keep(what, answer)
  local r = type(answer) == "table" and answer[1]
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
local function question(what)
  local go, nav, clock = polestar("GoTo"), polestar("Nav"), debugprofilestop
  if type(go) ~= "table" or type(go.Search) ~= "function" then return nil end
  local options, spent, from = { limit = 1 }, 0, 0
  if clock and type(nav) == "table" and type(nav.EstimateTravelCooperative) == "function" then
    local function work()                                      -- Polestar calls this as it goes, and is told the time used so far
      local now = clock()
      if now - from >= SLICE then spent = spent + now - from coroutine.yield() from = clock() now = from end
      return spent + now - from
    end
    options.estimate = function(place) return nav.EstimateTravelCooperative(nil, place, work) end
  end
  return coroutine.create(function() from = clock and clock() or 0 return go.Search(what, options) end)
end
local function ways(elapsed)
  waitFor = waitFor - elapsed
  if not told or InCombatLockdown() then if job then asked[job.what] = nil job = nil end return end
  if job then
    local clock = debugprofilestop
    local from = clock and clock() or 0
    local ok, answer = coroutine.resume(job.run)
    local took = clock and clock() - from or 0
    if took > slowest then slowest = took if Glasswright.SetPace then Glasswright.SetPace(took) end end
    job.took = math.max(job.took, took)
    if coroutine.status(job.run) ~= "dead" then return end
    keep(job.what, ok and answer or nil)
    -- a pause between questions, longer if one of them held up a frame
    waitFor = job.first and math.max(0.1, math.min(0.5, job.took * 0.02)) or math.max(0.5, math.min(4, job.took * 0.15))
    if job.tell then tell() end
    job = nil
    return
  end
  if waitFor > 0 then return end
  waitFor = 0.25
  if not (Glasswright.HasTouch and Glasswright.HasTouch()) then return end       -- only the buttons need it
  local map = C_Map and ask(C_Map.GetBestMapForUnit, "player")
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
  if not pick then return end
  asked[pick] = { map = map, a = a, b = b, at = now }
  local run = question(pick)
  if run then job = { what = pick, run = run, first = first, took = 0, tell = not first or left == 1 or left == 5 } end      -- in a new zone they are told in two lots, not eight
end
function Glasswright.CanGuide(what) return type(guiding(what)) == "function" end
function Glasswright.GuideTo(what) 
  local go = guiding(what)
  local answer = go and ask(go)
  if what ~= "back" and answer then keep(what, answer) tell() end
end

local function check()
  local ok = fine()
  if ok ~= told then told = ok Glasswright.SetLink("Polestar", version(), ok) end
  local t = target()
  local now = t and table.concat({ t.map, t.x, t.y, tostring(t.label) }, "|") or ""
  if now ~= last then last = now Glasswright.SetGuide(t) end
  local map = C_Map and ask(C_Map.GetBestMapForUnit, "player")
  if map and map ~= placesFor and not InCombatLockdown() then
    local list = places(map)
    tries = tries + 1
    if (list and #list > 0) or tries >= 4 then placesFor, tries = map, 0 end      -- Polestar may still be opening its books
    if placesFor == map then Glasswright.SetPlaces(map, list) end
  end
end

local since = 0
local clock = CreateFrame("Frame")
clock:SetScript("OnUpdate", function(_, elapsed)
  since = since + elapsed
  pcall(ways, elapsed)
  if since < 1 then return end
  since = 0
  if not pcall(check) and told ~= false then told = false Glasswright.SetLink("Polestar", version(), false) end
end)
