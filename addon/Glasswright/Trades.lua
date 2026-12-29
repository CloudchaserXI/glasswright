-- Glasswright: gear, professions, what can be made now, and reputation. The same for every class.
local ADDON, LL = ...
local Num, Text, True, Ask, row, round = LL.Num, LL.Text, LL.True, LL.Ask, LL.Row, LL.Round
local floor, min = math.floor, math.min

local function who() return UnitGUID and Text(UnitGUID("player")) or "player" end

-- "G": one row for each piece worn: slot, condition (blank if it never wears), picture, name.
function LL.builders.G()
  local ItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local out = {}
  for slot = 1, 18 do
    local id = Num(Ask(GetInventoryItemID, "player", slot))
    if id and slot ~= 4 then
      local now, full = Ask(GetInventoryItemDurability, slot)
      now, full = Num(now), Num(full)
      out[#out + 1] = row(slot, now and full and full > 0 and round(now / full * 100) or "", Num(Ask(GetInventoryItemTexture, "player", slot)),
        Text((Ask(ItemInfo, id))))
    end
  end
  LL.SetBlock("G", out)
end

-- ------------------------------------------------------------------ professions
-- Cooking, First Aid and Fishing, by the spells that teach them, so they are found in any language.
local SECONDARY = { 2550, 3273, 7620 }

