-- Glasswright: the dungeon you are in. Its bosses, which of them are down, and what each has dropped.
-- The drops come from the list in Drops.lua, and those you have seen yourself are written down in this PC's own settings file.
-- If Dungeon Journal is installed, its maps of the dungeons that are new in Forever are shown, because the game has none for those. They are
-- read from that add-on while you play, and nothing of it is kept or copied.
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

-- ------------------------------------------------------------------ Dungeon Journal, if it is there
-- It keeps the wings of some dungeons apart, as "Dire Maul: East", so there can be several answers. A map of its own is named by its
-- file; for the rest it names the game's pieces, and the first of those says which floor of ours is meant.
local journalOf
local ALSO = { [109] = "sunkentemple" }          -- where the game's name for a place is not the usual one
local function journal(map, name)
  local J = ForeverDungeonJournal_NS
  local maps = type(J) == "table" and type(J.DUNGEON_MAPS) == "table" and J.DUNGEON_MAPS
  if not maps or name == "" then return nil end
  if journalOf and journalOf.map == map then return journalOf end
  local ours, first = LL.MAPS[map], {}
  for n, f in ipairs(ours or {}) do first[tonumber(f[2]:match("^%d+"))] = n end
  local out, want = { map = map, floors = {}, bosses = {}, others = {} }, ALSO[map] or plain(name):gsub("^the", "")
  local function told(b, floor)
    local key = plain(b.name)
    local had = out.bosses[key]
    if not had then had = { id = Num(b.npcID), name = b.name } out.bosses[key] = had out.bosses[#out.bosses + 1] = had end
    if floor and Num(b.x) and Num(b.y) and not had.at then had.at = { floor, b.x, b.y } end
    had.id = had.id or Num(b.npcID)
    return had
  end
  for key, spec in pairs(maps) do
    if type(key) == "string" and type(spec) == "table" and type(spec.floors) == "table" then
      local same, floors = plain((key:gsub(":.*", ""))):find(want, 1, true) ~= nil, {}
      for n, f in ipairs(spec.floors) do
        local file = type(f.tiles) == "string" and Num((Ask(GetFileIDFromPath, f.tiles .. "1")))
        if file and first[file] then floors[n] = first[file] same = true
        elseif same and type(f.texture) == "string" then
          local own = { Text(f.label), (f.texture:gsub("\\", "/"):gsub("%.blp$", "")), Num(f.texRight) or 1, Num(f.texBottom) or 1 }
          if not ours then out.floors[#out.floors + 1] = own floors[n] = #out.floors
          else                                 -- both have a map of it: whichever places more of the bosses is shown
            own.bosses = {}
            for _, b in ipairs(type(spec.bosses) == "table" and spec.bosses or {}) do
              if type(b.name) == "string" and (Num(b.floor) or 1) == n and Num(b.x) and Num(b.y) then own.bosses[plain(b.name)] = b end
            end
            out.others[#out.others + 1] = own
          end
        end
      end
      if same then
        for _, b in ipairs(type(spec.bosses) == "table" and spec.bosses or {}) do if type(b.name) == "string" then told(b, floors[Num(b.floor) or 1]) end end
      end
    end
  end
  journalOf = out
  return out
end

-- ------------------------------------------------------------------ which wing
-- The game gives a dungeon with several wings one number, and no position inside. So the wing comes from the group finder, from the way in
-- you took, and after that from the last of its bosses you met.
local wingOf, leaderOf                   -- a boss's wing, and who stands for the several creatures of one fight
local function wings()
  if wingOf then return end
  wingOf, leaderOf = {}, {}
  for _, list in pairs(LL.BOSSES or {}) do
    local wing
    for _, b in ipairs(list) do if type(b) == "string" then wing = b else wingOf[b[1]] = wing end end
  end
  for _, who in pairs(LL.FIGHTS or {}) do for _, id in ipairs(who) do leaderOf[id] = leaderOf[id] or who[1] end end
  for _, s in ipairs(LL.SHARED or {}) do     -- one that is not listed belongs where those are that it shares its drops with
    local wing
    for _, id in ipairs(s[2]) do wing = wing or wingOf[id] end
    for _, id in ipairs(s[2]) do wingOf[id] = wingOf[id] or wing end
  end
end
local function met(id)                       -- a boss of some wing: that is where you are
  wings()
  local r, wing = run(), wingOf[id]
  if r and r.inside and wing and r.wing ~= wing then r.wing = wing LL.Want("E", 0.2) end
end
local outside = {}                           -- where you last stood in the open: continent, north, west, and when
local looked = 0
function LL.Outside()
  if GetTime() - looked < 1 then return end
  looked = GetTime()
  local a, b, _, land = Ask(UnitPosition, "player")
  a, b, land = Num(a), Num(b), Num(land)
  if a and b and land and not True((Ask(IsInInstance))) then outside[1], outside[2], outside[3], outside[4] = land, a, b, GetTime() end
end
local function wayIn(map, finder)
  local wing = LL.FINDER and LL.FINDER[finder or 0]
  if not wing and map == 229 and (Num(Ask(GetNumGroupMembers)) or 0) > 5 then return "Upper spire" end      -- both spires have one way in, and only the upper takes more than five
  if wing or not outside[4] or GetTime() - outside[4] > 180 then return wing end
  for _, w in ipairs(LL.WAYS_IN and LL.WAYS_IN[map] or {}) do
    if w[1] == outside[1] and (w[2] - outside[2]) ^ 2 + (w[3] - outside[3]) ^ 2 <= w[4] ^ 2 then return w[5] end
  end
end

-- ------------------------------------------------------------------ which floor
-- Where the game has a map of the place, it says which floor of it you are on. That counts only if its name is that of one of ours.
local onFloor
local function floorHere(map)
  local here = Num((Ask(C_Map and C_Map.GetBestMapForUnit, "player")))
  local group = here and Num((Ask(C_Map.GetMapGroupID, here)))
  local floors = group and Ask(C_Map.GetMapGroupMembersInfo, group)
  if type(floors) ~= "table" then return nil end
  for _, f in ipairs(floors) do
    if Num(f.mapID) == here then
      local name = Text(f.name)
      for n, own in ipairs(name ~= "" and LL.MAPS and LL.MAPS[map] or {}) do if own[1] == name then return n end end
    end
  end
end
local floorAt = 0
function LL.WatchFloor()
  local r = run()
  if not (r and r.inside) or GetTime() - floorAt < 1 then return end
  floorAt = GetTime()
  local now = floorHere(r.map)
  if now ~= onFloor then onFloor = now LL.Want("E", 0.2, true) end
end

-- ------------------------------------------------------------------ who is here
-- The list for one place: ours, or else what Dungeon Journal says, then those met here before that nobody knew.
local function dropsOf(id)
  local out = {}
  for item in ((LL.DROPS or {})[id] or ""):gmatch("%d+") do out[#out + 1] = tonumber(item) end
  return out
end
local function bossesOf(map)
  local out, have = {}, {}
  wings()
  local function add(id, name)
    if have[id] or have[plain(name)] then return end
    out[#out + 1] = { id = id, name = name, items = dropsOf(id) }
    have[id], have[plain(name)] = true, true
  end
  local r = run()
  local J = journal(map, r and r.map == map and r.name or "") or { bosses = {} }
  for _, b in ipairs(LL.BOSSES[map] or {}) do
    if type(b) == "string" then out[#out + 1] = { wing = b } else add(b[1], b[2]) end
  end
  if not LL.BOSSES[map] then
    for _, b in ipairs(J.bosses) do add(b.id or "j" .. plain(b.name), b.name) end
  end
  for _, b in ipairs(book("bosses")[map] or {}) do
    local n = #out
    add(b[1], b[2])
    local wing = #out > n and wingOf[b[1]]
    if wing then                                -- into its own wing, after the others there
      local one, at, here = table.remove(out), nil, nil
      for i, o in ipairs(out) do if o.wing then here = o.wing end if here == wing then at = i end end
      table.insert(out, (at or #out) + 1, one)
    end
  end
  local places = {}
  for name, at in pairs((LL.ALSO_AT or {})[map] or {}) do places[plain(name)] = at end
  for name, at in pairs(LL.PLACES[map] or {}) do places[plain(name)] = at end
  for _, b in ipairs(out) do
    if b.name then b.at = (J.bosses[plain(b.name)] or {}).at or places[plain(b.name)] end
  end
  local floors, other = LL.MAPS[map] or J.floors or {}, false
  for _, own in ipairs(J.others or {}) do
    local mine, theirs = 0, 0
    for _, b in ipairs(out) do if b.name and own.bosses[plain(b.name)] then theirs = theirs + 1 if b.at then mine = mine + 1 end end end
    if theirs > mine then
      if not other then other = {} for n, f in ipairs(floors) do other[n] = f end end
      other[#other + 1] = own
      for _, b in ipairs(out) do local at = b.name and own.bosses[plain(b.name)] if at then b.at = { #other, at.x, at.y } end end
    end
  end
  if other then                                -- a floor of ours with nobody left on it goes
    local now, new = {}, {}
    for n, f in ipairs(other) do
      for _, b in ipairs(out) do if b.at and b.at[1] == n then new[#new + 1] = f now[n] = #new break end end
    end
    for _, b in ipairs(out) do if b.at then b.at = { now[b.at[1]], b.at[2], b.at[3] } end end
    floors = new
  end
  return out, floors
end
local function byId(list, id)
  for _, b in ipairs(list) do if b.id and (b.id == id or b.id == "n" .. tostring(id)) then return b end end
  local leader = leaderOf and leaderOf[id]
  if leader and leader ~= id then for _, b in ipairs(list) do if b.id == leader then return b end end end
end
-- The one a fight was with. Several creatures can share a fight, and any of them will do.
local function byFight(list, fight)
  for _, id in ipairs((LL.FIGHTS or {})[fight] or {}) do local b = byId(list, id) if b then return b end end
end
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
local WITH = { [10429] = { 10339 } }       -- Rend comes down from Gyth's back once Gyth is beaten, and the game names Rend alone
local lastDown                        -- the boss that fell last, when, and the drops already written down for it
local down
function down(boss)
  local r = run()
  if not (r and boss and boss.id) then return end
  met(boss.id)
  if r.done[boss.id] then return end
  for _, id in ipairs(WITH[boss.id] or {}) do down({ id = id }) end      -- first, so that what is found now counts for the one named
  r.done[boss.id] = time()
  local d = book("drops")
  d[boss.id] = d[boss.id] or { n = 0, items = {} }
  d[boss.id].n = d[boss.id].n + 1
  lastDown = { id = boss.id, at = GetTime(), items = {} }
  LL.Want("E", 0.2, true)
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

-- With auto-loot the body can be empty before its window is ever seen, and then only the chat says what came of it. It counts for the
-- boss that has just fallen, if it is a thing that boss drops.
local function came(link)
  if not (lastDown and GetTime() - lastDown.at < 120) or LL.Hidden(link) or type(link) ~= "string" then return end
  local item = link:match("item:(%d+)")
  if not item then return end
  local function holds(list) return ("," .. list .. ","):find("," .. item .. ",", 1, true) end
  if holds((LL.DROPS or {})[lastDown.id] or "") then return dropped(lastDown.id, "item:" .. item) end
  for _, s in ipairs(LL.SHARED or {}) do
    for _, id in ipairs(s[2]) do if id == lastDown.id and holds(s[1]) then return dropped(lastDown.id, "item:" .. item) end end
  end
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

-- Version 1.2.0 wrote a boss it didn't list down by the number of the fight, which has no drops to its name. Those get the creature's number.
local function rename(map)
  local d, r = book("drops"), run()
  for _, b in ipairs(book("bosses")[map] or {}) do
    local old = b[1]
    local id = type(old) == "string" and ((LL.FIGHTS or {})[tonumber(old:match("^e(%d+)$") or "") or 0] or {})[1]
    if id then
      b[1] = id
      if d[old] and not d[id] then d[id] = d[old] end
      d[old] = nil
      if r and r.map == map and r.done[old] then r.done[id], r.done[old] = r.done[id] or r.done[old], nil end
    end
  end
end

function LL.EnterDungeon()
  local inside, kind = Ask(IsInInstance)
  local name, _, _, _, _, _, _, map, _, finder = Ask(GetInstanceInfo)
  name, map = Text(name), Num(map)
  local all, r = book("dungeon"), run()
  onFloor, floorAt = nil, 0
  if True(inside) and (kind == "party" or kind == "raid") and map then
    if not r or r.map ~= map or time() - (r.seen or 0) > AGAIN then r = { map = map, done = {} } all[me()] = r end
    if not r.inside then r.since = time() r.wing = wayIn(map, Num(finder)) or r.wing end
    r.name, r.inside, r.seen, r.copyRead = name, true, time(), nil
    rename(map)
  elseif r then
    if r.inside then r.seen = time() end
    r.inside = nil
  end
  LL.Want("E", 0.5)
  LL.Want("J", 1)
end

local events = LL.dungeonEvents or {}
LL.dungeonEvents = events
events.ENCOUNTER_END = function(id, name, _, _, won)
  local r = run()
  id, name = Num(id), Text(name)
  if not (r and r.inside and id) or LL.Hidden(won) or won ~= 1 and won ~= true then return end
  local list = bossesOf(r.map)
  local boss = name ~= "" and byName(list, name, true) or byFight(list, id) or name ~= "" and byName(list, name) or nil
  if not boss and name == "" then return end
  if not boss then
    -- Where the names are known in English only, another language would list everybody twice.
    local language = Text(Ask(GetLocale))
    if LL.BOSSES[r.map] and language ~= "enUS" and language ~= "enGB" then return end
    local known = book("bosses")
    known[r.map] = known[r.map] or {}
    boss = { id = ((LL.FIGHTS or {})[id] or {})[1] or "e" .. id, name = name }      -- by the creature's number, if the fight is known: then its drops are too
    table.insert(known[r.map], { boss.id, name })
    LL.Want("J", 0.5)
  end
  down(boss)
end
events.BOSS_KILL = function(id, name) events.ENCOUNTER_END(id, name, nil, nil, 1) end      -- the same news a second way: whichever comes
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
    else came(Ask(GetLootSlotLink, slot)) end
  end
end
events.LOOT_READY = events.LOOT_OPENED
events.CHAT_MSG_LOOT = function(text) came(text) end
events.START_LOOT_ROLL = function(roll) if lastDown and GetTime() - lastDown.at < 120 then dropped(lastDown.id, Ask(GetLootRollItemLink, roll)) end end
events.CHAT_MSG_COMBAT_XP_GAIN = function(text)            -- "Rhahk'Zor dies, you gain 100 experience."
  local r = run()
  if r and r.inside and Text(text) ~= "" then down(byName(bossesOf(r.map), Text(text), false, true)) end
end
events.PLAYER_TARGET_CHANGED = function()
  local r = run()
  if not (r and r.inside) then return end
  local id = look(Ask(UnitGUID, "target"))
  if id then met(id) end
  if id and True(Ask(UnitIsDead, "target")) then down(byId(bossesOf(r.map), id)) end
end
events.NAME_PLATE_UNIT_ADDED = function(unit) local r = run() if r and r.inside and not r.copyRead then if look(Ask(UnitGUID, unit)) then r.copyRead = true end end end
function LL.LeaveFight() events.PLAYER_TARGET_CHANGED() end

-- One thing a boss drops, or nothing while the game has yet to fetch it.
local function item(id, seen)
  local name, _, quality, _, needs, _, sort, _, place, picture = Ask(ItemInfo, id)
  name = Text(name)
  if name == "" then return nil end
  local worn = Text(place) ~= "" and Text(_G[Text(place)]) or ""
  return LL.Row("item", id, name, Num(quality), Num(picture), worn ~= "" and worn ~= Text(sort) and worn .. ", " .. Text(sort) or Text(sort), Num(needs), seen)
end
-- The game's own portrait of a boss, if it has one: the number of its file.
local faces = {}
local function face(name)
  if faces[name] == nil then faces[name] = Num((Ask(GetFileIDFromPath, "Interface\\EncounterJournal\\UI-EJ-BOSS-" .. ((LL.FACES or {})[name] or name)))) or false end
  return faces[name] or nil
end
local asks = {}
local function again(kind, waiting)
  if waiting and (asks[kind] or 0) < 6 then asks[kind] = (asks[kind] or 0) + 1 LL.Want(kind, 3) elseif not waiting then asks[kind] = nil end
end

-- "E": the dungeon you are in, or were in last: its number, its name, 1 if you are in it, the wing, and the floor you are on if the game says. Then "floor" for each picture of its map:
-- a name and the numbers of its pieces, or the file and how much of it is used, across and down; "wing", a name; "boss", its number, name,
-- 1 if it is down, how often you have beaten it, its place on the map: which floor, across, down; and the number of its portrait. Under each boss "item", for what you
-- have seen it drop: its number, name, quality, picture, what it is, the level it asks for, and how often.
function LL.builders.E()
  local r = run()
  LL.inside = r and r.inside
  if not r then return LL.SetBlock("E", {}) end
  if not LL.BOSSES then return end
  local list, floors = bossesOf(r.map)
  local out, waiting = { LL.Row(r.map, r.name, r.inside and 1 or 0, r.wing or "", r.inside and onFloor) }, false
  for _, f in ipairs(floors) do out[#out + 1] = LL.Row("floor", f[1], f[2], f[3], f[4]) end
  for _, b in ipairs(list) do
    if b.wing then out[#out + 1] = LL.Row("wing", b.wing)
    else
      local d = book("drops")[b.id] or { n = 0, items = {} }
      out[#out + 1] = LL.Row("boss", b.id, b.name, r.done[b.id] and 1 or 0, d.n, b.at and b.at[1], b.at and b.at[2] and ("%.4f"):format(b.at[2]), b.at and b.at[3] and ("%.4f"):format(b.at[3]), face(b.name))
      local ids = {}
      for id in pairs(d.items) do ids[#ids + 1] = id end
      table.sort(ids, function(x, y) if d.items[x] ~= d.items[y] then return d.items[x] > d.items[y] end return x < y end)
      for i = 1, math.min(20, #ids) do
        local row = item(ids[i], d.items[ids[i]])
        if row then out[#out + 1] = row else waiting = true end
      end
    end
  end
  again("E", waiting)
  LL.SetBlock("E", out, r.inside)            -- there is no page without it, so it goes before the rest
end

-- "J": all that the bosses of the dungeon you are in drop. The dungeon's number, then "boss", its number, and "item" as above. Then "shared",
-- with the numbers of some bosses, and "item" for what more than one of them drops. It is long
-- and never changes in there, so it goes on its own: a boss that falls does not wait for it.
function LL.builders.J()
  local r = run()
  if not (r and r.inside) then return LL.SetBlock("J", {}) end
  if not LL.BOSSES then return end
  local out, waiting, here = { LL.Row(r.map) }, false, bossesOf(r.map)
  for _, b in ipairs(here) do
    if b.id and #b.items > 0 then
      out[#out + 1] = LL.Row("boss", b.id)
      for _, id in ipairs(b.items) do
        local row = item(id)
        if row then out[#out + 1] = row else waiting = true end
      end
    end
  end
  for _, s in ipairs(LL.SHARED or {}) do
    local whose = {}
    for _, b in ipairs(here) do
      for _, id in ipairs(b.id and s[2] or {}) do if b.id == id then whose[#whose + 1] = id break end end
    end
    if #whose > 0 then
      out[#out + 1] = LL.Row("shared", table.concat(whose, ","))
      for id in s[1]:gmatch("%d+") do
        local row = item(tonumber(id))
        if row then out[#out + 1] = row else waiting = true end
      end
    end
  end
  again("J", waiting)
  LL.SetBlock("J", out)
end
