-- Loot roll results: what the player rolled on group loot, and whether it won. From the game's
-- loot history (C_LootHistory), read when a drop is finished. Logic apart from the C_LootHistory
-- call; Tracker.lua feeds it on LOOT_HISTORY_UPDATE_DROP.
--
-- Saved in a character's stats.lootRolls, one table per kind, keyed by the number rolled:
--   lootRolls = { need = { [87] = { rolled, won } }, greed = { ... }, other = { ... } }
-- Need (main spec and off spec) is "need", Greed "greed", Transmog "other" (disenchant has no state
-- of its own: 🎮). Pass and NoRoll are never counted here (decision 2026-12-17: passes only
-- under Loot).
--
-- LOOT_HISTORY_UPDATE_DROP fires many times per drop (411 in the probe), so a drop is counted
-- once, when it has a winner or everyone passed. The drops counted are remembered as
-- "encounterID-lootListKey-startTime" in CountlessCharDB.lootDrops (the last 50), so a /reload
-- doesn't count them again.
--
-- A finished drop also says who you rolled against. A "contest" is a drop where two or more
-- players, you among them, made the winner's choice (same state) and got a number. Saved in the
-- character's stats, on top of lootRolls:
--   lootContests = { need = { [rollers] = { rolled, won } }, greed = ..., other = ..., lastWon, lastTime }
--   lootItems = { [itemID] = { name, quality, lost, won, outranked, last, recent } }: recent is the
--     last 5 losses, newest first, { time, mine, theirs, guid }. lost, won and outranked are only
--     there once they're above 0. "Outranked": your Need, Greed or Transmog was beaten by a higher
--     kind of choice, which isn't a lost roll.
--   lootRivals = { [GUID] = { name, class, met, higher, lostTo, wonFrom, last } }: met is the
--     contests you both rolled in, higher those where your number was the higher one.
local _, ns = ...

ns.LOOT_ROLLS = {
  KEEP = 50, -- drops remembered
  ITEMS = 500, -- items kept per character
  RIVALS = 500, -- other players kept per character
  RECENT = 5, -- losses kept per item
  EXACT = 300, -- contests up to which the luck odds are worked out exactly
  EPIC = 4, -- Enum.ItemQuality: Epic; Legendary is above it
}

-- EncounterLootDropRollState (Enum on Forever): the numbers from the reference.
local KIND_OF_STATE = { [0] = "need", [1] = "need", [2] = "other", [3] = "greed" }
ns.LOOT_ROLL_KINDS = { "need", "greed", "other" }

local seenNow = {} -- "encounterID-lootListKey-startTime" of drops counted or skipped in this session
-- ns.GetLostRolls results by character key ("all" for everyone), until the saved data changes: the
-- open window asks every second, for up to 500 items per character.
local lostCache = {}

-- Forgets the added-up lost rolls (a contest was saved, a character was removed).
function ns.ForgetLostRolls()
  lostCache = {}
end

-- Forgets what this session has already looked at (tests; the saved list still decides).
function ns.ForgetLootRollCache()
  seenNow = {}
  ns.ForgetLostRolls()
end

local function Remembered(key)
  local list = CountlessCharDB.lootDrops
  if type(list) ~= "table" then
    return false
  end
  for i = 1, #list do
    if list[i] == key then
      return true
    end
  end
  return false
end

