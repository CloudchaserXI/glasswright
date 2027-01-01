-- Quill & Compass Live: hands the reading to Cloudchaser Addons on this PC, so the guide follows you while you play.
--
-- An add-on cannot send anything out of the game. So the reading is drawn as a thin strip of dim coloured squares, two or three pixels high, in a
-- corner of the game window, and the program reads that off the screen. If Glasswright is there, its strip carries this too and
-- nothing is drawn here. Nothing is sent over the network, no key is pressed and nothing in the game is changed.
local ADDON, Q = ...
local parts, take, here, read, ask = Q.parts, Q.take, Q.here, Q.read, Q.ask
local floor, random = math.floor, math.random

-- ------------------------------------------------------------------ two messages
-- "C" is short and changes often. "K" is the long list of finished quests and changes only when you hand one in. Both begin with the same
-- number, picked at each login, so that one character's quests are never put beside another's level.
local visitor = random(1, 999999999)
local blocks, waiting, given = {}, {}, {}

local function line()
  if not parts.class or not parts.level then return nil end
  return table.concat({ "FFGA1", parts.faction or "", parts.class, parts.race or "", parts.level, parts.gold or "", parts.skills or "", "", parts.sex or "", parts.log or "" }, ";")
end

local function glass() return type(Glasswright) == "table" and Glasswright.SetCode ~= nil and GlasswrightStrip ~= nil and GlasswrightStrip:IsShown() end
local function tell()
  local short = line()
  if not short then return end
  local now = { C = "C\n" .. visitor .. "\n" .. short, K = "K\n" .. visitor .. "\n" .. (parts.quests or "") }
  for kind, text in pairs(now) do if blocks[kind] ~= text then blocks[kind] = text waiting[kind] = 2 end end
  if type(Glasswright) == "table" and Glasswright.SetCode then
    for kind, text in pairs(blocks) do if given[kind] ~= text then given[kind] = text Glasswright.SetCode(kind, text:sub(3)) end end
  end
end

-- ------------------------------------------------------------------ the strip, when it has to draw its own
-- The same layout as Glasswright's: 8 squares to find it by, then 96 bytes of three squares each, the last of them a checksum. The first
-- byte is 200, which says that there is only this in it.
local BYTES, CHUNK, SYNC = 96, 49, { 7, 0, 7, 0, 1, 4, 2, 7 }
local CORNERS = { tl = "TOPLEFT", tr = "TOPRIGHT", bl = "BOTTOMLEFT", br = "BOTTOMRIGHT" }
local CELL, LEVEL = 3, 0.25
local strip, squares, shown, frame, laidFor = nil, {}, {}, {}, nil

local function colour(i, v)
  if shown[i] == v then return end
  shown[i] = v
  squares[i]:SetColorTexture(v >= 4 and LEVEL or 0, v % 4 >= 2 and LEVEL or 0, v % 2 == 1 and LEVEL or 0, 1)
end

local function layout()
  local count = #SYNC + BYTES * 3
  if not strip then
    strip = CreateFrame("Frame", "QuillCompassLiveStrip", nil)
    strip:SetFrameStrata("TOOLTIP")
    strip:SetFrameLevel(9000)
    for i = 1, count do
      local t = strip:CreateTexture(nil, "OVERLAY")
      if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
      if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
      squares[i] = t
    end
  end
  local _, high = GetPhysicalScreenSize()
  laidFor = high
  high = high and high > 0 and high or 1080
  local pixel = 768 / high
  local tall = (high >= 1800 and 3 or 2) * pixel      -- Windows can draw a border over the outermost row: the helper then reads the next one in
  local point = CORNERS[QuillCompassLiveCorner] or "TOPRIGHT"
  strip:ClearAllPoints()
  strip:SetSize(count * CELL * pixel, tall)
  strip:SetPoint(point, nil, point, 0, 0)
  for i = 1, count do
    squares[i]:ClearAllPoints()
    squares[i]:SetSize(CELL * pixel, tall)
    squares[i]:SetPoint("TOPLEFT", strip, "TOPLEFT", (i - 1) * CELL * pixel, 0)
    shown[i] = nil
  end
  for i, v in ipairs(SYNC) do colour(i, v) end
end

local sending, sequence = { text = "", at = 0, id = 0 }, 0
local function piece()
  if sending.at >= #sending.text then
    local kind = waiting.C and "C" or waiting.K and "K" or sending.kind == "C" and "K" or "C"
    if not blocks[kind] then return end
    if sending.kind ~= kind or sending.text ~= blocks[kind] then sending.id = sending.id % 255 + 1 end       -- the same again keeps its number: it fills in what was missed
    sending.kind, sending.text, sending.at, sending.quick = kind, blocks[kind], 0, waiting[kind] ~= nil
    if waiting[kind] then waiting[kind] = waiting[kind] > 1 and waiting[kind] - 1 or nil end
  end
  local at, part = sending.at, sending.text:sub(sending.at + 1, sending.at + CHUNK)
  sending.at = at + #part
  return at, part
