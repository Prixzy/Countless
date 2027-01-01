-- Loot roll results (LootRolls.lua): group loot rolls from the game's loot history. Run from the
-- repo root:
--   lua5.1 tests/test_lootrolls.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local drops = {} -- ["encounter-key"] = EncounterLootDropInfo
local SECRET = {}
C_LootHistory = {
  GetSortedInfoForDrop = function(encounterID, lootListKey)
    return drops[encounterID .. "-" .. lootListKey]
  end,
}
local function drop(encounterID, key, info)
  drops[encounterID .. "-" .. key] = info
  wow.fire("LOOT_HISTORY_UPDATE_DROP", encounterID, key)
end
-- A finished drop: our entry, and someone else's.
local function finished(own, extra)
  local info = {
    startTime = 500,
    allPassed = false,
    winner = { playerName = "Someone", isSelf = false, isWinner = true, state = 0, roll = 99 },
    rollInfos = {
      { isSelf = false, state = 0, roll = 99, isWinner = true },
      own,
    },
  }
  for k, v in pairs(extra or {}) do
    info[k] = v
  end
  return info
end
local function mine(state, roll, won)
  return { isSelf = true, state = state, roll = roll, isWinner = won }
end

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
local KEY = "Player-1-0000000A"
local function loot()
  return ns.char.stats.lootRolls
end
local function stat(id, key)
  return (ns.GetStat(key, id))
end

t.test("new metrics get since/sinceTime and sit in Rolls > Loot rolls", function()
  for _, id in ipairs({ "lootRollNeed", "lootRollNeedWon", "lootRollGreed", "lootRollGreedWon", "lootRoll1",
    "lootRoll100", "lootRollAverage" }) do
    t.eq(ns.char.since[id] ~= nil and ns.char.sinceTime[id] ~= nil, true, id)
    t.eq(ns.METRIC_BY_ID[id].section, "Loot rolls", id)
    t.eq(ns.METRIC_BY_ID[id].category, "Rolls", id)
  end
end)

t.test("a drop still being rolled for isn't counted; many events for a finished one count once", function()
  local open = finished(mine(0, 87, false), { winner = false, allPassed = false })
  open.winner = nil
  drop(1, 1, open)
  t.eq(loot(), nil, "not finished")
  drops["1-1"] = finished(mine(0, 87, true))
  for _ = 1, 20 do
    wow.fire("LOOT_HISTORY_UPDATE_DROP", 1, 1)
  end
  t.eq(loot().need[87][1], 1, "rolled once")
  t.eq(loot().need[87][2], 1, "won once")
end)

t.test("greed and transmog, lost and won", function()
  drop(1, 2, finished(mine(3, 12, false)))
  drop(1, 3, finished(mine(1, 87, false))) -- off spec need: need
  drop(1, 4, finished(mine(2, 100, true))) -- transmog: other
  t.eq(loot().greed[12][1], 1, "greed rolled")
  t.eq(loot().greed[12][2], 0, "greed lost")
  t.eq(loot().need[87][1], 2, "off spec need joins need")
  t.eq(loot().other[100][2], 1, "transmog won")
end)

t.test("pass, no roll and a drop without our entry are never counted", function()
  local before = ns.LootRollTotals(ns.GetLootRolls(KEY))
  drop(2, 1, finished(mine(5, nil, false))) -- pass
  drop(2, 2, finished(mine(4, nil, false))) -- no roll
  drop(2, 3, { startTime = 1, allPassed = true, rollInfos = { { isSelf = false, state = 5 } } })
  drop(2, 4, finished({ isSelf = false, state = 0, roll = 3, isWinner = false }))
  t.eq((ns.LootRollTotals(ns.GetLootRolls(KEY))), before, "nothing added")
end)

t.test("a tie, then the winner", function()
  local info = finished(mine(0, 50, false))
  info.winner, info.isTied = nil, true
  drop(3, 1, info)
  t.eq(loot().need[50], nil, "a tie isn't a result")
  drops["3-1"] = finished(mine(0, 50, true))
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 3, 1)
  t.eq(loot().need[50][1], 1, "counted when decided")
  t.eq(loot().need[50][2], 1, "and won")
