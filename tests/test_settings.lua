-- The Settings page: profiles and the two checkboxes. Run from the repo root:
--   lua5.1 tests/test_settings.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
dofile("tests/support/game.lua")

-- The game raises an error on a size that isn't a number (a constant used before its "local");
-- the stub takes anything.
local StubCreateFrame = CreateFrame
function CreateFrame(...)
  local frame = StubCreateFrame(...)
  frame.SetSize = function(_, width, height)
    assert(type(width) == "number" and type(height) == "number", "SetSize needs two numbers")
  end
  frame.SetWidth = function(_, width)
    assert(type(width) == "number", "SetWidth needs a number")
  end
  frame.SetHeight = function(_, height)
    assert(type(height) == "number", "SetHeight needs a number")
  end
  return frame
end

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.RunPending()

local KEY = "Player-1-0000000A" -- the GUID in tests/support/game.lua
local OTHER = "Player-9-0000000F"
CountlessDB.chars[OTHER] = { name = "Killy Killer", realm = "Forever", class = "ROGUE", stats = {}, since = {} }

ns.ToggleWindow()
local parts = ns.GetWindowParts()
local page = parts.settings
page.delete.SetEnabled = function(self, enabled)
  self.enabled = enabled
end
ns.RefreshWindow()

local function click(button, ...)
  button:GetScript("OnClick")(button, ...)
end
local function check(box)
  box:SetChecked(not box:GetChecked())
  click(box)
end
local function open()
  click(parts.settingsButton)
