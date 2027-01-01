-- The six miscounts found in the stats review of 2026-12-30: declined invites, hidden skill-ups,
-- releases after a /reload, jumps while dead or stunned, big XP gains and namesakes' rolls.
-- Run from the repo root:
--   lua5.1 tests/test_miscounts.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
_G.SKILL_RANK_UP = "Your skill in %s has increased to %d."

local groupSize, inGroup, corpse, control = 0, false, false, true
function GetNumGroupMembers() return groupSize end
function IsInGroup() return inGroup end
function UnitIsDead() return corpse end
function HasFullControl() return control end

local ns
-- A login (isInitialLogin) or a /reload: the addon's Lua starts again, the saved data is kept.
local function start(isInitialLogin)
  if ns then
    wow.fire("PLAYER_LOGOUT")
    wow.frames, wow.hooks = {}, {}
    C_Timer.pending = {}
  end
  ns = wow.loadAddon("Countless")
  wow.fire("ADDON_LOADED", "Countless")
  wow.fire("PLAYER_LOGIN")
  wow.fire("PLAYER_ENTERING_WORLD", isInitialLogin, not isInitialLogin)
end
start(true)
local function stat(id) return ns.char.stats[id] or 0 end

local function group(size)
  groupSize, inGroup = size, size > 0
end
local function invite() -- the events the recording shows for the inviter, before any answer
  group(1)
  wow.fire("GROUP_JOINED", 1, "Party-1")
  wow.fire("GROUP_ROSTER_UPDATE")
end
local function leave()
  group(0)
  wow.fire("GROUP_LEFT", 1, "Party-1")
  wow.fire("GROUP_ROSTER_UPDATE")
end

t.test("a declined invite isn't a group joined", function()
  local before = stat("groupsJoined")
  invite()
  leave()
  group(2) -- a later roster change mustn't revive the declined invite
  wow.fire("GROUP_ROSTER_UPDATE")
  group(0)
  t.eq(stat("groupsJoined"), before, "not counted")
end)

t.test("an accepted invite counts once", function()
  local before = stat("groupsJoined")
  invite()
  group(2)
  wow.fire("GROUP_ROSTER_UPDATE")
  group(3)
  wow.fire("GROUP_ROSTER_UPDATE")
  t.eq(stat("groupsJoined"), before + 1, "once")
  leave()
end)

t.test("joining someone's group counts at once", function()
  local before = stat("groupsJoined")
  group(2)
  wow.fire("GROUP_JOINED", 1, "Party-2")
  wow.fire("GROUP_ROSTER_UPDATE")
  t.eq(stat("groupsJoined"), before + 1, "joined")
  leave()
end)

t.test("an unanswered invite survives a /reload", function()
  local before = stat("groupsJoined")
  invite()
  start(false)
  group(2)
  wow.fire("GROUP_ROSTER_UPDATE")
  t.eq(stat("groupsJoined"), before + 1, "accepted after the reload")
  leave()
end)

t.test("an invite left behind by a logout is forgotten", function()
  local before = stat("groupsJoined")
  invite()
  group(0)
  start(true)
  group(2)
  wow.fire("GROUP_ROSTER_UPDATE")
  group(0)
  t.eq(stat("groupsJoined"), before, "not counted")
end)

local function skill(name, rank)
  wow.fire("CHAT_MSG_SKILL", "Your skill in " .. name .. " has increased to " .. rank .. ".")
end
local function ups(name) return (ns.char.stats.skillNames or {})[name] or 0 end

t.test("skill points hidden in a boss fight are caught up at the next message", function()
  local before = stat("skillUps")
  skill("Two-Handed Maces", 157)
  t.eq(stat("skillUps"), before + 1, "no saved rank: one")
  local HIDDEN = "hidden"
  issecretvalue = function(v) return v == HIDDEN end
  wow.fire("CHAT_MSG_SKILL", HIDDEN)
  issecretvalue = nil
  skill("Two-Handed Maces", 159)
  t.eq(stat("skillUps"), before + 3, "three points")
  t.eq(ups("Two-Handed Maces"), 3, "by skill")
  skill("Two-Handed Maces", 159)
  t.eq(stat("skillUps"), before + 4, "no difference: one")
end)

t.test("an unlearned skill starts over", function()
  local before = stat("skillUps")
  skill("Mining", 150)
  skill("Mining", 2)
  skill("Mining", 3)
  t.eq(stat("skillUps"), before + 3, "one each")
end)

t.test("the saved ranks last over a /reload, not over a login", function()
  skill("Cooking", 10)
  local before = stat("skillUps")
  start(false)
  skill("Cooking", 12)
  t.eq(stat("skillUps"), before + 2, "caught up after the reload")
  start(true)
  skill("Cooking", 20)
  t.eq(stat("skillUps"), before + 3, "gained while Countless may have been off: one")
end)

local function revive()
  game.dead, game.ghost, corpse = false, false, false
  wow.fire("PLAYER_UNGHOST")
  C_Timer.RunPending()
end
local function release()
  game.ghost, corpse = true, false
  wow.fire("PLAYER_ALIVE")
  C_Timer.RunPending()
end

t.test("a release after a /reload as a corpse counts", function()
  local before = stat("spiritReleases")
  game.dead, corpse = true, true
  wow.fire("PLAYER_DEAD")
  start(false)
  release()
  t.eq(stat("spiritReleases"), before + 1, "released")
  revive()
end)

