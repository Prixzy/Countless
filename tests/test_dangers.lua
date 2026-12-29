-- Falls, breath, fatigue and causes of death. Run from the repo root:
--   lua5.1 tests/test_dangers.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

local bar = {} -- what GetMirrorTimerProgress answers
function GetMirrorTimerProgress(name)
  return bar[name]
end

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.pending = {}

local function stat(id)
  return ns.char.stats[id] or 0
end

-- Falls for `seconds`, seen first by a movement start, with a look every 0.1 s.
local function fall(seconds)
  game.falling = true
  wow.fire("PLAYER_STARTED_MOVING")
  wow.clock = wow.clock + seconds
  game.falling = false
  C_Timer.RunPending()
  wow.fire("PLAYER_STOPPED_MOVING")
  C_Timer.pending = {}
end

local function die()
  game.dead = true
  wow.fire("PLAYER_DEAD")
  game.dead = false
  wow.fire("PLAYER_ALIVE")
end

-- Lands, and lets the running look see it, which ends its chain.
local function land()
  game.falling = false
  C_Timer.RunPending()
  C_Timer.pending = {}
end

local function lastCause()
  return ns.char.deathLog[#ns.char.deathLog].cause
end

t.test("a short hop isn't a fall, a long drop is", function()
  fall(0.8)
  t.eq(stat("falls"), 0, "jump-sized")
  fall(3)
  t.eq(stat("falls"), 1, "counted")
  t.eq(stat("longestFall"), 3, "seconds")
  fall(2)
  t.eq(stat("falls"), 2, "counted")
  t.eq(stat("longestFall"), 3, "the record stays")
end)

t.test("a jump off a ledge is timed from the press", function()
  wow.clock = wow.clock + 10
  local before = stat("falls")
  for _, hook in ipairs(wow.hooks.JumpOrAscendStart) do
    hook()
  end
  game.falling = true
  wow.clock = wow.clock + 0.2
  C_Timer.RunPending() -- the look 0.2 s after the press
  wow.clock = wow.clock + 4
  game.falling = false
  C_Timer.RunPending()
  t.eq(stat("falls"), before + 1, "counted")
  t.eq(math.abs(stat("longestFall") - 4.2) < 0.001, true, "from the press")
  C_Timer.pending = {}
end)

t.test("stopping in mid-air keeps the fall going, one chain only", function()
  wow.clock = wow.clock + 10
  local before = stat("falls")
  game.falling = true
  wow.fire("PLAYER_STARTED_MOVING")
  wow.fire("PLAYER_STOPPED_MOVING")
  wow.clock = wow.clock + 2
  C_Timer.RunPending()
  game.falling = false
  C_Timer.RunPending()
  t.eq(stat("falls"), before + 1, "once")
  C_Timer.pending = {}
end)

t.test("no falls on a flight path, and a loading screen forgets one", function()
  local before = stat("falls")
  game.onTaxi = true
  fall(5)
  game.onTaxi = false
  game.falling = true
  wow.fire("PLAYER_STARTED_MOVING")
  wow.clock = wow.clock + 3
  wow.fire("PLAYER_LEAVING_WORLD")
  game.falling = false
  C_Timer.RunPending()
  C_Timer.pending = {}
  t.eq(stat("falls"), before, "none")
end)

t.test("death on landing, or while still falling, is a fall", function()
  wow.clock = wow.clock + 100
  game.falling = true
  wow.fire("PLAYER_STARTED_MOVING")
  wow.clock = wow.clock + 2
  game.falling = false
  die() -- the death comes before the chain has looked again
  t.eq(lastCause(), "fall", "landing")
  land()
  wow.clock = wow.clock + 100
  game.falling = true
  wow.fire("PLAYER_STARTED_MOVING")
  wow.clock = wow.clock + 2
  die()
  t.eq(lastCause(), "fall", "in the air")
  land()
end)

t.test("a death long after landing, or after a short fall, is unknown", function()
  wow.clock = wow.clock + 100
  fall(2)
  wow.clock = wow.clock + 1
  die()
  t.eq(lastCause(), "unknown", "long after")
  fall(1.2)
  die()
  t.eq(lastCause(), "unknown", "too short to kill")
end)

t.test("breath nearly gone: once per dive, when 10 s are left", function()
  wow.clock = wow.clock + 100
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  bar.BREATH = 10000
  C_Timer.RunPending()
  t.eq(stat("breathLow"), 1, "counted")
  wow.fire("MIRROR_TIMER_START", "BREATH", 9000, 60000, -1, 0, "Breath")
  bar.BREATH = 9000
  C_Timer.RunPending()
  t.eq(stat("breathLow"), 1, "same dive")
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  bar.BREATH = 10200
  C_Timer.RunPending()
  t.eq(stat("breathLow"), 2, "the next dive")
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
end)

t.test("coming up refills the breath: the old timer does nothing", function()
  local before = stat("breathLow")
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.fire("MIRROR_TIMER_START", "BREATH", 30000, 60000, 10, 0, "Breath")
  bar.BREATH = 8000
  C_Timer.RunPending()
  t.eq(stat("breathLow"), before, "none")
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  C_Timer.pending = {}
end)

t.test("fatigue counts once until the bar stops", function()
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 40000, 60000, -1, 0, "Fatigue")
  t.eq(stat("fatigue"), 1, "once")
  wow.fire("MIRROR_TIMER_STOP", "EXHAUSTION")
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
  t.eq(stat("fatigue"), 2, "again")
  wow.fire("MIRROR_TIMER_STOP", "EXHAUSTION")
end)

