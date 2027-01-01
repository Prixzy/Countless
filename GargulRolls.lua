-- Rolls made with /roll for a loot master who uses the Gargul addon: Gargul says in chat which item
-- is rolled for, when the rolls end and who got it, and the rolls are the game's own roll messages.
-- The patterns below are our own, from what Gargul is seen to write (English only); none of its code
-- or translations are used. Tracker.lua feeds this file; LootRolls.lua saves and reads the contests.
--
-- An item is "open" while people roll. Closed, it waits in memory for its award message, and is
-- saved then, or without one after KEEP seconds or at logout. A new round for the item replaces it.
-- Saved in the character's stats, in the same shape as the loot history's tables:
--   chatContests, chatItems, chatRivals (see LootRolls.lua), and
--   chatRollLog = { { time, item, winner, rolls = { { name, roll, low, high } } } }: the last LOG items,
--     so that a wrong count can be found and worked out again.
local _, ns = ...

ns.GARGUL = {
  AFTER_STOP = 2, -- seconds rolls are still taken after "Stop your rolls!"
  AFTER_TIME = 3, -- the same, after the announced time when no stop message came
  KEEP = 600, -- seconds a closed item waits for its award, and for a reroll of a tie
  LOG = 100, -- items in chatRollLog
  MS = "1-100", -- the range that outranks the others
}
local G = ns.GARGUL

local open -- the item being rolled for
local closed = {} -- [itemID] = item waiting for its award
local awarded = {} -- [itemID] = { item, c, at }: a loss saved at an award, for a second copy

-- A name as compared: without a realm, lower case.
local function Norm(name)
  return (name:gsub("%-.*$", "")):lower()
end

local function IsMe(name)
  return ns.IsPlayerName((name:gsub("%-.*$", "")))
end

local function Locked()
  return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() == true
end

local function Readable(value)
  return ns.IsReadable(value) and value or nil
end