t.test("a /reload as a ghost counts no second release", function()
  local before = stat("spiritReleases")
  game.dead, corpse = true, true
  wow.fire("PLAYER_DEAD")
  release()
  start(false)
  wow.fire("PLAYER_ALIVE")
  C_Timer.RunPending()
  t.eq(stat("spiritReleases"), before + 1, "once")
  revive()
end)

t.test("a login as a corpse counts no release", function()
  local before = stat("spiritReleases")
  game.dead, corpse = true, true
  wow.fire("PLAYER_DEAD")
  start(true)
  release()
  t.eq(stat("spiritReleases"), before, "the game releases by itself")
  revive()
end)

t.test("jump presses while lying dead or without control don't count; a ghost's do", function()
  local before = stat("jumps")
  game.dead, corpse = true, true
  wow.callHooks("JumpOrAscendStart")
  game.dead, corpse = false, false
  control = false
  wow.callHooks("JumpOrAscendStart")
  control = true
  t.eq(stat("jumps"), before, "neither")
  game.dead, game.ghost = true, true
  wow.callHooks("JumpOrAscendStart")
  t.eq(stat("jumps"), before + 1, "a ghost jumps")
  game.dead, game.ghost = false, false
end)

-- A stun on Forever (check 157): the game still says you have full control. Only the count of active
-- effects says something is going on, and a silenced player can still jump.
local effects = 0
C_LossOfControl = {
  GetActiveLossOfControlDataCountByUnit = function()
    return effects
  end,
}
-- A press under `count` effects. `leaves`: the character is in the air when the addon looks.
local function press(count, leaves)
  effects = count
  wow.callHooks("JumpOrAscendStart")
  game.falling = leaves
  C_Timer.RunPending()
  game.falling, effects = false, 0
end

t.test("a press with no effect counts at once", function()
  local before = stat("jumps")
  wow.callHooks("JumpOrAscendStart")
  t.eq(stat("jumps"), before + 1, "no wait")
  C_Timer.RunPending()
  t.eq(stat("jumps"), before + 1, "and only once")
end)

t.test("a press while stunned doesn't count", function()
  local before = stat("jumps")
  press(1, false)
  t.eq(stat("jumps"), before, "the character didn't leave the ground")
end)

t.test("a jump while silenced counts, once it has left the ground", function()
  local before = stat("jumps")
  press(1, true)
  t.eq(stat("jumps"), before + 1, "counted")
end)

t.test("a stunned press and a real jump right after count once", function()
  local before = stat("jumps")
  effects = 1
  wow.callHooks("JumpOrAscendStart")
  effects = 0
  wow.clock = wow.clock + 0.1
  wow.callHooks("JumpOrAscendStart")
  game.falling = true
  C_Timer.RunPending()
  game.falling = false
  t.eq(stat("jumps"), before + 1, "only the real one")
end)

t.test("an effect count the addon may not read is like an active effect", function()
  local secret = {}
  issecretvalue = function(v)
    return v == secret
  end
  local before = stat("jumps")
  press(secret, false)
  t.eq(stat("jumps"), before, "on the ground")
  press(secret, true)
  issecretvalue = nil
  t.eq(stat("jumps"), before + 1, "in the air")
end)

local function xp(level, value, max)
  game.level, game.xp, game.xpMax = level, value, max
  wow.fire("PLAYER_XP_UPDATE", "player")
end

t.test("a gain bigger than a full level bar counts in full", function()
  xp(1, 101, 400) -- not the XP at login, or the event is skipped
  local before = stat("xp")
  xp(2, 201, 900)
  t.eq(stat("xp"), before + 500, "299 left of level 1, 201 into level 2")
end)

t.test("a new XP maximum with the old XP isn't a gain", function()
  xp(2, 800, 900)
  local before = stat("xp")
  xp(3, 800, 1400)
  t.eq(stat("xp"), before, "nothing yet")
end)

t.test("an old XP maximum at a level-up doesn't count the old level again", function()
  xp(3, 390, 400)
  local before = stat("xp")
  xp(4, 20, 400) -- 10 left of the old level, 20 into the new
  xp(4, 70, 900)
  t.eq(stat("xp"), before + 80, "30, then 50")
end)

t.test("a new XP maximum ahead of the XP doesn't count twice", function()
  xp(4, 800, 900)
  local before = stat("xp")
  xp(5, 800, 1400)
  xp(5, 50, 1400)
  t.eq(stat("xp"), before + 150, "100 left of the old level, 50 into the new")
end)

t.test("an XP maximum of 0 at login counts nothing extra", function()
  game.xp, game.xpMax = 50, 0
  start(true)
  local before = stat("xp")
  xp(2, 60, 900)
  t.eq(stat("xp"), before + 10, "only the difference")
end)

local function rolled(name)
  wow.fire("CHAT_MSG_SYSTEM", name .. " rolls 5 (1-100)")
end
local function rolls()
  local r = ns.char.stats.rolls and ns.char.stats.rolls["1-100"]
  return r and r.n or 0
end

t.test("with a surname, a roll by the bare first name is someone else's", function()
  local before = rolls()
  rolled("Prixzy")
  t.eq(rolls(), before, "not mine")
  rolled("Prixzy Ashveil")
  t.eq(rolls(), before + 1, "mine")
end)

t.test("without a surname, the first name is the player", function()
  local surname, before = game.surname, rolls()
  for i, none in ipairs({ "", false }) do
    game.surname = none or nil
    rolled("Prixzy")
    t.eq(rolls(), before + i, "mine")
  end
  game.surname = surname
end)

t.done()
