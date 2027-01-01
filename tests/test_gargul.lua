-- /roll for a loot master with Gargul (GargulRolls.lua). Run from the repo root:
--   lua5.1 tests/test_gargul.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

-- The group: member 1 is the player. Each is { first, surname, guid }.
local group = { { "Prixzy", "Ashveil", game.guid } }
local raid, locked, leader, assistant, masterLooter = false, false, 1, nil, nil
local SECRET = {}
function issecretvalue(v)
  return v == SECRET
end
local function member(unit)
  if unit == "player" then
    return group[1]
  end
  local i = tonumber(unit:match("%d+$"))
  return group[raid and i or i + 1]
end
function UnitName(unit)
  local m = member(unit)
  if m then
    return m[1], m[2]
  end
end
function UnitGUID(unit)
  local m = member(unit)
  return m and m[3]
end
function UnitClass()
  return "Mage", "MAGE"
end
function IsInRaid()
  return raid
end
function IsInGroup()
  return true
end
function GetNumGroupMembers()
  return #group
end
function UnitIsGroupLeader(unit)
  return member(unit) == group[leader]
end
function UnitIsGroupAssistant(unit)
  return member(unit) == group[assistant]
end
function GetRaidRosterInfo(i)
  return group[i][1], 0, 1, 60, "Mage", "MAGE", "Zone", true, false, nil, i == masterLooter
end
C_ChatInfo = {
  InChatMessagingLockdown = function()
    return locked
  end,
}
C_Item = {
  GetItemQualityByID = function()
    return 4
  end,
}
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
local KEY = game.guid

local ME = "Prixzy Ashveil"
local function reset()
  group = { { "Prixzy", "Ashveil", game.guid }, { "Alice", "Oak", "Player-2-Alice" },
    { "Bob", "Stone", "Player-2-Bob" }, { "Cara", "Vale", "Player-2-Cara" } }
  raid, locked, leader, assistant, masterLooter = false, false, 2, nil, nil
  ns.ForgetGargulRolls()
  ns.ForgetLostRolls()
  for _, key in ipairs({ "chatContests", "chatItems", "chatRivals", "chatRollLog", "lootContests", "lootItems",
    "lootRivals" }) do
    ns.char.stats[key] = nil
  end
  C_Timer.pending = {}
end

local function link(id, name)
  return "|cnIQ4:|Hitem:" .. id .. "::::|h[" .. (name or "Helm") .. "]|h|r"
end
local function say(text, event, guid)
  wow.fire(event or "CHAT_MSG_RAID_WARNING", "{rt3} Gargul : " .. text, "Alice", "", "", "", "", 0, 0, "", 0, 1,
    guid or group[leader][3])
end
local function start(id, seconds)
  say("You have " .. (seconds or 30) .. " seconds to roll on " .. link(id or 100)
    .. " - /roll for MS or /roll 99 for OS")
end
local function roll(name, n, high)
  wow.fire("CHAT_MSG_SYSTEM", name .. " rolls " .. n .. " (1-" .. (high or 100) .. ")")
end
local function stop()
  say("Stop your rolls!")
  C_Timer.RunPending()
end
local function award(id, name)
  say(link(id or 100) .. " was awarded to " .. name .. ". Congrats!", "CHAT_MSG_RAID")
end
local function stat(id)
  return (ns.GetStat(KEY, id))
end
-- One round, ended and awarded. rolls = { { name, roll, high } }
local function round(rolls, winner, id)
  start(id)
  for _, r in ipairs(rolls) do
    roll(r[1], r[2], r[3])
  end
  stop()
  if winner then
    award(id, winner)
  end
end
local function contest(size)
  local c = ns.char.stats.chatContests
  local kind = c and c.need
  return kind and kind[size]
end