local function skills()
  local list = {}
  if GetProfessions and GetProfessionInfo then
    for _, index in pairs({ GetProfessions() }) do
      local name, picture, rank, most = Ask(GetProfessionInfo, index)
      if Text(name) ~= "" then list[#list + 1] = { Text(name), Num(rank) or 0, Num(most) or 0, Num(picture) } end
    end
  end
  if #list > 0 or not GetNumSkillLines then return list end
  local extra = {}
  for _, id in ipairs(SECONDARY) do extra[Text((Ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id)))] = true end
  for i = 1, Num((Ask(GetNumSkillLines))) or 0 do
    local name, heading, _, rank, _, _, most, canDrop = Ask(GetSkillLineInfo, i)
    name = Text(name)
    if name ~= "" and not True(heading) and (True(canDrop) or extra[name]) then list[#list + 1] = { name, Num(rank) or 0, Num(most) or 0 } end
  end
  return list
end

-- What each recipe needs is written down when a profession window is open, and counted against the bags afterwards.
local function recipeStore()
  GlasswrightDB = GlasswrightDB or {}
  GlasswrightDB.recipes = GlasswrightDB.recipes or {}
  local mine = GlasswrightDB.recipes[who()] or {}
  GlasswrightDB.recipes[who()] = mine
  return mine
end

local function readNew(api)                    -- the newer calls: { name, picture, still teaches, item, amount, item, amount... }
  local list = {}
  for _, id in ipairs(Ask(api.GetAllRecipeIDs) or {}) do
    local r = Ask(api.GetRecipeInfo, id)
    if type(r) == "table" and True(r.learned) and #list < 400 then
      local one = { Text(r.name), Num(r.icon) or 0, (Num(r.relativeDifficulty) or 3) < 3 and 1 or 0 }
      local plan = Ask(api.GetRecipeSchematic, id, false)
      local whole = type(plan) == "table"
      for _, need in ipairs(whole and plan.reagentSlotSchematics or {}) do
        local item = need.reagents and need.reagents[1] and Num(need.reagents[1].itemID)
        if need.required ~= false then
          if item then one[#one + 1], one[#one + 2] = item, Num(need.quantityRequired) or 1 else whole = false end
        end
      end
      if whole and #one > 3 and one[1] ~= "" then list[#list + 1] = one end
    end
  end
  return list
end

local function readOld()                       -- the older calls, where the game still has them
  local list = {}
  for i = 1, Num((Ask(GetNumTradeSkills))) or 0 do
    local name, kind = Ask(GetTradeSkillInfo, i)
    if kind ~= "header" and kind ~= "subheader" and Text(name) ~= "" then
      local one = { Text(name), Num(Ask(GetTradeSkillIcon, i)) or 0, kind ~= "trivial" and 1 or 0 }
      local whole = true
      for j = 1, Num((Ask(GetTradeSkillNumReagents, i))) or 0 do
        local _, _, amount = Ask(GetTradeSkillReagentInfo, i, j)
        local item = tonumber(Text(Ask(GetTradeSkillReagentItemLink, i, j)):match("item:(%d+)"))
        if item then one[#one + 1], one[#one + 2] = item, Num(amount) or 1 else whole = false end
      end
      if whole and #one > 3 then list[#list + 1] = one end
    end
  end
  return list
end

function LL.ReadRecipes()
  local api, name, list = C_TradeSkillUI, "", nil
  if api and api.GetAllRecipeIDs and api.GetRecipeSchematic then
    if True(Ask(api.IsTradeSkillLinked)) or True(Ask(api.IsTradeSkillGuild)) then return end       -- somebody else's
    local about = Ask(api.GetBaseProfessionInfo)
    name = type(about) == "table" and Text(about.professionName) or ""
    list = readNew(api)
  elseif GetNumTradeSkills then
    if True(Ask(IsTradeSkillLinked)) then return end
    name = Text((Ask(GetTradeSkillLine)))
    list = readOld()
  end
  if name ~= "" and list and #list > 0 then recipeStore()[name] = list end
end

-- "P": "skill", name, rank, most, picture. Then "make", name, how many the bags allow, picture, 1 if it still teaches; and
-- "near", name, what is still needed, picture, 1 if it still teaches, for those short of a single ingredient.
function LL.builders.P()
  local ItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local out, known, make, near = {}, recipeStore(), {}, {}
  for _, s in ipairs(skills()) do
    out[#out + 1] = row("skill", s[1], s[2], s[3], s[4], known[s[1]] and 1 or 0)
    for _, r in ipairs(known[s[1]] or {}) do
      local n, short, lack, some = nil, 0, nil, false
      for i = 4, #r, 2 do
        local held = LL.bags.items[r[i]]
        local can = floor((held and held.n or 0) / r[i + 1])
        if not n or can < n then n = can end
        if held then some = true end
        if can < 1 then short, lack = short + 1, { r[i], r[i + 1] - (held and held.n or 0) } end
      end
      if n and n > 0 then make[#make + 1] = { r[1], n, r[2], r[3] }
      elseif short == 1 and some then near[#near + 1] = { r[1], lack[2], r[2], r[3], lack[1] } end
    end
  end
  table.sort(make, function(a, b) if a[4] ~= b[4] then return a[4] > b[4] end return a[1] < b[1] end)
  for i = 1, min(24, #make) do out[#out + 1] = row("make", unpack(make[i])) end
  -- what is one ingredient away, the smallest gap first
  table.sort(near, function(a, b) if a[4] ~= b[4] then return a[4] > b[4] end if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
  for i = 1, min(14, #near) do
    local item = Text((Ask(ItemInfo, near[i][5])))
    if item ~= "" then out[#out + 1] = row("near", near[i][1], near[i][2] .. " " .. item, near[i][3], near[i][4]) end
  end
  LL.SetBlock("P", out)
end

-- ------------------------------------------------------------------ reputation
-- "R": name, standing (1 hated to 8 exalted), how far through it, its size. Friendliest first.
function LL.builders.R()
  local list, new = {}, C_Reputation and C_Reputation.GetFactionDataByIndex
  LL.Need(new and C_Reputation.GetNumFactions or GetNumFactions, "reputation calls")
  local count = Num((Ask(new and C_Reputation.GetNumFactions or GetNumFactions))) or 0
  for i = 1, min(count, 200) do
    local name, standing, low, high, now, heading, counts
    if new then
      local f = Ask(new, i)
      if type(f) == "table" then
        name, standing, low, high, now, heading, counts = f.name, f.reaction, f.currentReactionThreshold, f.nextReactionThreshold, f.currentStanding, f.isHeader, f.isHeaderWithRep
      end
    else
      local _
      name, _, standing, low, high, now, _, _, heading, _, counts = Ask(GetFactionInfo, i)
    end
    name, standing, low, high, now = Text(name), Num(standing), Num(low), Num(high), Num(now)
    if name ~= "" and standing and low and high and now and (not True(heading) or True(counts)) then
      list[#list + 1] = { name, standing, now - low, high - low, now }
    end
  end
  table.sort(list, function(a, b) if a[5] ~= b[5] then return a[5] > b[5] end return a[1] < b[1] end)
  local out = {}
  for i = 1, min(40, #list) do out[i] = row(list[i][1], list[i][2], list[i][3], list[i][4]) end
  LL.SetBlock("R", out)
end