end)

t.test("secret values: tried again later, then counted once", function()
  issecretvalue = function(v)
    return v == SECRET
  end
  local info = finished(mine(0, SECRET, true))
  drop(4, 1, info)
  t.eq(loot().need[SECRET], nil, "nothing saved for a secret roll")
  local unreadableWinner = finished(mine(0, 20, true), { winner = SECRET })
  drop(4, 2, unreadableWinner)
  t.eq(loot().need[20], nil, "a secret winner field isn't a result")
  local unknownSelf = finished({ isSelf = SECRET, state = 0, roll = 21, isWinner = true })
  drop(4, 3, unknownSelf)
  t.eq(loot().need[21], nil, "can't tell which entry is ours")
  issecretvalue = nil
  for _, key in ipairs({ 1, 2, 3 }) do
    drops["4-" .. key] = finished(mine(0, 30 + key, true))
    wow.fire("LOOT_HISTORY_UPDATE_DROP", 4, key)
  end
  t.eq(loot().need[31][1], 1, "readable now: counted")
  t.eq(loot().need[33][1], 1, "all three")
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 4, 1)
  t.eq(loot().need[31][1], 1, "never twice")
end)

t.test("/reload: counted drops aren't counted again; only the last 50 are remembered", function()
  local before = loot().need[31][1]
  wow.fire("PLAYER_ENTERING_WORLD", false, true)
  -- A fresh Lua state forgets the session's quick list: simulate with a new addon load of the same
  -- saved data by clearing the cache through a different key path (the saved list decides).
  ns.ForgetLootRollCache()
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 4, 1)
  t.eq(loot().need[31][1], before, "the saved list says it was counted")
  for i = 1, 60 do
    drop(10, i, finished(mine(3, 5, false)))
  end
  t.eq(#CountlessCharDB.lootDrops, 50, "capped")
  t.eq(CountlessCharDB.lootDrops[50], "10-60-500", "the newest is last, keyed encounter-key-start")
end)

t.test("the same IDs with a new start time are a new kill: counted again", function()
  drop(20, 1, finished(mine(3, 44, true), { startTime = 1000 }))
  drop(20, 1, finished(mine(3, 44, false), { startTime = 2000 }))
  t.eq(loot().greed[44][1], 2, "both kills")
  t.eq(loot().greed[44][2], 1, "one won")
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 20, 1)
  t.eq(loot().greed[44][1], 2, "and neither twice")
end)