t.test("a lost roll: the item, who got it, and the stats", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 90 } }, "Alice Oak")
  t.eq(stat("chatEpicsLost"), 1, "epic lost")
  t.eq(stat("chatRollsLost"), 1, "roll lost")
  t.eq(stat("chatBeatsMost")["Player-2-Alice"], 1, "Alice")
  t.eq(stat("lootRollsLost"), nil, "not in the Need and Greed list")
  local row = ns.METRIC_BY_ID.chatEpicsLost.details(nil, KEY)[1]
  t.eq(row.label, "Helm", "the item")
  t.eq(row.value, "lost 1 of 1", "of the contests")
  t.eq(row.tooltip[1][2]:match("^you 40, ") ~= nil, true, "both rolls")
  t.eq(ns.Luck(KEY).number, 25, "luck counts it")
  t.eq(#ns.char.stats.chatRollLog, 1, "logged")
end)

t.test("rolled highest and got it", function()
  reset()
  round({ { "Alice Oak", 10 }, { ME, 90 } }, ME)
  t.eq(contest(2)[2], 1, "won")
  t.eq(stat("chatRollsLost"), nil, "nothing lost")
  t.eq(stat("lootContestsWon"), 1, "a roll won against others")
end)

t.test("rolled highest, someone else got it: not lost", function()
  reset()
  round({ { ME, 90 }, { "Alice Oak", 10 } }, "Alice Oak")
  t.eq(contest(2)[2], 1, "rolled highest")
  t.eq(stat("chatRollsLost"), nil, "not lost")
end)

t.test("someone rolled higher but you got the item: not lost, not a win", function()
  reset()
  round({ { ME, 10 }, { "Alice Oak", 90 } }, ME)
  t.eq(contest(2)[1], 1, "a contest")
  t.eq(contest(2)[2], 0, "not highest")
  t.eq(stat("chatRollsLost"), nil, "not lost")
end)

t.test("off spec beaten by main spec isn't lost; ranges stay apart", function()
  reset()
  round({ { ME, 90, 99 }, { "Alice Oak", 5 } }, "Alice Oak")
  t.eq(stat("chatRollsLost"), nil, "outranked")
  t.eq(ns.char.stats.chatItems[100].outranked, 1, "noted")
  t.eq(ns.Luck(KEY), nil, "no contest")
  reset()
  round({ { ME, 50 }, { "Alice Oak", 98, 99 } }, "Alice Oak")
  t.eq(ns.Luck(KEY), nil, "an off spec roll isn't a rival of main spec")
end)

t.test("only the first roll counts, and late rolls don't", function()
  reset()
  start()
  roll(ME, 40)
  roll(ME, 100)
  roll("Alice Oak", 50)
  stop()
  roll("Bob Stone", 99)
  award(100, "Alice Oak")
  t.eq(contest(2)[1], 1, "two rollers")
  t.eq(ns.char.stats.chatItems[100].recent[1].mine, 40, "first roll")
end)

t.test("no stop message: closes after the announced time", function()
  reset()
  start(100, 20)
  roll(ME, 40)
  roll("Alice Oak", 50)
  C_Timer.RunPending()
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "counted")
end)

t.test("no award message: saved by the rolls after a while, or at logout", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 50 } })
  t.eq(stat("chatRollsLost"), nil, "waiting")
  C_Timer.RunPending()
  t.eq(stat("chatRollsLost"), 1, "after the wait")
  reset()
  round({ { ME, 40 }, { "Alice Oak", 50 } })
  wow.fire("PLAYER_LOGOUT")
  t.eq(stat("chatRollsLost"), 1, "at logout")
end)

t.test("no start message: nothing counted", function()
  reset()
  roll(ME, 40)
  roll("Alice Oak", 50)
  stop()
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "nothing")
end)

t.test("a new round before the award replaces the old one", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 50 } })
  round({ { ME, 60 }, { "Alice Oak", 50 } }, ME)
  t.eq(contest(2)[1], 1, "one contest")
  t.eq(contest(2)[2], 1, "the new one")
end)

t.test("a tie: the reroll decides, by a new round or by plain rolls", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 }, { "Bob Stone", 5 } })
  round({ { ME, 10 }, { "Alice Oak", 20 } }, "Alice Oak")
  t.eq(contest(3)[1], 1, "the first round's size")
  t.eq(stat("chatRollsLost"), 1, "lost the reroll")
  t.eq(stat("chatBeatsMost")["Player-2-Alice"], 1, "to Alice")
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  roll("Bob Stone", 100)
  roll(ME, 70)
  roll("Alice Oak", 20)
  award(100, ME)
  t.eq(contest(2)[2], 1, "won the reroll")
