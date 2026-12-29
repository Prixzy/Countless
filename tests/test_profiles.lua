-- Profiles: the saved data, its migration and ns.Profile(). Run from the repo root:
--   lua5.1 tests/test_profiles.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")

local KEY = "Player-1-0000000A" -- the GUID in tests/support/game.lua
local OTHER = "Player-9-0000000F"

-- Saved data as an earlier version left it, then loaded and logged in.
local function load(db)
  CountlessDB, CountlessCharDB = db, nil
  ns.char, ns.charKey = nil, nil
  ns.InitDB()
  ns.InitCharacter()
end

local function ids(list)
  return list and table.concat(list, ",")
end

t.test("a fresh install has the Default profile and everyone is on it", function()
  load(nil)
  t.eq(CountlessDB.schemaVersion, 6, "schema")
  t.eq(CountlessDB.profiles.Default.hideEmpty, false, "default setting")
  t.eq(CountlessDB.profiles.Default.summary, nil, "no picks: the default ones")
  t.eq(ns.ProfileName(), "Default", "name")
  t.eq(ns.Profile(), CountlessDB.profiles.Default, "table")
  t.eq(CountlessDB.settings.hideEmpty, nil, "not in settings any more")
end)

t.test("updating moves the picks and the checkbox to Default", function()
  load({
    schemaVersion = 5,
    settings = { hideEmpty = true, summary = { "deaths" }, inspectSummary = { "kills" }, minimap = { hide = true } },
    chars = {},
  })
  local default = CountlessDB.profiles.Default
  t.eq(default.hideEmpty, true, "checkbox")
  t.eq(ids(default.summary), "deaths", "Dashboard")
  t.eq(ids(default.inspectSummary), "kills", "inspect Dashboard")
  t.eq(CountlessDB.settings.hideEmpty, nil, "cleared")
  t.eq(CountlessDB.settings.summary, nil, "cleared")
  t.eq(CountlessDB.settings.inspectSummary, nil, "cleared")
  t.eq(CountlessDB.settings.minimap.hide, true, "the minimap icon stays account-wide")
  ns.InitDB()
  t.eq(ids(CountlessDB.profiles.Default.summary), "deaths", "running it twice changes nothing")
end)

t.test("a removed stat is moved before the picks go to Default", function()
  load({
    schemaVersion = 4,
    settings = { summary = { "uniqueContainers", "deaths" } },
    chars = {},
  })
  t.eq(ids(CountlessDB.profiles.Default.summary), "containersOpened,deaths", "picks")
end)

t.test("the move never overwrites what Default already has", function()
  load({
    schemaVersion = 5,
    settings = { hideEmpty = true, summary = { "deaths" } },
    profiles = { Default = { hideEmpty = false, summary = { "jumps" } } },
    chars = {},
  })
  t.eq(CountlessDB.profiles.Default.hideEmpty, false, "checkbox")
  t.eq(ids(CountlessDB.profiles.Default.summary), "jumps", "picks")
end)

t.test("every profile gets the settings it lacks", function()
  load({ schemaVersion = 6, profiles = { PvP = {} }, chars = {} })
  t.eq(CountlessDB.profiles.PvP.hideEmpty, false, "PvP")
  t.eq(CountlessDB.profiles.Default.hideEmpty, false, "Default")
end)

t.test("a character on a profile that doesn't exist is on Default", function()
  load({ schemaVersion = 6, chars = { [KEY] = { profile = "Gone" } } })
  t.eq(ns.ProfileName(), "Default", "name")
  t.eq(ns.Profile(), CountlessDB.profiles.Default, "table")
end)

t.test("before login the settings are Default's", function()
  load({ schemaVersion = 6, profiles = { PvP = {} }, chars = { [KEY] = { profile = "PvP" } } })
  local char = ns.char
  ns.char = nil
  t.eq(ns.Profile(), CountlessDB.profiles.Default, "no character yet")
  ns.char = char
  t.eq(ns.Profile(), CountlessDB.profiles.PvP, "logged in")
end)

t.test("Create copies all three settings, and the two don't share anything", function()
  load(nil)
  local default = ns.Profile()
  default.hideEmpty, default.summary, default.inspectSummary = true, { "deaths" }, { "kills" }
  t.eq(ns.CreateProfile("  PvP  "), true, "created")
  t.eq(ns.ProfileName(), "PvP", "the character switches to it, the name trimmed")
  local pvp = ns.Profile()
  t.eq(pvp.hideEmpty, true, "checkbox")
  t.eq(ids(pvp.summary), "deaths", "Dashboard")
  t.eq(ids(pvp.inspectSummary), "kills", "inspect Dashboard")
  pvp.summary[1], pvp.hideEmpty = "jumps", false
  pvp.inspectSummary[1] = "logins"
  t.eq(default.summary[1], "deaths", "the original's picks")
  t.eq(default.inspectSummary[1], "kills", "the original's inspect picks")
  t.eq(default.hideEmpty, true, "the original's checkbox")
  default.summary[1] = "zones"
  t.eq(pvp.summary[1], "jumps", "and the other way round")
end)

