-- Glasswright: Touch buttons. It waits, and takes no keys, until they are switched on in the helper.
--
-- Gives eleven key combinations one fixed meaning each. When Touch buttons are switched on in the Glasswright helper,
-- one touch on the panel presses one of them, once. This add-on presses nothing itself, and nothing here casts, moves,
-- targets, buys, sells or loots. In a fight it does nothing. A key you already use is left alone.
local VERSION = "1.0.3"

-- The numbers are shared with the helper (Touch.cs) and the panel. F4 is left out on purpose: with Alt or Ctrl it closes things.
local KEYS = { "F1", "F2", "F3", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12" }
for n, key in ipairs(KEYS) do KEYS[n] = "CTRL-SHIFT-" .. key end

local function tidy() return C_Container and C_Container.SortBags or SortBags end
local function guide(what) return { polestar = what } end
local ACTIONS = {
  { "OPENALLBAGS", "TOGGLEBACKPACK" },
  { click = function() tidy()() end, there = function() return type(tidy()) == "function" end },
  guide("repair"), guide("vendor"), guide("auctioneer"), guide("innkeeper"), guide("class trainer"), guide("stable master"), guide("mailbox"), guide("bank"), guide("back"),
}

local owner = CreateFrame("Frame", "GlasswrightTouch", UIParent)
local function button(n, run)
  local b = CreateFrame("Button", "GlasswrightTouch" .. n, owner)
  b:RegisterForClicks("AnyDown")
  if run then b:SetScript("OnClick", function() if not InCombatLockdown() then pcall(run) end end) end
  return "GlasswrightTouch" .. n
end
local buttons, told = {}, nil

-- What a key is to do: one of the game's own commands, or a click on one of the buttons above. Nil if the game or Polestar lacks it.
local function meaning(n, act)
  for _, command in ipairs(act) do if _G["BINDING_NAME_" .. command] then return command end end
  local run = act.click
  if act.polestar == "stable master" and select(2, UnitClass("player")) ~= "HUNTER" then return nil end
  if act.polestar then
    if not (Glasswright.CanGuide and Glasswright.CanGuide(act.polestar)) then return nil end
    run = function() Glasswright.GuideTo(act.polestar) end
  elseif not (act.there and act.there()) then return nil end
  buttons[n] = buttons[n] or button(n, run)
  return nil, buttons[n]
end

-- What works here, with the player's own keys left out: they win, and those buttons are not shown.
local function works(n, act)
  local mine = GetBindingAction(KEYS[n])
  if mine == nil or mine == "" then return meaning(n, act) end
end
local function tell()
  local can = {}
  for n, act in ipairs(ACTIONS) do local command, click = works(n, act) if command or click then can[#can + 1] = n end end
  local list = table.concat(can, " ")
  if list ~= told then told = list Glasswright.SetTouch(VERSION, list) end
end

-- No key is taken while you play. The helper presses Ctrl, then Shift, then the key, a fortieth of a second apart. When Ctrl and
-- Shift go down that close together the keys are lent to the buttons for a moment, and given back. With Touch buttons off in the
-- helper nothing presses them. Keys can't change in a fight, so nothing is lent then.
local CLOSE, MOMENT = 0.15, 0.25
local lent, first, loan = false, nil, 0
local function back(last)                -- "last": the game still allows it while it announces a fight
  if lent and (last or not InCombatLockdown()) then ClearOverrideBindings(owner) lent = false end
end
local function lend()
  if lent or InCombatLockdown() then return end
  for n, act in ipairs(ACTIONS) do
    local command, click = works(n, act)
    if command then SetOverrideBinding(owner, true, KEYS[n], command) lent = true
    elseif click then SetOverrideBindingClick(owner, true, KEYS[n], click) lent = true end
  end
  loan = loan + 1
  local this = loan
  C_Timer.After(MOMENT, function() if this == loan then back() end end)
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "MODIFIER_STATE_CHANGED" }) do owner:RegisterEvent(event) end
owner:SetScript("OnEvent", function(_, event, key, down)
  if event == "MODIFIER_STATE_CHANGED" then
    if key == "LCTRL" and down == 1 then first = GetTime()
    elseif key == "LSHIFT" and down == 1 and first and GetTime() - first <= CLOSE then first = nil lend()
    else first = nil back() end
  else
    back(event == "PLAYER_REGEN_DISABLED")
    if event ~= "PLAYER_REGEN_DISABLED" and not InCombatLockdown() then tell() end
  end
end)