end)

t.test("a slow reroll counts until the award, another item or ten minutes", function()
  local function tied()
    reset()
    round({ { ME, 80 }, { "Alice Oak", 80 } })
    C_Timer.pending = {}
  end
  tied()
  wow.clock = wow.clock + 500
  roll(ME, 5, 99)
  roll(ME, 70)
  roll("Alice Oak", 20)
  award(100, ME)
  t.eq(contest(2)[2], 1, "minutes later, another range ignored")
  tied()
  start(200)
  stop()
  roll(ME, 70)
  roll("Alice Oak", 20)
  award(100, ME)
  t.eq(ns.char.stats.chatContests, nil, "after another item it's no reroll")
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 }, { "Bob Stone", 80 } })
  roll("Alice Oak", 90)
  roll("Bob Stone", 20)
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "one passed: the award names the highest reroll")
end)

t.test("a tie with no reroll isn't counted", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } }, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "not counted")
end)

t.test("the item goes to someone below you: not lost, whoever rolled highest", function()
  reset()
  round({ { ME, 50 }, { "Alice Oak", 100 }, { "Bob Stone", 30 } }, "Bob Stone")
  t.eq(stat("chatRollsLost"), nil, "not lost")
  t.eq(stat("chatBeatsMost"), nil, "nobody beat you")
  t.eq(contest(3)[3], 1, "neither won nor lost")
  t.eq(ns.Luck(KEY).wins, 0, "not highest")
  reset()
  round({ { ME, 50 }, { "Alice Oak", 100 }, { "Bob Stone", 90 } }, "Bob Stone")
  t.eq(stat("chatBeatsMost")["Player-2-Bob"], 1, "lost to who got it")
  t.eq(stat("chatBeatsMost")["Player-2-Alice"], nil, "not to the higher roll")
end)

t.test("two copies from one roll: your own award turns the loss into a got", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 95 } }, "Alice Oak")
  award(100, ME)
  t.eq(stat("chatRollsLost"), nil, "not lost")
  t.eq(contest(2)[1], 1, "still one contest")
  t.eq(contest(2)[3], 1, "got anyway")
  t.eq(ns.char.stats.chatItems[100].won, 1, "item got")
  t.eq(#ns.char.stats.chatItems[100].recent, 0, "no loss row")
  t.eq(ns.char.stats.chatRivals["Player-2-Alice"].lostTo, 0, "not lost to her")
  award(100, ME)
  t.eq(contest(2)[3], 1, "only once")
end)

t.test("a member whose name isn't fully known isn't a stranger", function()
  for _, name in ipairs({ { "Alice" }, { "Alice", "" }, { "Unknown" } }) do
    reset()
    group[2][1], group[2][2] = name[1], name[2]
    round({ { ME, 40 }, { "Alice Oak", 90 } }, "Alice Oak")
    t.eq(stat("chatRollsLost"), 1, name[1] .. " " .. tostring(name[2]))
  end
end)

t.test("a reroll as a new round waits for every tied player", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  round({ { ME, 50 } })
  roll("Alice Oak", 70)
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "Alice's later roll counts")
end)

t.test("quick rerolls, before or just after the stop message, count", function()
  reset()
  start()
  roll(ME, 80)
  roll("Alice Oak", 80)
  roll(ME, 10)
  roll("Alice Oak", 60)
  stop()
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "both before the stop")
  reset()
  start()
  roll(ME, 80)
  roll("Alice Oak", 80)
  say("Stop your rolls!")
  roll(ME, 10)
  C_Timer.RunPending()
  roll("Alice Oak", 60)
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "one inside the two seconds")
  reset()
  start()
  roll("Alice Oak", 80)
  roll("Alice Oak", 1)
  roll(ME, 80)
  stop()
  roll(ME, 10)
  award(100, ME)
  t.eq(ns.char.stats.chatContests, nil, "a roll from before the tie isn't a reroll")
end)

