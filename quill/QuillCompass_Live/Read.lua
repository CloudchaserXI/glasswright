-- Quill & Compass Live: what the guide needs to know about your character.
--
-- The same reading as in the Quill & Compass add-on, word for word: class, race, sex, faction, level, gold, professions, whether you
-- own a mount, and the numbers of the quests you have handed in or are carrying. Your character's name is never read.
local ADDON, Q = ...
local parts = {}                                -- the last good reading of each part

-- Any call the game lacks, refuses or answers with a hidden value counts as no answer.
local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if not r[1] then return nil end
  for i = 2, 12 do if issecretvalue and issecretvalue(r[i]) then r[i] = nil end end
  return unpack(r, 2, 12)
end
local function whole(v) return type(v) == "number" and v == v and v >= 0 and math.floor(v) or nil end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function short(n)                         -- a number in base 36
  local s = ""
  repeat local d = n % 36 s = DIGITS:sub(d + 1, d + 1) .. s n = (n - d) / 36 until n == 0
  return s
end

-- Professions go out as the game's own skill numbers, so any language works.
local BY_SPELL = { [2259] = 171, [2018] = 164, [7411] = 333, [4036] = 202, [2108] = 165, [2575] = 186, [8613] = 393, [3908] = 197, [2550] = 185, [3273] = 129, [7620] = 356 }
local KNOWN = { [182] = true }
for _, line in pairs(BY_SPELL) do KNOWN[line] = true end

local function professions()
  local found = {}
  if GetProfessions and GetProfessionInfo then
    local list = { pcall(GetProfessions) }
    for i = 2, 8 do
      if list[1] and list[i] then
        local _, _, rank, _, _, _, line = ask(GetProfessionInfo, list[i])
        rank, line = whole(rank), whole(line)
        if rank and KNOWN[line] then found[line] = rank end
      end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local names = { Herbalism = 182 }
    for spell, line in pairs(BY_SPELL) do
      local name = ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, spell)
      if type(name) == "string" then names[name] = line end
    end
    for i = 1, whole((ask(GetNumSkillLines))) or 0 do
      local name, heading, _, rank = ask(GetSkillLineInfo, i)
      rank = whole(rank)
      if type(name) == "string" and not heading and rank and names[name] and not found[names[name]] then found[names[name]] = rank end
    end
  end
  if (whole((ask(UnitLevel, "player"))) or 0) >= 40 and C_MountJournal then       -- 762 is riding: sent once a mount is owned
    for _, id in ipairs(ask(C_MountJournal.GetMountIDs) or {}) do
      if select(11, ask(C_MountJournal.GetMountInfoByID, id)) == true then found[762] = 1 break end
    end
  end
  local out = {}
  for line, rank in pairs(found) do out[#out + 1] = line .. ":" .. rank end
  table.sort(out)
  return #out > 0 and table.concat(out, ",") or nil
end

local function quests()
  local list = ask(C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs)
  if type(list) ~= "table" then return nil end
  local ids, out, last = {}, {}, 0
  for _, id in pairs(list) do ids[#ids + 1] = whole(id) end
  table.sort(ids)
  for _, id in ipairs(ids) do
    if id > last then out[#out + 1] = short(id - last) last = id end
  end
  return #out > 0 and table.concat(out, ".") or nil
end

-- The quests you are carrying, with ! after each one that is ready to hand in.
local function carrying()
  local log, out = C_QuestLog, {}
  local count = whole((ask(log and log.GetNumQuestLogEntries)))
  if not count or type(log.GetInfo) ~= "function" then return nil end
  for i = 1, count do
    local q = ask(log.GetInfo, i)
    local id = type(q) == "table" and not q.isHeader and not q.isHidden and whole(q.questID)
    if id and id > 0 then out[#out + 1] = id .. (ask(log.IsComplete, id) == true and "!" or "") end
  end
  table.sort(out)
  return table.concat(out, ",")
end

local function word(v) return type(v) == "string" and v:match("^%a+$") or nil end

-- Each part is read on its own, and a part that gets no answer keeps its last good reading.
local take = {}
function take.who()
  local _, class = ask(UnitClass, "player")
  local _, race = ask(UnitRace, "player")
  parts.class = word(class) or parts.class
  parts.race = word(race) or parts.race
  local sex = ask(UnitSex, "player")
  parts.sex = sex == 2 and "M" or sex == 3 and "F" or parts.sex
  parts.faction = word((ask(UnitFactionGroup, "player"))) or parts.faction
  parts.level = whole((ask(UnitLevel, "player"))) or parts.level
end
function take.gold()
  local money = whole((ask(GetMoney)))
  parts.gold = money and math.floor(money / 10000) or parts.gold
end
function take.skills() parts.skills = ask(professions) or parts.skills end
function take.quests() parts.quests = ask(quests) or parts.quests end
function take.log() parts.log = ask(carrying) or parts.log end
-- An empty character has no backpack either, so with no backpack nothing is read.
local function here()
  local slots = ask(C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots, 0)
  return slots ~= 0
end
local function read() if here() then for _, fn in pairs(take) do fn() end end end

Q.parts, Q.take, Q.here, Q.read, Q.ask = parts, take, here, read, ask
