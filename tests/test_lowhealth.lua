-- Low health warnings: the game's own red warning at the screen edges. Run from the repo root:
--   lua5.1 tests/test_lowhealth.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

-- A frame as the game's: hooks run when it shows and hides.
local function hookable()
  local frame = { shown = false, scripts = {} }
  function frame:HookScript(name, fn)
    self.scripts[name] = self.scripts[name] or {}
    table.insert(self.scripts[name], fn)
  end
  function frame:IsShown()
    return self.shown
  end
  function frame:run(name)
    for _, fn in ipairs(self.scripts[name] or {}) do
      fn(self)
    end
  end
  return frame
end

LowHealthFrame = hookable()
WorldMapFrame = hookable()
function WorldMapFrame:IsMaximized()
  return self.maximized
end
UIParent.HookScript = function(_, name, fn)
  if name == "OnShow" then
    UIParent.back = fn
  end
end
local inCombat = false
function InCombatLockdown()
  return inCombat
end

wow.clock = 1000
local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.pending = {}

local function count()
  return ns.char.stats.lowHealth or 0
end
local function warn()
  LowHealthFrame.shown = true
  LowHealthFrame:run("OnShow")
end
local function heal()
  LowHealthFrame.shown = false
  LowHealthFrame:run("OnHide")
end
-- Alt+Z or a cinematic: OnHide fires, but the frame stays shown.
local function hideInterface()
  LowHealthFrame:run("OnHide")
end
local function showInterface()
  if LowHealthFrame.shown then
    LowHealthFrame:run("OnShow")
  end
  UIParent.back(UIParent)
  C_Timer.RunPending()
end
local function later(seconds)
  wow.clock = wow.clock + seconds
end

t.test("each warning counts once, in or out of combat", function()
  warn()
  t.eq(count(), 1, "out of combat")
  heal()
  later(60)
  inCombat = true
  warn()
  t.eq(count(), 2, "in combat")
  heal()
  inCombat = false
end)

t.test("back within 10 s is the same warning", function()
  later(60)
  local before = count()
  warn()
  heal()
  later(10)
  warn()
  t.eq(count(), before + 1, "same one")
  heal()
  later(10.5)
  warn()
  t.eq(count(), before + 2, "a new one")
  heal()
end)

t.test("hiding the interface while red counts nothing more", function()
  later(60)
  local before = count()
  warn()
  later(30)
  hideInterface()
  later(30)
  showInterface()
  t.eq(count(), before + 1, "still one")
  heal()
  later(60)
  warn()
  t.eq(count(), before + 2, "the next one counts")
  heal()
end)

t.test("healed while the interface was hidden: the next warning counts", function()
  later(60)
  local before = count()
  warn()
  hideInterface()
  LowHealthFrame.shown = false -- no OnHide: it was already out of sight
  later(30)
  showInterface()
  later(30)
  warn()
  t.eq(count(), before + 2, "counted")
  heal()
end)

t.test("the red flash under a full-screen map isn't low health, also before lockdown", function()
  later(60)
  local before = count()
  WorldMapFrame.shown, WorldMapFrame.maximized = true, true
  warn() -- at PLAYER_REGEN_DISABLED, InCombatLockdown() is still false
  t.eq(count(), before, "not counted")
  heal()
  WorldMapFrame.shown = false
  warn()
  t.eq(count(), before + 1, "a real one right after counts")
  heal()
end)

t.test("the small map doesn't hide a real warning", function()
  later(60)
  local before = count()
  inCombat, WorldMapFrame.shown, WorldMapFrame.maximized = true, true, false
  warn()
  t.eq(count(), before + 1, "counted")
  heal()
  inCombat, WorldMapFrame.shown = false, false
end)

t.test("without IsMaximized any shown map is taken as full screen", function()
  later(60)
  local before, method = count(), WorldMapFrame.IsMaximized
  WorldMapFrame.IsMaximized, WorldMapFrame.shown = nil, true
  warn()
  t.eq(count(), before, "not counted")
  heal()
  WorldMapFrame.IsMaximized, WorldMapFrame.shown = method, false
end)

t.test("a flash while dead or a ghost isn't counted", function()
  later(60)
  local before = count()
  game.dead = true
  warn()
  t.eq(count(), before, "not counted")
  heal()
  game.dead = false
  warn()
  t.eq(count(), before + 1, "alive again")
  heal()
end)

t.test("an unreadable IsShown is taken as gone", function()
  later(60)
  local before, secret = count(), {}
  issecretvalue = function(v)
    return v == secret
  end
  warn()
  LowHealthFrame.shown = secret
  LowHealthFrame:run("OnHide")
  later(60)
  warn()
  t.eq(count(), before + 2, "both counted")
  heal()
  issecretvalue = nil
end)

t.test("shown in Combat and on the Hardcore page", function()
  local metric = ns.METRIC_BY_ID.lowHealth
  t.eq(metric.category, "Combat", "category")
  t.eq(metric.section, "Close calls", "section")
  t.eq(metric.hardcore, "Close calls", "Hardcore")
end)

t.done()