t.test("an empty second round doesn't wipe the first", function()
  for _, mine in ipairs({ 40, 90 }) do
    reset()
    round({ { ME, mine }, { "Alice Oak", 90 } })
    round({})
    if mine == 90 then
      roll(ME, 10)
      roll("Alice Oak", 60)
    end
    award(100, "Alice Oak")
    t.eq(stat("chatRollsLost"), 1, "the first round, " .. mine)
  end
end)

t.test("the next item in lockdown still ends the wait for a reroll", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  locked = true
  start(200)
  locked = false
  roll(ME, 10)
  roll("Alice Oak", 60)
  award(100, ME)
  t.eq(ns.char.stats.chatContests, nil, "not a reroll")
end)

t.test("a lost reroll shows the rerolls", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  roll(ME, 10)
  roll("Alice Oak", 60)
  award(100, "Alice Oak")
  local recent = ns.char.stats.chatItems[100].recent[1]
  t.eq(recent.mine, 10, "mine")
  t.eq(recent.theirs, 60, "theirs")
end)

t.test("an item saved late doesn't overwrite a newer latest roll", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 90 } })
  C_Timer.pending = {}
  wow.clock = wow.clock + 10
  round({ { ME, 90 }, { "Alice Oak", 5 } }, ME, 200)
  wow.fire("PLAYER_LOGOUT")
  t.eq(ns.char.stats.chatContests.lastWon, true, "the newer roll")
end)

t.test("a single reroll and an award don't settle a tie", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  roll("Alice Oak", 60)
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "not counted")
end)

t.test("an official reroll round replaces earlier rerolls", function()
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  roll(ME, 70)
  round({ { ME, 20 }, { "Alice Oak", 50 } }, "Alice Oak")
  t.eq(contest(2)[2], 0, "not a win")
  t.eq(stat("chatRollsLost"), 1, "lost the round")
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 }, { "Bob Stone", 80 } })
  roll(ME, 70)
  round({ { "Alice Oak", 50 }, { "Bob Stone", 40 } })
  roll(ME, 10)
  award(100, "Alice Oak")
  t.eq(contest(3)[2], 0, "the late reroll counts, not the early 70")
  t.eq(stat("chatRollsLost"), 1, "lost")
end)

t.test("who the item goes to decides whether it's lost", function()
  local three = { { ME, 50 }, { "Alice Oak", 90 }, { "Bob Stone", 70 }, { "Cara Vale", 10 } }
  local function check(rolls, winner, lost, to, what)
    reset()
    round(rolls, winner)
    if not winner then
      wow.fire("PLAYER_LOGOUT")
    end
    t.eq(stat("chatRollsLost"), lost, what .. ": lost")
    t.eq((ns.char.stats.chatItems[100] or {}).lost, lost, what .. ": item")
    local by = stat("chatBeatsMost")
    t.eq(by and next(by), to, what .. ": beats you")
  end
  check(three, "Cara Vale", nil, nil, "rolled lower")
  check(three, "Dora Nobody", nil, nil, "didn't roll")
  check({ { ME, 50 }, { "Alice Oak", 90 }, { "Bob Stone", 99, 99 } }, "Bob Stone", nil, nil, "another range")
  check(three, "Bob Stone", 1, "Player-2-Bob", "the lower of two above you")
  check(three, "Alice Oak", 1, "Player-2-Alice", "the higher of two above you")
  check(three, nil, 1, "Player-2-Alice", "no award message")
  reset()
  round({ { ME, 80 }, { "Alice Oak", 80 } })
  roll(ME, 10)
  roll("Alice Oak", 60)
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "the reroll's winner")
  t.eq(ns.char.stats.chatItems[100].lost, 1, "item")
  t.eq(stat("chatBeatsMost")["Player-2-Alice"], 1, "beats you")
end)

t.test("soft reserve: only the named players are compared", function()
  reset()
  start()
  say("This item was reserved by: Prixzy Ashveil (2x), Bob Stone", "CHAT_MSG_RAID")
  roll(ME, 40)
  roll("Alice Oak", 99)
  roll("Bob Stone", 30)
  stop()
  award(100, ME)
  t.eq(contest(2)[2], 1, "highest of the reservers")
end)