-- The group's unit tokens, and whether it's a raid. In a raid, "raidN" is GetRaidRosterInfo's N.
local function Units()
  local raid = IsInRaid and IsInRaid() or false
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  local units = {}
  if not raid then
    units[1], n = "player", n - 1
  end
  for i = 1, n do
    units[#units + 1] = (raid and "raid" or "party") .. i
  end
  return units, raid
end

-- Whether a Gargul message from this sender counts: anyone in a party; in a raid the leader, an
-- assistant or the loot master.
local function Allowed(guid)
  if not Readable(guid) then
    return false
  end
  local units, raid = Units()
  for index, unit in ipairs(units) do
    if Readable(UnitGUID(unit)) == guid then
      if not raid then
        return true
      end
      if (UnitIsGroupLeader and UnitIsGroupLeader(unit)) or (UnitIsGroupAssistant and UnitIsGroupAssistant(unit)) then
        return true
      end
      return GetRaidRosterInfo ~= nil and select(11, GetRaidRosterInfo(index)) == true
    end
  end
  return false
end

-- GUID and class of the group member a roll message names: the full name, or a first name only one
-- member has; else the one member with that first name whose surname isn't known. Nothing if that
-- can't be told. The third result is true for a stranger: every member's name could be read and none
-- can be this one (Gargul ignores those rolls too).
local function Member(name)
  local wanted, found, firsts, maybe, maybes, allRead = Norm(name), nil, 0, nil, 0, true
  for _, unit in ipairs((Units())) do
    local first, surname = UnitName(unit)
    first, surname = Readable(first), Readable(surname)
    if first == (UNKNOWNOBJECT or "Unknown") then
      first = nil -- not loaded yet
    end
    allRead = allRead and first ~= nil
    if first then
      local named = surname and surname ~= ""
      local full = named and (first .. " " .. surname) or first
      if Norm(full) == wanted then
        found, firsts = unit, 1
        break
      end
      if first:lower() == wanted then
        found, firsts = unit, firsts + 1
      elseif not named and wanted:match("^(%S+) ") == first:lower() then
        maybe, maybes = unit, maybes + 1
      end
    end
  end
  if firsts == 0 and maybes == 1 then
    found, firsts = maybe, 1
  end
  if firsts ~= 1 then
    return nil, nil, firsts == 0 and maybes == 0 and allRead
  end
  local class = select(2, UnitClass(found))
  return Readable(UnitGUID(found)), Readable(class)
end

-- The roller of an item that a name in the award or reserve message means, by the same rule.
local function RollerNamed(item, name)
  local wanted = Norm(name)
  if item.rolls[wanted] then
    return wanted
  end
  local found, n = nil, 0
  for key in pairs(item.rolls) do
    if key:match("^(%S+)") == wanted then
      found, n = key, n + 1
    end
  end
  return n == 1 and found or nil
end

local function IsReserved(item, key)
  if not item.reserved then
    return true
  end
  return item.reserved[key] or item.reserved[key:match("^(%S+)")] or false
end

local function Log(stats, item, awardee)
  local log = stats.chatRollLog
  if type(log) ~= "table" then
    log = {}
    stats.chatRollLog = log
  end
  local rolls = {}
  for _, key in ipairs(item.order) do
    local r = item.rolls[key]
    rolls[#rolls + 1] = { r.name, r.roll, r.low, r.high }
  end
  log[#log + 1] = { time = item.time, item = item.id, winner = awardee, rolls = rolls }
  while #log > G.LOG do
    table.remove(log, 1)
  end
end

-- Works out a closed item and saves it. `awardee`: who the award message named, if one came.
-- Returns the saved contest and your key in the item when it was saved as lost.
local function Save(item, awardee)
  local char = ns.char
  if not char or #item.order == 0 then
    return
  end
  local stats = char.stats
  Log(stats, item, awardee)
  local myKey
  for _, key in ipairs(item.order) do
    if IsMe(item.rolls[key].name) then
      myKey = key
    end
  end
  if not myKey or not IsReserved(item, myKey) then
    return
  end
  local me = item.rolls[myKey]
  local range = me.low .. "-" .. me.high
  local gotKey = awardee and RollerNamed(item, awardee)
  local got = awardee ~= nil and (gotKey == myKey or IsMe(awardee))
  local others, top, outranked = {}, 0, false
  for _, key in ipairs(item.order) do
    local r = item.rolls[key]
    if key ~= myKey and IsReserved(item, key) then
      local other = r.low .. "-" .. r.high
      if other == range then
        others[#others + 1] = { key = key, roll = r.roll, guid = r.guid, name = r.name, class = r.class }
        top = math.max(top, r.roll)
      elseif other == G.MS then
        outranked = true
      end
    end
  end
  if outranked then
    ns.RecordOutranked(stats, "chat", item.link, item.time)
    return
  end
  if #others == 0 then
    return -- nobody to beat
  end
  local highest = me.roll > top
  if me.roll == top then
    if not item.tieWinner then
      return -- tied, and no reroll
    end
    highest = item.tieWinner == myKey
  end
  -- Lost: you weren't highest, and whoever got the item beat you. An item that went to someone below
  -- you isn't lost, whoever rolled highest. Without an award message the rolls alone decide.
  local to -- who a lost roll went to
  if not highest and not got then
    local tied = me.roll == top
    for _, other in ipairs(others) do
      if awardee then
        if other.key == gotKey and (other.roll > me.roll or tied and other.key == item.tieWinner) then
          to = other
        end
      elseif not to and (tied and other.key == item.tieWinner or not tied and other.roll == top) then
        to = other
      end
    end
  end
  local lost = to ~= nil
  if lost then
    to.lostTo = true
  end
  local c = {
    source = "chat", kind = range == G.MS and "need" or "other", size = #others + 1, highest = highest,
    lost = lost, time = item.time, link = item.link, mine = me.roll, theirs = to and to.roll,
    theirGuid = to and to.guid, others = others,
  }
  -- A tie: the rerolls decided, so those are the numbers to show.
  local decider = me.roll == top and item.decider
  if lost and decider and decider[myKey] and decider[to.key] then
    c.shownMine, c.shownTheirs = decider[myKey], decider[to.key]
  end
  ns.RecordContest(stats, c)
  if lost then
    item.me = myKey
    return c
  end
end

local function Finish(item, awardee)
  local tie = item.tie
  -- Some tied players passed the reroll: the award names the highest of those who did roll.
  if tie and awardee then
    local key = RollerNamed(item, awardee) or (IsMe(awardee) and item.me)
    local top, n = 0, 0
    for _, roll in pairs(tie.rolled) do
      top, n = math.max(top, roll), n + 1
    end
    if n >= 2 and key and tie.rolled[key] == top then
      item.tieWinner, item.decider = key, tie.rolled
    end
  end
  if closed[item.id] == item then
    closed[item.id] = nil
  end
  local c = Save(item, awardee)
  awarded[item.id] = c and awardee and { item = item, c = c, at = GetTime() } or nil
end

-- Saves a closed item without an award after KEEP seconds, counted from now.
local function Expire(item)
  item.wait = (item.wait or 0) + 1
  local wait = item.wait
  C_Timer.After(G.KEEP, function()
    if closed[item.id] == item and item.wait == wait then
      Finish(item)
    end
  end)
end

-- The highest of some rolls ({ [key] = number }): the keys that have it.
local function Highest(rolls)
  local top, keys = 0, {}
  for key, roll in pairs(rolls) do
    if roll > top then
      top, keys = roll, {}
    end
    if roll == top then
      keys[key] = true
    end
  end
  return keys
end

-- Settles a tie from the rerolls so far: a winner, or a new tie between fewer players.
local function SettleTie(item)
  local tie = item.tie
  local keys = Highest(tie.rolled)
  local first = next(keys)
  if not first then
    return
  end
  if next(keys, first) == nil then
    item.tieWinner, item.decider, item.tie = first, tie.rolled, nil
  else
    item.tie = { players = keys, rolled = {}, range = tie.range }
    Expire(item) -- tied again: the same wait again
  end
end

-- Settles the tie once every tied player has rerolled.
local function SettleIfAll(item)
  for player in pairs(item.tie.players) do
    if not item.tie.rolled[player] then
      return false
    end
  end
  SettleTie(item)
  return true
end

-- Keeps a closed item until its award, and notes a tie for the highest roll that you are in: others'
-- ties don't change whether you rolled highest.
local function Keep(item)
  closed[item.id] = item
  local me
  for key, r in pairs(item.rolls) do
    if IsMe(r.name) and IsReserved(item, key) then
      me = r
    end
  end
  if me then
    local rolls = {}
    for key, r in pairs(item.rolls) do
      if r.low == me.low and r.high == me.high and IsReserved(item, key) then
        rolls[key] = r.roll
      end
    end
    local keys = Highest(rolls)
    local first = next(keys)
    for key in pairs(keys) do
      if next(keys, first) and IsMe(item.rolls[key].name) then
        item.me = key
        item.tie = { players = keys, rolled = {}, range = me.low .. "-" .. me.high }
      end
    end
  end
  Expire(item)
  local tie = item.tie
  if tie then
    -- Rerolls made before the round closed, if the tie they answered still stands.
    for key in pairs(tie.players) do
      local extra = item.extra[key]
      if extra and extra.range == tie.range and extra.top == item.rolls[key].roll then
        tie.rolled[key] = extra.roll
      end
    end
    SettleIfAll(item)
  end
end

local function Close(item)
  if open == item then
    open = nil
  end
  if Locked() then
    return -- rolls may be missing
  end
  local old = item.previous
  if old and #item.order == 0 then
    closed[old.id] = old -- nobody rolled: the round before it still counts
    Expire(old)
    return
  end
  if old and old.tie then
    -- A new round only tied players rolled in is their reroll; anyone else in it makes it a new roll.
    local reroll = true
    for _, key in ipairs(item.order) do
      reroll = reroll and old.tie.players[key] and true or false
    end
    if reroll then
      old.tie.rolled = {} -- the official round replaces earlier rerolls
      for _, key in ipairs(item.order) do
        old.tie.rolled[key] = item.rolls[key].roll
      end
      closed[old.id] = old
      old.over = nil
      Expire(old)
      SettleIfAll(old)
      return
    end
  end
  Keep(item)
end

local function CloseAfter(item, seconds)
  item.token = (item.token or 0) + 1
  local token = item.token
  C_Timer.After(seconds, function()
    if open == item and item.token == token then
      Close(item)
    end
  end)
end

local function Start(seconds, link)
  local id = tonumber(link:match("item:(%d+)"))
  if not id then
    return
  end
  if open and open.id ~= id then
    Close(open) -- no stop message came
  end
  local old = closed[id] or (open and open.previous) -- a round still open is dropped
  open = nil
  closed[id], awarded[id] = nil, nil -- a new round replaces the old one
  for _, item in pairs(closed) do
    item.over = true -- another item is up: rolls from now on are for it, not a reroll of this one
  end
  if Locked() then
    return
  end
  open = { id = id, link = link, time = time(), rolls = {}, order = {}, extra = {}, previous = old }
  CloseAfter(open, seconds + G.AFTER_TIME)
end

local function Award(link, name)
  local id = tonumber(link:match("item:(%d+)"))
  if open and open.id == id then
    Close(open)
  end
  local item = closed[id]
  if item then
    Finish(item, name)
    return
  end
  -- A second copy from the same roll, now yours: the loss saved for the first one wasn't one.
  local last = awarded[id]
  if last and GetTime() - last.at <= G.KEEP and (IsMe(name) or RollerNamed(last.item, name) == last.item.me) then
    ns.UndoLoss(ns.char.stats, last.c)
    awarded[id] = nil
  end
end

-- A party, raid or raid warning message.
function ns.OnGargulMessage(message, guid)
  if not ns.IsReadable(message) or type(message) ~= "string" then
    open = nil -- hidden: rolls may be missing
    return
  end
  local at = message:find("Gargul : ", 1, true)
  -- Only at the start, after at most a raid marker ("{rt3} ").
  if not at or not (at == 1 or message:sub(1, at - 1):match("^{[%w]+} $")) or not Allowed(guid) then
    return
  end
  local text = message:sub(at + #"Gargul : ")
  local seconds, link = text:match("^You have (%d+) seconds to roll on (|.*)$")
  if seconds then
    Start(tonumber(seconds), link)
    return
  end
  if text:match("^Stop your rolls!") then
    if open then
      CloseAfter(open, G.AFTER_STOP)
    end
    return
  end
  local reserved = text:match("^This item was reserved by: (.+)$")
  if reserved then
    if open then
      open.reserved = {}
      for name in reserved:gmatch("[^,]+") do
        name = strtrim((name:gsub("%b()", "")))
        if name ~= "" then
          open.reserved[Norm(name)] = true
        end
      end
    end
    return
  end
  local item, winner = text:match("^(|.-|h|r) was awarded to (.+)$")
  if not item then
    item, winner = text:match("^(|.-%]|h) was awarded to (.+)$")
  end
  if item then
    winner = winner:match("^([^%.!,]+)") or winner
    winner = strtrim(winner:match("^(.-) for ") or winner)
    Award(item, winner)
  end
end

-- A second roll from a player who is tied for the highest right now: kept as their reroll, should
-- the tie still stand when the round closes.
local function Extra(item, key, roll, low, high)
  local first = item.rolls[key]
  if item.extra[key] then
    return
  end
  local tied = 0
  for other, r in pairs(item.rolls) do
    if r.low == first.low and r.high == first.high and IsReserved(item, other) then
      if r.roll > first.roll then
        return
      elseif r.roll == first.roll then
        tied = tied + 1
      end
    end
  end
  if tied > 1 then
    item.extra[key] = { roll = roll, range = low .. "-" .. high, top = first.roll }
  end
end

-- A system message: someone's roll, if an item or a tie is waiting for one.
function ns.OnGargulRoll(message)
  if not ns.IsReadable(message) or type(message) ~= "string" then
    open = nil
    return
  end
  if not open and not next(closed) then
    return
  end
  local name, roll, low, high = ns.MatchRoll(message)
  if not (name and roll and low and high) or low > high or roll < low or roll > high then
    return
  end
  local key = Norm(name)
  if open then
    if Locked() then
      open = nil
    elseif not open.rolls[key] then -- only the first roll counts
      local guid, class, stranger = Member(name)
      if stranger then
        return
      end
      open.rolls[key] = { name = name, roll = roll, low = low, high = high, guid = guid, class = class }
      open.order[#open.order + 1] = key
    else
      Extra(open, key, roll, low, high)
    end
    return
  end
  for _, item in pairs(closed) do
    local tie = item.tie
    if tie and not item.over and tie.players[key] and not tie.rolled[key] and tie.range == low .. "-" .. high then
      tie.rolled[key] = roll
      SettleIfAll(item)
      return
    end
  end
end

-- Logout and /reload: closed items are saved by their rolls; one still open is dropped.
function ns.SaveGargulRolls()
  local items = {}
  for _, item in pairs(closed) do
    items[#items + 1] = item
  end
  for _, item in ipairs(items) do
    Finish(item)
  end
end

-- Forgets what is open or waiting (tests).
function ns.ForgetGargulRolls()
  open, closed, awarded = nil, {}, {}
end