t.test("drowning and fatigue deaths come after the bar is empty", function()
  wow.clock = wow.clock + 100
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.clock = wow.clock + 65
  die()
  t.eq(lastCause(), "drown", "drowned")
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.clock = wow.clock + 20
  die()
  t.eq(lastCause(), "unknown", "breath left")
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
  wow.clock = wow.clock + 62
  die()
  t.eq(lastCause(), "fatigue", "fatigue")
  wow.fire("MIRROR_TIMER_STOP", "EXHAUSTION")
  C_Timer.pending = {}
end)

t.test("hidden values are skipped", function()
  local secret = {}
  issecretvalue = function(v)
    return v == secret
  end
  local breath, falls = stat("breathLow"), stat("falls")
  wow.fire("MIRROR_TIMER_START", "BREATH", secret, secret, -1, 0, "Breath")
  game.falling = secret
  wow.fire("PLAYER_STARTED_MOVING")
  wow.clock = wow.clock + 5
  game.falling = false
  C_Timer.RunPending()
  issecretvalue = nil
  t.eq(stat("breathLow"), breath, "no breath")
  t.eq(stat("falls"), falls, "no fall")
  C_Timer.pending = {}
end)

t.test("jumping again right away doesn't join the jumps into a fall", function()
  wow.clock = wow.clock + 100
  C_Timer.pending = {}
  local before = stat("falls")
  for _ = 1, 5 do
    game.falling = false -- on the ground for the press, too briefly for a look to see it
    wow.callHooks("JumpOrAscendStart")
    game.falling = true
    wow.clock = wow.clock + 0.2
    C_Timer.RunPending()
    wow.clock = wow.clock + 0.6
    C_Timer.RunPending()
  end
  land()
  t.eq(stat("falls"), before, "none")
end)

t.test("the bar stopping just before the death is still drowning", function()
  wow.clock = wow.clock + 100
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.clock = wow.clock + 65
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  die()
  t.eq(lastCause(), "drown", "stop, then death")
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.clock = wow.clock + 65
  wow.fire("MIRROR_TIMER_STOP", "BREATH")
  wow.clock = wow.clock + 5
  die()
  t.eq(lastCause(), "unknown", "long after")
  C_Timer.pending = {}
end)

t.test("a bar whose stop never came is forgotten at a death and a loading screen", function()
  wow.clock = wow.clock + 100
  wow.fire("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Breath")
  wow.clock = wow.clock + 65
  die()
  wow.clock = wow.clock + 500
  die()
  t.eq(lastCause(), "unknown", "after a death")
  local before = stat("fatigue")
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
  wow.clock = wow.clock + 65
  wow.fire("PLAYER_ENTERING_WORLD", false, false)
  die()
  t.eq(lastCause(), "unknown", "after a loading screen")
  wow.fire("MIRROR_TIMER_START", "EXHAUSTION", 60000, 60000, -1, 0, "Fatigue")
  t.eq(stat("fatigue"), before + 2, "and counted again")
  wow.fire("MIRROR_TIMER_STOP", "EXHAUSTION")
  C_Timer.pending = {}
end)

t.test("the death log and the causes show words", function()
  local cause = ns.METRIC_BY_ID.deathCauses
  t.eq(cause.nameFormat("drown"), "Drowning", "row name")
  t.eq(ns.DescribeDeath({ level = 5, zone = "Westfall", cause = "fall" }), "Level 5, Westfall, falling", "log")
  t.eq(ns.DescribeDeath({ level = 5, zone = "Westfall", cause = "unknown" }), "Level 5, Westfall", "unknown")
  t.eq(ns.DescribeDeath({ level = 5, zone = "Westfall" }), "Level 5, Westfall", "saved before")
  t.eq(ns.GetStat(ns.charKey, "deathCauses").drown, 3, "counted")
end)

t.done()
