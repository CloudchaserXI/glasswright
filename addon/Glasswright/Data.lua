-- Glasswright: what is read from the game, and how it is laid out for the helper.
local ADDON, LL = ...
local Num, Text, True, Ask = LL.Num, LL.Text, LL.True, LL.Ask
local floor, min, max = math.floor, math.min, math.max

local function row(...)
  local r = { ... }
  for i = 1, select("#", ...) do r[i] = r[i] == nil and "" or tostring(r[i]) end
  return table.concat(r, "\t")
end
LL.Row = row
local function round(v, places) v = Num(v) return v and string.format("%." .. (places or 0) .. "f", v) or "" end
LL.Round = round

-- Forever keeps most item calls under C_Item and C_Container.
local ItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local ItemKind = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant

-- The map you are on. Over some rivers and out at sea the game names no zone and gives its map of the whole continent instead:
-- there the last zone's map stays, until the next one.
local lastZone
local kinds = {}
local function here()
  local map = Num(Ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  if map and kinds[map] == nil then
    local info = Ask(C_Map.GetMapInfo, map)
    kinds[map] = type(info) == "table" and Num(info.mapType) or false
  end
  local kind = map and kinds[map]
  local between = kind and kind <= 2 and not True((Ask(IsInInstance)))
  if between and lastZone then return lastZone, true end
  if kind == 3 then lastZone = map elseif map and not between then lastZone = nil end
  return map, false
end
Glasswright.Here = here

local function pointXY(p)
  if LL.Hidden(p) or type(p) ~= "table" then return nil end
  local x, y
  if p.GetXY then x, y = Ask(p.GetXY, p) else x, y = p.x, p.y end
  x, y = Num(x), Num(y)
  if x and y then return x, y end
end

-- ------------------------------------------------------------------ bags
local LAST_BAG = (NUM_BAG_SLOTS or 4) + (NUM_REAGENTBAG_SLOTS or 0)
local bags = { free = 0, total = 0, items = {} }
LL.bags = bags

local function readBags()
  local box = C_Container
  LL.Need(box and box.GetContainerNumSlots, "bag calls")
  bags.free, bags.total, bags.items = 0, 0, {}
  for bag = 0, LAST_BAG do
    local slots = Num(Ask(box.GetContainerNumSlots, bag)) or 0
    if bag <= (NUM_BAG_SLOTS or 4) then             -- a reagent bag's items count, its slots do not
      bags.total = bags.total + slots
      bags.free = bags.free + (Num((Ask(box.GetContainerNumFreeSlots, bag))) or 0)
    end
    for slot = 1, slots do
      local it = Ask(box.GetContainerItemInfo, bag, slot)
      local id = type(it) == "table" and Num(it.itemID)
      if id then
        local seen = bags.items[id]
        local count = Num(it.stackCount) or 1
        if not seen then
          local info = { Ask(ItemInfo, id) }
          local kind = { Ask(ItemKind, id) }
          seen = { n = 0, stacks = {}, quality = Num(it.quality) or 1, name = Text(it.itemName or info[1]), sell = Num(info[11]) or 0, picture = Num(it.iconFileID),
            class = Num(kind[6]), sub = Num(kind[7]), level = Num(info[4]) }
          if it.hasNoValue then seen.sell = 0 end
          bags.items[id] = seen
        end
        seen.n = seen.n + count
        seen.stacks[#seen.stacks + 1] = count
      end
    end
  end
end

-- Item classes are numbers, so this works in every language: 0 is consumable (1 potion, 5 food and drink, 7 bandage).
local function countKind(class, sub)
  local n, most, picture = 0, 0, nil
  for _, it in pairs(bags.items) do
    if it.class == class and it.sub == sub then
      n = n + it.n
      if it.n > most then most, picture = it.n, it.picture end
    end
  end
  return n, picture
end

local function wear()
  local worst, slot, sum, n = nil, nil, 0, 0
  for i = 1, 18 do
    local now, full = Ask(GetInventoryItemDurability, i)
    now, full = Num(now), Num(full)
    if now and full and full > 0 then
      local p = now / full * 100
      sum, n = sum + p, n + 1
      if not worst or p < worst then worst, slot = p, i end
    end
  end
  return worst, slot, n > 0 and sum / n or nil
end

-- "B": head line = free, total, junk count, junk value, food and drink, worst slot, its condition, average condition,
-- repair bill (only while a repairer is open). Then a row for each kind of thing carried, the dearest first: name, count,
-- quality, vendor value of them all, picture, item class, and how many are in each slot.
local function buildBags()
  readBags()
  local rows, junk, junkValue = {}, 0, 0
  for _, it in pairs(bags.items) do
    local value = it.sell * it.n
    if it.quality == 0 then junk, junkValue = junk + it.n, junkValue + value end
    rows[#rows + 1] = { it.name, it.n, it.quality, value, it.picture or 0, it.class or 15, table.concat(it.stacks, ",") }
  end
  table.sort(rows, function(a, b) if a[4] ~= b[4] then return a[4] > b[4] end return a[1] < b[1] end)
  local worst, slot, average = wear()
  local bill = MerchantFrame and MerchantFrame:IsShown() and Num((Ask(GetRepairAllCost))) or nil
  local out = { row(bags.free, bags.total, junk, junkValue, (countKind(0, 5)), slot, round(worst), round(average), bill) }
  for i = 1, min(96, #rows) do out[#out + 1] = row(unpack(rows[i])) end
  LL.SetBlock("B", out)
end

-- ------------------------------------------------------------------ character
local function best(fn)          -- the highest of the six magic schools
  local top
  for school = 2, 7 do local v = Num((Ask(fn, school))) if v and (not top or v > top) then top = v end end
  return top
end

-- "I": first line = name, class token, level, XP, XP needed, rested XP, bind place, hearthstone seconds left.
-- Then one "key value" row per stat the game gives; the panel picks what suits the class or the player's choice.
local function buildCharacter()
  local class = select(2, UnitClass("player"))
  local started, length = Ask(C_Container and C_Container.GetItemCooldown, 6948)
  started, length = Num(started) or 0, Num(length) or 0
  local wait = length > 0 and max(0, started + length - GetTime()) or 0
  local out = { row(Text(UnitName("player")), Text(class), Num(UnitLevel("player")), Num(UnitXP("player")), LL.NeedXP(),
    Num(GetXPExhaustion()) or 0, Text(Ask(GetBindLocation)), floor(wait)) }
  local function stat(key, value) if value and value ~= "" then out[#out + 1] = row(key, value) end end
  stat("health", Num((Ask(UnitHealthMax, "player"))))
  local _, power = Ask(UnitPowerType, "player")
  stat("power", Num((Ask(UnitPowerMax, "player"))))
  stat("powertype", Text(power))
  stat("armour", Num((select(2, Ask(UnitArmor, "player")))))
  for i, key in ipairs({ "strength", "agility", "stamina", "intellect", "spirit" }) do
    stat(key, Num((select(2, Ask(UnitStat, "player", i)))))
  end
  local function attack(fn)
    local base, plus, minus = Ask(fn, "player")
    base = Num(base)
    return base and base + (Num(plus) or 0) + (Num(minus) or 0)
  end
  stat("attack", attack(UnitAttackPower))
  stat("ranged", attack(UnitRangedAttackPower))
  stat("crit", round((Ask(GetCritChance)), 1))
  stat("rangedcrit", round((Ask(GetRangedCritChance)), 1))
  stat("spellcrit", round(best(GetSpellCritChance), 1))
  stat("spell", best(GetSpellBonusDamage))
  stat("healing", Num((Ask(GetSpellBonusHealing))))
  stat("dodge", round((Ask(GetDodgeChance)), 1))
  stat("parry", round((Ask(GetParryChance)), 1))
  stat("block", round((Ask(GetBlockChance)), 1))
  LL.SetBlock("I", out)
end

-- ------------------------------------------------------------------ the tile that changes with the class
-- Reagents by item number. The game supplies the names, so a number it does not know is simply left out.
LL.REAGENTS = {
  PRIEST = { 17028, 17029, 17056 }, MAGE = { 17031, 17032, 17020, 17056 }, WARLOCK = { 6265 }, SHAMAN = { 17030 },
  PALADIN = { 21177, 17033 }, DRUID = { 17021, 17026 }, ROGUE = { 5140, 5530 },
}
local HAS_PET = { HUNTER = true, WARLOCK = true }

-- Food a pet eats is either ready to eat, or raw meat and fish, which the game files under trade goods (7, 8).
-- The game knows what kind a pet eats, but not that it refuses food 30 or more levels below its own.
local function petFood()
  local can = C_PetInfo and C_PetInfo.CanPetEatItem
  if not can then return nil end
  local level = Num(Ask(UnitLevel, "pet")) or 0
  local n, most, picture, asked, answered = 0, 0, nil, false, false
  for id, it in pairs(bags.items) do
    if it.class == 0 and it.sub == 5 or it.class == 7 and it.sub == 8 then
      local yes = Ask(can, id)
      asked = true
      if yes ~= nil then answered = true end
      if True(yes) and not (it.level and it.level > 0 and it.level <= level - 30) then
        n = n + it.n
        if it.n > most then most, picture = it.n, it.picture end
      end
    end
  end
  if asked and not answered then return nil end
  return n, picture
end

-- Lasting spells a class window shows, by the part it lights. Compared by name, so every rank counts in any language.
local BUFFS = {
  PRIEST = { { "flame", 588 } }, SHAMAN = { { "bolt", 324 } }, WARLOCK = { { "fire", 687, 706 } },
  MAGE = { { "owl", 1459, 23028 }, { "snow", 168, 7302 }, { "crystal", 6117 } },
}
local function spellName(id) return Text((Ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id))) end
local function buffNames()                            -- what is up, by name and by number, each with when it ends (0 if it does not say)
  local up = {}
  for i = 1, 40 do
    local name, id, ends = ""
    if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
      local aura = Ask(C_UnitAuras.GetBuffDataByIndex, "player", i)
      if type(aura) ~= "table" then break end
      name, id, ends = Text(aura.name), Num(aura.spellId), Num(aura.expirationTime)
    else
      local n, _, _, _, _, e, _, _, _, s = Ask(UnitBuff, "player", i)
      if n == nil then break end
      name, id, ends = Text(n), Num(s), Num(e)
    end
    if name ~= "" then up[name] = ends or 0 end       -- one the game keeps to itself does not hide the rest
    if id then up[id] = ends or 0 end
  end
  return up
end
-- The campfire. Forever has no question to ask about one, only these spells: a fire is near (about 100 yards), sitting beside
-- one, and what a minute there gives. The minute is counted here, from sitting down.
local NEAR, SITTING, CAMP, MINUTE = { 1283391 }, { 1229739, 1289723 }, { 1229741 }, 60
local satDown
local function anyOf(up, ids)
  for _, id in ipairs(ids) do
    local ends = up[id] or up[spellName(id)]
    if ends then return ends end
  end
end

-- Is there something on the blade in this hand (0 main, 1 off)? The game answers with a list for each weapon; an older one gives
-- both hands in one row.
local function coated(hand)
  local now = C_Item and C_Item.GetWeaponEnchantInfo
  if not now then return True((select(hand * 4 + 1, Ask(GetWeaponEnchantInfo)))) end
  local list = Ask(now, hand)
  for _, e in ipairs(type(list) == "table" and list or {}) do if type(e) == "table" and True(e.hasEnchant) then return true end end
  return false
end

-- "T": "key value" rows, already in the order to show them; "item" rows carry a name and a count. Where the game has a
-- picture for a row it is the last cell, as "i:" and its number.
local function picture(v) v = Num(v) return v and "i:" .. v or "" end
local function spellPicture(id) return picture((Ask(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, id))) end
-- A picture by its name in the game's own files. Not every version of the game has every one of them.
local function named(name) return Num((Ask(GetFileIDFromPath, "Interface\\Icons\\" .. name))) end
-- The kind of pet that is out, as the game draws it: from the stable's list if it is there, else by the name of its family.
local FAMILY = { ["Carrion Bird"] = "Vulture", ["Bird of Prey"] = "Owl" }
local function petPicture()
  local name = Text((Ask(UnitName, "pet")))
  for _, p in ipairs(Ask(C_StableInfo and C_StableInfo.GetActivePetList) or {}) do
    if type(p) == "table" and name ~= "" and Text(p.name) == name and Num(p.icon) then return Num(p.icon) end
  end
  local own = Num((Ask(GetPetIcon)))
  if own then return own end
  local family = Text((Ask(UnitCreatureFamily, "pet")))
  return family ~= "" and named("Ability_Hunter_Pet_" .. (FAMILY[family] or family):gsub(" ", "")) or nil
end
local function buildTile()
  local class = select(2, UnitClass("player"))
  local out = {}
  local function add(key, ...) out[#out + 1] = row(key, ...) end
  if HAS_PET[class] and True(Ask(UnitExists, "pet")) then
    add("pet", Text(Ask(UnitName, "pet")), Num(Ask(UnitLevel, "pet")), Text((Ask(UnitCreatureFamily, "pet"))), class == "HUNTER" and picture(petPicture()) or "")
    if class == "HUNTER" then
      local mood = Num((Ask(C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness)))
      if mood and mood > 0 then add("mood", mood) end
      local food, look = petFood()
      if food then add("petfood", food, picture(look or named("INV_Misc_Food_14"))) end
    end
  end
  if HAS_PET[class] then
    add("petstate", not True(Ask(UnitExists, "pet")) and "away" or True(Ask(UnitIsDead, "pet")) and "dead" or "here")
  end
  if class == "PALADIN" then                        -- the aura that is up, and its own name in the player's language
    for i = 1, Num((Ask(GetNumShapeshiftForms))) or 0 do
      local _, active, _, spell = Ask(GetShapeshiftFormInfo, i)
      if True(active) and Num(spell) then 
        local name, part = spellName(spell), "shield"
        if name == spellName(7294) then part = "hammer" elseif name == spellName(19746) then part = "dove" end
        add("aura", part, name, spellPicture(spell))
       end
    end
  elseif class == "ROGUE" then
    add("poison", (coated(0) or coated(1)) and 1 or 0)
  end
  local up = buffNames()
  local near, sitting, camp = anyOf(up, NEAR), anyOf(up, SITTING), anyOf(up, CAMP)
  satDown = sitting and (satDown or GetTime()) or nil
  if near or sitting or camp then                     -- "camp", a fire near or not, sitting by it or not, when its buffs end, when they begin if they have yet to
    add("camp", (near or sitting) and 1 or 0, sitting and 1 or 0, camp and camp > 0 and floor(time() + camp - GetTime() + 0.5) or 0,
      sitting and not camp and floor(time() + satDown + MINUTE - GetTime() + 0.5) or 0)
  end
  if BUFFS[class] then                                -- "buff", part, up or not, its name (the first of them if none is up)
    for _, b in ipairs(BUFFS[class]) do
      local on, name, seen = 0, spellName(b[2]), b[2]
      for i = 2, #b do local n = spellName(b[i]) if n ~= "" and up[n] then on, name, seen = 1, n, b[i] end end
      if name ~= "" then add("buff", b[1], on, name, spellPicture(seen)) end
    end
  end
  if class == "HUNTER" then
    local ammo = Num(Ask(GetInventoryItemID, "player", 0))
    if ammo then add("ammo", Num(Ask(GetInventoryItemCount, "player", 0)) or 0, Text((Ask(ItemInfo, ammo))), picture(Ask(GetInventoryItemTexture, "player", 0))) end
  end
  for _, id in ipairs(LL.REAGENTS[class] or {}) do
    local name = Text((Ask(ItemInfo, id)))
    if name ~= "" then add(id == 6265 and "shards" or "item", name, bags.items[id] and bags.items[id].n or 0,
      picture(bags.items[id] and bags.items[id].picture or (select(10, Ask(ItemInfo, id))))) end
  end
  for _, k in ipairs({ { "food", 5 }, { "potions", 1 }, { "bandages", 7 } }) do
    local n, p = countKind(0, k[2])
    add(k[1], n, picture(p))
  end
  LL.SetBlock("T", out)
end

-- ------------------------------------------------------------------ quests
-- "Q": number, level, done (1) or not (0), zone heading, title, map x, map y (0 to 1, blank if not on this map), then
-- the objectives, each led by + for done or - for open, the game's own word for the kind of quest (Dungeon, Elite), and
-- for a finished one the zone it is handed in.
-- Where a finished quest is handed in. The game marks the spot on that zone's own map and on no list, so the maps of the world are
-- looked through, two at a time, whenever a finished quest has no zone yet.
local goals, zones, nextZone, looking, lookedAt = {}, nil, 1, false, 0
local function worldZones()
  local list = {}
  for _, m in ipairs(Ask(C_Map and C_Map.GetMapChildrenInfo, 946, 3, true) or {}) do
    if type(m) == "table" and Num(m.mapID) and Text(m.name) ~= "" then
      local across, down = LL.Yards(m.mapID)
      list[#list + 1] = { m.mapID, Text(m.name), (across or 1e5) * (down or 1e5) }
    end
  end
  table.sort(list, function(a, b) return a[3] < b[3] end)          -- a city before the land around it, whose map shows the same spot
  return list
end
local function look()
  if LL.InCombat() then return C_Timer.After(2, look) end
  local found = false
  for _ = 1, 2 do
    local z = zones[nextZone]
    if not z then looking = false return end
    nextZone = nextZone + 1
    for _, q in ipairs(Ask(C_QuestLog and C_QuestLog.GetQuestsOnMap, z[1]) or {}) do
      local id, x, y = Num(q.questID), Num(q.x), Num(q.y)
      if id and goals[id] == false and x and y and x > 0 and x < 1 and y > 0 and y < 1 then goals[id] = z[2] found = true end
    end
  end
  if found then LL.Want("Q", 1) end
  C_Timer.After(0.1, look)
end
-- The zone the game itself would open its map on for a quest. A spot near a border also falls on the map next door, so this goes first.
local function ownZone(id)
  local map = Num((Ask(GetQuestUiMapID, id, true)))
  for _ = 1, 4 do
    local info = map and map > 0 and Ask(C_Map.GetMapInfo, map)
    if type(info) ~= "table" then return "" end
    if Num(info.mapType) == 3 then return Text(info.name) end
    map = Num(info.mapType) and Num(info.mapType) > 3 and Num(info.parentMapID) or nil      -- a cave or a floor: the zone it lies in
  end
  return ""
end
local function goalOf(id)
  if goals[id] == nil then goals[id] = false end
  if not goals[id] and not looking and C_Timer and C_Timer.After and GetTime() - lookedAt > 60 then
    zones = zones or worldZones()
    if #zones > 0 then looking, nextZone, lookedAt = true, 1, GetTime() C_Timer.After(0.1, look) end
  end
  return goals[id] or ""
end
local function buildQuests()
  local log = C_QuestLog
  LL.Need(log and log.GetNumQuestLogEntries and log.GetInfo, "quest calls")
  local places = {}
  local map = here()
  for _, q in ipairs(map and Ask(log.GetQuestsOnMap, map) or {}) do
    local id, x, y = Num(q.questID), Num(q.x), Num(q.y)
    if id and x and y then places[id] = { x, y } end
  end
  local zone = map and Ask(C_Map.GetMapInfo, map)
  zone = type(zone) == "table" and Num(zone.mapType) == 3 and Text(zone.name) or ""
  local out, heading = {}, ""
  for i = 1, Num((Ask(log.GetNumQuestLogEntries))) or 0 do
    local q = Ask(log.GetInfo, i)
    if type(q) == "table" then
      if q.isHeader then heading = Text(q.title)
      elseif not q.isHidden and Num(q.questID) then
        local objectives = {}
        for _, o in ipairs(Ask(log.GetQuestObjectives, q.questID) or {}) do
          objectives[#objectives + 1] = (True(o.finished) and "+" or "-") .. (Text(o.text):gsub("|", "/"))
        end
        local p, tag = places[q.questID], Ask(log.GetQuestTagInfo, q.questID)
        local done = True(Ask(log.IsComplete, q.questID))
        -- The game may only tell this in the zone itself, so it is remembered. Right at the edge the spot can belong next door.
        local own = done and ownZone(q.questID) or ""
        if not done then goals[q.questID] = nil
        elseif own ~= "" then goals[q.questID] = own
        elseif p and zone ~= "" and not goals[q.questID] and min(p[1], p[2], 1 - p[1], 1 - p[2]) > 0.03 then goals[q.questID] = zone end
        out[#out + 1] = row(q.questID, Num(q.level), done and 1 or 0, heading, Text(q.title),
          p and round(p[1], 4), p and round(p[2], 4), table.concat(objectives, "|"),
          Text(type(tag) == "table" and tag.tagName or ""), done and goalOf(q.questID) or "", p and map, type(tag) == "table" and Num(tag.tagID))
      end
    end
  end
  LL.SetBlock("Q", out)
  LL.Want("O", 1)
end

-- "O": the game's own words for the quests on this map, for the panel to show when one is opened: number, what to do, where to hand it in,
-- the reward, the story. Long, so it goes last and only for quests that belong here; the panel keeps what it has read.
local function short(text, most)                                     -- cut at a whole letter, as the game counts some letters as two bytes or more
  if #text <= most then return text end
  return (text:sub(1, most):gsub("[\192-\255][\128-\191]*$", "")) .. "..."
end
local function rewardOf(id)
  local out, copper = {}, Num((Ask(GetQuestLogRewardMoney, id))) or 0
  local g, s, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
  local coins = (g > 0 and g .. "g " or "") .. (s > 0 and s .. "s " or "") .. (c > 0 and c .. "c" or "")
  if coins ~= "" then out[1] = (coins:gsub(" $", "")) end
  for i = 1, min(Num((Ask(GetNumQuestLogRewards, id))) or 0, 6) do
    local name, _, count = Ask(GetQuestLogRewardInfo, i, id)
    if Text(name) ~= "" then out[#out + 1] = Text(name) .. ((Num(count) or 1) > 1 and " x" .. Num(count) or "") end
  end
  return table.concat(out, ", ")
end
local function buildWords()
  local log, out, before = C_QuestLog, {}, nil
  if not GetQuestLogQuestText then return LL.SetBlock("O", out) end
  local map, places = here(), {}
  for _, q in ipairs(map and Ask(log.GetQuestsOnMap, map) or {}) do if Num(q.questID) then places[q.questID] = true end end
  local zone, heading = map and Ask(C_Map.GetMapInfo, map), ""
  zone = type(zone) == "table" and Text(zone.name) or ""
  local count = Num((Ask(log.GetNumQuestLogEntries))) or 0
  for i = 1, count do                          -- a game that only reads the quest picked in its log says the same for the first two: then nothing is true
    local q = Ask(log.GetInfo, i)
    local story = type(q) == "table" and not q.isHeader and Text((Ask(GetQuestLogQuestText, i))) or ""
    if story ~= "" then
      if story == before then return LL.SetBlock("O", out) end
      if before then break end
      before = story
    end
  end
  for i = 1, count do
    local q = Ask(log.GetInfo, i)
    if type(q) == "table" then
      local id = Num(q.questID)
      if q.isHeader then heading = Text(q.title)
      elseif not q.isHidden and id and (places[id] or zone ~= "" and (heading == zone or goals[id] == zone)) then
        local story, task = Ask(GetQuestLogQuestText, i)
        story, task = Text(story), Text(task)
        out[#out + 1] = row(id, short(task, 400), short(Text((Ask(GetQuestLogCompletionText, i))), 200), rewardOf(id), short(story, 1200))
      end
    end
  end
  LL.SetBlock("O", out)
end

-- ------------------------------------------------------------------ the map
local function continentOf(map)
  for _ = 1, 8 do
    local info = map and Ask(C_Map.GetMapInfo, map)
    if type(info) ~= "table" then return nil end
    if Num(info.mapType) == 2 then return map end
    map = Num(info.parentMapID)
  end
end
local whole = {}                          -- the continent of the map you are on, looked up once a map
local function continent()
  local map = here()
  if whole.of ~= map then whole.of, whole.map = map, continentOf(map) end
  return whole.map
end
LL.Continent = continent
-- Where a spot on one map falls on another, from 0 to 1.
local function onto(map, x, y, big)
  if not big then return nil end
  if map == big then return x, y end
  local l, r, t, b = Ask(C_Map.GetMapRectOnMap, map, big)
  l, r, t, b = Num(l), Num(r), Num(t), Num(b)
  if l and r and t and b and r > l and b > t then return l + x * (r - l), t + y * (b - t) end
end
LL.Onto = onto
-- How many yards a map is across and down.
local function yards(map)
  if not (map and CreateVector2D) then return nil end
  local _, p = Ask(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
  local _, q = Ask(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
  local a, b = pointXY(p)
  local c, d = pointXY(q)
  if a and b and c and d then return math.abs(d - b), math.abs(c - a) end      -- the world counts north first, then west
end
LL.Yards = yards
-- Where you are on a zone's map that you have just stepped off: at its edge, on the side you left by.
local function beside(map)
  if not CreateVector2D then return nil end
  local land, p = Ask(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
  local _, q = Ask(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
  local north, west = pointXY(p)
  local south, east = pointXY(q)
  local a, b, _, mine = Ask(UnitPosition, "player")
  a, b = Num(a), Num(b)
  if not (north and south and a and b) or land ~= mine or north == south or west == east then return nil end
  return max(0.002, min(0.998, (b - west) / (east - west))), max(0.002, min(0.998, (a - north) / (south - north)))
end

-- "Z": map number, zone, place, yes/no for a guide, its name, what it points at, the guide's zone, our version, the map's
-- width and height in yards, where the guide points on the continent, and the number of the quest its step is for.
local function buildZone()
  local g = LL.guide
  local there = g and Ask(C_Map and C_Map.GetMapInfo, g.map)
  local map, between = here()
  local own = between and Ask(C_Map.GetMapInfo, map)
  local across, down = yards(map)
  local gx, gy
  if g then gx, gy = onto(g.map, g.x, g.y, continent()) end
  LL.SetBlock("Z", { row(map or 0, type(own) == "table" and Text(own.name) or Text(Ask(GetRealZoneText)), between and "" or Text(Ask(GetSubZoneText)), g and 1 or 0, g and g.name, g and g.label,
    type(there) == "table" and Text(there.name) or "", LL.VERSION,
    round(across), round(down), round(gx, 4), round(gy, 4), g and g.quest or "") })
end

-- "M": what the game itself marks on this zone's map: kind, name, x, y. Flight points, then towns and other places.
-- The game's list also holds the four towers in the Eastern Plaguelands, where no flight master stands, and Nighthaven's two, which only fly druids.
local NOT_A_STOP, DRUIDS_ONLY = { [84] = true, [85] = true, [86] = true, [87] = true }, { [62] = true, [63] = true }
local function buildMarks()
  local map = here()
  if not map then return LL.SetBlock("M", { "0" }) end
  local out = { tostring(map) }
  local function add(kind, name, position)
    local x, y = pointXY(position)
    if x and #out < 60 then out[#out + 1] = row(kind, Text(name), round(x, 4), round(y, 4)) end
  end
  local side = UnitFactionGroup("player") == "Alliance" and 2 or 1      -- the game's numbers: 0 both, 1 Horde, 2 Alliance
  for _, n in ipairs(Ask(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap, map) or {}) do
    local f, id = Num(n.faction), Num(n.nodeID) or 0
    local left = Text(n.name):sub(1, 2) == "zz"                 -- how the game marks places it no longer uses
    local open = not NOT_A_STOP[id] and (not DRUIDS_ONLY[id] or select(2, UnitClass("player")) == "DRUID")
    if (not f or f == 0 or f == side) and not left and open then add("flight", n.name, n.position) end
  end
  local marks = Ask(C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap, map)
  for _, id in ipairs(not LL.Hidden(marks) and type(marks) == "table" and marks or {}) do
    local p = Ask(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
    if not LL.Hidden(p) and type(p) == "table" then add("place", p.name, p.position) end
  end
  LL.SetBlock("M", out)
end

-- "A": which of the game's own pictures make up this zone's map, for a helper that reads them from the player's install.
-- First line = map, width, height, tile width, tile height. Then "base" and the pictures left to right, top to bottom,
-- and one "seen" row for each explored part: x, y, width, height and its pictures. Only numbers are sent, never a picture.
local function buildArt()
  local map = here()
  local layer = map and Ask(C_Map.GetMapArtLayers, map)
  layer = type(layer) == "table" and layer[1]
  local base = layer and Ask(C_Map.GetMapArtLayerTextures, map, 1)
  if type(base) ~= "table" or #base == 0 then return LL.SetBlock("A", { tostring(map or 0) }) end
  local out = { row(map, Num(layer.layerWidth), Num(layer.layerHeight), Num(layer.tileWidth), Num(layer.tileHeight)), row("base", table.concat(base, ",")) }
  for _, part in ipairs(Ask(C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures, map) or {}) do
    if type(part.fileDataIDs) == "table" and not part.isShownByMouseOver then
      out[#out + 1] = row("seen", Num(part.offsetX), Num(part.offsetY), Num(part.textureWidth), Num(part.textureHeight), table.concat(part.fileDataIDs, ","))
    end
  end
  LL.SetBlock("A", out)
end

-- "W": the whole continent, in the same form as "A": map, width, height, tile width, tile height, name; then its pictures.
local function buildWorld()
  local map = continent()
  local layer = map and Ask(C_Map.GetMapArtLayers, map)
  layer = type(layer) == "table" and layer[1]
  local base = layer and Ask(C_Map.GetMapArtLayerTextures, map, 1)
  if type(base) ~= "table" or #base == 0 then return LL.SetBlock("W", { "0" }) end
  local info = Ask(C_Map.GetMapInfo, map)
  LL.SetBlock("W", { row(map, Num(layer.layerWidth), Num(layer.layerHeight), Num(layer.tileWidth), Num(layer.tileHeight), type(info) == "table" and Text(info.name) or ""),
    row("base", table.concat(base, ",")) })
end

-- "S": who offers what in this zone, if another add-on told us: map, then role, name, title, x, y.
local function buildPlaces()
  local places = LL.places
  local out, list, early = { tostring(places and places.map or 0) }, {}, LL.nearFirst
  for _, p in ipairs(places and places.list or {}) do if Num(p[4]) and Num(p[5]) then list[#list + 1] = p end end
  if early then                            -- just arrived: the nearest few at once, and everyone a little later
    LL.nearFirst = nil
    local x, y = pointXY(places and Ask(C_Map.GetPlayerMapPosition, places.map, "player"))
    local far = {}
    for i, p in ipairs(list) do far[p] = { x and ((p[4] - x) * 1.5) ^ 2 + (p[5] - y) ^ 2 or 0, i } end
    table.sort(list, function(a, b) if far[a][1] ~= far[b][1] then return far[a][1] < far[b][1] end return far[a][2] < far[b][2] end)
    early = #list > 24
  elseif LL.few then                       -- the first few have to be on their way before everyone follows
    if LL.Waiting("S") then return LL.Want("S", 0.5) end
    LL.few = nil
  end
  for i, p in ipairs(list) do
    if i > (early and 24 or 120) then break end
    out[#out + 1] = row(Text(p[1]), Text(p[2]), Text(p[3]), round(p[4], 4), round(p[5], 4))
  end
  if early then out[#out + 1] = "more" LL.few = true LL.Want("S", 1) end
  LL.SetBlock("S", out, early)
end

-- "D": where the guide's buttons would lead. The continent, its width and height in yards; then for each: the button's word,
-- x and y on the continent (none if it is on another), 1 if it starts with the Hearthstone, and the zone.
local function buildWays()
  if not LL.ways then return LL.SetBlock("D", {}) end
  local big = continent()
  local across, down = yards(big)
  local at = C_Map and C_Map.GetWorldPosFromMapPos
  local land, corner = nil, nil
  if across then land, corner = Ask(at, big, CreateVector2D(0, 0)) end
  local north, west = pointXY(corner)
  local out = { row(big or 0, round(across), round(down)) }
  for _, w in ipairs(LL.ways) do
    local x, y
    if north and west and Num(w[4]) and Num(w[5]) and Num(w[3]) == Num(land) then x, y = (west - w[5]) / across, (north - w[4]) / down end
    local info = Ask(C_Map and C_Map.GetMapInfo, w[2])
    out[#out + 1] = row(Text(w[1]), round(x, 5), round(y, 5), w[6] and 1 or 0, type(info) == "table" and Text(info.name) or "")
  end
  LL.SetBlock("D", out)
end

-- "Y": the game's own clock, as minutes ahead of this PC's (so it only changes when one of them is set), and 1 by day, 0 by night.
local function buildClock()
  local hour, minute = Ask(GetGameTime)
  hour, minute = Num(hour), Num(minute)
  local day = Ask(C_DateAndTime and C_DateAndTime.IsDayTime)
  local ahead = hour and minute and (hour * 60 + minute - floor(time() / 60)) % 1440
  if ahead and LL.clock and math.abs(ahead - LL.clock) <= 1 then ahead = LL.clock end      -- the two do not turn over on the same second
  LL.clock = ahead
  LL.SetBlock("Y", { row(ahead, type(day) == "boolean" and (day and 1 or 0) or "") })
end

LL.builders = { Y = buildClock, W = buildWorld, S = buildPlaces, D = buildWays, A = buildArt, Z = buildZone, I = buildCharacter, T = buildTile, Q = buildQuests, O = buildWords, B = buildBags, M = buildMarks }

-- ------------------------------------------------------------------ the fast part: 46 bytes of numbers in every frame
local function guideDistance(g)          -- in yards; nil where the game gives no position or on another continent
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local land, p = Ask(C_Map.GetWorldPosFromMapPos, g.map, CreateVector2D(g.x, g.y))
  local a, b, _, myLand = Ask(UnitPosition, "player")
  local x, y = pointXY(p)
  a, b = Num(a), Num(b)
  if not (x and a and b) or land ~= myLand then return nil end
  return math.sqrt((x - a) ^ 2 + (y - b) ^ 2)
end

local sequence = 0
function LL.FillFrame(withText)
  local f = LL.frame
  for i = 1, LL.BYTES do f[i] = 0 end
  local function byte(at, v) f[at] = max(0, min(255, floor((Num(v) or 0) + 0.5))) end
  local function word(at, v) v = max(0, min(65535, floor((Num(v) or 0) + 0.5))) f[at], f[at + 1] = floor(v / 256), v % 256 end
  local function flags(at, list) local v = 0 for i, on in ipairs(list) do if on then v = v + 2 ^ (i - 1) end end f[at] = v end

  sequence = sequence % 255 + 1
  f[1], f[2] = LL.PROTOCOL, sequence
  LL.Try("place", function()
    local facing = Num(Ask(GetPlayerFacing))
    local x, y
    local map, between = here()
    if map and map ~= LL.onMap then LL.onMap = map LL.Want("Z", 0) LL.Want("A", 0) LL.Want("M", 0.3) LL.Want("Q", 0.3) end      -- a new map: its picture goes first
    if between then x, y = beside(map) elseif map then x, y = pointXY(Ask(C_Map.GetPlayerMapPosition, map, "player")) end
    if x == 0 and y == 0 then x, y = nil, nil end
    flags(3, { LL.InCombat(), True(Ask(UnitIsDeadOrGhost, "player")), True(Ask(IsMounted)), True(Ask(UnitOnTaxi, "player")),
      True(Ask(IsResting)), True((Ask(IsInInstance))), x ~= nil, facing ~= nil })
    word(5, map)
    word(7, (x or 0) * 65535)
    word(9, (y or 0) * 65535)
    byte(11, (facing or 0) / (2 * math.pi) * 255)
    flags(4, { True(Ask(HasNewMail)), MerchantFrame ~= nil and True(MerchantFrame:IsShown()), BankFrame ~= nil and True(BankFrame:IsShown()),
      LL.guide ~= nil, LL.touch ~= nil, GetCurrentKeyBoardFocus ~= nil and True(GetCurrentKeyBoardFocus() ~= nil) })
  end)
  LL.Try("you", function()
    byte(12, UnitLevel("player"))
    local xp, need = Num(UnitXP("player")) or 0, LL.NeedXP() or 0
    if need > 0 then
      word(13, xp / need * 10000)
      word(15, (Num(GetXPExhaustion()) or 0) / need * 10000)
    end
    byte(17, bags.free)
    byte(18, bags.total)
    local money = Num(GetMoney()) or 0
    word(19, floor(money / 65536))
    word(21, money % 65536)
  end)
  LL.Try("way", function()
    local g = LL.guide
    if g then
      word(23, g.map)
      word(25, g.x * 65535)
      word(27, g.y * 65535)
      word(29, guideDistance(g) or 65535)
    end
  end)
  LL.Try("form", function()
    -- What shape or stance you are in. 255 means the game would not say, as it may in a fight; the panel then keeps the last one.
    local function shape(at, fn)
      if not fn then return end
      local answer = Ask(fn)
      if answer == nil then byte(at, 0) else byte(at, Num(answer) or 255) end
    end
    shape(31, GetShapeshiftFormID)
    shape(32, GetShapeshiftForm)
    -- Which totems stand: fire 1, earth 2, water 4, air 8. 255 again means not told.
    if GetTotemInfo and select(2, UnitClass("player")) == "SHAMAN" then
      local v = 0
      for i = 1, 4 do
        local up, name, _, lasts = Ask(GetTotemInfo, i)
        if LL.Hidden(up) or LL.Hidden(lasts) then v = 255 break end
        if True(up) and (Num(lasts) or 0) > 0 then v = v + 2 ^ (i - 1) end
      end
      byte(33, v)
    end
  end)
  LL.Try("speed", function()
    -- How smoothly the game is running. These change all the time, so on their own they never repaint the strip.
    byte(34, Ask(GetFramerate))
    word(35, (select(4, Ask(GetNetStats))))
    local big, bx, by = continent(), nil, nil
    if big then bx, by = pointXY(Ask(C_Map.GetPlayerMapPosition, big, "player")) end
    word(37, (bx or 0) * 65535)
    word(39, (by or 0) * 65535)
  end)
  if withText then
    local id, at, length, piece = LL.NextPiece()
    byte(41, id)
    word(42, at)
    word(44, length)
    byte(46, #piece)
    for i = 1, #piece do f[46 + i] = piece:byte(i) end
  end
  local sum = 90
  for i = 1, LL.BYTES - 1 do sum = (sum + f[i] * (i % 7 + 1)) % 256 end
  f[LL.BYTES] = sum
end
