-- Glasswright: when things are read, how often the strip changes, and the /glasswright command.
local ADDON, LL = ...

-- ------------------------------------------------------------------ what is due
-- Text is rebuilt a moment after something changes, one block at a time, and not in a fight. Only a boss that falls, another floor, or a battleground doesn't wait.
local due, atOnce = {}, {}
function LL.Want(kind, delay, now)
  if now then atOnce[kind] = true end
  local at = GetTime() + (delay or 0.5)
  if not due[kind] or due[kind] > at then due[kind] = at end
end
local Want = LL.Want
local ORDER = { "H", "V", "U", "X", "Z", "A", "D", "B", "I", "T", "Q", "M", "N", "G", "S", "P", "R", "W", "L", "Y", "F", "E", "J", "O", "recipes" }       -- bags first: others count from them
local function wantAll(delay) for i, kind in ipairs(ORDER) do if kind ~= "recipes" then Want(kind, delay + i * 0.05) end end end

-- "H": how things stand. This add-on's version, the game's version, any link to a guide, and each part that failed.
function LL.builders.H()
  local version, _, _, interface = LL.Ask(GetBuildInfo)
  local out = { LL.Row("addon", LL.VERSION), LL.Row("game", LL.Text(version), LL.Num(interface), LL.TESTED) }
  if LL.link then out[#out + 1] = LL.Row("link", LL.link.name, LL.link.version, LL.link.fine and 1 or 0) end
  if LL.touch then out[#out + 1] = LL.Row("touch", LL.touch.version, LL.touch.can) end
  local parts = {}
  for part in pairs(LL.faults) do if #part <= 7 then parts[#parts + 1] = part end end       -- a slip in one event is not a part
  table.sort(parts)
  for _, part in ipairs(parts) do out[#out + 1] = LL.Row("fault", part) end
  LL.SetBlock("H", out)
end

LL.builders.recipes = function() LL.ReadRecipes() Want("P", 0.2) end      -- not a block: it only writes recipes down
local function buildDue()
  local fight, now = LL.InCombat(), GetTime()
  for _, kind in ipairs(ORDER) do
    if due[kind] and due[kind] <= now and (not fight or atOnce[kind]) then
      due[kind], atOnce[kind] = nil, nil
      if not LL.Try(kind, LL.builders[kind]) and kind ~= "recipes" then LL.SetBlock(kind, {}) end
      return
    end
  end
end

-- ------------------------------------------------------------------ the clock
-- Changed text goes out in a short burst. Otherwise the strip repaints only when a number on the panel changed, at
-- most four times a second. Standing still it goes on at that pace with what has been sent before, a piece at a time: whoever
-- switches away from the game just after logging in misses the burst, and has the rest soon after coming back. For the first ten minutes it goes twice as fast.
local TICK, CALM, FRESH, REFRESH = 0.066, 0.25, 0.13, 30
local sinceTick, sincePaint, sinceText, sinceRefresh, last = 0, 9, 9, 0, ""

local function onUpdate(_, elapsed)
  sinceTick = sinceTick + elapsed
  if sinceTick < TICK then return end
  sincePaint, sinceText, sinceRefresh = sincePaint + sinceTick, sinceText + sinceTick, sinceRefresh + sinceTick
  sinceTick = 0
  local _, tall = GetPhysicalScreenSize()          -- another resolution, or a window made larger or smaller: the squares have to be whole pixels again
  if tall ~= LL.laidFor then LL.LayoutStrip() end
  if sinceRefresh >= REFRESH then sinceRefresh = 0 Want("Z", 0) Want("I", 0) Want("N", 0) Want("Y", 0) for part in pairs(LL.faults) do if LL.builders[part] then Want(part, 1) end end end
  LL.Try("event flight", LL.WatchFlight)
  LL.Try("event way in", LL.Outside)
  LL.Try("event floor", LL.WatchFloor)
  LL.Try("event battle", LL.WatchBattle)
  if LL.flying and not LL.True(LL.Ask(UnitOnTaxi, "player")) then LL.flying = false LL.LogPlace() Want("L") end      -- landed
  buildDue()
  local text = LL.TextWaiting() or (math.min(sinceText, sincePaint) >= (LL.Fresh() and FRESH or CALM))
  if not text and sincePaint < CALM then return end
  if not LL.Try("frame", LL.FillFrame, text) then return end
  local now = table.concat(LL.frame, ",", 3, 33)
  if not text and now == last then return end
  last, sincePaint = now, 0
  if text then sinceText = 0 end
  LL.Paint()
end

function LL.Start()
  LL.started = GetTime()
  LL.LayoutStrip()
  LL.strip:SetScript("OnUpdate", onUpdate)
  LL.strip:Show()
  wantAll(1)
end

function LL.Stop()
  if not LL.strip then return end
  LL.strip:SetScript("OnUpdate", nil)
  LL.strip:Hide()
end

-- ------------------------------------------------------------------ is the helper new enough
-- The helper keeps a folder of its own beside this one, with nothing in it but its version. None there means no helper, or one from before 1.2.2.
-- Said in the chat once a day at most, when you log in, and only if this add-on needs a newer one.
local function number(v)
  local a, b, c = LL.Text(v):match("^(%d+)%.(%d+)%.(%d+)$")
  return a and a * 1000000 + b * 1000 + c
end
function LL.HelperWord()
  local ask = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  local is, store = LL.Ask(ask, "Glasswright_Helper", "Version"), LL.Text((LL.Ask(ask, "Glasswright_Helper", "X-From"))) == "Microsoft Store"
  local has = number(is)
  if has and has >= number(LL.HELPER) then return nil end
  return (has and "the helper on this PC is " .. is .. ", and this add-on needs " .. LL.HELPER or "the helper on this PC is older than this add-on, or missing") .. ", so the panel may miss things. "
    .. (store and "Update Cloudchaser Addons in the Microsoft Store, under Library, then start the game again." or "Close the game for a minute and it updates itself. If you see this again, run Set up from cloudchaserxi.com/glasswright.")
end
local function askAfterHelper()
  if not LL.Setting("on") or not LL.Setting("strip") or not LL.HelperWord() or time() - (LL.Setting("helperSaid") or 0) < 20 * 3600 then return end
  C_Timer.After(10, function() local word = LL.HelperWord() if word then LL.SetSetting("helperSaid", time()) print("Glasswright: " .. word) end end)
end

-- ------------------------------------------------------------------ events
local events = {
  PLAYER_LOGIN = function() LL.SessionStart() if LL.Setting("on") then LL.Start() end LL.Try("event minimap", LL.MinimapButton) end,
  PLAYER_ENTERING_WORLD = function(login) if LL.True(login) then LL.Try("event helper", askAfterHelper) end LL.LogPlace() LL.FlightStarts() LL.EnterDungeon() LL.EnterBattle() wantAll(2) end,
  PLAYER_REGEN_ENABLED = function() LL.LeaveFight() wantAll(1) end,
  ZONE_CHANGED_NEW_AREA = function() LL.LogPlace() Want("L") Want("W", 1.5) Want("Z") Want("M", 1) Want("A", 1) Want("Q", 1) end,
  MAP_EXPLORATION_UPDATED = function() Want("A", 1) end,
  ZONE_CHANGED = function() Want("Z") end,
  ZONE_CHANGED_INDOORS = function() Want("Z") end,
  QUEST_LOG_UPDATE = function() Want("Q", 1) end,
  QUEST_TURNED_IN = function(id) LL.SessionQuest(id) Want("N") Want("L") end,
  BAG_UPDATE_DELAYED = function() Want("B") Want("T", 0.8) Want("P", 1.5) end,
  GET_ITEM_INFO_RECEIVED = function() Want("B", 2) Want("T", 2.3) Want("G", 2.6) Want("E", 3) Want("J", 3.2) end,
  UPDATE_INVENTORY_DURABILITY = function() Want("B", 1) Want("G", 1.2) end,
  MERCHANT_SHOW = function() Want("B", 0.3) end,
  MERCHANT_CLOSED = function() Want("B", 0.3) end,
  PLAYER_EQUIPMENT_CHANGED = function() Want("G", 1) Want("I", 1) Want("T", 1) end,
  PLAYER_LEVEL_UP = function(level) LL.Log("level", LL.Num(level) or UnitLevel("player")) Want("L") Want("I", 1) end,
  PLAYER_DEAD = function() LL.SessionDeath() LL.BattleDeath() Want("N") Want("L") end,
  SKILL_LINES_CHANGED = function() Want("P", 1) end,
  TRADE_SKILL_SHOW = function() Want("recipes", 1) end,
  TRADE_SKILL_LIST_UPDATE = function() Want("recipes", 1) end,
  UPDATE_FACTION = function() Want("R", 2) end,
  PLAYER_XP_UPDATE = function() LL.SessionXP() Want("I", 1) Want("N", 1) end,
  PLAYER_MONEY = function() LL.SessionMoney() Want("N", 1) end,
  UNIT_PET = function() Want("T", 1) end,
  UPDATE_SHAPESHIFT_FORM = function() Want("T", 0.2) end,
  WEAPON_ENCHANT_CHANGED = function() Want("T", 0.5) end,
  UNIT_AURA = function() Want("T", 0.5) end,
  HEARTHSTONE_BOUND = function() Want("I") end,
  DIEL_CYCLE_CHANGED = function() Want("Y", 0) end,
  TAXIMAP_OPENED = function() LL.ReadNodes() end,
}
for name, fn in pairs(LL.dungeonEvents) do events[name] = fn end
for name, fn in pairs(LL.battleEvents) do events[name] = fn end
LL.events = events
local listener = CreateFrame("Frame")
for name in pairs(events) do                                                       -- an event the game lacks is skipped
  if name == "UNIT_AURA" then pcall(listener.RegisterUnitEvent, listener, name, "player") else pcall(listener.RegisterEvent, listener, name) end
end
listener:SetScript("OnEvent", function(_, name, ...)
  LL.Try("event " .. name, events[name], ...)
end)

-- ------------------------------------------------------------------ /glasswright
local RANGE = { cell = { 2, 6 }, height = { 1, 6 }, dim = { 10, 100 } }
local CORNER = { tl = "top left", tr = "top right", bl = "bottom left", br = "bottom right" }

SLASH_GLASSWRIGHT1 = "/glasswright"
SlashCmdList.GLASSWRIGHT = function(message)
  local word, value = (message or ""):lower():match("^(%S*)%s*(%S*)")
  local function say(text) print("Glasswright: " .. text) end
  local function apply() if LL.strip then LL.LayoutStrip() end end
  if word == "on" then LL.SetSetting("on", true) LL.Start() say("on.")
  elseif word == "off" then LL.SetSetting("on", false) LL.Stop() say("off.")
  elseif word == "corner" and CORNER[value] then LL.SetSetting("corner", value) apply() say("strip is now " .. CORNER[value] .. ".")
  elseif word == "strip" then LL.SetSetting("strip", not LL.Setting("strip")) apply() say(LL.Setting("strip") and "strip shown." or "strip hidden, so the panel gets nothing. The data stays there for other add-ons.")
  elseif word == "battle" then for _, line in ipairs(LL.BattleWords()) do say(line) end
  elseif word == "minimap" and LL.ShowButton then say("its button by the minimap is " .. (LL.ShowButton() and "shown." or "hidden."))
  elseif RANGE[word] and tonumber(value) then
    local v = math.floor(math.max(RANGE[word][1], math.min(RANGE[word][2], tonumber(value))))
    LL.SetSetting(word, v) apply() say(word .. " is now " .. v .. ".")
  else
    say("version " .. LL.VERSION .. ", " .. (LL.Setting("on") and "on" or "off") .. ", strip " .. (LL.Setting("strip") and (CORNER[LL.Setting("corner")] or "top right") or "hidden")
      .. ", guide " .. (LL.guide and "linked" or "none") .. (LL.pace and string.format(" (longest hold on a frame: %.0f ms at first, %.0f since, %.0f for the rest; %d answers; %.0f while loading)", LL.pace.first or 0, LL.pace.since or 0, LL.pace.rest or 0, LL.pace.questions or 0, LL.pace.loading or 0) or "") .. (LL.lastError and (". Last fault: " .. LL.lastError) or "."))
    if LL.Setting("strip") and LL.HelperWord() then say(LL.HelperWord()) end
    say("/glasswright on, off, minimap (shows or hides the button), battle (what the game gave in your last battleground), strip (shows or hides the strip alone), corner (tl, tr, bl or br), cell 2 to 6, height 1 to 6, dim 10 to 100")
  end
end

-- ------------------------------------------------------------------ the game's add-on menu, by the minimap
-- The game calls these by the names in the .toc: pointed at, it says how things stand; a click does what /glasswright corner, on and off do.
local NEXT = { tr = "tl", tl = "bl", bl = "br", br = "tr" }
function Glasswright_MenuEnter(_, button)
  if not (GameTooltip and button) then return end
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:SetText("Glasswright " .. LL.VERSION, 1, 0.82, 0)
  local on = LL.Setting("on")
  GameTooltip:AddLine(on and not LL.Setting("strip") and "On, with its strip hidden" or on and "On, with its strip at the " .. (CORNER[LL.Setting("corner")] or CORNER.tr) or "Switched off", 1, 1, 1)
  if on then GameTooltip:AddLine("Click: move the strip to the next corner", 0.8, 0.8, 0.8) end
  GameTooltip:AddLine("Right-click: switch it " .. (on and "off" or "on"), 0.8, 0.8, 0.8)
  GameTooltip:Show()
end
function Glasswright_MenuLeave() if GameTooltip then GameTooltip:Hide() end end
function Glasswright_MenuClick(_, mouse)
  Glasswright_MenuLeave()
  if mouse == "RightButton" then SlashCmdList.GLASSWRIGHT(LL.Setting("on") and "off" or "on")
  elseif LL.Setting("on") then SlashCmdList.GLASSWRIGHT("corner " .. (NEXT[LL.Setting("corner")] or "tl")) end
end

-- ------------------------------------------------------------------ the button by the minimap
-- Drawers that gather minimap buttons often hide the game's add-on menu, and take real buttons only. With LibDBIcon there (many
-- add-ons bring it) the button is made by that, so every drawer knows it. Without, it is a plain one of our own.
local ICON = "Interface\\AddOns\\Glasswright\\Icon.tga"
local function place(button, angle)
  if button:GetParent() ~= Minimap then return end                     -- a drawer has it: it stays where that put it
  local x, y, r = math.cos(math.rad(angle)), math.sin(math.rad(angle)), Minimap:GetWidth() / 2 + 5
  if GetMinimapShape and GetMinimapShape() == "SQUARE" then local k = 1 / math.max(math.abs(x), math.abs(y)) x, y = x * k, y * k end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end

local function plain(saved)
  local button = CreateFrame("Button", "GlasswrightMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local function picture(layer, file, size, x, y)
    local t = button:CreateTexture(nil, layer)
    t:SetTexture(file) t:SetSize(size, size) t:SetPoint("TOPLEFT", x, y)
    return t
  end
  picture("BACKGROUND", "Interface\\Minimap\\UI-Minimap-Background", 20, 7, -5)
  button.icon = picture("ARTWORK", ICON, 17, 7, -6)
  picture("OVERLAY", "Interface\\Minimap\\MiniMap-TrackingBorder", 53, 0, 0)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", Glasswright_MenuClick)
  button:SetScript("OnEnter", function(self) Glasswright_MenuEnter(nil, self) end)
  button:SetScript("OnLeave", Glasswright_MenuLeave)
  button:SetScript("OnDragStart", function(self)
    Glasswright_MenuLeave()
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      if mx then saved.minimapPos = math.deg(math.atan2(cy / s - my, cx / s - mx)) % 360 place(self, saved.minimapPos) end
    end)
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  place(button, saved.minimapPos)
  return button
end

function LL.MinimapButton()
  if not Minimap or LL.ShowButton then return end
  GlasswrightDB = GlasswrightDB or {}
  local saved = GlasswrightDB.minimap or { hide = false, minimapPos = 205 }
  GlasswrightDB.minimap = saved
  local lib, broker = LibStub and LibStub("LibDBIcon-1.0", true), LibStub and LibStub("LibDataBroker-1.1", true)
  local made = lib and broker and pcall(function()
    lib:Register(ADDON, broker:NewDataObject(ADDON, { type = "launcher", label = "Glasswright", tocname = ADDON, icon = ICON,
      OnClick = Glasswright_MenuClick, OnEnter = function(button) Glasswright_MenuEnter(nil, button) end, OnLeave = Glasswright_MenuLeave }), saved)
  end)
  if lib and not made then pcall(lib.Hide, lib, ADDON) end
  local own = not made and plain(saved) or nil
  if own and saved.hide then own:Hide() end
  function LL.ShowButton()                                              -- /glasswright minimap: shows it, or hides it
    saved.hide = not saved.hide
    if made then if saved.hide then lib:Hide(ADDON) else lib:Show(ADDON) end
    elseif saved.hide then own:Hide() else own:Show() end
    return not saved.hide
  end
end
