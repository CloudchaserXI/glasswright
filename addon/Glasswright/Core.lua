-- Glasswright: shows your character, map, quests and bags on a second screen.
--
-- How it works: a thin strip of coloured squares is drawn along one edge of the game window. The Glasswright
-- helper on the same PC reads that strip off the screen and hands it to the panel. The add-on sends nothing over
-- the network, presses nothing and changes nothing in the game. It only reads what the game gives any add-on.
--
-- This file: settings, guards against values the game hides, and the strip itself.
local ADDON, LL = ...

LL.VERSION = "1.4.0"
LL.HELPER = "1.2.2"                        -- the oldest helper this add-on is at home with: raise it only when it needs something new of it
LL.PROTOCOL = 2
LL.TESTED = 16001                          -- the newest game version this has been checked on

local floor, min, max = math.floor, math.min, math.max

LL.DEFAULTS = { on = true, strip = true, corner = "tr", cell = 3, dim = 25 }       -- height: see LL.Height

function LL.Setting(key)
  local saved = GlasswrightDB and GlasswrightDB.settings
  local v = saved and saved[key]
  if v == nil then return LL.DEFAULTS[key] end
  return v
end

function LL.SetSetting(key, value)
  GlasswrightDB = GlasswrightDB or {}
  GlasswrightDB.settings = GlasswrightDB.settings or {}
  GlasswrightDB.settings[key] = value
end