local function Remember(key)
  local list = CountlessCharDB.lootDrops
  if type(list) ~= "table" then
    list = {}
    CountlessCharDB.lootDrops = list
  end
  list[#list + 1] = key
  while #list > ns.LOOT_ROLLS.KEEP do
    table.remove(list, 1)
  end
end

-- Saves one roll of the player's.
function ns.AddLootRoll(kind, roll, won)
  local char = ns.char
  if not char then
    return
  end
  local all = char.stats.lootRolls
  if type(all) ~= "table" then
    all = {}
    char.stats.lootRolls = all
  end
  local rolls = all[kind]
  if type(rolls) ~= "table" then
    rolls = {}
    all[kind] = rolls
  end
  local entry = rolls[roll]
  if not entry then
    entry = { 0, 0 }
    rolls[roll] = entry
  end
  entry[1] = entry[1] + 1
  if won then
    entry[2] = entry[2] + 1
  end
end

-- True for a value the game hides (nil is not hidden).
local function Secret(v)
  return v ~= nil and not ns.IsReadable(v)
end

local function Number(v)
  return ns.IsReadable(v) and type(v) == "number" and v or nil
end

-- A readable non-empty string, or nil.
local function Text(v)
  return ns.IsReadable(v) and type(v) == "string" and v ~= "" and v or nil
end

-- The item in a drop's link: id, name and quality (name and quality may be nil), or nothing.
local function ReadItem(link)
  link = Text(link)
  local id = link and tonumber(link:match("item:(%d+)"))
  if not id then
    return nil
  end
  -- A link's colour says the quality ("|cnIQ4:"); else the game is asked.
  local quality = tonumber(link:match("|cnIQ(%d+):"))
  if not quality and C_Item and C_Item.GetItemQualityByID then
    local ok, v = pcall(C_Item.GetItemQualityByID, id)
    quality = ok and Number(v) or nil
  end
  return id, Text(link:match("|h%[(.-)%]|h")), quality
end

-- Drops the worst entries of a table until it has at most `limit`.
local function Trim(t, limit, worse)
  local n = 0
  for _ in pairs(t) do
    n = n + 1
  end
  while n > limit do
    local worst
    for key, entry in pairs(t) do
      if not worst or worse(entry, t[worst]) then
        worst = key
      end
    end
    t[worst] = nil
    n = n - 1
  end
end

-- The items to drop first: the lowest quality, then the one rolled for longest ago.
local function WorseItem(a, b)
  if (a.quality or 0) ~= (b.quality or 0) then
    return (a.quality or 0) < (b.quality or 0)
  end
  return (a.last or 0) < (b.last or 0)
end

-- The players to drop first: never lost to, then fewest met, then met longest ago.
local function WorseRival(a, b)
  local aBeat, bBeat = (a.lostTo or 0) > 0, (b.lostTo or 0) > 0
  if aBeat ~= bBeat then
    return bBeat
  end
  if a.met ~= b.met then
    return a.met < b.met
  end
  return (a.last or 0) < (b.last or 0)
end

local function Table(parent, key)
  local t = parent[key]
  if type(t) ~= "table" then
    t = {}
    parent[key] = t
  end
  return t
end

-- The saved record of a drop's item (new if needed), or nil if the link can't be read.
local function ItemRecord(stats, link, now)
  local id, name, quality = ReadItem(link)
  if not id then
    return nil
  end
  local items = Table(stats, "lootItems")
  local item = Table(items, id)
  item.name, item.quality, item.last = name or item.name, quality or item.quality, now
  return item
end

-- Saves who you rolled against on a finished drop. Your own entry `own` has a readable state; `roll`
-- is your number (nil only when outranked). Every other field is checked: an unreadable name or
-- GUID leaves that player out, an unreadable link the item.
local function SaveContest(info, own, kind, roll, outranked)
  local char, winner = ns.char, info.winner
  if not (char and type(winner) == "table") then
    return
  end
  local now = time()
  local stats = char.stats
  if outranked then
    local item = ItemRecord(stats, info.itemHyperlink, now)
    if item then
      item.outranked = (item.outranked or 0) + 1
      Trim(stats.lootItems, ns.LOOT_ROLLS.ITEMS, WorseItem)
      ns.ForgetLostRolls()
    end
    return
  end
  local state, winning = Number(winner.state), Number(winner.roll)
  if state ~= own.state or not roll then
    return
  end
  local rollers = {}
  for _, entry in ipairs(info.rollInfos) do
    local number = Number(entry.roll)
    if Number(entry.state) == state and number then
      local isWinner = ns.IsReadable(entry.isWinner) and entry.isWinner == true
      -- A number above the winner's that didn't win: someone the game passed over (it happens when
      -- several of the same item drop). Not part of this roll.
      if winning and number > winning and not isWinner then
        if entry == own then
          return
        end
      else
        rollers[#rollers + 1] = { entry = entry, roll = number, won = isWinner }
      end
    end
  end
  if #rollers < 2 then
    return -- nobody to beat
  end
  local won = own.isWinner == true

  local contests = Table(stats, "lootContests")
  local count = Table(Table(contests, kind), #rollers)
  count[1] = (count[1] or 0) + 1
  count[2] = (count[2] or 0) + (won and 1 or 0)
  contests.lastWon, contests.lastTime = won, now

  local item = ItemRecord(stats, info.itemHyperlink, now)
  if item then
    if won then
      item.won = (item.won or 0) + 1
    else
      item.lost = (item.lost or 0) + 1
      local recent = Table(item, "recent")
      table.insert(recent, 1, { time = now, mine = roll, theirs = winning, guid = Text(winner.playerGUID) })
      recent[ns.LOOT_ROLLS.RECENT + 1] = nil
    end
    Trim(stats.lootItems, ns.LOOT_ROLLS.ITEMS, WorseItem)
  end

  for _, other in ipairs(rollers) do
    local entry = other.entry
    local guid, name = Text(entry.playerGUID), Text(entry.playerName)
    if entry ~= own and guid and name then
      local rivals = Table(stats, "lootRivals")
      local rival = rivals[guid]
      if not rival then
        rival = { met = 0, higher = 0, lostTo = 0, wonFrom = 0 }
        rivals[guid] = rival
      end
      rival.name, rival.class, rival.last = name, Text(entry.playerClass) or rival.class, now
      rival.met = rival.met + 1
      if roll > other.roll then
        rival.higher = rival.higher + 1
      end
      if won then
        rival.wonFrom = rival.wonFrom + 1
      elseif other.won then
        rival.lostTo = rival.lostTo + 1
      end
    end
  end
  if stats.lootRivals then
    Trim(stats.lootRivals, ns.LOOT_ROLLS.RIVALS, WorseRival)
  end
  ns.ForgetLostRolls()
end

-- A drop's loot history changed. Nothing happens until the drop is finished and everything
-- needed is readable: a drop that can't be read yet is tried again on the next event for it.
function ns.OnLootHistoryDrop(encounterID, lootListKey)
  if not (ns.char and CountlessCharDB and C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then
    return
  end
  encounterID, lootListKey = Number(encounterID), Number(lootListKey)
  if not (encounterID and lootListKey) then
    return
  end
  local quick = encounterID .. "-" .. lootListKey
  local ok, info = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListKey)
  if not ok or type(info) ~= "table" then
    return
  end
  local winner, allPassed = info.winner, info.allPassed
  if Secret(winner) or Secret(allPassed) then
    return
  end
  if not winner and allPassed ~= true then
    return -- still being rolled for, or tied
  end
  local startTime = Number(info.startTime)
  local rollInfos = info.rollInfos
  if not (startTime and ns.IsReadable(rollInfos) and type(rollInfos) == "table") then
    return
  end
  -- The same IDs come again for the next kill of the same boss: the start time tells them apart.
  local key = quick .. "-" .. startTime
  if seenNow[key] then
    return
  end
  if Remembered(key) then
    seenNow[key] = true
    return
  end
  local own
  for _, entry in ipairs(rollInfos) do
    local isSelf = entry.isSelf
    if Secret(isSelf) then
      return -- can't tell which entry is the player's yet
    end
    if isSelf then
      own = entry
      break
    end
  end
  if own and (Secret(own.state) or Secret(own.roll) or Secret(own.isWinner)) then
    return -- try again on the next event
  end
  local kind = own and KIND_OF_STATE[own.state]
  if kind then
    local roll = Number(own.roll)
    local winnerState = type(winner) == "table" and Number(winner.state)
    -- A higher kind of choice won (a Need over your Greed): lower numbers are higher kinds.
    local outranked = winnerState and winnerState < own.state or false
    if not (roll or outranked) then
      -- The number may come with a later event.
      return
    end
    if roll and not (roll >= 1 and roll <= 100 and roll == math.floor(roll)) then
      roll = nil
    end
    if roll then
      ns.AddLootRoll(kind, roll, own.isWinner == true) -- no winner flag: lost
    end
    SaveContest(info, own, kind, roll, outranked)
  end
  Remember(key)
  seenNow[key] = true
end

-- Reading, for the window --------------------------------------------------------

-- The loot rolls of one character, or all characters merged (charKey nil):
-- { need = { [roll] = { rolled, won } }, greed = ..., other = ... }. A new table each time.
function ns.GetLootRolls(charKey)
  local merged = { need = {}, greed = {}, other = {} }
  local function Take(char)
    local all = type(char) == "table" and type(char.stats) == "table" and char.stats.lootRolls
    if type(all) ~= "table" then
      return
    end
    for _, kind in ipairs(ns.LOOT_ROLL_KINDS) do
      for roll, entry in pairs(type(all[kind]) == "table" and all[kind] or {}) do
        local into = merged[kind][roll]
        if not into then
          into = { 0, 0 }
          merged[kind][roll] = into
        end
        into[1], into[2] = into[1] + entry[1], into[2] + entry[2]
      end
    end
  end
  if charKey then
    Take(CountlessDB.chars[charKey])
  else
    for _, char in pairs(CountlessDB.chars) do
      Take(char)
    end
  end
  return merged
end

-- Totals of a kind (nil: all kinds): rolled, won.
function ns.LootRollTotals(rolls, kind)
  local rolled, won = 0, 0
  for _, k in ipairs(ns.LOOT_ROLL_KINDS) do
    if kind == nil or kind == k then
      for _, entry in pairs(rolls[k]) do
        rolled, won = rolled + entry[1], won + entry[2]
      end
    end
  end
  return rolled, won
end

-- How often a number came up over all kinds.
function ns.LootRollsOf(rolls, number)
  local n = 0
  for _, k in ipairs(ns.LOOT_ROLL_KINDS) do
    local entry = rolls[k][number]
    n = n + (entry and entry[1] or 0)
  end
  return n
end

-- The average roll over all kinds: nil if there are none.
function ns.LootRollAverage(rolls)
  local sum, n = 0, 0
  for _, k in ipairs(ns.LOOT_ROLL_KINDS) do
    for roll, entry in pairs(rolls[k]) do
      sum, n = sum + roll * entry[1], n + entry[1]
    end
  end
  return n > 0 and sum / n or nil
end

-- A kind in groups of ten: { label = "Rolled 1-10", value = "won 1 of 4", tooltip = per number },
-- only for the groups that have rolls.
function ns.LootRollRows(rolls, kind)
  local rows = {}
  for group = 0, 9 do
    local low, high = group * 10 + 1, group * 10 + 10
    local rolled, won, tooltip = 0, 0, {}
    for number = low, high do
      local entry = rolls[kind][number]
      if entry then
        rolled, won = rolled + entry[1], won + entry[2]
        tooltip[#tooltip + 1] = { tostring(number), "won " .. entry[2] .. " of " .. entry[1] }
      end
    end
    if rolled > 0 then
      rows[#rows + 1] = {
        label = "Rolled " .. low .. "-" .. high,
        value = "won " .. ns.FormatNumber(won) .. " of " .. ns.FormatNumber(rolled),
        tooltip = tooltip,
      }
    end
  end
  return rows
end

-- Lost rolls, for the window ---------------------------------------------------

-- What one character, or all characters added up (charKey nil), rolled against others:
-- { items = { [itemID] = item }, rivals = { [GUID] = rival }, as saved (see the top of the file),
-- contests = { [rollers] = { rolled, won } } (Need, Greed and Transmog together: only the number of
-- rollers sets the odds), lastWon, lastTime }.
-- Cached until the saved data changes: don't change the tables.
function ns.GetLostRolls(charKey)
  local cacheKey = charKey or "all"
  if lostCache[cacheKey] then
    return lostCache[cacheKey]
  end
  local items, rivals = {}, {}
  local contests, lastWon, lastTime = {}, false, 0
  local function Take(char)
    local stats = type(char) == "table" and type(char.stats) == "table" and char.stats
    if not stats then
      return
    end
    local saved = type(stats.lootContests) == "table" and stats.lootContests or {}
    for _, kind in ipairs(ns.LOOT_ROLL_KINDS) do
      for rollers, count in pairs(type(saved[kind]) == "table" and saved[kind] or {}) do
        local into = contests[rollers]
        if not into then
          into = { 0, 0 }
          contests[rollers] = into
        end
        into[1], into[2] = into[1] + count[1], into[2] + count[2]
      end
    end
    if (saved.lastTime or 0) > lastTime then
      lastTime, lastWon = saved.lastTime, saved.lastWon
    end
    for id, item in pairs(type(stats.lootItems) == "table" and stats.lootItems or {}) do
      local into = items[id]
      if not into then
        into = { lost = 0, won = 0, outranked = 0, last = 0, recent = {} }
        items[id] = into
      end
      if (item.last or 0) >= into.last then
        into.name, into.last = item.name or into.name, item.last or 0
      end
      into.quality = math.max(into.quality or 0, item.quality or 0)
      into.lost = into.lost + (item.lost or 0)
      into.won = into.won + (item.won or 0)
      into.outranked = into.outranked + (item.outranked or 0)
      for _, loss in ipairs(item.recent or {}) do
        into.recent[#into.recent + 1] = loss
      end
    end
    for guid, rival in pairs(type(stats.lootRivals) == "table" and stats.lootRivals or {}) do
      local into = rivals[guid]
      if not into then
        into = { met = 0, higher = 0, lostTo = 0, wonFrom = 0, last = 0 }
        rivals[guid] = into
      end
      if (rival.last or 0) >= into.last then
        into.name, into.class, into.last = rival.name, rival.class, rival.last or 0
      end
      for _, field in ipairs({ "met", "higher", "lostTo", "wonFrom" }) do
        into[field] = into[field] + (rival[field] or 0)
      end
    end
  end
  if charKey then
    Take(CountlessDB.chars[charKey])
  else
    for _, char in pairs(CountlessDB.chars) do
      Take(char)
    end
  end
  for _, item in pairs(items) do
    table.sort(item.recent, function(a, b)
      return a.time > b.time
    end)
    for i = #item.recent, ns.LOOT_ROLLS.RECENT + 1, -1 do
      item.recent[i] = nil
    end
  end
  lostCache[cacheKey] = { items = items, rivals = rivals, contests = contests, lastWon = lastWon,
    lastTime = lastTime }
  return lostCache[cacheKey]
end

-- Lost rolls in all, or only for items of at least a quality. nil if there are none. All of them
-- come from the contests: the items miss those with an unreadable link and those dropped at the limit.
function ns.LostRollCount(charKey, minQuality)
  local n = 0
  if minQuality then
    for _, item in pairs(ns.GetLostRolls(charKey).items) do
      if item.quality >= minQuality then
        n = n + item.lost
      end
    end
  else
    for _, count in pairs(ns.GetLostRolls(charKey).contests) do
      n = n + count[1] - count[2]
    end
  end
  return n > 0 and n or nil
end

-- A player's name in their class colour, by GUID.
function ns.RivalName(guid)
  local rival = ns.GetLostRolls(nil).rivals[guid]
  if not rival then
    return "someone"
  end
  return ns.ClassColored(rival.name, rival.class)
end

-- One row per item with a lost roll, epics and legendaries first, then the most lost. The tooltip
-- has the last losses: when, your number, the winning one and who got it.
function ns.LostItemRows(charKey, minQuality)
  local list = {}
  for id, item in pairs(ns.GetLostRolls(charKey).items) do
    if item.lost > 0 and (item.quality or 0) >= (minQuality or 0) then
      local label = item.name or ns.ItemLabel(id)
      list[#list + 1] = { item = item, label = label, epic = item.quality >= ns.LOOT_ROLLS.EPIC }
    end
  end
  table.sort(list, function(a, b)
    if a.epic ~= b.epic then
      return a.epic
    end
    if a.item.lost ~= b.item.lost then
      return a.item.lost > b.item.lost
    end
    return a.label < b.label
  end)
  local rows = {}
  for i, entry in ipairs(list) do
    local item, tooltip = entry.item, {}
    for _, loss in ipairs(item.recent) do
      local who = loss.guid and ns.RivalName(loss.guid) or "someone"
      tooltip[#tooltip + 1] = { ns.FormatDate(loss.time),
        "you " .. loss.mine .. ", " .. who .. (loss.theirs and " " .. loss.theirs or "") }
    end
    if item.outranked > 0 then
      tooltip[#tooltip + 1] = { "Beaten by a higher choice (not counted as lost)", ns.FormatNumber(item.outranked) }
    end
    rows[i] = {
      label = entry.label,
      value = "lost " .. ns.FormatNumber(item.lost) .. " of " .. ns.FormatNumber(item.lost + item.won),
      tooltip = tooltip,
    }
  end
  return rows
end

-- The players you've lost rolls to, as { [GUID] = times }. nil if nobody.
function ns.BeatenBy(charKey)
  local by = {}
  for guid, rival in pairs(ns.GetLostRolls(charKey).rivals) do
    if rival.lostTo > 0 then
      by[guid] = rival.lostTo
    end
  end
  return next(by) and by or nil
end

-- One row per player who beat you, most often first (ties by GUID, so the first row is the player
-- the stat itself names); the tooltip says how you did against them.
function ns.RivalRows(charKey)
  local list = {}
  local rivals = ns.GetLostRolls(charKey).rivals
  for guid in pairs(ns.BeatenBy(charKey) or {}) do
    list[#list + 1] = guid
  end
  table.sort(list, function(a, b)
    if rivals[a].lostTo ~= rivals[b].lostTo then
      return rivals[a].lostTo > rivals[b].lostTo
    end
    return a < b
  end)
  local rows = {}
  for i, guid in ipairs(list) do
    local rival = rivals[guid]
    rows[i] = {
      label = ns.ClassColored(rival.name, rival.class),
      value = "lost to " .. ns.FormatNumber(rival.lostTo) .. (rival.lostTo == 1 and " time" or " times"),
      tooltip = {
        { "You both rolled for an item", ns.FormatNumber(rival.met) },
        { "You rolled higher", ns.FormatNumber(rival.higher) },
        { "They rolled higher or the same", ns.FormatNumber(rival.met - rival.higher) },
      },
    }
  end
  return rows
end

-- Luck ---------------------------------------------------------------------------

-- The error function, to about 1e-7 (Abramowitz and Stegun 7.1.26).
local function Erf(x)
  local sign = x < 0 and -1 or 1
  x = math.abs(x)
  local t = 1 / (1 + 0.3275911 * x)
  local poly = ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
  return sign * (1 - poly * math.exp(-x * x))
end

-- The share (0 to 1) of players with exactly these contests who'd have won fewer times than `wins`,
-- plus half of those who'd have won as often. Each contest is won 1 time in its number of rollers.
local function Luckier(contests, rolls, fair, wins)
  if rolls > ns.LOOT_ROLLS.EXACT then
    -- A normal curve: as good as exact at this size, and cheap.
    local variance = 0
    for rollers, count in pairs(contests) do
      variance = variance + count[1] * (1 / rollers) * (1 - 1 / rollers)
    end
    return 0.5 * (1 + Erf((wins - fair) / math.sqrt(2 * variance)))
  end
  local chance = { [0] = 1 } -- of winning exactly n times
  local done = 0
  for rollers, count in pairs(contests) do
    local p = 1 / rollers
    for _ = 1, count[1] do
      done = done + 1
      chance[done] = 0
      for n = done, 1, -1 do
        chance[n] = chance[n] * (1 - p) + chance[n - 1] * p
      end
      chance[0] = chance[0] * (1 - p)
    end
  end
  local share = chance[wins] / 2
  for n = 0, wins - 1 do
    share = share + chance[n]
  end
  return share
end

-- The luck of one character, or all characters (charKey nil), from the contests:
-- { number = 0-100 (how many of 100 players with exactly your rolls you'd be luckier than),
-- blessed, rolls, wins, fair = wins you'd have with normal luck, contests }. nil before the first
-- contest. Exactly 50 goes to whoever won the latest roll.
function ns.Luck(charKey)
  local lost = ns.GetLostRolls(charKey)
  if lost.luck ~= nil then
    return lost.luck or nil
  end
  local rolls, wins, fair = 0, 0, 0
  for rollers, count in pairs(lost.contests) do
    rolls, wins, fair = rolls + count[1], wins + count[2], fair + count[1] / rollers
  end
  if rolls == 0 then
    lost.luck = false
    return nil
  end
  local number = math.floor(Luckier(lost.contests, rolls, fair, wins) * 100 + 0.5)
  local blessed = number > 50 or (number == 50 and lost.lastWon == true)
  lost.luck = { number = number, blessed = blessed, rolls = rolls, wins = wins, fair = fair,
    contests = lost.contests }
  return lost.luck
end

-- One row per number of rollers: "5 rolling: won 2 of 20, fair share 4.0".
function ns.LuckRows(charKey)
  local contests = ns.GetLostRolls(charKey).contests
  local sizes = {}
  for rollers in pairs(contests) do
    sizes[#sizes + 1] = rollers
  end
  table.sort(sizes)
  local rows = {}
  for i, rollers in ipairs(sizes) do
    local count = contests[rollers]
    rows[i] = {
      label = rollers .. " rolling",
      value = "won " .. ns.FormatNumber(count[2]) .. " of " .. ns.FormatNumber(count[1]) .. ", fair share "
        .. string.format("%.1f", count[1] / rollers),
    }
  end
  return rows
end