end
-- The shown profile rows as "name / users", the one in use starred.
local function rows()
  local list = {}
  for _, row in ipairs(page.rows) do
    if row:IsShown() then
      list[#list + 1] = (row.selected:IsShown() and "*" or "") .. row.name:GetText() .. " / " .. row.users:GetText()
    end
  end
  return table.concat(list, "; ")
end
local function row(name)
  for _, shown in ipairs(page.rows) do
    if shown:IsShown() and shown.profile == name then
      return shown
    end
  end
end
local function plain(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function create(name)
  page.nameBox:SetText(name)
  click(page.create)
end
local function reset()
  CountlessDB.profiles = { Default = { hideEmpty = false } }
  ns.char.profile, CountlessDB.chars[OTHER].profile = nil, nil
  page.nameBox:SetText("")
  page.nameBox.filled = ""
  parts.summaryButton:GetScript("OnClick")(parts.summaryButton)
  open()
end

t.test("the button beside the X opens the page", function()
  wow.tooltip = {}
  parts.settingsButton:GetScript("OnEnter")(parts.settingsButton)
  t.eq(wow.tooltip[1], "Settings", "name")
  open()
  t.eq(page.frame:IsShown(), true, "page")
  t.eq(parts.scrollFrame:IsShown(), false, "no stats")
  t.eq(parts.summary.frame:IsShown(), false, "no Dashboard")
  t.eq(parts.coming.frame:IsShown(), false, "no Coming next")
  click(parts.summaryButton)
  t.eq(page.frame:IsShown(), false, "the Dashboard leaves it")
  open()
  click(parts.comingButton)
  t.eq(page.frame:IsShown(), false, "so does Coming next")
  open()
  click(parts.categoryButtons[1])
  t.eq(page.frame:IsShown(), false, "and a category")
end)

t.test("the page starts on Default, used by every character", function()
  reset()
  t.eq(plain(page.who:GetText()), "Profile for Prixzy Ashveil", "whose")
  t.eq(plain(rows()), "*Default / Prixzy Ashveil, 1 other", "rows")
  t.eq(page.nameBox:GetText(), "Prixzy Ashveil", "the name is filled in")
  t.eq(page.delete.enabled == true, false, "Default can't be deleted")
end)

t.test("Create makes a copy and switches to it", function()
  reset()
  check(page.hideEmptyCheck)
  click(page.create)
  t.eq(ns.ProfileName(), "Prixzy Ashveil", "switched")
  t.eq(ns.Profile().hideEmpty, true, "copied")
  t.eq(plain(rows()), "Default / Killy Killer; *Prixzy Ashveil / Prixzy Ashveil", "rows")
  t.eq(page.delete.enabled, true, "can be deleted")
end)

t.test("a refused name says why", function()
  reset()
  local hint = plain(page.message:GetText())
  create("default")
  t.eq(plain(page.message:GetText()), "There is already a profile with that name.", "taken")
  create("   ")
  t.eq(plain(page.message:GetText()), "Type a name first.", "empty")
  page.nameBox:GetScript("OnTextChanged")(page.nameBox, true)
  t.eq(plain(page.message:GetText()), hint, "typing brings the hint back")
  t.eq(#ns.ProfileList(), 1, "nothing made")
end)

t.test("Enter in the name box creates, Escape leaves it", function()
  reset()
  local cleared = 0
  page.nameBox.ClearFocus = function()
    cleared = cleared + 1
  end
  page.nameBox:SetText("PvP")
  page.nameBox:GetScript("OnEnterPressed")(page.nameBox)
  t.eq(ns.ProfileName(), "PvP", "made")
  t.eq(cleared > 0, true, "and left")
  local before = cleared
  page.nameBox:GetScript("OnEscapePressed")(page.nameBox)
  t.eq(cleared, before + 1, "Escape")
  page.nameBox.ClearFocus = nil
end)

t.test("clicking a profile switches the tiles, the stars and the checkbox at once", function()
  reset()
  CountlessDB.profiles.Default.summary = { "deaths" }
  create("PvP")
  ns.ToggleSummary("jumps")
  check(page.hideEmptyCheck)
  t.eq(table.concat(ns.SummaryIDs(), ","), "deaths,jumps", "PvP's picks")
  click(row("Default"))
  t.eq(table.concat(ns.SummaryIDs(), ","), "deaths", "Default's picks")
  t.eq(page.hideEmptyCheck:GetChecked(), false, "its checkbox")
  t.eq(plain(rows()):find("*Default", 1, true) ~= nil, true, "marked")
  click(parts.summaryButton)
  t.eq(parts.summary.tiles[1].metric.id, "deaths", "tile")
  t.eq(parts.summary.tiles[2].metric, nil, "one tile")
  open()
  click(row("PvP"))
  click(parts.summaryButton)
  t.eq(parts.summary.tiles[2].metric.id, "jumps", "PvP's tiles again")
end)

t.test("choosing another character keeps your profile", function()
  reset()
  create("PvP")
  CountlessDB.chars[OTHER].profile = "Default"
  CountlessDB.profiles.Default.hideEmpty = false
  CountlessDB.profiles.PvP.hideEmpty = true
  click(parts.picker)
  for _, button in ipairs(parts.menuButtons) do
    if button:IsShown() and button.key == OTHER then
      click(button)
    end
  end
  t.eq(plain(page.who:GetText()), "Profile for Prixzy Ashveil", "still about you")
  t.eq(ns.ProfileName(), "PvP", "yours")
  t.eq(page.hideEmptyCheck:GetChecked(), true, "your checkbox")
  click(parts.picker)
  for _, button in ipairs(parts.menuButtons) do
    if button:IsShown() and button.key == KEY then
      click(button)
    end
  end
end)

t.test("Delete takes a second click", function()
  reset()
  create("PvP")
  click(page.delete)
  t.eq(page.delete:GetText(), "Click again to delete", "asks")
  t.eq(ns.ProfileName(), "PvP", "still there")
  click(page.delete)
  t.eq(ns.ProfileName(), "Default", "gone")
  t.eq(#ns.ProfileList(), 1, "only Default")
  t.eq(page.delete:GetText(), "Delete profile", "disarmed")
  click(page.delete)
  t.eq(#ns.ProfileList(), 1, "nothing to delete on Default")
end)

t.test("an armed Delete disarms: in time, on leaving and on switching", function()
  reset()
  create("PvP")
  local function armed()
    click(page.delete)
    t.eq(page.delete:GetText(), "Click again to delete", "armed")
  end
  local function disarmed(what)
    ns.RefreshWindow()
    t.eq(page.delete:GetText(), "Delete profile", what)
  end
  armed()
  C_Timer.RunPending()
  disarmed("after 5 seconds")
  armed()
  click(parts.summaryButton)
  open()
  disarmed("after leaving the page")
  armed()
  parts.window:Hide()
  parts.window:Show()
  disarmed("after closing the window")
  armed()
  click(row("Default"))
  click(row("PvP"))
  disarmed("after switching")
end)

t.test("the minimap checkbox and /cl minimap are one setting, the same in every profile", function()
  reset()
  CountlessDB.settings.minimap.hide = false
  ns.RefreshWindow()
  t.eq(page.minimapCheck:GetChecked(), false, "shown")
  check(page.minimapCheck)
  t.eq(CountlessDB.settings.minimap.hide, true, "hidden")
  create("PvP")
  t.eq(page.minimapCheck:GetChecked(), true, "same in another profile")
  SlashCmdList["COUNTLESS"]("minimap")
  t.eq(CountlessDB.settings.minimap.hide, false, "shown again")
  t.eq(page.minimapCheck:GetChecked(), false, "the box follows at once")
end)

t.test("the refresh doesn't overwrite a half-typed name", function()
  reset()
  page.nameBox:SetText("Bank al")
  ns.RefreshWindow()
  t.eq(page.nameBox:GetText(), "Bank al", "typed")
  page.nameBox:SetText("")
  page.nameBox.HasFocus = function()
    return true
  end
  page.nameBox.filled = ""
  ns.RefreshWindow()
  t.eq(page.nameBox:GetText(), "", "nor an emptied box that has the keyboard")
  page.nameBox.HasFocus = nil
end)

t.test("leaving the page or closing the window releases the keyboard", function()
  reset()
  local cleared = 0
  page.nameBox.ClearFocus = function()
    cleared = cleared + 1
  end
  click(parts.summaryButton)
  t.eq(cleared > 0, true, "leaving")
  open()
  local before = cleared
  parts.window:Hide()
  t.eq(cleared > before, true, "closing")
  parts.window:Show()
  page.nameBox.ClearFocus = nil
end)

t.test("a pipe in a name can't colour the list", function()
  reset()
  create("a|cffff0000b")
  t.eq(row("a|cffff0000b").name:GetText(), "a||cffff0000b", "escaped")
end)

t.test("more than 10 profiles scroll with the mouse wheel", function()
  reset()
  for i = 1, 14 do
    CountlessDB.profiles[string.format("P%02d", i)] = {}
  end
  ns.RefreshWindow()
  local function shown()
    local n = 0
    for _, line in ipairs(page.rows) do
      n = n + (line:IsShown() and 1 or 0)
    end
    return n
  end
  t.eq(shown(), 10, "ten")
  t.eq(row("P14"), nil, "the last is below")
  local wheel = page.list:GetScript("OnMouseWheel")
  wheel(page.list, -1)
  wheel(page.list, -1)
  wheel(page.list, -1)
  wheel(page.list, -1)
  wheel(page.list, -1)
  t.eq(row("P14") ~= nil, true, "scrolled to it")
  t.eq(row("Default"), nil, "the top is above")
  wheel(page.list, 1)
  wheel(page.list, 1)
  wheel(page.list, 1)
  wheel(page.list, 1)
  wheel(page.list, 1)
  t.eq(row("Default") ~= nil, true, "and back")
  reset()
  t.eq(shown(), 1, "fewer rows again")
end)

t.done()