t.test("names: empty, taken in any case and too long are refused", function()
  load(nil)
  for _, name in ipairs({ "", "   ", "Default", "default", "DEFAULT" }) do
    t.eq(ns.CreateProfile(name), false, "'" .. name .. "'")
  end
  t.eq(ns.CreateProfile("PvP"), true, "first")
  t.eq(ns.CreateProfile("pvp"), false, "same in another case")
  t.eq(ns.CreateProfile(string.rep("x", 41)), false, "41 letters")
  t.eq(ns.CreateProfile(string.rep("x", 40)), true, "40 letters")
  t.eq(ns.CreateProfile(string.rep("ö", 40)), true, "letters, not bytes")
  t.eq(ns.CreateProfile("a|cffff0000b"), true, "a pipe is allowed (the window escapes it)")
end)

t.test("two characters on one profile share it; on two profiles they don't", function()
  load({ schemaVersion = 6, chars = { [OTHER] = { name = "Killy Killer" } } })
  CountlessDB.chars[OTHER].profile = nil
  local mine = ns.Profile()
  mine.hideEmpty = true
  local other = CountlessDB.chars[OTHER]
  ns.char = other
  t.eq(ns.Profile().hideEmpty, true, "both on Default")
  ns.CreateProfile("Alts")
  ns.Profile().hideEmpty = false
  ns.char = CountlessDB.chars[KEY]
  t.eq(ns.Profile().hideEmpty, true, "mine is untouched")
end)

t.test("switching profile", function()
  load(nil)
  ns.CreateProfile("PvP")
  t.eq(ns.UseProfile("Default"), true, "back")
  t.eq(ns.char.profile, nil, "Default is saved as no profile")
  t.eq(ns.UseProfile("PvP"), true, "again")
  t.eq(ns.ProfileName(), "PvP", "name")
  t.eq(ns.UseProfile("Nope"), false, "unknown")
  t.eq(ns.ProfileName(), "PvP", "unchanged")
end)

t.test("the list: Default first, then by name, each with who uses it", function()
  load({
    schemaVersion = 6,
    profiles = { zed = {}, Alpha = {} },
    chars = {
      [OTHER] = { name = "Zoe Z", profile = "Alpha" },
      ["Player-9-02"] = { name = "Adam A", profile = "Alpha" },
      ["Player-9-03"] = { name = "Lost L", profile = "Gone" },
    },
  })
  ns.UseProfile("Alpha")
  local list = ns.ProfileList()
  t.eq(#list, 3, "three")
  t.eq(list[1].name, "Default", "first")
  t.eq(list[2].name, "Alpha", "then by name, whatever the case")
  t.eq(list[3].name, "zed", "last")
  t.eq(ids(list[1].chars), "Player-9-03", "an unknown profile counts as Default")
  t.eq(ids(list[2].chars), KEY .. ",Player-9-02," .. OTHER, "this character first, then by name")
  t.eq(#list[3].chars, 0, "not used")
end)

t.test("deleting puts its characters on Default; Default stays", function()
  load({ schemaVersion = 6, chars = { [OTHER] = { name = "Killy Killer" } } })
  ns.CreateProfile("PvP")
  CountlessDB.chars[OTHER].profile = "PvP"
  t.eq(ns.DeleteProfile("Default"), false, "Default")
  t.eq(ns.DeleteProfile("Nope"), false, "unknown")
  t.eq(ns.DeleteProfile("PvP"), true, "deleted")
  t.eq(CountlessDB.profiles.PvP, nil, "gone")
  t.eq(CountlessDB.chars[KEY].profile, nil, "me")
  t.eq(CountlessDB.chars[OTHER].profile, nil, "the other")
  t.eq(CountlessDB.profiles.Default ~= nil, true, "Default is still there")
end)

t.test("removing a character leaves its profile", function()
  load({ schemaVersion = 6, chars = { [OTHER] = { name = "Killy Killer" } }, profiles = { PvP = {} } })
  CountlessDB.chars[OTHER].profile = "PvP"
  ns.RemoveCharacter(OTHER)
  t.eq(CountlessDB.profiles.PvP ~= nil, true, "kept")
end)

t.done()
