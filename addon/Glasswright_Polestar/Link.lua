-- Glasswright: Polestar link. Copyright (C) 2026 CloudchaserXI. Licensed under the GNU GPL, version 3 only (see LICENSE).
--
-- Once a second, reads where Polestar's arrow is pointing, and in each new zone who offers what there, and passes both
-- to Glasswright. It changes nothing in Polestar, unless you use the optional Touch buttons to point its arrow. Nav, Codex
-- and GoTo are Polestar's own internals and may change with an update; if they do, Glasswright shows no guide or no
-- townsfolk and its Connection page says so.
local last, placesFor, told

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

local function target()
  local nav = polestar("Nav")
  local t = nav and ask(nav.GetTarget)
  if type(t) ~= "table" then return nil end
  local map, x, y = tonumber(t.map), share(t.x, t.y)
  if not (map and x and y) then return nil end
  return { name = "Polestar", map = map, x = x, y = y, label = t.label }
end

local ROLES = { "repair", "innkeeper", "banker", "auctioneer", "flightmaster", "stablemaster", "weapon", "trainer", "vendor" }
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
      if f and (f == "" or f == "AH" or f == side) and (npc.instance or "") == "" then
        for _, s in ipairs(npc.spawns or {}) do
          local x, y = share(s.x or s[2], s.y or s[3])
          if (s.map or s[1]) == map and x and #list < 250 then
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
  return function() local found = ask(go.Search, what) if type(found) == "table" and found[1] then ask(go.Go, found[1]) end end
end
function Glasswright.CanGuide(what) return type(guiding(what)) == "function" end
function Glasswright.GuideTo(what) local go = guiding(what) if go then ask(go) end end

local function check()
  local ok = fine()
  if ok ~= told then told = ok Glasswright.SetLink("Polestar", version(), ok) end
  local t = target()
  local now = t and table.concat({ t.map, t.x, t.y, tostring(t.label) }, "|") or ""
  if now ~= last then last = now Glasswright.SetGuide(t) end
  local map = C_Map and ask(C_Map.GetBestMapForUnit, "player")
  if map and map ~= placesFor and not InCombatLockdown() then
    placesFor = map
    Glasswright.SetPlaces(map, places(map))
  end
end

local since = 0
local clock = CreateFrame("Frame")
clock:SetScript("OnUpdate", function(_, elapsed)
  since = since + elapsed
  if since < 1 then return end
  since = 0
  if not pcall(check) and told ~= false then told = false Glasswright.SetLink("Polestar", version(), false) end
end)