t.test("everyone passed: nothing counted for us, but the drop is remembered", function()
  local before = #CountlessCharDB.lootDrops
  drop(21, 1, { startTime = 3000, allPassed = true, rollInfos = { { isSelf = true, state = 5 } } })
  t.eq(#CountlessCharDB.lootDrops, before + 1 > 50 and 50 or before + 1, "remembered")
  t.eq(CountlessCharDB.lootDrops[#CountlessCharDB.lootDrops], "21-1-3000", "by its key")
end)

t.test("our entry without a winner flag counts as rolled, not won", function()
  local info = finished({ isSelf = true, state = 0, roll = 61 })
  info.rollInfos[1].isSelf = nil -- someone else's entry without the flag doesn't stop the drop
  drop(22, 1, info)
  t.eq(loot().need[61][1], 1, "rolled")
  t.eq(loot().need[61][2], 0, "not won")
end)

t.test("a finished drop without our roll number yet waits; counted once when it comes", function()
  drop(23, 1, finished(mine(0, nil, true)))
  t.eq(loot().need[45], nil, "nothing yet")
  drops["23-1"] = finished(mine(0, 45, true))
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 23, 1)
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 23, 1)
  t.eq(loot().need[45][1], 1, "once")
end)

t.test("a Greed beaten by Need gets no number: no roll counted, no error", function()
  drop(24, 1, finished(mine(3, nil, false)))
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 24, 1)
  t.eq(loot().greed[12][1], 1, "greed numbers unchanged")
  t.eq(CountlessCharDB.lootDrops[#CountlessCharDB.lootDrops], "24-1-500", "remembered: it's final")
end)

t.test("no loot history, missing events: no error", function()
  local saved = C_LootHistory
  C_LootHistory = nil
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 9, 9)
  C_LootHistory = { GetSortedInfoForDrop = function() error("bad argument") end }
  wow.fire("LOOT_HISTORY_UPDATE_DROP", 9, 8)
  wow.fire("LOOT_HISTORY_UPDATE_DROP", SECRET, 1)
  C_LootHistory = saved
end)

t.test("numbers: totals, ones and hundreds, average, 'won' counts", function()
  ns.char.stats.lootRolls = {
    need = { [1] = { 2, 0 }, [87] = { 3, 1 }, [100] = { 1, 1 } },
    greed = { [1] = { 1, 0 }, [12] = { 4, 2 } },
    other = { [100] = { 1, 1 } },
  }
  t.eq(stat("lootRollNeed", KEY), 6, "need rolls")
  t.eq(stat("lootRollNeedWon", KEY), 2, "need won")
  t.eq(stat("lootRollGreed", KEY), 5, "greed rolls")
  t.eq(stat("lootRollGreedWon", KEY), 2, "greed won")
  t.eq(stat("lootRoll1", KEY), 3, "rolls of 1, all kinds")
  t.eq(stat("lootRoll100", KEY), 2, "rolls of 100, all kinds")
  local sum = 2 * 1 + 3 * 87 + 100 + 1 + 4 * 12 + 100
  t.eq(stat("lootRollAverage", KEY), sum / 12, "average")
  t.eq(stat("rollsAll", KEY), 12 + (ns.char.stats.rolls and 10 or 0), "all rolls include loot rolls")
end)

t.test("Need and Greed open to groups of ten, with each number in the tooltip", function()
  local rows = ns.METRIC_BY_ID.lootRollNeed.details(nil, KEY)
  t.eq(#rows, 3, "1-10, 81-90 and 91-100: only groups with rolls")
  t.eq(rows[1].label, "Rolled 1-10", "first group")
  t.eq(rows[1].value, "won 0 of 2", "value")
  t.eq(rows[2].label, "Rolled 81-90", "second group")
  t.eq(rows[2].value, "won 1 of 3", "won 1 of 3")
  t.eq(rows[2].tooltip[1][1], "87", "the number")
  t.eq(rows[2].tooltip[1][2], "won 1 of 3", "and its result")
  t.eq(rows[3].label, "Rolled 91-100", "third group")
  t.eq(ns.METRIC_BY_ID.lootRollGreed.details(nil, KEY)[2].label, "Rolled 11-20", "greed")
end)

t.test("all characters merge; a character with none gives nothing", function()
  CountlessDB.chars["Player-8-0000000E"] = { name = "Other", realm = "Forever", class = "MAGE", since = {},
    sinceTime = {}, stats = { lootRolls = { need = { [87] = { 2, 2 } }, greed = {}, other = {} } } }
  t.eq(stat("lootRollNeed", nil), 8, "need rolls of both")
  t.eq(stat("lootRollNeedWon", nil), 4, "won of both")
  t.eq(stat("lootRollGreed", "Player-8-0000000E"), nil, "nothing counted: no value")
  CountlessDB.chars["Player-8-0000000E"] = nil
end)

-- Lost rolls: who beat you, to which items ----------------------------------

local function link(id, quality, name)
  return "|cnIQ" .. quality .. ":|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
end
local BLADE, CLOAK, RING = link(100, 4, "Blade of Examples"), link(200, 5, "Cloak of Samples"), link(300, 2, "Ring")
local function player(n, state, roll, won, extra)
  local entry = { isSelf = false, playerGUID = "Player-2-" .. n, playerName = n, playerClass = "MAGE",
    state = state, roll = roll, isWinner = won }
  for k, v in pairs(extra or {}) do
    entry[k] = v
  end
  return entry
end
local nextKey = 0
-- A finished drop of an item with these players' entries; `own` is the player's.
local function contest(item, own, others, extra)
  local winner = own.isWinner and own or nil
  for _, entry in ipairs(others) do
    winner = entry.isWinner and entry or winner
  end
  local rollInfos = { own }
  for _, entry in ipairs(others) do
    rollInfos[#rollInfos + 1] = entry
  end
  local info = { startTime = 9000, itemHyperlink = item, winner = winner, rollInfos = rollInfos }
  for k, v in pairs(extra or {}) do
    info[k] = v
  end
  nextKey = nextKey + 1
  drop(100, nextKey, info)
end
local function me(state, roll, won)
  return { isSelf = true, playerGUID = KEY, playerName = "Me", state = state, roll = roll, isWinner = won }
end
local function fresh()
  ns.char.stats.lootContests, ns.char.stats.lootItems, ns.char.stats.lootRivals = nil, nil, nil
  ns.ForgetLootRollCache()
end
local function item(id)
  return ns.char.stats.lootItems and ns.char.stats.lootItems[id]
end
local function rival(n)
  return ns.char.stats.lootRivals["Player-2-" .. n]
end

t.test("lost to someone with the same choice: item, rival and contest are saved", function()
  fresh()
  contest(BLADE, me(0, 40, false), { player("Bob", 0, 87, true), player("Alice", 0, 10) })
  t.eq(item(100).lost, 1, "lost")
  t.eq(item(100).won, nil, "no win yet")
  t.eq(item(100).name, "Blade of Examples", "name from the link")
  t.eq(item(100).quality, 4, "quality from the link's colour")
  t.eq(item(100).recent[1].mine, 40, "my number")
  t.eq(item(100).recent[1].theirs, 87, "the winning number")
  t.eq(item(100).recent[1].guid, "Player-2-Bob", "who won")
  t.eq(ns.char.stats.lootContests.need[3][1], 1, "three rollers, one contest")
  t.eq(ns.char.stats.lootContests.need[3][2], 0, "not won")
  t.eq(ns.char.stats.lootContests.lastWon, false, "latest roll lost")
  t.eq(rival("Bob").lostTo, 1, "Bob beat me")
  t.eq(rival("Bob").met, 1, "met")
  t.eq(rival("Bob").higher, 0, "I wasn't higher than Bob")
  t.eq(rival("Alice").lostTo, 0, "Alice didn't win")
  t.eq(rival("Alice").higher, 1, "but I was higher than her")
end)

t.test("won against others: counted, not a lost roll", function()
  fresh()
  contest(BLADE, me(0, 90, true), { player("Bob", 0, 5) })
  t.eq(item(100).won, 1, "won")
  t.eq(item(100).lost, nil, "not lost")
  t.eq(ns.char.stats.lootContests.need[2][2], 1, "a won contest")
  t.eq(rival("Bob").wonFrom, 1, "won from Bob")
  t.eq(stat("lootRollsLost", KEY), nil, "nothing lost")
  t.eq(stat("lootBeatsMost", KEY), nil, "nobody beats me")
end)

t.test("outranked, alone on a choice, passed and passed over aren't lost rolls", function()
  fresh()
  contest(BLADE, me(3, nil, false), { player("Bob", 0, 50, true) })
  contest(BLADE, me(1, 30, false), { player("Bob", 0, 50, true) }) -- off spec beaten by main spec
  t.eq(item(100).outranked, 2, "outranked twice")
  t.eq(item(100).lost, nil, "not lost")
  contest(CLOAK, me(0, 70, true), { player("Bob", 3, 99) }) -- only me on Need
  contest(CLOAK, me(5, nil, false), { player("Bob", 0, 50, true) }) -- passed
  contest(CLOAK, me(0, 99, false), { player("Bob", 0, 50, true), player("Alice", 0, 10) }) -- passed over
  t.eq(item(200), nil, "nothing for the cloak")
  t.eq(ns.char.stats.lootContests, nil, "no contest")
  t.eq(ns.char.stats.lootRivals, nil, "no rival")
end)

t.test("someone else passed over is left out of the rollers", function()
  fresh()
  contest(BLADE, me(0, 40, false), { player("Bob", 0, 50, true), player("Alice", 0, 99) })
  t.eq(ns.char.stats.lootContests.need[2][1], 1, "two rollers")
  t.eq(rival("Alice"), nil, "not a rival of this roll")
end)

t.test("the same top number, decided: the one without the win lost", function()
  fresh()
  contest(BLADE, me(0, 80, false), { player("Bob", 0, 80, true) })
  t.eq(item(100).lost, 1, "lost")
  t.eq(rival("Bob").higher, 0, "not higher")
  t.eq(rival("Bob").lostTo, 1, "lost to Bob")
end)

t.test("a raid-sized drop", function()
  fresh()
  local others = { player("Winner", 0, 100, true) }
  for i = 1, 38 do
    others[#others + 1] = player("P" .. i, 0, i)
  end
  contest(BLADE, me(0, 20, false), others)
  t.eq(ns.char.stats.lootContests.need[40][1], 1, "forty rollers")
  t.eq(rival("P5").met, 1, "every one is met")
  t.eq(rival("P5").higher, 1, "and I was higher than 5")
end)

t.test("secret or missing names, GUIDs and links skip only that part", function()
  fresh()
  issecretvalue = function(v)
    return v == SECRET
  end
  contest(SECRET, me(0, 40, false), { player("Bob", 0, 87, true, { playerName = SECRET }),
    player("Alice", 0, 10, false, { playerGUID = SECRET }), player("Cara", 0, 20) })
  issecretvalue = nil
  t.eq(ns.char.stats.lootContests.need[4][1], 1, "the contest still counts")
  t.eq(ns.char.stats.lootItems, nil, "no item without a link")
  t.eq(rival("Bob"), nil, "no rival without a name")
  t.eq(ns.char.stats.lootRivals["Player-2-Alice"], nil, "or a GUID")
  t.eq(rival("Cara").met, 1, "the readable one is saved")
  contest(BLADE, me(0, 40, false), { player("Bob", 0, nil, true) })
  t.eq(item(100), nil, "one numbered roller: nobody to compare with")
end)

t.test("quality falls back to the game when the link has no colour name", function()
  fresh()
  C_Item = { GetItemQualityByID = function() return 4 end }
  contest("|Hitem:400|h[Plain]|h", me(0, 40, false), { player("Bob", 0, 87, true) })
  C_Item = nil
  t.eq(item(400).quality, 4, "quality from the game")
end)

t.test("only the last five losses are kept, newest first", function()
  fresh()
  for i = 1, 8 do
    contest(BLADE, me(0, i, false), { player("Bob", 0, 99, true) })
  end
  t.eq(item(100).lost, 8, "all counted")
  t.eq(#item(100).recent, 5, "five kept")
  t.eq(item(100).recent[1].mine, 8, "newest first")
end)

t.test("at most 500 items and rivals: the least useful go first", function()
  fresh()
  ns.char.stats.lootItems = {}
  ns.char.stats.lootRivals = {}
  for i = 1, 500 do
    ns.char.stats.lootItems[1000 + i] = { quality = 4, lost = 1, last = i }
    ns.char.stats.lootRivals["Player-2-" .. i] = { name = "R" .. i, met = 2, higher = 0, lostTo = 1, wonFrom = 0,
      last = i }
  end
  ns.char.stats.lootRivals["Player-2-1"].lostTo = 0
  contest(BLADE, me(0, 40, false), { player("New", 0, 87, true) })
  t.eq(item(1001), nil, "the oldest epic went")
  t.eq(item(100).lost, 1, "the new one stays")
  t.eq(rival("1"), nil, "never lost to goes first")
  t.eq(rival("New").lostTo, 1, "the new rival stays")
  contest(RING, me(0, 40, false), { player("New", 0, 87, true) })
  t.eq(item(300), nil, "a lower quality item goes before the epics")
  t.eq(stat("lootRollsLost", KEY), 2, "both losses still count, the dropped item's too")
end)

t.test("a loss with an unreadable link still counts", function()
  fresh()
  contest(nil, me(0, 40, false), { player("Bob", 0, 87, true) })
  t.eq(stat("lootRollsLost", KEY), 1, "counted")
  t.eq(#ns.METRIC_BY_ID.lootRollsLost.details(nil, KEY), 0, "without a row")
end)

t.test("a tie for who beats you most: the stat and the first row name the same player", function()
  fresh()
  contest(BLADE, me(0, 40, false), { player("1", 0, 87, true, { playerName = "Zed", playerClass = "NONE" }) })
  contest(BLADE, me(0, 40, false), { player("2", 0, 87, true, { playerName = "Abe", playerClass = "NONE" }) })
  local metric = ns.METRIC_BY_ID.lootBeatsMost
  local first = metric.details(nil, KEY)[1].label
  t.eq(ns.FormatStat(metric, stat("lootBeatsMost", KEY)), first .. " (1)", "the same one")
end)

t.test("the stats: epics, all items, who beats you most, and their rows", function()
  fresh()
  contest(BLADE, me(0, 40, false), { player("Bob", 0, 87, true) })
  contest(BLADE, me(0, 41, false), { player("Bob", 0, 88, true) })
  contest(CLOAK, me(0, 42, false), { player("Alice", 0, 89, true), player("Bob", 0, 1) })
  contest(RING, me(3, 5, false), { player("Cara", 3, 90, true) })
  contest(RING, me(3, 99, true), { player("Cara", 3, 90) })
  t.eq(stat("lootEpicsLost", KEY), 3, "epic and legendary")
  t.eq(stat("lootRollsLost", KEY), 4, "all items")
  t.eq(stat("lootBeatsMost", KEY)["Player-2-Bob"], 2, "Bob twice")
  local shown = ns.FormatStat(ns.METRIC_BY_ID.lootBeatsMost, stat("lootBeatsMost", KEY))
  t.eq(shown, "|cff3fc6eaBob|r (2)", "the most, in class colour")
  local epics = ns.METRIC_BY_ID.lootEpicsLost.details(nil, KEY)
  t.eq(#epics, 2, "two epic items")
  t.eq(epics[1].label, "Blade of Examples", "most lost first")
  t.eq(epics[1].value, "lost 2 of 2", "of the contests")
  t.eq(epics[1].tooltip[1][2]:match("^you 41, ") ~= nil, true, "newest loss first")
  local all = ns.METRIC_BY_ID.lootRollsLost.details(nil, KEY)
  t.eq(#all, 3, "three items")
  t.eq(all[3].label, "Ring", "epics first")
  t.eq(all[3].value, "lost 1 of 2", "one of two")
  local rivals = ns.METRIC_BY_ID.lootBeatsMost.details(nil, KEY)
  t.eq(#rivals, 3, "three players")
  t.eq(rivals[1].value, "lost to 2 times", "Bob first")
  t.eq(rivals[1].tooltip[1][2], "3", "rolled for three items together")
end)

t.test("all characters are added up, and a removed one is gone", function()
  fresh()
  contest(BLADE, me(0, 40, false), { player("Bob", 0, 87, true) })
  CountlessDB.chars["Player-8-0000000E"] = { name = "Other", realm = "Forever", class = "MAGE", since = {},
    sinceTime = {}, stats = { lootContests = { need = { [2] = { 2, 0 } } },
      lootItems = { [100] = { name = "Blade of Examples", quality = 4, lost = 2, last = 1 } },
      lootRivals = { ["Player-2-Bob"] = { name = "Bob", met = 2, higher = 0, lostTo = 2, wonFrom = 0, last = 1 } } } }
  ns.ForgetLostRolls()
  t.eq(stat("lootRollsLost", nil), 3, "added up")
  t.eq(stat("lootBeatsMost", nil)["Player-2-Bob"], 3, "rivals too")
  ns.RemoveCharacter("Player-8-0000000E")
  t.eq(stat("lootRollsLost", nil), 1, "without the removed character")
end)

t.test("nothing on an inspected player", function()
  ns.compared = { char = { stats = {} } }
  for _, id in ipairs({ "lootEpicsLost", "lootRollsLost", "lootBeatsMost" }) do
    t.eq(ns.IsInspectable(ns.METRIC_BY_ID[id]), false, id)
  end
  ns.compared = nil
end)

-- Luck ---------------------------------------------------------------------------

local function luckWith(contests, lastWon, key)
  ns.char.stats.lootContests = { need = contests, greed = {}, other = {}, lastWon = lastWon, lastTime = 5 }
  ns.ForgetLostRolls()
  return ns.Luck(key or KEY)
end

t.test("the number: the five examples from the plan", function()
  fresh()
  local examples = {
    { 1, 0, 40, "Cursed (40)" }, { 1, 1, 90, "Blessed (90)" }, { 20, 2, 14, "Cursed (14)" },
    { 20, 4, 52, "Blessed (52)" }, { 20, 7, 94, "Blessed (94)" },
  }
  for _, e in ipairs(examples) do
    local luck = luckWith({ [5] = { e[1], e[2] } }, false)
    t.eq(luck.number, e[3], e[4])
    t.eq(ns.FormatStat(ns.METRIC_BY_ID.luck, stat("luck", KEY)), e[4], "shown")
  end
end)

t.test("an even 50 goes to whoever won the latest roll", function()
  fresh()
  luckWith({ [2] = { 2, 1 } }, true)
  t.eq(ns.FormatStat(ns.METRIC_BY_ID.luck, stat("luck", KEY)), "Blessed (50)", "won the latest")
  luckWith({ [2] = { 2, 1 } }, false)
  t.eq(ns.FormatStat(ns.METRIC_BY_ID.luck, stat("luck", KEY)), "Cursed (50)", "lost the latest")
end)

t.test("above 300 contests the normal curve agrees with the exact odds", function()
  fresh()
  local exact = luckWith({ [5] = { 300, 70 } }, false).number
  local keep = ns.LOOT_ROLLS.EXACT
  ns.LOOT_ROLLS.EXACT = 299
  local curve = luckWith({ [5] = { 300, 70 } }, false).number
  ns.LOOT_ROLLS.EXACT = keep
  t.eq(math.abs(exact - curve) <= 1, true, exact .. " vs " .. curve)
  t.eq(luckWith({ [5] = { 5000, 2000 } }, false).number, 100, "very lucky, many rolls")
  t.eq(luckWith({ [5] = { 5000, 0 } }, false).number, 0, "never won")
end)

t.test("mixed sizes add up; Need, Greed and Transmog together; the rows and tooltip", function()
  fresh()
  ns.char.stats.lootContests = { need = { [5] = { 20, 2 } }, greed = { [2] = { 2, 1 } }, other = { [5] = { 1, 0 } },
    lastWon = true, lastTime = 5 }
  ns.ForgetLostRolls()
  t.eq(stat("lootContestsWon", KEY), 3, "wins")
  t.eq(math.abs(stat("lootFairShare", KEY) - 5.2) < 1e-9, true, "fair share")
  local rows = ns.METRIC_BY_ID.luck.details(nil, KEY)
  t.eq(rows[1].label, "2 rolling", "smallest first")
  t.eq(rows[2].value, "won 2 of 21, fair share 4.2", "row")
  t.eq(ns.METRIC_BY_ID.luck.basis(KEY), "Based on 23 rolls.", "basis")
  luckWith({ [2] = { 1, 1 } }, true)
  t.eq(ns.METRIC_BY_ID.luck.basis(KEY), "Based on 1 roll. Under 10 it means little.", "few")
end)

t.test("no contest: no luck; a contest from a drop gives one, also for all characters", function()
  fresh()
  t.eq(ns.Luck(KEY), nil, "none")
  t.eq(stat("luck", KEY), nil, "no value")
  contest(BLADE, me(0, 40, false), { player("Bob", 0, 87, true) })
  t.eq(ns.Luck(KEY).number, 25, "one of two, lost")
  t.eq(ns.Luck(nil).rolls, 1, "all characters")
  ns.ForgetLootRollCache()
  t.eq(ns.Luck(KEY).number, 25, "the same after a /reload")
end)

t.done()
