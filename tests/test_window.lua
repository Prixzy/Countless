-- The stats window and the formatting it uses, in a fake WoW API. Run from the repo root:
--   lua5.1 tests/test_window.lua
local wow = dofile("../wow-addon-kit/testing/wowstub.lua")
local t = wow.runner()
local game = dofile("tests/support/game.lua")

-- The stub ignores SetPoint: keep each frame's and text's anchors, for the layout tests.
local function recordPoints(object)
  object.points = {}
  object.SetPoint = function(self, ...)
    self.points[#self.points + 1] = { ... }
  end
  return object
end
local StubCreateFrame = CreateFrame
function CreateFrame(...)
  local frame = recordPoints(StubCreateFrame(...))
  frame.SetWidth = function(self, width)
    self.width = width
  end
  frame.CreateFontString = function(self)
    return recordPoints(wow.newObject(self))
  end
  return frame
end

local ns = wow.loadAddon("Countless")
wow.fire("ADDON_LOADED", "Countless")
wow.fire("PLAYER_LOGIN")
wow.fire("PLAYER_ENTERING_WORLD", true, false)
C_Timer.RunPending() -- a second later: the login zone is read

local KEY = "Player-1-0000000A" -- the GUID in tests/support/game.lua

-- The shown row with this label, or nil.
local function row(label)
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() and line.label:GetText() == label then
      return line
    end
  end
end
-- The shown section header with this title, or nil.
local function header(title)
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() and not line.metric and line.title:GetText() == title then
      return line
    end
  end
end
-- The per-character rows shown under a stat's row, in order.
local function characterRows(label)
  local rows, found = {}, false
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() then
      if found and line.charKey then
        rows[#rows + 1] = line
      elseif found then
        break
      elseif line.metric and not line.charKey and line.label:GetText() == label then
        found = true
      end
    end
  end
  return rows
end
-- The shown menu entries' keys and header texts, in order: keys, false, or "# header".
local function menuList()
  local list = {}
  for _, b in ipairs(ns.GetWindowParts().menuButtons) do
    if b:IsShown() then
      list[#list + 1] = b.header and ("# " .. b.header) or b.key
    end
  end
  return list
end
-- The shown menu button for a character key (or false for all characters).
local function menuButton(key)
  for _, b in ipairs(ns.GetWindowParts().menuButtons) do
    if b:IsShown() and b.header == nil and b.key == key then
      return b
    end
  end
end
local function value(label)
  local line = row(label)
  return line and line.value:GetText()
end
local function click(button)
  button:GetScript("OnClick")(button)
end
local function tooltipHas(text)
  for _, line in ipairs(wow.tooltip) do
    if tostring(line):find(text, 1, true) then
      return true
    end
  end
  return false
end

t.test("number, time, money and name formatting", function()
  t.eq(ns.FormatNumber(1234567), "1,234,567", "millions")
  t.eq(ns.FormatNumber(999), "999", "hundreds")
  t.eq(ns.FormatNumber(0), "0", "zero")
  t.eq(ns.FormatNumber(-1234), "-1,234", "negative")
  t.eq(ns.FormatNumber(12.6), "13", "rounded")
  t.eq(ns.FormatDuration(5), "5s", "seconds")
  t.eq(ns.FormatDuration(65), "1m 5s", "minutes")
  t.eq(ns.FormatDuration(3700), "1h 1m", "hours")
  t.eq(ns.FormatDuration(90061), "1d 1h 1m", "days")
  t.eq(ns.FormatDuration(-3), "0s", "never negative")
  t.eq(ns.FormatCoins(12345), "1g 23s 45c", "without coin icons")
  C_CurrencyInfo = {
    GetCoinTextureString = function(copper)
      return "icons:" .. copper
    end,
  }
  t.eq(ns.FormatCoins(12345), "icons:12345", "with coin icons")
  C_CurrencyInfo = nil
  t.eq(ns.ClassColored("Prixzy", "MAGE"), "|cff3fc6eaPrixzy|r", "class colour")
  t.eq(ns.ClassColored("Odd", "NOPE"), "Odd", "unknown class")
  t.eq(ns.ClassColored("Odd", nil), "Odd", "no class")
end)

t.test("/countless opens and closes the window", function()
  SlashCmdList["COUNTLESS"]("")
  local parts = ns.GetWindowParts()
  t.eq(parts.window:IsShown(), true, "open")
  t.eq(UISpecialFrames[#UISpecialFrames], "CountlessWindow", "Escape closes it")
  SlashCmdList["COUNTLESS"]("")
  t.eq(parts.window:IsShown(), false, "closed")
  SlashCmdList["COUNTLESS"]("help")
  t.eq(wow.chat[#wow.chat]:find("open the stats window") ~= nil, true, "help")
end)

local function rightClick(line)
  line:GetScript("OnClick")(line, "RightButton")
end

local function tile(label)
  for _, t2 in ipairs(ns.GetWindowParts().summary.tiles) do
    if t2.metric and t2.label:GetText() == label then
      return t2
    end
  end
end

t.test("the window opens on the summary: tiles and metric counts", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  t.eq(parts.summaryButton.selected:IsShown(), true, "summary lit")
  t.eq(parts.categoryButtons[1].selected:IsShown(), false, "no category lit")
  t.eq(parts.summary.frame:IsShown(), true, "summary shown")
  t.eq(parts.scrollFrame:IsShown(), false, "stat rows hidden")
  t.eq(parts.summary.tagline:GetText(), "How many times did I...?", "tagline")
  t.eq(tile("Time logged in") ~= nil, true, "a default pick")
  t.eq(tile("Jumps").value:GetText(), "0", "picks are shown even without a value")
  local total, own, fromGame = ns.MetricCounts()
  local performance = 0
  for _, m in ipairs(ns.METRICS) do
    performance = performance + (m.category == "Performance" and 1 or 0)
  end
  t.eq(performance, 14, "the Performance page's stats")
  t.eq(total, #ns.METRICS - performance, "total: all but those")
  t.eq(own + fromGame >= total, true, "every metric is one or the other (or both)")
  t.eq(parts.summary.countsTitle:GetText(), "Countless in numbers", "counts have a title")
  local counts = parts.summary.counts
  t.eq(counts[1].label:GetText(), "Unique stats counted", "renamed")
  t.eq(counts[1].value:GetText(), ns.FormatNumber(total), "total shown")
  t.eq(counts[2].value:GetText(), ns.FormatNumber(own), "own shown")
  t.eq(counts[3].value:GetText(), ns.FormatNumber(fromGame), "from the game shown")
  wow.tooltip = {}
  counts[3]:GetScript("OnEnter")(counts[3])
  t.eq(tooltipHas("add up to more than the total"), true, "count tooltip")
  local some, zeros, dashes = ns.ValueCounts()
  t.eq(some + zeros + dashes, total, "value, 0 and -- make up the total")
  t.eq(some > 0 and zeros > 0 and dashes > 0, true, "each has some")
  t.eq(counts[4].label:GetText(), "With a value")
  t.eq(counts[4].value:GetText(), ns.FormatNumber(some), "with a value shown")
  wow.tooltip = {}
  counts[4]:GetScript("OnEnter")(counts[4])
  t.eq(tooltipHas("Showing 0 | " .. ns.FormatNumber(zeros)), true, "zeros on hover")
  t.eq(tooltipHas("Showing -- | " .. ns.FormatNumber(dashes)), true, "dashes on hover")
  local before = some
  ns.Add("jumps")
  t.eq(ns.ValueCounts(), before + 1, "a 0 that gets counted moves over")
  local count, calls = ns.ValueCounts, 0
  ns.ValueCounts = function()
    calls = calls + 1
    return count()
  end
  local realTime, later = GetTime, 1 -- only the window's clock moves: no session time passes
  GetTime = function()
    return realTime() + later
  end
  ns.RefreshWindow()
  t.eq(calls, 0, "not counted again a second later")
  t.eq(counts[4].value:GetText(), ns.FormatNumber(before), "the last number stays")
  later = 11
  ns.RefreshWindow()
  t.eq(calls, 1, "counted again after 10 s")
  t.eq(counts[4].value:GetText(), ns.FormatNumber(before + 1))
  click(parts.categoryButtons[1])
  click(parts.summaryButton)
  t.eq(calls, 2, "and when the Dashboard is opened again")
  GetTime = realTime
  ns.ValueCounts = count
  ns.char.stats.jumps = nil
  local deaths = tile("Deaths")
  wow.tooltip = {}
  deaths:GetScript("OnEnter")(deaths)
  t.eq(tooltipHas("Right-click to remove from the Dashboard"), true, "tile tooltip")
  deaths:GetScript("OnClick")(deaths, "LeftButton")
  t.eq(parts.summary.frame:IsShown(), false, "left-click opens the stat's category")
  t.eq(row("Deaths") ~= nil, true, "Deaths category")
  click(parts.summaryButton)
  t.eq(parts.summary.frame:IsShown(), true, "back")
end)

t.test("right-click adds a stat to the summary and removes it", function()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  local line = row("Logins")
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Right-click to show on the Dashboard"), true, "hint")
  rightClick(line)
  t.eq(#ns.SummaryIDs(), 8, "full: 8 defaults, not added")
  t.eq(wow.chat[#wow.chat]:find("at most 8", 1, true) ~= nil, true, "says why")
  click(parts.summaryButton)
  local deaths = tile("Deaths")
  deaths:GetScript("OnClick")(deaths, "RightButton")
  t.eq(tile("Deaths"), nil, "removed from the summary")
  t.eq(#CountlessDB.profiles.Default.summary, 7, "saved without it")
  t.eq(parts.summary.tiles[8].metric, nil, "an empty tile")
  t.eq(parts.summary.tiles[8].label:GetText():find("Click to add", 1, true) ~= nil, true, "how to add")
  parts.summary.tiles[8]:GetScript("OnClick")(parts.summary.tiles[8], "RightButton") -- empty: nothing
  t.eq(#CountlessDB.profiles.Default.summary, 7, "unchanged")
  click(parts.categoryButtons[1])
  rightClick(row("Logins"))
  click(parts.summaryButton)
  t.eq(tile("Logins").value:GetText(), "1", "added, last")
  for _, id in ipairs(ns.SummaryIDs()) do
    ns.ToggleSummary(id)
  end
  t.eq(#ns.SummaryIDs(), 0, "emptied")
  ns.RefreshWindow()
  t.eq(parts.summary.tiles[1].label:GetText():find("Click to add", 1, true) ~= nil, true, "first tile says how")
  CountlessDB.profiles.Default.summary = { "mountsSummoned", "emotes" }
  ns.RefreshWindow()
  t.eq(tile("Mounts summoned") ~= nil, true, "a saved pick stays, also when it's no longer a default")
  t.eq(tile("Different emotes used") ~= nil, true, "a renamed stat stays picked")
  t.eq(tile("Jumps"), nil, "the new default isn't added to saved picks")
  CountlessDB.profiles.Default.summary = { "noSuchStat", "logins" }
  ns.RefreshWindow()
  t.eq(tile("Logins") ~= nil, true, "unknown IDs skipped")
  ns.ToggleSummary("deaths")
  t.eq(CountlessDB.profiles.Default.summary[1], "logins", "unknown IDs dropped on change")
  CountlessDB.profiles.Default.summary = nil
  parts.searchBox:SetText("gold")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  t.eq(parts.summary.frame:IsShown(), false, "searching shows rows")
  ns.ClearSearch()
  ns.RefreshWindow()
  t.eq(parts.summary.frame:IsShown(), true, "summary again after the search")
  ns.ToggleWindow()
end)

t.test("a star marks the stats on the Dashboard", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  CountlessDB.profiles.Default.summary = { "deaths" }
  ns.RefreshWindow()
  local line = row("Logins")
  t.eq(line.star:IsShown(), false, "not picked")
  rightClick(line)
  t.eq(row("Logins").star:IsShown(), true, "picked")
  rightClick(row("Logins"))
  t.eq(row("Logins").star:IsShown(), false, "removed again")
  rightClick(row("Logins"))
  click(parts.categoryButtons[2])
  for _, shown in ipairs(parts.lines) do
    if shown:IsShown() and shown.metric then
      local picked = shown.metric.id == "deaths" or shown.metric.id == "logins"
      t.eq(shown.star:IsShown(), picked and not shown.charKey and not shown.detail, shown.label:GetText())
    end
  end
  parts.searchBox:SetText("logins")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  t.eq(row("Logins").star:IsShown(), true, "in search results too")
  ns.ClearSearch()
  CountlessDB.profiles.Default.summary = nil
  ns.ToggleWindow()
end)

t.test("the star beside a row turns into a trash can; a click takes the stat off", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  CountlessDB.profiles.Default.summary = { "logins" }
  ns.RefreshWindow()
  local pin = row("Logins").star
  t.eq(pin.icon:IsShown(), true, "a star")
  t.eq(pin.trash:IsShown(), false, "no trash can yet")
  wow.tooltip = {}
  pin:GetScript("OnEnter")(pin)
  t.eq(pin.trash:IsShown(), true, "a trash can while hovered")
  t.eq(pin.icon:IsShown(), false, "instead of the star")
  t.eq(tooltipHas("Remove from the Dashboard"), true, "says what it does")
  pin:GetScript("OnLeave")(pin)
  t.eq(pin.icon:IsShown(), true, "the star again")
  click(pin)
  t.eq(#ns.SummaryIDs(), 0, "taken off")
  t.eq(row("Logins").star:IsShown(), false, "no square")
  CountlessDB.profiles.Default.summary = nil
  ns.ToggleWindow()
end)

t.test("an empty Dashboard box opens a list to pick a stat from", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.summaryButton)
  CountlessDB.profiles.Default.summary = { "logins" }
  ns.RefreshWindow()
  local picker = parts.summary.picker
  -- The shown rows' labels (section titles too), joined.
  local function listed()
    local labels = {}
    for _, r in ipairs(picker.rows) do
      if r:IsShown() then
        labels[#labels + 1] = r.entry.header or r.entry.label
      end
    end
    return table.concat(labels, " | ")
  end
  local function type(text)
    picker.search:SetText(text)
    picker.search:GetScript("OnTextChanged")(picker.search)
  end
  t.eq(picker:IsShown(), false, "closed at first")
  click(parts.summary.tiles[2])
  t.eq(picker:IsShown(), true, "opened by an empty box")
  t.eq(picker.rows[1].entry.header ~= nil, true, "starts with a section title")
  t.eq(picker.up:IsShown(), false, "at the top")
  t.eq(picker.down:IsShown(), true, "more below")
  local first = listed()
  picker:GetScript("OnMouseWheel")(picker, -1)
  t.eq(listed() ~= first, true, "the wheel scrolls")
  click(picker.down)
  t.eq(picker.up:IsShown(), true, "the arrows too")

  type("logins")
  t.eq(listed():find("| Logins", 1, true), nil, "a stat already there isn't offered")
  type("zzz")
  t.eq(picker.none:IsShown(), true, "says when nothing matches")
  type("deaths in")
  t.eq(listed(), "Deaths: Deaths | Deaths in instances | Deaths in 5-player dungeons", "what the search would find")
  click(picker.rows[1]) -- a title: nothing
  t.eq(picker:IsShown(), true, "still open")
  click(picker.rows[2])
  t.eq(picker:IsShown(), false, "closed by picking")
  t.eq(tile("Deaths in instances") ~= nil, true, "on the Dashboard")
  t.eq(parts.summary.tiles[2].metric.label, "Deaths in instances", "after the others")

  click(parts.summary.tiles[3])
  t.eq(picker.search:GetText(), "", "opens with an empty search")
  click(picker.close)
  t.eq(picker:IsShown(), false, "the X closes it")
  click(parts.summary.tiles[3])
  picker.search:GetScript("OnEscapePressed")(picker.search)
  t.eq(picker:IsShown(), false, "Escape too")
  click(parts.summary.tiles[3])
  click(parts.summary.tiles[1])
  t.eq(picker:IsShown(), false, "a click on a filled box closes it")
  click(parts.summaryButton)
  click(parts.summary.tiles[3])
  click(parts.settingsButton)
  click(parts.summaryButton)
  t.eq(picker:IsShown(), false, "gone after visiting another page")
  click(parts.summary.tiles[3])
  click(parts.picker)
  t.eq(picker:IsShown(), false, "closed by the character menu")
  click(menuButton(false))
  click(parts.picker)
  click(menuButton(KEY))
  CountlessDB.profiles.Default.summary = nil
  ns.ToggleWindow()
end)

t.test("dragging a Dashboard box onto another swaps them", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.summaryButton)
  CountlessDB.profiles.Default.summary = { "noSuchStat", "logins", "deaths", "jumps" }
  ns.RefreshWindow()
  local tiles = parts.summary.tiles
  local function over(target)
    for _, t2 in ipairs(tiles) do
      t2.IsMouseOver = function(self)
        return self == target
      end
    end
  end
  local function drag(from, to)
    from:GetScript("OnDragStart")(from)
    over(to)
    ns.RefreshWindow() -- the window redraws every second
    from:GetScript("OnDragStop")(from)
  end
  local function order()
    return table.concat(CountlessDB.profiles.Default.summary, ",")
  end
  drag(tiles[1], tiles[3])
  t.eq(order(), "jumps,deaths,logins", "the two swap")
  t.eq(tiles[1].metric.id, "jumps", "shown so")
  drag(tiles[1], tiles[8])
  t.eq(order(), "deaths,logins,jumps", "onto an empty box: last")
  drag(tiles[1], nil)
  t.eq(order(), "deaths,logins,jumps", "anywhere else: nothing")
  drag(tiles[2], tiles[2])
  t.eq(order(), "deaths,logins,jumps", "onto itself: nothing")
  drag(tiles[8], tiles[1])
  t.eq(order(), "deaths,logins,jumps", "an empty box can't be dragged")
  CountlessDB.profiles.Default.summary = nil
  ns.RefreshWindow()
  drag(tiles[2], tiles[2])
  t.eq(CountlessDB.profiles.Default.summary, nil, "onto itself: the default list isn't saved")
  local first, second = tiles[1].metric.id, tiles[2].metric.id
  drag(tiles[1], tiles[2])
  t.eq(CountlessDB.profiles.Default.summary[1], second, "the first drag saves the default list")
  t.eq(CountlessDB.profiles.Default.summary[2], first, "swapped")
  for _, t2 in ipairs(tiles) do
    t2.IsMouseOver = nil
  end
  CountlessDB.profiles.Default.summary = nil
  ns.ToggleWindow()
end)

t.test("the tooltip shows the share of played time a stat was counted for", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  local char = ns.char
  local savedGame = char.game
  char.game = { sessionTime = (char.stats.sessionTime or 0) * 2 + 7200 }
  local line = row("Logins")
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("% of played time"), true, "coverage")
  char.game = savedGame
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("of played time"), false, "no /played: no coverage")
  char.stats.playHours = { ["21:00"] = 3700, ["08:00"] = 65 }
  click(parts.categoryButtons[14]) -- Time
  t.eq(value("Hours of the day played"), "2", "how many hours")
  line = row("Hours of the day played")
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("21:00 | 1h 1m"), true, "time per hour, most first")
  click(parts.summaryButton)
  ns.ToggleWindow()
end)

t.test("the first category shows this character's stats", function()
  ns.ToggleWindow()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  t.eq(#parts.categoryButtons, 14, "categories")
  t.eq(header("Sessions") ~= nil, true, "section header")
  t.eq(row("Logins").toggle:IsShown(), false, "one character: nothing to expand")
  click(row("Logins"))
  t.eq(#characterRows("Logins"), 0, "clicking does nothing")
  t.eq(value("Logins"), "1", "logins")
  t.eq(value("UI reloads"), "0", "never counted shows 0")
  t.eq(parts.picker:GetText():find("Prixzy", 1, true) ~= nil, true, "picker shows the character")
  t.eq(parts.picker:GetText(), ns.ClassColored("Prixzy Ashveil", "MAGE"), "name only, no ruleset")
  t.eq(parts.removeButton:IsShown(), false, "can't remove this character")
end)

t.test("switching category", function()
  local parts = ns.GetWindowParts()
  game.money = 15000
  wow.fire("PLAYER_MONEY")
  click(parts.categoryButtons[3]) -- Wealth
  t.eq(value("Gold earned"), "1g 0s 0c", "money")
  t.eq(value("Logins"), nil, "other category's rows are hidden")
  t.eq(parts.categoryButtons[3].selected:IsShown(), true, "selected")
  t.eq(parts.categoryButtons[1].selected:IsShown(), false, "not selected")
end)

t.test("keyed stats: count in the row, top names in the tooltip", function()
  local parts = ns.GetWindowParts()
  game.zone = "Westfall"
  wow.fire("ZONE_CHANGED_NEW_AREA")
  click(parts.categoryButtons[6]) -- Travel
  t.eq(value("Zones visited"), "2", "zones")
  wow.tooltip = {}
  local line = row("Zones visited")
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Westfall | 1"), true, "zone with its count")
  t.eq(tooltipHas("Counting since | "), true, "start date")
  t.eq(tooltipHas("Some characters since"), false, "one character")
  t.eq(tooltipHas("Names are in your client's language"), true, "language note")
end)

t.test("a long list stops at the top 10", function()
  for i = 1, 14 do
    ns.AddKeyed("zones", "Zone " .. i, i)
  end
  wow.tooltip = {}
  local line = row("Zones visited")
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Zone 14 | 14"), true, "biggest first")
  t.eq(tooltipHas("Zone 4 |"), false, "cut off")
  t.eq(tooltipHas("and 6 more"), true, "rest counted")
end)

t.test("all characters: summed, records with their holder", function()
  CountlessDB.chars["Alt-Forever"] = {
    name = "Alt",
    realm = "Forever",
    class = "WARRIOR",
    level = 20,
    stats = { logins = 4, mostMoney = 999999 },
    since = { logins = 5000 },
  }
  local parts = ns.GetWindowParts()
  click(parts.picker)
  t.eq(parts.menu:IsShown(), true, "menu open")
  t.eq(table.concat(menuList(), "|", 1, 2), "# Normal|" .. KEY, "this character first in its ruleset")
  t.eq(menuButton(KEY).text:GetText():find("this character", 1, true) ~= nil, true, "marked in the menu")
  t.eq(menuButton(KEY).text:GetText():find("(Normal)", 1, true), nil, "the header names the ruleset")
  local list = menuList()
  t.eq(list[3], "# Unknown ruleset", "characters without a saved ruleset last")
  t.eq(list[4], "Alt-Forever", "under it")
  t.eq(list[5], false, "then all characters")
  t.eq(menuButton("Alt-Forever").text:GetText(), "Alt |cff888888Forever, level 20|r", "name, realm, level")
  click(menuButton(false))
  t.eq(parts.menu:IsShown(), false, "menu closed")
  t.eq(parts.picker:GetText(), "All characters", "picker")
  click(parts.categoryButtons[1])
  t.eq(value("Logins"), "5", "summed")
  wow.tooltip = {}
  local line = row("Logins")
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Some characters since"), false, "all started on the same day")
  CountlessDB.chars["Alt-Forever"].since.logins = 200000 -- two days later
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Some characters since | 03 Jan 1970"), true, "some characters started later")
  CountlessDB.chars["Alt-Forever"].since.logins = 5000
  click(parts.categoryButtons[3])
  t.eq(value("Most gold owned"), "99g 99s 99c |cffd8d0c0(Alt)|r", "record holder")
  t.eq(parts.removeButton:IsShown(), false, "nothing to remove")
  click(parts.summaryButton)
  local gold = tile("Most gold owned")
  t.eq(gold.value:GetText(), "99g 99s 99c", "no name on the tile")
  wow.tooltip = {}
  gold:GetScript("OnEnter")(gold)
  t.eq(tooltipHas("Character: Alt"), true, "the holder is in the tooltip")
  local jumps = tile("Jumps")
  wow.tooltip = {}
  jumps:GetScript("OnEnter")(jumps)
  t.eq(tooltipHas("Character:"), false, "a sum has no holder")
end)

t.test("every row expands to each character's value, in every view", function()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  t.eq(row("Logins").toggle:IsShown(), true, "two characters: can expand")
  t.eq(#characterRows("Logins"), 0, "collapsed at first")
  click(row("Logins"))
  local rows = characterRows("Logins")
  t.eq(#rows, 2, "one row per character")
  t.eq(rows[1].charKey, "Alt-Forever", "biggest first")
  t.eq(rows[1].label:GetText(), ns.ClassColored("Alt", "WARRIOR"), "class coloured name")
  t.eq(rows[1].value:GetText(), "4", "the character's value")
  t.eq(rows[2].charKey, KEY, "then the others")
  t.eq(rows[2].value:GetText(), "1", "this character's value")
  t.eq(value("Logins"), "5", "the stat's row still shows the total")
  t.eq(rows[1].viewed, false, "all characters: nobody highlighted")

  click(menuButton(KEY)) -- this character
  rows = characterRows("Logins")
  t.eq(#rows, 2, "still expanded for one character")
  t.eq(rows[2].viewed, true, "the viewed character is highlighted")
  t.eq(rows[1].viewed, false, "the other isn't")
  t.eq(value("Logins"), "1", "the stat's row shows the viewed character")

  wow.tooltip = {}
  rows[1]:GetScript("OnEnter")(rows[1])
  t.eq(tooltipHas("Alt"), true, "tooltip names the character")
  t.eq(tooltipHas("Counting since | 01 Jan 1970"), true, "and that character's start date")
  t.eq(tooltipHas("Click to"), false, "a character's row doesn't expand")

  click(parts.categoryButtons[3]) -- Wealth
  click(row("Most gold owned"))
  rows = characterRows("Most gold owned")
  t.eq(rows[1].charKey, "Alt-Forever", "records: highest first")
  t.eq(rows[1].value:GetText(), "99g 99s 99c", "no holder in a character's row")
  click(row("Gold looted"))
  rows = characterRows("Gold looted")
  t.eq(rows[1].value:GetText(), "|cff888888--|r", "no value from the game")
  t.eq(rows[2].value:GetText(), "|cff888888--|r", "none either")

  click(parts.categoryButtons[1])
  t.eq(#characterRows("Logins"), 2, "stays expanded after switching category")
  wow.tooltip = {}
  local line = row("Logins")
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Click to hide the characters"), true, "tooltip says how to collapse")
  click(line)
  t.eq(#characterRows("Logins"), 0, "clicking again collapses")
  t.eq(value("UI reloads"), "0", "rows below move back up")
end)

t.test("namesakes are told apart by ruleset, and by level on the same one", function()
  local parts = ns.GetWindowParts()
  CountlessDB.chars["Player-3-0000000D"] = {
    name = "Prixzy Ashveil",
    realm = "Forever",
    ruleset = "PvP",
    class = "MAGE",
    level = 40,
    stats = { logins = 3 },
    since = {},
  }
  CountlessDB.chars["Player-2-0000000B"] = {
    name = "Prixzy Ashveil",
    realm = "Forever",
    ruleset = "Normal",
    class = "MAGE",
    level = 30,
    stats = { logins = 2 },
    since = {},
  }
  click(parts.categoryButtons[1])
  local wasCollapsed = #characterRows("Logins") == 0
  if wasCollapsed then
    click(row("Logins"))
  end
  local labels = {}
  for _, line in ipairs(characterRows("Logins")) do
    labels[line.charKey] = line.label:GetText()
  end
  local name = ns.ClassColored("Prixzy Ashveil", "MAGE")
  t.eq(labels[KEY], name .. " |cffd8d0c0(Normal)|r |cffd8d0c0level 10|r", "this one")
  t.eq(labels["Player-2-0000000B"], name .. " |cffd8d0c0(Normal)|r |cffd8d0c0level 30|r", "same ruleset: level")
  t.eq(labels["Player-3-0000000D"], name .. " |cffd8d0c0(PvP)|r", "other ruleset: no level needed")
  t.eq(labels["Alt-Forever"], ns.ClassColored("Alt", "WARRIOR"), "others unchanged")
  click(parts.picker)
  t.eq(table.concat(menuList(), ", ", 1, 6),
    "# Normal, " .. KEY .. ", Player-2-0000000B, # PvP, Player-3-0000000D, # Unknown ruleset",
    "grouped by ruleset in the game's order, this character first")
  t.eq(menuButton("Player-3-0000000D").text:GetText(),
    ns.ClassColored("Prixzy Ashveil", "MAGE") .. " |cff888888Forever, level 40|r", "no ruleset in the row")
  local headerButton = parts.menuButtons[4]
  headerButton:GetScript("OnClick")(headerButton)
  t.eq(parts.menu:IsShown(), true, "a header isn't clickable")
  click(parts.picker)
  if wasCollapsed then
    click(row("Logins"))
  end
  CountlessDB.chars["Player-2-0000000B"], CountlessDB.chars["Player-3-0000000D"] = nil, nil
  ns.RefreshWindow()
end)

t.test("the picker fits its text, up to a limit; the menu fits its widest row", function()
  local parts = ns.GetWindowParts()
  local fs = parts.picker:GetFontString()
  local widths, set = {}, {}
  parts.picker.SetWidth = function(_, w)
    widths[#widths + 1] = w
  end
  fs.SetWidth = function(_, w)
    set.text = w
  end
  fs.GetStringWidth = function()
    return 150
  end
  ns.RefreshWindow()
  t.eq(widths[#widths], 200, "short name: the minimum")
  fs.GetStringWidth = function()
    return 220
  end
  ns.RefreshWindow()
  t.eq(widths[#widths], 250, "grows with the text")
  fs.GetStringWidth = function()
    return 400
  end
  ns.RefreshWindow()
  t.eq(widths[#widths], 270, "stops before the title")
  t.eq(set.text, 250, "the text is cut off inside the button")
  parts.picker.SetWidth, fs.SetWidth, fs.GetStringWidth = nil, nil, nil

  local menuWidth
  parts.menu.SetWidth = function(_, w)
    menuWidth = w
  end
  click(parts.picker)
  t.eq(menuWidth, 260, "unknown text width: the minimum")
  click(parts.picker)
  parts.menu.SetWidth = nil
end)

t.test("session time is live while the window is open", function()
  local parts = ns.GetWindowParts()
  click(menuButton(KEY)) -- back to this character
  click(parts.categoryButtons[14]) -- Time
  wow.clock = wow.clock + 125
  C_Timer.RunPending()
  t.eq(value("Time logged in"), "2m 5s", "updated by the refresh loop")
  t.eq(#C_Timer.pending, 2, "one loop, and the performance sampling")
  parts.window:Hide()
  C_Timer.RunPending()
  t.eq(#C_Timer.pending, 1, "loop stops when closed; the sampling goes on")
  ns.ToggleWindow()
  ns.ToggleWindow()
  ns.ToggleWindow()
  C_Timer.RunPending()
  t.eq(#C_Timer.pending, 2, "reopening doesn't start a second loop")
end)

t.test("removing a character needs two clicks", function()
  local parts = ns.GetWindowParts()
  click(parts.picker)
  click(menuButton("Alt-Forever")) -- Alt
  t.eq(parts.removeButton:IsShown(), true, "shown for another character")
  click(parts.removeButton)
  t.eq(parts.removeButton:GetText(), "Click again to remove", "armed")
  t.eq(CountlessDB.chars["Alt-Forever"] ~= nil, true, "not yet")
  -- After a few seconds it disarms. Run only the disarm timer, not the refresh loop.
  C_Timer.RunPending()
  t.eq(parts.removeButton:GetText(), "Remove character", "disarmed")
  click(parts.removeButton)
  click(parts.removeButton)
  t.eq(CountlessDB.chars["Alt-Forever"], nil, "removed")
  t.eq(wow.chat[#wow.chat]:find("Removed Alt-Forever", 1, true) ~= nil, true, "confirmed in chat")
  t.eq(parts.picker:GetText():find("Prixzy", 1, true) ~= nil, true, "back to this character")
  t.eq(parts.removeButton:IsShown(), false, "hidden again")
end)

t.test("a selected character that disappears falls back to this one", function()
  CountlessDB.chars["Gone-Forever"] = { name = "Gone", stats = {} } -- no realm, class or level
  local parts = ns.GetWindowParts()
  click(parts.picker)
  t.eq(menuButton("Gone-Forever").text:GetText(), "Gone |cff888888|r", "missing details don't break the menu")
  click(menuButton("Gone-Forever"))
  click(parts.categoryButtons[1])
  click(row("Logins"))
  local rows = characterRows("Logins")
  t.eq(#rows, 2, "a character without details still gets a row")
  t.eq(rows[2].label:GetText(), "Gone", "named by its name")
  t.eq(rows[2].value:GetText(), "|cff888888--|r", "never counted on it: no value, not 0")
  t.eq(rows[2].viewed, true, "highlighted while viewed")
  CountlessDB.chars["Gone-Forever"] = nil
  ns.RefreshWindow()
  t.eq(parts.picker:GetText():find("Prixzy", 1, true) ~= nil, true, "fallback")
end)

local function search(text)
  local box = ns.GetWindowParts().searchBox
  box:SetText(text)
  box:GetScript("OnTextChanged")(box, true)
end
-- The shown section headers' titles, in order.
local function headers()
  local list = {}
  for _, line in ipairs(ns.GetWindowParts().lines) do
    if line:IsShown() and not line.metric and line.bannerMiddle:IsShown() then
      list[#list + 1] = line.title:GetText()
    end
  end
  return table.concat(list, " | ")
end

t.test("search shows matching stats from every category", function()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  search("  GOLD ")
  t.eq(value("Gold earned") ~= nil, true, "a stat name matches, case and spaces ignored")
  t.eq(value("Gold looted") ~= nil, true, "in another section too")
  t.eq(value("Logins"), nil, "the category's other stats are hidden")
  t.eq(header("Wealth: Gold") ~= nil, true, "headers name the category")
  t.eq(parts.categoryButtons[1].selected:IsShown(), false, "no category lit while searching")

  search("deaths in")
  t.eq(headers(), "Deaths: Deaths", "one section")
  t.eq(value("Deaths in instances") ~= nil, true, "found")

  search("combat")
  t.eq(value("Critters killed") ~= nil, true, "a category name shows all its stats")
  t.eq(value("Fights") ~= nil, true, "every section of it")

  search("kills")
  t.eq(value("Total kills") ~= nil, true, "stat names")
  t.eq(value("Different bosses killed"), nil, "no match: hidden")
  t.eq(headers(), "Skills: Skills | Skills: Professions | Skills: Skill levels | Skills: Recipes known | "
    .. "Combat: Kills | PvP: Player kills | PvP: Honor and duels",
    "a category name match (Skills too), player kills and Honorable kills")

  search("%(|r[")
  t.eq(parts.lines[1].title:GetText(), "|cffd8d0c0No stats match|r", "pattern characters are plain text")
  search("-")
  t.eq(value("5-player dungeons entered") ~= nil, true, "a dash matches literally")
  search("zzz")
  t.eq(headers(), "", "no sections")
  t.eq(parts.lines[1].title:GetText(), "|cffd8d0c0No stats match|r", "says so")
  t.eq(parts.lines[2]:IsShown(), false, "nothing else")

  search("gold")
  click(parts.categoryButtons[1])
  t.eq(parts.searchBox:GetText(), "", "clicking a category clears the search")
  t.eq(value("Logins") ~= nil, true, "and shows the category")
  t.eq(value("Gold earned"), nil, "not the results")
  t.eq(parts.categoryButtons[1].selected:IsShown(), true, "lit again")

  search("")
  t.eq(value("Logins") ~= nil, true, "an empty search shows the category")
end)

t.test("a section title in the search results opens its page at that section", function()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  search("deaths in")
  local title = header("Deaths: Deaths")
  t.eq(title.link ~= nil, true, "a link")
  t.eq(title.arrow:IsShown(), true, "with an arrow")
  click(title)
  t.eq(parts.searchBox:GetText(), "", "the search is cleared")
  t.eq(header("Deaths") ~= nil, true, "the category's page")
  t.eq(value("Deaths in instances") ~= nil, true, "the stat")
  t.eq(header("Deaths").link, nil, "a page's titles aren't links")
  t.eq(header("Deaths").arrow:IsShown(), false, "no arrow")

  -- A section further down: the page scrolls to it, also once the scrollbar has caught up.
  search("honor and duels")
  local link = header("PvP: Honor and duels")
  local scrolled
  parts.scrollFrame.GetHeight = function()
    return 24 -- a window one row high
  end
  parts.scrollFrame.SetVerticalScroll = function(_, y)
    scrolled = y
  end
  click(link)
  local at
  for i, line in ipairs(parts.lines) do
    if line:IsShown() and not line.metric and line.title:GetText() == "Honor and duels" then
      at = i
    end
  end
  t.eq(at > 1, true, "not the first section")
  t.eq(scrolled > 0, true, "scrolled")
  scrolled = nil
  C_Timer.RunPending()
  t.eq(scrolled ~= nil, true, "and again a frame later")
  parts.scrollFrame.SetVerticalScroll, parts.scrollFrame.GetHeight = nil, nil

  search("memory in use")
  for _, line in ipairs(parts.lines) do
    if line:IsShown() and line.link then
      click(line)
      break
    end
  end
  t.eq(parts.searchBox:GetText(), "", "the Performance page's titles are links too")
  t.eq(value("CPU time per frame") ~= nil, true, "the Performance page")
  click(parts.categoryButtons[1])
end)

t.test("hiding stats with no value keeps zeros", function()
  local parts = ns.GetWindowParts()
  CountlessDB.profiles.Default.hideEmpty = false
  click(parts.categoryButtons[1])
  t.eq(parts.hideEmptyCheck:GetChecked(), false, "unchecked by default")
  t.eq(value("UI reloads"), "0", "a zero")
  click(parts.categoryButtons[3]) -- Wealth: the game's income statistics aren't read
  t.eq(value("Total gold acquired"), "|cff888888--|r", "shown while unchecked")

  parts.hideEmptyCheck:SetChecked(true)
  click(parts.hideEmptyCheck)
  t.eq(CountlessDB.profiles.Default.hideEmpty, true, "saved")
  t.eq(value("Total gold acquired"), nil, "-- is hidden")
  click(parts.categoryButtons[1])
  t.eq(value("UI reloads"), "0", "0 still shows")
  t.eq(value("Logins"), "1", "values show")
  t.eq(row("Logins").stripe:IsShown(), true, "striped")

  click(parts.categoryButtons[12]) -- Consumables: all from the game, none read
  t.eq(headers(), "", "an empty section loses its banner")
  t.eq(parts.lines[1].title:GetText(), "|cffd8d0c0No stats with a value yet|r", "says so")

  search("killing")
  t.eq(value("Killing blows"), nil, "search hides them too")
  t.eq(value("Killing blows in the world"), nil, "all of them")
  t.eq(parts.lines[1].title:GetText(), "|cffd8d0c0No matching stats have a value yet|r", "nothing left")

  search("")
  click(parts.categoryButtons[3])
  parts.hideEmptyCheck:SetChecked(false)
  click(parts.hideEmptyCheck)
  t.eq(CountlessDB.profiles.Default.hideEmpty, false, "saved off")
  t.eq(value("Total gold acquired"), "|cff888888--|r", "shown again")
end)

t.test("hiding empty stats in per-character rows", function()
  local parts = ns.GetWindowParts()
  CountlessDB.chars["Player-9-0000000F"] = {
    name = "Late Comer",
    realm = "Forever",
    class = "WARRIOR",
    stats = {},
    since = {}, -- hasn't logged in since these stats were added
  }
  click(parts.categoryButtons[1])
  if #characterRows("Logins") == 0 then
    click(row("Logins"))
  end
  local rows = characterRows("Logins")
  local last = rows[#rows]
  t.eq(last.charKey, "Player-9-0000000F", "no value sorts last")
  t.eq(last.value:GetText(), "|cff888888--|r", "shown as --")
  wow.tooltip = {}
  last:GetScript("OnEnter")(last)
  t.eq(tooltipHas("Counting since | your next login"), true, "the tooltip says why")
  local before = #rows
  CountlessDB.profiles.Default.hideEmpty = true
  ns.RefreshWindow()
  rows = characterRows("Logins")
  t.eq(#rows, before - 1, "hidden with the toggle")
  t.eq(rows[#rows].value:GetText() ~= "|cff888888--|r", true, "counted ones stay")
  CountlessDB.profiles.Default.hideEmpty = false
  CountlessDB.chars["Player-9-0000000F"] = nil
  ns.RefreshWindow()
end)

t.test("hiding stats that are 0, on its own", function()
  local parts = ns.GetWindowParts()
  local jumps, spent = ns.METRIC_BY_ID.jumps, ns.METRIC_BY_ID.moneySpent
  t.eq(ns.IsZero(jumps, nil, false), true, "counted, none yet")
  t.eq(ns.IsZero(jumps, 0, false), true)
  t.eq(ns.IsZero(jumps, 2, false), false)
  t.eq(ns.IsZero(jumps, nil, true), false, "--")
  t.eq(ns.IsZero(spent, 0, false), true, "money")
  t.eq(ns.IsZero(ns.METRIC_BY_ID.sessionTime, 0.4, false), true, "a time shown as 0s")
  t.eq(ns.IsZero(ns.METRIC_BY_ID.sessionTime, 0.6, false), false)
  t.eq(ns.IsZero({ format = "decimal" }, 0.04, false), true)
  t.eq(ns.IsZero({ format = "decimal" }, 0.4, false), false)
  t.eq(ns.IsZero(ns.METRIC_BY_ID.zones, {}, false), true, "no names")
  t.eq(ns.IsZero(ns.METRIC_BY_ID.zones, { Elwynn = 1 }, false), false)
  t.eq(ns.IsZero(ns.METRIC_BY_ID.craftedItems, {}, false), false, "a top stat shows --")
  local function zeros()
    local n, dashes = 0, 0
    for _, line in ipairs(parts.lines) do
      if line:IsShown() and line.metric then
        local text = line.value:GetText()
        n = n + (text == "0" and 1 or 0)
        dashes = dashes + (text == "|cff888888--|r" and 1 or 0)
      end
    end
    return n, dashes
  end
  local all = 0
  for i = 1, #parts.categoryButtons do
    click(parts.categoryButtons[i])
    local before, dashes = zeros()
    CountlessDB.profiles.Default.hideZero = true
    ns.RefreshWindow()
    local after, dashesAfter = zeros()
    t.eq(after, 0, "no 0 left")
    t.eq(dashesAfter, dashes, "-- stays")
    all = all + before
    CountlessDB.profiles.Default.hideZero = false
    ns.RefreshWindow()
    t.eq((zeros()), before, "back")
  end
  t.eq(all > 0, true, "there were some")
  local box = parts.settings.hideZeroCheck
  box:SetChecked(true)
  click(box)
  t.eq(CountlessDB.profiles.Default.hideZero, true, "saved in the profile")
  t.eq(CountlessDB.profiles.Default.hideEmpty and true or false, false, "on its own")
  CountlessDB.profiles.Default.hideZero = false
  ns.RefreshWindow()
end)

t.test("clicking a category starts it at the top", function()
  local parts = ns.GetWindowParts()
  local scroll
  parts.scrollFrame.SetVerticalScroll = function(_, v)
    scroll = v
  end
  click(parts.categoryButtons[3])
  t.eq(scroll, 0, "scrolled to the top")
  parts.scrollFrame.SetVerticalScroll, parts.scrollFrame.GetHeight = nil, nil
end)

t.test("the category list never reaches the button below: extra categories scroll", function()
  local parts = ns.GetWindowParts()
  -- Summary, the real categories and Hardcore:
  t.eq(ns.CategoryScrollRange(#parts.categoryButtons + 2), 0, "today's buttons all fit")
  t.eq(ns.CategoryScrollRange(17), 0, "17 fit: More from WoW and one more")
  t.eq(parts.categoryList.range, 0, "so the list doesn't scroll")
  t.eq(ns.CategoryScrollRange(18) > 0, true, "18 scroll instead of overlapping the button")
  t.eq(ns.CategoryScrollRange(31), ns.CategoryScrollRange(30) + 26, "a row further per category")
end)

t.test("a long character menu has a maximum height and scrolls", function()
  local parts = ns.GetWindowParts()
  for i = 1, 25 do
    CountlessDB.chars[string.format("Player-1-ALT%02d", i)] = {
      name = string.format("Alt%02d Test", i),
      realm = "Forever",
      ruleset = "Normal",
      class = "MAGE",
      stats = {},
    }
  end
  parts.menu:Hide()
  click(parts.picker)
  local shown = menuList()
  t.eq(#shown, 16, "16 rows at most")
  t.eq(parts.menu.up:IsShown(), false, "nothing above")
  t.eq(parts.menu.down:IsShown(), true, "more below")
  local wheel = parts.menu:GetScript("OnMouseWheel")
  wheel(parts.menu, -1)
  t.eq(menuList()[1] ~= shown[1], true, "the wheel scrolls")
  t.eq(parts.menu.up:IsShown(), true, "now something above")
  for _ = 1, 20 do
    wheel(parts.menu, -1)
  end
  local list = menuList()
  t.eq(#list, 16, "still 16 rows")
  t.eq(list[#list], false, "All characters is reachable at the end")
  t.eq(parts.menu.down:IsShown(), false, "nothing more below")
  click(menuButton("Player-1-ALT25"))
  t.eq(parts.menu:IsShown(), false, "picked")
  click(parts.picker)
  t.eq(menuButton("Player-1-ALT25") ~= nil, true, "reopens with the viewed character in sight")
  click(parts.menu.up)
  t.eq(parts.menu.down:IsShown(), true, "the arrow scrolls back up")
  t.eq(menuButton("Player-1-ALT25"), nil, "and the last rows are out of sight")
  parts.menu:Hide()
  for i = 1, 25 do
    CountlessDB.chars[string.format("Player-1-ALT%02d", i)] = nil
  end
  ns.RefreshWindow() -- the viewed character is gone: back to this one
end)

t.test("Time per level opens to one row per level, with the characters in the tooltip", function()
  local level = ns.char.level
  ns.char.level, ns.char.stats.levelTimes = 10, { ["9"] = 3600, ["10"] = 60 }
  ns.GetWindowParts().searchBox:SetText("time per level")
  ns.GetWindowParts().searchBox:GetScript("OnTextChanged")(ns.GetWindowParts().searchBox)
  local line = row("Time per level")
  t.eq(line.value:GetText(), "1h 0m", "the average")
  t.eq(line.toggle:IsShown(), true, "opens")
  t.eq(row("Level 9"), nil, "closed at first")
  line:GetScript("OnClick")(line, "LeftButton")
  t.eq(row("Level 9").value:GetText(), "1h 0m", "level 9")
  t.eq(row("Level 10").value:GetText(), "1m 0s so far", "the current level")
  wow.tooltip = {}
  row("Level 9"):GetScript("OnEnter")(row("Level 9"))
  t.eq(tooltipHas(ns.char.name), true, "this character's name")
  line:GetScript("OnClick")(line, "LeftButton")
  ns.char.level = level
  ns.ClearSearch()
end)

local function typeInto(box, text)
  box:SetText(text)
  box:GetScript("OnTextChanged")(box, true)
end

t.test("Hardcore: a grey button that does nothing, with a tooltip", function()
  local parts = ns.GetWindowParts()
  t.eq(#parts.categoryButtons, 14, "real categories unchanged")
  click(parts.summaryButton)
  click(parts.hardcoreButton)
  t.eq(parts.summary.frame:IsShown(), true, "still on the summary")
  t.eq(parts.hardcoreButton.selected:IsShown(), false, "never lit")
  click(parts.categoryButtons[1])
  click(parts.hardcoreButton)
  t.eq(parts.scrollFrame:IsShown(), true, "still on the category")
  t.eq(parts.categoryButtons[1].selected:IsShown(), true, "the category stays lit")
  t.eq(ns.METRIC_BY_ID.hardcore, nil, "not a metric")
  game.serverTime = ns.HARDCORE_LAUNCH - 100
  wow.tooltip = {}
  parts.hardcoreButton:GetScript("OnEnter")(parts.hardcoreButton)
  t.eq(tooltipHas("Coming with Hardcore on February 4"), true, "before launch")
  t.eq(tooltipHas("Play a Hardcore character to fill this in."), true, "how to open it")
  game.serverTime = ns.HARDCORE_LAUNCH + 100
  wow.tooltip = {}
  parts.hardcoreButton:GetScript("OnEnter")(parts.hardcoreButton)
  t.eq(tooltipHas("Coming with Hardcore on February 4"), false, "after launch")
  game.serverTime = nil
end)

t.test("Coming next opens, search shows stats, clearing the search returns", function()
  local parts = ns.GetWindowParts()
  click(parts.comingButton)
  t.eq(parts.coming.frame:IsShown(), true, "page shown")
  t.eq(parts.summary.frame:IsShown(), false, "summary hidden")
  t.eq(parts.scrollFrame:IsShown(), false, "stats hidden")
  t.eq(parts.summaryButton.selected:IsShown(), false, "no category lit")
  for _, button in ipairs(parts.categoryButtons) do
    t.eq(button.selected:IsShown(), false, "no category lit")
  end
  click(parts.comingButton)
  t.eq(parts.coming.frame:IsShown(), true, "a second click stays")
  parts.searchBox:SetText("deaths")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  t.eq(parts.coming.frame:IsShown(), false, "page hidden while searching")
  t.eq(parts.scrollFrame:IsShown(), true, "results shown")
  parts.searchBox:SetText("")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  t.eq(parts.coming.frame:IsShown(), true, "back on the page")
  t.eq(parts.scrollFrame:IsShown(), false, "stats hidden again")
  click(parts.summaryButton)
  t.eq(parts.coming.frame:IsShown(), false, "the summary replaces it")
  t.eq(parts.summary.frame:IsShown(), true, "summary shown")
end)

t.test("Feedback: texts and boxes keep their indent", function()
  local page = ns.GetWindowParts().feedback
  local function left(object) -- from the page's left edge, through the chain of anchors
    if object == page.frame then
      return 0
    end
    local _, relative, _, x = unpack(object.points[1])
    return left(relative) + x
  end
  for _, text in ipairs(page.texts) do
    t.eq(left(text), 12, text:GetText())
  end
  for _, box in ipairs(page.boxes) do
    t.eq(left(box), 12, box.url)
  end
end)

t.test("Coming next: a banner per group, then its lines, one under the other", function()
  local coming = ns.GetWindowParts().coming
  t.eq(#coming.headers, #ns.COMING, "one banner per group")
  local items, y = 0, 32
  for i, group in ipairs(ns.COMING) do
    local banner = coming.headers[i]
    t.eq(banner.title:GetText(), group.title)
    t.eq(banner.points[1][5], -y, "banner's place")
    y = y + 24
    for _, item in ipairs(group.items) do
      items = items + 1
      local line = coming.rows[items]
      t.eq(line.label:GetText(), item)
      t.eq(line.points[1][5], -y, "row's place")
      y = y + 24
    end
  end
  t.eq(#coming.rows, items)
end)

t.test("Coming next: the list scrolls and opens at the top", function()
  local parts = ns.GetWindowParts()
  local coming = parts.coming
  local scrolledTo
  coming.scroll.SetVerticalScroll = function(_, v)
    scrolledTo = v
  end
  click(parts.comingButton)
  coming.scroll.SetVerticalScroll = nil
  t.eq(scrolledTo, 0, "opens at the top")
end)

t.test("Feedback is a page like Settings, opened by its button", function()
  local parts = ns.GetWindowParts()
  click(parts.categoryButtons[1])
  t.eq(parts.feedback.frame:IsShown(), false, "not shown at first")
  click(parts.feedbackButton)
  t.eq(parts.feedback.frame:IsShown(), true, "shown")
  t.eq(parts.scrollFrame:IsShown(), false, "in the stats' place")
  t.eq(parts.categoryButtons[1].selected:IsShown(), false, "no category lit")
  click(parts.feedbackButton)
  t.eq(parts.feedback.frame:IsShown(), true, "a second click stays")
  for _, leave in ipairs({ parts.summaryButton, parts.categoryButtons[1], parts.comingButton,
    parts.settingsButton }) do
    click(parts.feedbackButton)
    click(leave)
    t.eq(parts.feedback.frame:IsShown(), false, "left")
  end
  click(parts.feedbackButton)
  parts.searchBox:SetText("jumps")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox, true)
  t.eq(parts.feedback.frame:IsShown(), false, "a search shows stats")
  t.eq(parts.scrollFrame:IsShown(), true)
  click(parts.feedbackButton)
  t.eq(parts.feedback.frame:IsShown(), true, "and the button ends the search")
  t.eq(parts.coming.boxes, nil, "no boxes on Coming next")
  click(parts.summaryButton)
end)

t.test("the frame buttons stay their size and say what they're for on hover", function()
  local parts = ns.GetWindowParts()
  local coming, feedback, settings = parts.comingButton, parts.feedbackButton, parts.settingsButton
  for name, button in pairs({ ["Coming next"] = coming, Feedback = feedback, Settings = settings }) do
    wow.tooltip = {}
    button:GetScript("OnEnter")(button)
    t.eq(wow.tooltip[1], name, "its name")
    t.eq(type(wow.tooltip[2]), "string", "and what it's for")
    t.eq(button.width, 24, "no wider")
    button:GetScript("OnLeave")(button)
  end
  t.eq(feedback.points[1][3], "LEFT", "Feedback hangs left of the X")
  t.eq(coming.points[1][2], feedback, "Coming next left of Feedback")
  t.eq(settings.points[1][2], coming, "Settings left of Coming next")
  click(feedback)
  t.eq(parts.feedback.frame:IsShown(), true, "a click opens it")
  click(parts.summaryButton)
end)

t.test("Feedback: only addresses that exist get a box, and typing can't change them", function()
  local parts = ns.GetWindowParts()
  t.eq(#parts.feedback.boxes, 2, "GitHub and CurseForge")
  local box = parts.feedback.boxes[1]
  t.eq(box:GetText(), "https://github.com/Prixzy/Countless/issues", "the address")
  typeInto(box, "https://github.com/Prixzy/Countless/issuesX")
  t.eq(box:GetText(), "https://github.com/Prixzy/Countless/issues", "typing is undone")
  typeInto(box, "")
  t.eq(box:GetText(), "https://github.com/Prixzy/Countless/issues", "deleting is undone")
  box:SetText("changed by the addon")
  box:GetScript("OnTextChanged")(box, false)
  t.eq(box:GetText(), "changed by the addon", "only typing is blocked")
  box:SetText("https://github.com/Prixzy/Countless/issues")
end)

t.test("Feedback: Escape, Enter and leaving the page or closing the window release the keyboard", function()
  local parts = ns.GetWindowParts()
  local box = parts.feedback.boxes[1]
  local cleared = 0
  box.ClearFocus = function()
    cleared = cleared + 1
  end
  box:GetScript("OnEscapePressed")(box)
  t.eq(cleared, 1, "Escape")
  box:GetScript("OnEnterPressed")(box)
  t.eq(cleared, 2, "Enter")
  local function releases(what, close)
    click(parts.feedbackButton)
    local before = cleared
    close()
    t.eq(cleared > before, true, what)
  end
  releases("leaving the page", function()
    click(parts.summaryButton)
  end)
  releases("the character menu", function()
    click(parts.picker)
  end)
  parts.menu:Hide()
  releases("closing the window", function()
    parts.window:Hide()
  end)
  parts.window:Show()
  parts.menu:Hide()
  box.ClearFocus = nil
end)

t.test("the summary shows the Hardcore teaser and moves the tiles down for it", function()
  local parts = ns.GetWindowParts()
  click(parts.summaryButton)
  local summary = parts.summary
  t.eq(summary.teaser:IsShown(), true, "teaser shown")
  t.eq(summary.teaser:GetText():find("Hardcore arrives in", 1, true) ~= nil, true, "text")
  t.eq(summary.shift > 0, true, "tiles moved down")
  local function shareY()
    return summary.share.points[#summary.share.points][5]
  end
  t.eq(shareY(), summary.share.y - summary.shift, "the share line too")
  game.serverTime = ns.HARDCORE_LAUNCH + 30 * 86400
  ns.RefreshWindow()
  t.eq(summary.teaser:IsShown(), false, "gone a week after launch")
  t.eq(summary.shift, 0, "tiles back in their old places")
  t.eq(shareY(), summary.share.y, "and the share line")
  game.serverTime = ns.HARDCORE_LAUNCH + 100
  CountlessDB.chars["Player-1-HC"] = { ruleset = "Hardcore" }
  ns.RefreshWindow()
  t.eq(summary.teaser:IsShown(), false, "no 'is here' for a Hardcore player")
  CountlessDB.chars["Player-1-HC"] = nil
  ns.RefreshWindow()
  t.eq(summary.teaser:GetText(), "Hardcore is here.", "for everyone else")
  game.serverTime = nil
  ns.RefreshWindow()
  t.eq(summary.shift > 0, true, "and back before launch")
end)

t.test("a closed row with its own rows doesn't build them", function()
  local metric = ns.METRIC_BY_ID.skillUps
  local original, built = metric.details, 0
  metric.details = function(...)
    built = built + 1
    return original(...)
  end
  ns.char.stats.skillUps, ns.char.stats.skillNames = 2, { Mining = 2 }
  click(ns.GetWindowParts().categoryButtons[2])
  ns.RefreshWindow()
  t.eq(row("Skill-ups").canExpand, true, "can be opened")
  t.eq(built, 0, "not built while closed")
  click(row("Skill-ups"))
  t.eq(built > 0, true, "built when opened")
  t.eq(row("Mining").value:GetText(), "2", "its row shows")
  click(row("Skill-ups"))
  t.eq(row("Mining"), nil, "gone when closed")
  metric.details = original
  ns.char.stats.skillUps, ns.char.stats.skillNames = nil, nil
end)

t.test("moving the window saves its position", function()
  local w = ns.GetWindowParts().window
  w:GetScript("OnDragStop")(w)
  t.eq(CountlessDB.settings.window.point, "CENTER", "saved")
end)

local function view(key)
  click(ns.GetWindowParts().picker)
  click(menuButton(key))
end

-- The tooltip's lines for a row or tile.
local function tooltipOf(line)
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  return wow.tooltip
end

t.test("the tooltip's groups come in order, with an empty line between them", function()
  local parts = ns.GetWindowParts()
  if not parts.window:IsShown() then
    ns.ToggleWindow()
  end
  view(KEY)
  click(parts.categoryButtons[6]) -- Travel
  local lines = tooltipOf(row("Zones visited"))
  local function at(text)
    for i, line in ipairs(lines) do
      if tostring(line):find(text, 1, true) then
        return i
      end
    end
    error("not in the tooltip: " .. text)
  end
  local metric = ns.METRIC_BY_ID.zones
  t.eq(at("Zones visited"), 1, "title")
  t.eq(at(metric.about), 2, "what it counts, right under the name")
  t.eq(lines[3], " ", "then a space")
  t.eq(at("Zone 14 | 14") > at(metric.about), true, "then the list")
  t.eq(at("Counting since") > at("and "), true, "then the numbers")
  t.eq(at(metric.note) > at("Counting since"), true, "then the note")
  t.eq(at("Names are in") == at(metric.note) + 1, true, "the language line with it")
  t.eq(at("Right-click") > at("Names are in"), true, "clicks last")
  local click1 = lines[#lines - 1]:find("Click to", 1, true) and #lines - 1 or #lines
  t.eq(lines[click1 - 1], " ", "space before the clicks")
end)

-- Every stat row and character row of every category, and every tile.
local function checkSpacing(what)
  local parts = ns.GetWindowParts()
  local checked, characterRowsSeen = 0, 0
  local function check(line)
    local lines = tooltipOf(line)
    for i, text in ipairs(lines) do
      if text == " " then
        t.eq(i > 1 and i < #lines and lines[i - 1] ~= " ", true, what .. ": empty lines of " .. line.metric.id)
      end
    end
    checked = checked + 1
  end
  for _, button in ipairs(parts.categoryButtons) do
    click(button)
    local stats = {}
    for _, line in ipairs(parts.lines) do
      if line:IsShown() and line.metric and not line.charKey and not line.detail then
        stats[#stats + 1] = line.metric.id
        check(line)
      end
    end
    for _, id in ipairs(stats) do
      for _, line in ipairs(parts.lines) do
        if line:IsShown() and line.metric and line.metric.id == id and line.canExpand and not line.metric.details then
          click(line)
          for _, child in ipairs(parts.lines) do
            if child:IsShown() and child.charKey and child.metric.id == id then
              check(child)
              local about, note = child.metric.about, child.metric.note
              for _, text in ipairs(wow.tooltip) do
                t.eq(text ~= about and text ~= note, true, what .. ": only the stat's row explains " .. id)
              end
              characterRowsSeen = characterRowsSeen + 1
            end
          end
          click(line)
          break
        end
      end
    end
  end
  return checked, characterRowsSeen
end

t.test("no stat's tooltip has a double, first or last empty line", function()
  -- Rows only open to characters with two of them saved.
  local second = { name = "Second", realm = "Forever", class = "MAGE", stats = {}, since = {} }
  CountlessDB.chars["Player-9-0000000E"] = second
  for _, key in ipairs({ KEY, false }) do
    view(key)
    local what = key and "own" or "all characters"
    local stats, characters = checkSpacing(what)
    t.eq(stats >= #ns.METRICS, true, what .. ": every stat seen")
    t.eq(characters > #ns.METRICS, true, what .. ": character rows seen: " .. characters)
  end
  CountlessDB.chars["Player-9-0000000E"] = nil
  view(KEY)
end)

t.test("a Dashboard tile says that a click opens its category", function()
  click(ns.GetWindowParts().summaryButton)
  local jumps = tile("Jumps")
  local lines = tooltipOf(jumps)
  t.eq(lines[#lines - 1], "Click to open its category", "hint")
  t.eq(lines[#lines], "Right-click to remove from the Dashboard", "and the other one")
end)

t.test("the Dashboard shows the share of played time Countless was there for", function()
  local char = CountlessDB.chars[KEY]
  local savedOwn, savedGame = char.stats.sessionTime, char.game
  local function dashboard(key)
    view(key)
    click(ns.GetWindowParts().summaryButton)
    local summary = ns.GetWindowParts().summary
    return summary.share, summary.share.text:GetText()
  end
  -- The window flushes the session first: keep the clock still so the times are exact.
  ns.FlushSession()
  char.stats.sessionTime, char.game = 3600, { sessionTime = 7200 }
  local line, text = dashboard(KEY)
  t.eq(line:IsShown(), true, "shown")
  t.eq(text, "Countless was there for 50% of my played time", "own")
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Counted by Countless | " .. ns.FormatDuration(3600)), true, "counted")
  t.eq(tooltipHas("Played (/played) | " .. ns.FormatDuration(7200)), true, "played")

  CountlessDB.chars["Player-9-0000000F"] = {
    name = "Alt", stats = { sessionTime = 300 }, game = { sessionTime = 2800 }, since = {},
    sinceTime = { sessionTime = 0 },
  }
  local _, other = dashboard("Player-9-0000000F")
  t.eq(other:find("Alt", 1, true) ~= nil, true, "names the character")
  t.eq(other:find("11% of", 1, true) ~= nil, true, "their share")
  local _, all = dashboard(false)
  t.eq(all, "Countless was there for 39% of all my characters' played time", "(3600 + 300) of 10000")

  char.game = nil
  CountlessDB.chars["Player-9-0000000F"] = nil
  line = dashboard(KEY)
  t.eq(line:IsShown(), false, "hidden until /played is known")
  char.stats.sessionTime, char.game = savedOwn, savedGame
  view(KEY)
end)

-- Text widths as in game, roughly: 6 a letter, without colour codes.
local function measured(fontString)
  fontString.GetStringWidth = function(self)
    local text = (self:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #text * 6
  end
  fontString.SetWidth = function(self, width)
    self.width = width
  end
end

t.test("a long name never runs into its value: the holder moves to the tooltip, then the name is cut", function()
  local parts = ns.GetWindowParts()
  ns.ClearSearch()
  local char = CountlessDB.chars[KEY]
  local savedGame = char.game
  char.game = { continentMost = 1564, creatureTypes = 8, names = { continentMost = "Eastern Kingdoms" } }
  -- Rows are made as needed: open the category first.
  parts.searchBox:SetText("most killing blows")
  parts.searchBox:GetScript("OnTextChanged")(parts.searchBox)
  view(false)
  for _, line in ipairs(parts.lines) do
    measured(line.label)
    measured(line.value)
    line:GetParent().GetWidth = function()
      return 468
    end
  end
  ns.RefreshWindow()
  local label = "Continent with the most killing blows"
  local line = row(label)
  t.eq(line.value:GetText(), "1,564 (Eastern Kingdoms)", "no room for the character")
  t.eq(line.holder, char.name, "in the tooltip")
  wow.tooltip = {}
  line:GetScript("OnEnter")(line)
  t.eq(tooltipHas("Character: " .. char.name), true, "the tooltip says whose")
  t.eq(line.label.width, 0, "the name fits now")

  char.game.names.continentMost = ("Long "):rep(10)
  ns.RefreshWindow()
  local room = line.label.width
  t.eq(room > 0 and room < #label * 6, true, "the name is cut")

  char.game.names.continentMost = "X"
  ns.RefreshWindow()
  t.eq(line.label.width, 0, "whole again")
  t.eq(line.holder, nil, "and named in the row")
  t.eq(line.value:GetText():find(char.name, 1, true) ~= nil, true, "in the row")
  char.game = savedGame
  ns.ClearSearch()
  view(KEY)
end)

t.test("The buttons beside the X close the character menu", function()
  local parts = ns.GetWindowParts()
  for _, name in ipairs({ "feedbackButton", "comingButton", "settingsButton" }) do
    click(parts.picker)
    t.eq(parts.menu:IsShown(), true, name .. ": menu open")
    click(parts[name])
    t.eq(parts.menu:IsShown(), false, name .. ": menu closed")
  end
  click(parts.summaryButton)
end)

t.done()
