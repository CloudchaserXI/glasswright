-- Glasswright: the dungeon you are in. Its bosses, which of them are down, and what each has dropped.
-- Drops are written down as you see them, in this PC's own settings file. If AtlasLoot is installed, its list is shown as well: it is read
-- from that add-on while you play, and nothing of it is kept or copied.
local ADDON, LL = ...
local Num, Text, True, Ask = LL.Num, LL.Text, LL.True, LL.Ask
local AGAIN = 4 * 3600           -- away for longer than this, and the bosses are taken to be back
local ItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo

local function book(name) GlasswrightDB = GlasswrightDB or {} GlasswrightDB[name] = GlasswrightDB[name] or {} return GlasswrightDB[name] end
local function me() return UnitGUID and Text(UnitGUID("player")) or "player" end
local function run() return book("dungeon")[me()] end
local function plain(name) return (name:lower():gsub("[^%w\128-\255]", "")) end

-- A creature's own number, and the numbers of the place and of this copy of it, from its long name in the game. Often hidden in a fight.
local function creature(guid)
  if LL.Hidden(guid) or type(guid) ~= "string" then return nil end
  local place, copy, id = guid:match("^Creature%-%d+%-%d+%-(%d+)%-(%d+)%-(%d+)%-")
  return tonumber(id), tonumber(place), tonumber(copy)
end