-- ------------------------------------------------------------------ guards
-- The game marks some values as secret (health in a fight, for instance). Comparing one or doing sums with it is an
-- error, so every value passes through Num or Text before anything else touches it. A hidden value becomes nil or "".
local function hidden(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
LL.Hidden = hidden

function LL.Num(v)
  if hidden(v) or type(v) ~= "number" or v ~= v then return nil end
  return v
end

function LL.Text(v)
  if hidden(v) or v == nil then return "" end
  return (tostring(v):gsub("[%c]", " "))
end

function LL.True(v)
  if hidden(v) then return false end
  return v and true or false
end

-- Calls fn if it exists; any error counts as no answer.
function LL.Ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if r[1] then return unpack(r, 2, 20) end
  return nil
end

-- ------------------------------------------------------------------ when something breaks
-- Each part stands alone. One that fails is emptied and named here, so the panel can say so, and is tried again later.
LL.faults = {}
function LL.Try(part, fn, ...)
  local ok, err = pcall(fn, ...)
  local was = LL.faults[part]
  if ok then LL.faults[part] = nil else LL.faults[part] = LL.Text(err) LL.lastError = part .. ": " .. LL.Text(err) end
  if (was == nil) ~= ok and LL.Want then LL.Want("H", 0) end
  return ok
end
-- For a part that cannot work at all without one of the game's calls.
function LL.Need(call, name) if not call then error("the game has no " .. name, 0) end end

-- XP the next level takes, or 0 at the highest level, where the game can still name a figure.
function LL.NeedXP()
  local level, top = LL.Num(LL.Ask(UnitLevel, "player")), LL.Num((LL.Ask(GetMaxPlayerLevel)))
  if LL.True((LL.Ask(IsPlayerAtEffectiveMaxLevel))) or level and top and top > 0 and level >= top then return 0 end
  return LL.Num(UnitXPMax("player"))
end

function LL.InCombat() return InCombatLockdown ~= nil and InCombatLockdown() and true or false end

-- ------------------------------------------------------------------ the strip
-- 8 sync squares, then 96 bytes of three squares each. A square is a mix of full or no red, green and blue (0 to 7),
-- so a byte is 3 + 3 + 2 bits, and the spare bit is odd parity. Byte 96 is a checksum.
LL.BYTES = 96
LL.SYNC = { 7, 0, 7, 0, 1, 4, 2, 7 }
local BYTES, SYNC = LL.BYTES, LL.SYNC

LL.frame = {}
for i = 1, BYTES do LL.frame[i] = 0 end

local strip, squares, shown, level = nil, {}, {}, 0.25

local function colour(i, v)
  if shown[i] == v then return end
  shown[i] = v
  squares[i]:SetColorTexture(v >= 4 and level or 0, v % 4 >= 2 and level or 0, v % 2 == 1 and level or 0, 1)
end

local POINTS = { tl = "TOPLEFT", tr = "TOPRIGHT", bl = "BOTTOMLEFT", br = "BOTTOMRIGHT" }

-- How many screen pixels high. In a window, borderless full screen included, Windows can draw its border over the outermost row, and the
-- helper then reads the next one in. Borders grow with the screen's scaling, so a tall screen gets one more. A height you chose stays.
function LL.Height(screenHeight)
  return LL.Setting("height") or (screenHeight >= 1800 and 3 or 2)
end

-- Sizes and places the strip from the settings; safe to call again when one changes.
function LL.LayoutStrip()
  local count = #SYNC + BYTES * 3
  if not strip then
    strip = CreateFrame("Frame", "GlasswrightStrip", nil)
    strip:SetFrameStrata("TOOLTIP")
    strip:SetFrameLevel(9000)
    for i = 1, count do
      local t = strip:CreateTexture(nil, "OVERLAY")
      if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
      if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
      squares[i] = t
    end
    LL.strip = strip
  end
  local _, screenHeight = GetPhysicalScreenSize()
  LL.laidFor = screenHeight
  if not screenHeight or screenHeight <= 0 then screenHeight = 1080 end
  local pixel = 768 / screenHeight          -- one screen pixel, for a frame with no parent
  local width, height = LL.Setting("cell") * pixel, LL.Height(screenHeight) * pixel
  level = LL.Setting("dim") / 100
  strip:ClearAllPoints()
  strip:SetSize(count * width, height)
  local point = POINTS[LL.Setting("corner")] or "TOPRIGHT"
  strip:SetPoint(point, nil, point, 0, 0)
  for i = 1, count do
    squares[i]:ClearAllPoints()
    squares[i]:SetSize(width, height)
    squares[i]:SetPoint("TOPLEFT", strip, "TOPLEFT", (i - 1) * width, 0)
    shown[i] = nil
  end
  strip:SetAlpha(LL.Setting("strip") and 1 or 0)        -- unseen, not hidden: a hidden frame would stop the clock in Run.lua
  for i, v in ipairs(SYNC) do colour(i, v) end
  LL.Paint()
end

function LL.Paint()
  for i = 1, BYTES do
    local b = LL.frame[i]
    local ones, x = 0, b
    while x > 0 do ones = ones + x % 2 x = floor(x / 2) end
    local k = #SYNC + (i - 1) * 3
    colour(k + 1, floor(b / 32))
    colour(k + 2, floor(b / 4) % 8)
    colour(k + 3, (b % 4) * 2 + (ones % 2 == 0 and 1 or 0))
  end
end

-- ------------------------------------------------------------------ text blocks
-- Anything longer than a few numbers travels as text, 49 bytes a frame. A block that changed goes first; the rest
-- go round in turn, so a helper that starts late still fills in.
LL.CHUNK = 49
local ORDER = { "H", "U", "V", "Z", "Y", "F", "I", "T", "Q", "B", "M", "A", "D", "N", "G", "S", "P", "R", "W", "L", "E", "X", "J", "C", "K", "O" }
local FIRST = { "A", "Z", "D" }            -- short, and wanted at once in a new zone: these cut in on a long block
local TWICE = { "H", "E", "V", "X", "F", "A", "Z", "D", "M", "S", "Q", "B", "G", "C", "K", "J" }
local SELDOM = { C = true, K = true, J = true, O = true }       -- on the first round and every third: only a program that missed them needs them
local SOON = { "H", "G", "B", "Q", "Z" }     -- what you look at first: after logging in, these go again before each long text
local blocks, changed, again, ahead, cut = {}, {}, {}, {}, {}
local sending = { text = "", at = 0, id = 0, urgent = false }
-- A text keeps its number for as long as it stays the same, so the helper can put it together from several rounds.
local numbers, given = {}, math.random(255)
local function numberOf(text)
  local own = numbers[text:sub(1, 1)]
  if not own or own.text ~= text then given = given % 255 + 1 own = { text = text, id = given } numbers[text:sub(1, 1)] = own end
  return own.id
end
local turn, round, between, soon = 0, 0, false, 0
function LL.Fresh() return LL.started ~= nil and GetTime() - LL.started < 600 end

function LL.SetBlock(kind, lines, early)       -- early: it goes before the others that are waiting
  local text = kind .. "\n" .. table.concat(lines, "\n")
  if #text > 60000 then text = text:sub(1, 60000) end
  if blocks[kind] ~= text then blocks[kind] = text changed[kind] = true ahead[kind] = early or nil again[kind] = true LL.Tell(kind) end
end

function LL.TextWaiting()
  return (sending.urgent and sending.at < #sending.text) or (sending.spare and not sending.second) or next(changed) ~= nil or next(again) ~= nil
end

function LL.Waiting(kind) return changed[kind] ~= nil or (sending.kind == kind and sending.urgent and sending.at < #sending.text) end
local function take(kind, from) from[kind] = nil ahead[kind] = nil return blocks[kind], true, kind, from == again end

local function nextBlock()
  for _, kind in ipairs(FIRST) do if changed[kind] then return take(kind, changed) end end      -- a new map does not wait behind the quest log
  for _, kind in ipairs(ORDER) do if changed[kind] and ahead[kind] then return take(kind, changed) end end
  for _, kind in ipairs(ORDER) do
    if kind == "J" and again.E then return take("E", again) end      -- all the drops take a quarter of a minute, and the dungeon's page can't wait for that
    if changed[kind] then return take(kind, changed) end
  end
  -- What the map needs goes out again once nothing else waits: the helper may miss a frame, and a turn comes round slowly.
  for _, kind in ipairs(TWICE) do if again[kind] then return take(kind, again) end end
  again = {}
  for _ = 1, #ORDER do
    turn = turn % #ORDER + 1
    if turn == 1 then round = round + 1 end
    between = LL.inside and blocks.E and turn % 5 == 0 and not between      -- in a dungeon, its page again between every few of the others
    if between then turn = turn - 1 return blocks.E, true, "E", true end
    local kind = ORDER[turn]
    if blocks[kind] and (not SELDOM[kind] or round % 3 == 1) then
      if SELDOM[kind] and #blocks[kind] > 600 and LL.Fresh() then
        while soon < #SOON do soon = soon + 1 if blocks[SOON[soon]] then turn = turn - 1 return blocks[SOON[soon]], false end end
        soon = 0
      end
      return blocks[kind], false
    end
  end
end

-- Whether what is being sent steps aside. The map's picture always goes in front; the other two only if much is left, and
-- not for a block that has stepped aside twice already, so that everything gets through in the end.
local function stepAside()
  local kind, left = sending.kind, #sending.text - sending.at
  if left <= 0 and not sending.spare then return false end
  if sending.spare then                        -- a repeat gives way to anything new, but the dungeon's page not to what comes after it
    if sending.second and left <= 0 then return false end
    for other in pairs(changed) do if kind ~= "E" or not SELDOM[other] then return true end end
    return false
  end
  if kind == "A" then return false end
  if changed.A then return true end
  if (cut[kind] or 0) >= 2 then return false end
  if (changed.U or changed.V) and kind ~= "U" and kind ~= "V" and left > 300 then return true end      -- a battleground does not wait
  return (kind == "K" or kind == "J" or kind == "O") and next(changed) ~= nil or (changed.Z or changed.D) and kind ~= "Z" and kind ~= "D" and left > 600
end

function LL.NextPiece()
  local aside = stepAside()
  if sending.spare and not aside and not sending.second and sending.at >= #sending.text then
    sending.at, sending.second = 0, true       -- twice in a row: what the first round missed, the second fills in
  end
  if aside or sending.at >= #sending.text then
    local was = sending.kind
    if aside and sending.spare then again[was] = again[was] or not changed[was] or nil
    elseif aside and sending.urgent then changed[was] = true cut[was] = (cut[was] or 0) + 1 elseif was then cut[was] = nil end      -- it starts again afterwards
    local text, urgent, kind, spare = nextBlock()
    if not text then return 0, 0, 0, "" end
    sending.text, sending.at, sending.urgent, sending.kind, sending.spare, sending.second = text, 0, urgent, kind, spare, nil
    sending.id = numberOf(text)
  end
  local at = sending.at
  local piece = sending.text:sub(at + 1, at + LL.CHUNK)
  sending.at = at + #piece
  return sending.id, at, #sending.text, piece
end

-- ------------------------------------------------------------------ a guide, if another add-on offers one
-- Public and general: any add-on may call Glasswright.SetGuide({ name =, map =, x =, y =, label =, quest = }) with x and y
-- from 0 to 1, or Glasswright.SetGuide(nil) to clear it. Glasswright itself knows nothing about any guide add-on.
Glasswright = { VERSION = LL.VERSION }
function Glasswright.SetGuide(g)
  if type(g) == "table" and LL.Num(g.map) and LL.Num(g.x) and LL.Num(g.y) then
    LL.guide = { map = g.map, x = min(1, max(0, g.x)), y = min(1, max(0, g.y)), label = LL.Text(g.label), name = LL.Text(g.name), quest = LL.Num(g.quest) }
  else
    LL.guide = nil
  end
  if LL.Want then LL.Want("Z", 0) end
end

-- How the link to another add-on is doing: its version, and true if everything the link needs is still there.
function Glasswright.SetLink(name, version, fine)
  LL.link = { name = LL.Text(name), version = LL.Text(version), fine = fine and true or false }
  if LL.Want then LL.Want("H", 0) end
end

-- The optional Touch add-on tells its version and which of its buttons work here: Glasswright.SetTouch("1.0", "1 2 3").
function Glasswright.SetTouch(version, list)
  LL.touch = { version = LL.Text(version), can = LL.Text(list) }
  if LL.Want then LL.Want("H", 0) end
end

-- A short message from another add-on to its own page on this PC, carried by the same strip: kind "C" or "K".
function Glasswright.SetCode(kind, text)
  if (kind == "C" or kind == "K") and type(text) == "string" and not hidden(text) then LL.SetBlock(kind, { text }) end
end

-- What Glasswright has read, for an add-on that wants to show it in a window of its own. Glasswright.GetBlock("Q") gives one block as text,
-- a line for each row, its fields parted by tabs, or nil if there is none yet. Glasswright.OnBlock(fn) calls fn(kind) whenever one changes.
-- The comments in Data.lua say what each block holds. /glasswright strip switches off the strip alone, for who doesn't use the panel.
local listeners = {}
function LL.Tell(kind) for _, fn in ipairs(listeners) do LL.Ask(fn, kind) end end
function Glasswright.GetBlock(kind) local text = blocks[kind] return text and text:sub(#kind + 2) end
function Glasswright.OnBlock(fn) if type(fn) == "function" then listeners[#listeners + 1] = fn end end

function Glasswright.HasTouch() return LL.touch ~= nil end
function Glasswright.SetPace(pace) LL.pace = type(pace) == "table" and pace or nil end      -- shown by /glasswright

-- Who offers what on one map: Glasswright.SetPlaces(map, { { role, name, title, x, y }, ... }), or nil for nobody.
function Glasswright.SetPlaces(map, list)
  LL.places = LL.Num(map) and type(list) == "table" and { map = map, list = list } or nil
  LL.nearFirst = true
  if LL.Want then LL.Want("S", 0) end
end

-- Where another add-on's buttons would lead: Glasswright.SetWays({ { word, map, land, north, west, hearth }, ... }), land,
-- north and west as the game's UnitPosition gives them, hearth true if the way there starts with the Hearthstone. The panel shows how far each one is.
function Glasswright.SetWays(list)
  LL.ways = type(list) == "table" and list or nil
  if LL.Want then LL.Want("D", 0) end
end
