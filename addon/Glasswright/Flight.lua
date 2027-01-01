-- Glasswright: the flight you are on. The game says you are flying, but not where to or for how long. So the choice made at the flight
-- master is noted, and each flight is timed: the second time you take it, the panel can count down to the second.
local ADDON, LL = ...
local Num, Text, True, Ask = LL.Num, LL.Text, LL.True, LL.Ask

local SPEED = 30                 -- yards a second, once in the air
local BEND = 1.2                 -- how much longer the way is than a straight line, as a rule
local chosen                     -- picked at the flight master, not yet in the air
local first                      -- the first look after a loading screen has not been taken yet

local function times() GlasswrightDB = GlasswrightDB or {} GlasswrightDB.flights = GlasswrightDB.flights or {} return GlasswrightDB.flights end
local function me() return UnitGUID and Text(UnitGUID("player")) or "player" end

-- The flight points on the flight master's map: by the number of the button, and the one you stand at.
local nodes, here, big = {}, nil, nil
local function readNodes()
  local map = Num(Ask(GetTaxiMapID))
  local list = map and Ask(C_TaxiMap and C_TaxiMap.GetAllTaxiNodes, map)
  if type(list) ~= "table" or #list == 0 then return end
  nodes, here, big = {}, nil, map
  local current = Enum and Enum.FlightPathState and Enum.FlightPathState.Current or 0
  for _, n in ipairs(list) do
    local slot, id = Num(n.slotIndex), Num(n.nodeID)
    local x, y
    if type(n.position) == "table" then if n.position.GetXY then x, y = n.position:GetXY() else x, y = n.position.x, n.position.y end end
    if slot and id then
      nodes[slot] = { id = id, name = Text(n.name), x = Num(x), y = Num(y) }
      if Num(n.state) == current then here = nodes[slot] end
    end
  end
end

LL.ReadNodes = readNodes

-- How long it should take, and whether that was timed. A way with stops is added up from its legs, where those were flown.
local function expected(slot)
  local to = nodes[slot]
  local known = times()[here.id .. ">" .. to.id]
  if known then return known, true end
  local back = times()[to.id .. ">" .. here.id]              -- the way back takes about as long
  if back then return back, false end
  local across, down = LL.Yards(big)
  local sum, from = 0, here
  for i = 1, math.max(1, Num(Ask(GetNumRoutes, slot)) or 1) do
    local stop = nodes[Num(Ask(TaxiGetNodeSlot, slot, i, false)) or slot] or to
    local leg = times()[from.id .. ">" .. stop.id] or times()[stop.id .. ">" .. from.id]
    if not leg then
      if not (across and from.x and from.y and stop.x and stop.y) then return nil end
      leg = math.sqrt(((stop.x - from.x) * across) ^ 2 + ((stop.y - from.y) * down) ^ 2) * BEND / SPEED
    end
    sum, from = sum + leg, stop
  end
  return sum > 10 and sum or nil, false
end

local function choose(slot)
  slot = Num(slot)
  if not slot then return end
  readNodes()                                  -- if the map has already shut, what was read as it opened still stands
  local to = nodes[slot]
  if not (here and to) or here == to then chosen = nil return end
  local seconds, sure = expected(slot)
  chosen = { at = GetTime(), from = here.id, to = to.id, name = to.name, seconds = seconds, sure = sure, map = big, x = to.x, y = to.y }
end
if hooksecurefunc and TakeTaxiNode then hooksecurefunc("TakeTaxiNode", function(slot) LL.Try("event flight", choose, slot) end) end
if hooksecurefunc and TaxiRequestEarlyLanding then hooksecurefunc("TaxiRequestEarlyLanding", function()
  local f = GlasswrightDB and GlasswrightDB.flight
  if f then f.cut = true f.seconds = nil LL.Want("F", 0) end      -- down at the next stop, and nobody says when
end) end

-- Looked at on every tick of the strip. The flight is kept with the settings, so a /reload in the air does not lose it.
function LL.WatchFlight()
  local up = True(Ask(UnitOnTaxi, "player"))
  GlasswrightDB = GlasswrightDB or {}
  local f = GlasswrightDB.flight
  if f and time() - f.left > 2400 then f, GlasswrightDB.flight = nil, nil end      -- from another day
  if up and not (f and f.who == me()) then
    f = chosen and GetTime() - chosen.at < 20 and chosen or {}
    chosen = nil
    f.who, f.left, f.took = me(), time(), GetTime()
    if first then f.cut = true end                         -- already in the air when this began: no telling since when
    GlasswrightDB.flight = f
    LL.Want("F", 0)
  elseif not up and f and f.who == me() then
    local took = f.took and GetTime() - f.took
    if f.from and not f.cut and took and took > 8 and took < 1800 then times()[f.from .. ">" .. f.to] = math.floor(took + 0.5) end
    GlasswrightDB.flight = nil
    LL.Want("F", 0)
  elseif up and first then f.cut = true end                -- a loading screen on the way: the countdown goes on, but it is not timed
  first = nil
end
function LL.FlightStarts() first = true end

-- "F", empty unless you fly: when you left (the PC's clock), how long it takes, 1 if that was timed, where you land, and where that is on the
-- map of the continent, and how many yards that map is across and down.
function LL.builders.F()
  local f = GlasswrightDB and GlasswrightDB.flight
  if not f or f.who ~= me() then return LL.SetBlock("F", {}) end
  local x, y = f.x, f.y
  if x and y then x, y = LL.Onto(f.map, x, y, LL.Continent()) end
  local across, down = LL.Yards(LL.Continent())
  LL.SetBlock("F", { LL.Row(f.left, LL.Round(f.seconds), f.sure and 1 or 0, f.name or "", LL.Round(x, 4), LL.Round(y, 4), LL.Round(across), LL.Round(down)) }, true)
end