-- ------------------------------------------------------------------ AtlasLoot, if it is there
local asked
local function atlas(map, mayLoad)
  local db = AtlasLoot and AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage
  if type(db) ~= "table" then return nil end
  if mayLoad and not asked and not LL.InCombat() then asked = true Ask(C_AddOns and C_AddOns.LoadAddOn or LoadAddOn, "AtlasLootClassic_DungeonsAndRaids") end
  local found
  for _, module in pairs(db) do
    for key, place in pairs(type(module) == "table" and module or {}) do
      if key ~= "__atlaslootdata" and type(place) == "table" and rawget(place, "InstanceID") == map and type(place.items) == "table" then
        found = found or {}
        found[#found + 1] = place
      end
    end
  end
  return found
end
local function atlasBosses(map, mayLoad)
  local list, by = {}, {}
  for _, place in ipairs(atlas(map, mayLoad) or {}) do
    for _, b in ipairs(place.items) do
      local id = type(b) == "table" and (Num(b.npcID) or type(b.npcID) == "table" and Num(b.npcID[1]))
      if id and type(b.name) == "string" and not by[id] then
        local boss, seen = { id = id, name = Text((b.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))), items = {} }, {}
        for difficulty, rows in pairs(b) do
          if type(difficulty) == "number" and type(rows) == "table" then
            for _, r in ipairs(rows) do
              local item = type(r) == "table" and Num(r[2])
              if item and not seen[item] then seen[item] = true boss.items[#boss.items + 1] = item end
            end
          end
        end
        by[id] = boss
        list[#list + 1] = boss
      end
    end
  end
  return list, by
end

-- ------------------------------------------------------------------ who is here
-- The list for one place: ours, then any that AtlasLoot has and we do not, then those met here before that nobody knew.
local function bossesOf(map, mayLoad)
  local out, have = {}, {}
  local function add(id, name, items)
    if have[id] or have[plain(name)] then return end
    out[#out + 1] = { id = id, name = name, items = items }
    have[id], have[plain(name)] = true, true
  end
  local list, by = atlasBosses(map, mayLoad)
  for _, b in ipairs(LL.BOSSES[map] or {}) do
    if type(b) == "string" then out[#out + 1] = { wing = b } else add(b[1], b[2], by[b[1]] and by[b[1]].items) end
  end
  if not LL.BOSSES[map] then for _, b in ipairs(list) do add(b.id, b.name, b.items) end end
  for _, b in ipairs(book("bosses")[map] or {}) do add(b[1], b[2]) end
  return out, #list > 0
end
local function byId(list, id) for _, b in ipairs(list) do if b.id and (b.id == id or b.id == "n" .. tostring(id)) then return b end end end
-- "Sneed" is part of "Sneed's Shredder", so the longest name that fits is the one meant.
local function byName(list, text, whole, leads)
  local best
  text = plain(text)
  for _, b in ipairs(list) do
    local name = b.name and plain(b.name)
    if name and name ~= "" and (name == text or not whole and (leads and text:find(name, 1, true) == 1 or not leads and text:find(name, 1, true))) and (not best or #b.name > #best.name) then best = b end
  end
  return best
end

-- ------------------------------------------------------------------ one is down
local lastDown                        -- the boss that fell last, when, and the drops already written down for it
local function down(boss)
  local r = run()
  if not (r and boss and boss.id) then return end
  if r.done[boss.id] then return end
  r.done[boss.id] = time()
  local d = book("drops")
  d[boss.id] = d[boss.id] or { n = 0, items = {} }
  d[boss.id].n = d[boss.id].n + 1
  lastDown = { id = boss.id, at = GetTime(), items = {} }
  LL.Want("E", 0.2)
end
local function dropped(id, link)
  if LL.Hidden(link) or type(link) ~= "string" then return end
  local item = tonumber(link:match("item:(%d+)"))
  local quality = item and Num((select(3, Ask(ItemInfo, link)))) or 0
  local d = book("drops")[id]
  if not (item and d and quality >= 2) then return end
  if not lastDown or lastDown.id ~= id then lastDown = { id = id, at = GetTime(), items = {} } end
  if lastDown.items[item] then return end                    -- the same thing, seen in the roll and again on the body
  lastDown.items[item] = true
  d.items[item] = (d.items[item] or 0) + 1
  LL.Want("E", 0.5)
end

-- Any creature whose number can be read tells which copy of the dungeon this is. In a new one nobody is down yet, but whoever fell since
-- you came in fell here.
local function look(guid)
  local id, place, copy = creature(guid)
  local r = run()
  if not (id and r and r.inside and place == r.map) then return nil end
  if r.copy ~= copy then
    if r.copy then for key, at in pairs(r.done) do if at < r.since then r.done[key] = nil end end LL.Want("E", 0) end
    r.copy = copy
  end
  return id
end

function LL.EnterDungeon()
  local inside, kind = Ask(IsInInstance)
  local name, _, _, _, _, _, _, map = Ask(GetInstanceInfo)
  name, map = Text(name), Num(map)
  local all, r = book("dungeon"), run()
  if True(inside) and (kind == "party" or kind == "raid") and map then
    if not r or r.map ~= map or time() - (r.seen or 0) > AGAIN then r = { map = map, done = {} } all[me()] = r end
    if not r.inside then r.since = time() end
    r.name, r.inside, r.seen, r.copyRead = name, true, time(), nil
  elseif r then
    if r.inside then r.seen = time() end
    r.inside = nil
  end
  LL.Want("E", 0.5)
end

local events = LL.dungeonEvents or {}
LL.dungeonEvents = events
events.ENCOUNTER_END = function(id, name, _, _, won)
  local r = run()
  id, name = Num(id), Text(name)
  if not (r and r.inside and id and name ~= "") or LL.Hidden(won) or won ~= 1 and won ~= true then return end
  local list = bossesOf(r.map)
  local boss = byName(list, name, true) or byName(list, name)
  if not boss then
    -- Where the names are known in English only, another language would list everybody twice.
    local language = Text(Ask(GetLocale))
    if LL.BOSSES[r.map] and language ~= "enUS" and language ~= "enGB" then return end
    local met = book("bosses")
    met[r.map] = met[r.map] or {}
    boss = { id = "e" .. id, name = name }
    table.insert(met[r.map], { boss.id, name })
  end
  down(boss)
end
events.LOOT_OPENED = function()
  local r = run()
  if not (r and r.inside) then return end
  local list
  for slot = 1, Num(Ask(GetNumLootItems)) or 0 do
    local id = look((Ask(GetLootSourceInfo, slot)))
    if id then
      list = list or bossesOf(r.map)
      local boss = byId(list, id)
      if boss then down(boss)
      elseif lastDown and type(lastDown.id) == "string" and GetTime() - lastDown.at < 90 and Num((select(5, Ask(GetLootSlotInfo, slot)))) and select(5, Ask(GetLootSlotInfo, slot)) >= 3 then boss = lastDown end
      if boss then dropped(boss.id, Ask(GetLootSlotLink, slot)) end
    end
  end
end
events.START_LOOT_ROLL = function(roll) if lastDown and GetTime() - lastDown.at < 120 then dropped(lastDown.id, Ask(GetLootRollItemLink, roll)) end end
events.CHAT_MSG_COMBAT_XP_GAIN = function(text)            -- "Rhahk'Zor dies, you gain 100 experience."
  local r = run()
  if r and r.inside and Text(text) ~= "" then down(byName(bossesOf(r.map), Text(text), false, true)) end
end
events.PLAYER_TARGET_CHANGED = function()
  local r = run()
  if not (r and r.inside) then return end
  local id = look(Ask(UnitGUID, "target"))
  if id and True(Ask(UnitIsDead, "target")) then down(byId(bossesOf(r.map), id)) end
end
events.NAME_PLATE_UNIT_ADDED = function(unit) local r = run() if r and r.inside and not r.copyRead then if look(Ask(UnitGUID, unit)) then r.copyRead = true end end end
function LL.LeaveFight() events.PLAYER_TARGET_CHANGED() end

-- "E": the dungeon you are in, or were in last: its number, its name, 1 if you are in it, and "atlas" if AtlasLoot's list is there too.
-- Then "wing", a name; "boss", its number, name, 1 if it is down, how often you have beaten it; and under each boss "item", its number, name,
-- quality, picture, what it is, the level it asks for, and how often you have seen it drop.
function LL.builders.E()
  local r = run()
  if not r then return LL.SetBlock("E", {}) end
  if not LL.BOSSES then return end
  local list, more = bossesOf(r.map, r.inside)
  local out, waiting = { LL.Row(r.map, r.name, r.inside and 1 or 0, more and "atlas" or "") }, false
  for _, b in ipairs(list) do
    if b.wing then out[#out + 1] = LL.Row("wing", b.wing)
    else
      local d = book("drops")[b.id] or { n = 0, items = {} }
      out[#out + 1] = LL.Row("boss", b.id, b.name, r.done[b.id] and 1 or 0, d.n)
      local ids, seen = {}, {}
      for id in pairs(d.items) do ids[#ids + 1] = id seen[id] = true end
      table.sort(ids, function(x, y) if d.items[x] ~= d.items[y] then return d.items[x] > d.items[y] end return x < y end)
      for _, id in ipairs(b.items or {}) do if not seen[id] then seen[id] = true ids[#ids + 1] = id end end
      for i = 1, math.min(20, #ids) do
        local name, _, quality, _, needs, _, sort, _, place, picture = Ask(ItemInfo, ids[i])
        name = Text(name)
        if name == "" then waiting = true
        else
          local worn = Text(place) ~= "" and Text(_G[Text(place)]) or ""
          out[#out + 1] = LL.Row("item", ids[i], name, Num(quality), Num(picture), worn ~= "" and worn ~= Text(sort) and worn .. ", " .. Text(sort) or Text(sort), Num(needs), d.items[ids[i]] or 0)
        end
      end
    end
  end
  if waiting and (r.asks or 0) < 6 then r.asks = (r.asks or 0) + 1 LL.Want("E", 3) elseif not waiting then r.asks = nil end      -- the game fetches what it does not know yet
  LL.SetBlock("E", out)
end