t.test("hidden chat or lockdown while people roll throws the item away", function()
  reset()
  start()
  roll(ME, 40)
  wow.fire("CHAT_MSG_SYSTEM", SECRET)
  roll("Alice Oak", 50)
  stop()
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "hidden system message")
  reset()
  start()
  roll(ME, 40)
  wow.fire("CHAT_MSG_RAID", SECRET)
  stop()
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "hidden group message")
  reset()
  start()
  locked = true
  roll(ME, 40)
  locked = false
  roll("Alice Oak", 50)
  stop()
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "lockdown")
end)

t.test("in a raid only the leader, assistants and the loot master are believed", function()
  reset()
  raid = true
  say("You have 30 seconds to roll on " .. link(100), "CHAT_MSG_RAID", "Player-2-Bob")
  roll(ME, 40)
  roll("Alice Oak", 50)
  stop()
  award(100, "Alice Oak")
  t.eq(ns.char.stats.chatContests, nil, "a normal raider's fake message")
  for _, who in ipairs({ "assistant", "master" }) do
    reset()
    raid = true
    assistant = who == "assistant" and 3 or nil
    masterLooter = who == "master" and 3 or nil
    say("You have 30 seconds to roll on " .. link(100), "CHAT_MSG_RAID", "Player-2-Bob")
    roll(ME, 40)
    roll("Alice Oak", 50)
    stop()
    award(100, "Alice Oak")
    t.eq(stat("chatRollsLost"), 1, who)
  end
end)

t.test("a roll from outside the group is ignored; first names only when unique", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 10 }, { "Zed Gone", 90 } }, ME)
  t.eq(contest(2)[2], 1, "the stranger isn't compared")
  reset()
  group[5] = { nil, nil, "Player-2-New" }
  round({ { ME, 40 }, { "Zed Gone", 90 } }, "Zed Gone")
  t.eq(stat("chatRollsLost"), 1, "a name that can't be read yet: counted")
  t.eq(ns.char.stats.chatRivals, nil, "no GUID, no rival")
  reset()
  group[4] = { "Alice", "Vale", "Player-2-Alice2" }
  round({ { ME, 40 }, { "Alice Oak", 90 }, { "Alice Vale", 1 } }, "Alice Oak")
  t.eq(stat("chatBeatsMost")["Player-2-Alice"], 1, "the full name tells them apart")
end)

t.test("40 rollers", function()
  reset()
  local rolls = { { ME, 2 } }
  for i = 1, 39 do
    group[i + 1] = { "R" .. i, "", "Player-3-" .. i }
    rolls[#rolls + 1] = { "R" .. i, 3 }
  end
  round(rolls, "R1")
  t.eq(contest(40)[1], 1, "forty")
end)

t.test("both kinds of rolls: one verdict, two lists, a total in the tooltip", function()
  reset()
  round({ { ME, 40 }, { "Alice Oak", 90 } }, "Alice Oak")
  ns.char.stats.lootContests = { need = { [2] = { 1, 1 } }, lastWon = true, lastTime = time() + 5 }
  ns.char.stats.lootRivals = { ["Player-2-Alice"] = { name = "Alice Oak", met = 2, higher = 0, lostTo = 2,
    wonFrom = 0, last = 1 } }
  ns.ForgetLostRolls()
  local luck = ns.Luck(KEY)
  t.eq(luck.rolls, 2, "both")
  t.eq(luck.wins, 1, "one won")
  t.eq(luck.blessed, true, "an even 50 follows the latest roll")
  local tooltip = ns.METRIC_BY_ID.chatBeatsMost.details(nil, KEY)[1].tooltip
  t.eq(tooltip[#tooltip][2], "3", "total")
end)

t.test("a client in another language still reads Gargul's English", function()
  reset()
  RANDOM_ROLL_RESULT = "%s würfelt. Ergebnis: %d (%d-%d)"
  ns.ResetRollPattern()
  start()
  wow.fire("CHAT_MSG_SYSTEM", ME .. " würfelt. Ergebnis: 40 (1-100)")
  wow.fire("CHAT_MSG_SYSTEM", "Alice Oak würfelt. Ergebnis: 90 (1-100)")
  stop()
  award(100, "Alice Oak")
  t.eq(stat("chatRollsLost"), 1, "counted")
  RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
  ns.ResetRollPattern()
end)

t.done()