end

local function paint()
  for i = 1, BYTES do frame[i] = 0 end
  sequence = sequence % 255 + 1
  frame[1], frame[2], frame[3] = 200, sequence, InCombatLockdown and InCombatLockdown() and 1 or 0
  local at, part = piece()
  if at then
    frame[41], frame[42], frame[43], frame[44], frame[45], frame[46] = sending.id, floor(at / 256), at % 256, floor(#sending.text / 256), #sending.text % 256, #part
    for i = 1, #part do frame[46 + i] = part:byte(i) end
  end
  local sum = 90
  for i = 1, BYTES - 1 do sum = (sum + frame[i] * (i % 7 + 1)) % 256 end
  frame[BYTES] = sum
  for i = 1, BYTES do
    local b, ones, x = frame[i], 0, frame[i]
    while x > 0 do ones = ones + x % 2 x = floor(x / 2) end
    local k = #SYNC + (i - 1) * 3
    colour(k + 1, floor(b / 32)) colour(k + 2, floor(b / 4) % 8) colour(k + 3, (b % 4) * 2 + (ones % 2 == 0 and 1 or 0))
  end
end

-- Quick while there is something new, then twice a second, so that a program opened later still gets it all.
local since = 0
local clock = CreateFrame("Frame")
clock:SetScript("OnUpdate", function(_, elapsed)
  since = since + elapsed
  if since < ((next(waiting) or sending.quick and sending.at < #sending.text) and 0.066 or 0.5) then return end
  since = 0
  if type(GlasswrightStrip) == "table" and GlasswrightStrip:IsShown() then      -- one strip is enough
    if strip then strip:Hide() end
    return
  end
  if not blocks.C then return end
  local _, high = GetPhysicalScreenSize()                                   -- another resolution or window size: whole pixels again
  if not strip or high ~= laidFor then layout() end
  strip:Show()
  paint()
end)

SLASH_QUILLCOMPASSLIVE1 = "/qclive"
SlashCmdList.QUILLCOMPASSLIVE = function(said)
  local to = type(said) == "string" and said:lower():match("^%s*corner%s+(%a%a)%s*$")
  if to and CORNERS[to] then QuillCompassLiveCorner = to if strip then layout() end print("Quill & Compass Live: the strip has moved.")
  else print("Quill & Compass Live: " .. (glass() and "Glasswright's strip carries it." or "/qclive corner tl, tr, bl or br moves the strip to another corner.")) end
end

-- The game's add-on menu, by the minimap: it calls these by the names in the .toc.
local NEXT = { TOPRIGHT = "tl", TOPLEFT = "bl", BOTTOMLEFT = "br", BOTTOMRIGHT = "tr" }
function QuillCompassLive_MenuEnter(_, button)
  if not (GameTooltip and button) then return end
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:SetText("Quill & Compass Live", 1, 0.82, 0)
  GameTooltip:AddLine(glass() and "On, carried by Glasswright's strip" or "On, with a strip of its own", 1, 1, 1)
  if not glass() then GameTooltip:AddLine("Click: move the strip to the next corner", 0.8, 0.8, 0.8) end
  GameTooltip:Show()
end
function QuillCompassLive_MenuLeave() if GameTooltip then GameTooltip:Hide() end end
function QuillCompassLive_MenuClick()
  QuillCompassLive_MenuLeave()
  SlashCmdList.QUILLCOMPASSLIVE(glass() and "" or "corner " .. NEXT[CORNERS[QuillCompassLiveCorner] or "TOPRIGHT"])
end

-- ------------------------------------------------------------------ when it reads
-- Not while you log out or a loading screen is up: the game then answers "no gold" and "no professions". And never in a fight.
local listener = CreateFrame("Frame")
local awake, visit, due, queued = false, 0, {}, false
local CHANGES = { PLAYER_MONEY = "gold", PLAYER_LEVEL_UP = "who", SKILL_LINES_CHANGED = "skills", NEW_MOUNT_ADDED = "skills", QUEST_TURNED_IN = "quests", QUEST_ACCEPTED = "log", QUEST_REMOVED = "log", QUEST_LOG_UPDATE = "log" }

local function catchUp()
  if awake and InCombatLockdown and InCombatLockdown() then return C_Timer.After(3, catchUp) end
  queued = false
  if awake and here() then for part in pairs(due) do take[part]() end tell() end
  due = {}
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD" }) do pcall(listener.RegisterEvent, listener, event) end
for event in pairs(CHANGES) do pcall(listener.RegisterEvent, listener, event) end
listener:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LEAVING_WORLD" then awake, visit = false, visit + 1
  elseif event == "PLAYER_ENTERING_WORLD" then
    visit = visit + 1
    local this = visit
    C_Timer.After(5, function() if this == visit then awake = true for part in pairs(take) do due[part] = true end if not queued then queued = true catchUp() end end end)
  elseif awake then
    due[CHANGES[event]] = true
    if not queued then queued = true C_Timer.After(2, catchUp) end
  end
end)
