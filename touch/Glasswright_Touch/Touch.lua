-- Glasswright: Touch buttons. Optional, and a download of its own.
--
-- Gives eleven key combinations one fixed meaning each. When Touch buttons are switched on in the Glasswright helper,
-- one touch on the panel presses one of them, once. This add-on presses nothing itself, and nothing here casts, moves,
-- targets, buys, sells or loots. In a fight every one of the keys does nothing. A key you already use is left alone.
local VERSION = "1.0.0"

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
local nothing, buttons, told = button(0), {}, nil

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

-- Keys can only change outside a fight, so on the way into one they are all pointed at the button that does nothing.
local function bind(fight)
  local can = {}
  for n, act in ipairs(ACTIONS) do
    local mine = GetBindingAction(KEYS[n])                     -- the player's own use of this key, which wins
    if mine == nil or mine == "" then
      local command, click = meaning(n, act)
      if fight or not (command or click) then SetOverrideBindingClick(owner, true, KEYS[n], nothing)
      else
        if command then SetOverrideBinding(owner, true, KEYS[n], command) else SetOverrideBindingClick(owner, true, KEYS[n], click) end
        can[#can + 1] = n
      end
    else SetOverrideBinding(owner, true, KEYS[n], nil) end
  end
  if fight then return end
  local list = table.concat(can, " ")
  if list ~= told then told = list Glasswright.SetTouch(VERSION, list) end
end

owner:RegisterEvent("PLAYER_ENTERING_WORLD") owner:RegisterEvent("PLAYER_REGEN_DISABLED") owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_DISABLED" then bind(true) elseif not InCombatLockdown() then bind(false) end
end)
