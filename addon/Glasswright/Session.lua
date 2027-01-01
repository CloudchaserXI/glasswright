-- Glasswright: this session's running totals. A break of more than half an hour starts a new session.
local ADDON, LL = ...
local Num = LL.Num
local BREAK = 1800

local function store()
  GlasswrightDB = GlasswrightDB or {}
  GlasswrightDB.sessions = GlasswrightDB.sessions or {}
  local who = (UnitGUID and LL.Text(UnitGUID("player"))) or "player"
  local s = GlasswrightDB.sessions[who]
  if not s or time() - (s.seen or 0) > BREAK then
    s = { played = 0, xp = 0, quests = 0, money = 0, deaths = 0, log = {}, seen = time() }
    GlasswrightDB.sessions[who] = s
  end
  return s
end

local lastXP, lastNeed, lastMoney, lastTick

function LL.SessionStart()
  lastXP, lastNeed, lastMoney = Num(UnitXP("player")), LL.NeedXP(), Num(GetMoney())
  lastTick = time()
  store()
end

-- Gaining a level empties the bar, so what was left of the old bar is added first.
function LL.SessionXP()
  local xp, need = Num(UnitXP("player")), LL.NeedXP()
  if not (xp and need) then return end
  if lastXP and lastNeed then
    local gain
    if need ~= lastNeed or xp < lastXP then gain = (lastNeed - lastXP) + xp else gain = xp - lastXP end
    local s = store()
    s.xp = s.xp + math.max(0, gain)
  end
  lastXP, lastNeed = xp, need
end

function LL.SessionMoney()
  local now = Num(GetMoney())
  if now and lastMoney then local s = store() s.money = s.money + now - lastMoney end
  lastMoney = now or lastMoney
end

-- The session's own diary, newest last: time, kind, words, and minutes for time spent in a dungeon.
local LINES = 24
function LL.Log(kind, text, minutes)
  local s = store()
  s.log = s.log or {}
  s.log[#s.log + 1] = { time(), kind, LL.Text(text), minutes }
  if #s.log > LINES then table.remove(s.log, 1) end
end

function LL.SessionQuest(id)
  local s = store()
  s.quests = s.quests + 1
  LL.Log("quest", LL.Text(LL.Ask(C_QuestLog and C_QuestLog.GetTitleForQuestID, id)))
end

function LL.SessionDeath() local s = store() s.deaths = (s.deaths or 0) + 1 LL.Log("death", LL.Ask(GetRealZoneText)) end

-- A new zone, or a dungeon entered or left. Zones you only fly over are left out; the one you land in goes in.
-- Right after a loading screen the game can still give the name of the place you came from: inside, the dungeon's own name is asked for
-- instead, and outside nothing is written until the dungeon's name has gone. The game says so once it has.
local behind, since
function LL.LogPlace()
  local s = store()
  local inside = LL.Ask(IsInInstance)
  local name = LL.Text(LL.Ask(GetRealZoneText))
  if LL.True(inside) then
    local own = LL.Text((LL.Ask(GetInstanceInfo)))
    if own ~= "" then name = own end
    if name == "" then return end
    if not s.inside or s.inside[1] ~= name then s.inside = { name, time() } LL.Log("enter", name) end
  else
    if s.inside then
      behind, since = s.inside[1], GetTime()
      LL.Log("leave", s.inside[1], math.floor((time() - s.inside[2]) / 60)) s.inside = nil
      if C_Timer then C_Timer.After(5, function() LL.Try("place", LL.LogPlace) LL.Want("L", 0) end) end
    end
    LL.flying = LL.True(LL.Ask(UnitOnTaxi, "player"))
    if LL.flying or name == "" or behind == name and GetTime() - since < 30 then return end
    if s.zone ~= name then s.zone = name LL.Log("zone", name) end
  end
end

-- "L": one row for each line of the diary: time, kind, words, minutes.
function LL.builders.L()
  local out = {}
  for i, line in ipairs(store().log or {}) do out[i] = LL.Row(line[1], line[2], line[3], line[4] or "") end
  LL.SetBlock("L", out)
end

-- "N": seconds played, XP gained, money made (can be below nothing), quests handed in, deaths.
function LL.builders.N()
  local s = store()
  local now = time()
  if lastTick then s.played = s.played + math.max(0, math.min(BREAK, now - lastTick)) end
  lastTick, s.seen = now, now
  LL.SetBlock("N", { table.concat({ s.played, s.xp, s.money, s.quests, s.deaths or 0 }, "\t") })
end
