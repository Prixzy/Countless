-- The stats window, styled like the game's Achievements > Statistics window: a character
-- picker on top, bronze category buttons on parchment on the left, and on the right banner
-- section headers over striped stat rows, value right-aligned. Every stat row expands to show
-- each character's value. Reads stats through ns.GetStat / ns.GetSince (Metrics.lua); never
-- changes them, except removing a character on request.
local _, ns = ...

local WIDTH, HEIGHT = 720, 614 -- 614: room for 17 category buttons (Dashboard, 14, Hardcore and one more)
local INSET = 24 -- inside the wood border
local TOP = 66 -- below the title and the character picker
local LEFT_WIDTH = 190
local ROW_HEIGHT = 24 -- stat rows, like the game's
local MENU_ROW_HEIGHT = 20
local SEARCH_HEIGHT = 28 -- the search box above the categories
-- The category list: between the search box and the bottom border. More categories than fit
-- scroll with the mouse wheel.
local CATEGORY_STEP = ROW_HEIGHT + 2
local CATEGORY_ART_BELOW = 8 -- the button art hangs below the button (Category-Background)
local CATEGORY_TOP = TOP + 8 + SEARCH_HEIGHT
-- Below the list: the performance button (PerformanceButton.lua).
local CATEGORY_BOTTOM = INSET + 40
-- The character picker grows with its text, up to where the window title starts; longer names
-- are cut off with "...". The menu grows with its widest row.
local PICKER_MIN_WIDTH, PICKER_MAX_WIDTH, PICKER_PADDING = 200, 270, 30
local MENU_MIN_WIDTH = 260
local MENU_MAX_ROWS = 16 -- more entries scroll (mouse wheel or the arrows)
local MENU_ARROW_SIZE = 16
local MENU_INDENT = 16 -- characters under their ruleset's header
local GOLD = "|cffffd100" -- gold, like the game's headers
-- The buttons beside the X ("Settings", "Coming next" and "Feedback"): an icon, with a tooltip.
local FRAME_BUTTON_WIDTH, FRAME_BUTTON_ICON = 24, 14
local FEEDBACK_ICON = "Interface\\AddOns\\Countless\\Media\\feedback"
local SETTINGS_ICON = "Interface\\AddOns\\Countless\\Media\\settings"
local PROFILE_ROWS, PROFILE_ROW_HEIGHT = 10, 18 -- more profiles scroll with the mouse wheel
local ADDRESS_HEIGHT = 22 -- the edit boxes: feedback addresses and the new profile's name
local CHILD_INDENT = 34 -- a character's row under an expanded stat
local TOOLTIP_TOP = 10 -- names shown in a "keyed" stat's tooltip
local GREY = "|cff888888"
-- Pale grey for side notes on the parchment (rulesets, realms, the empty summary tiles): the
-- darker GREY is hard to read there (owner, 2026-12-19).
local SOFT = "|cffd8d0c0"
-- Marks values from the game's own statistics: the World of Warcraft logo, 2:1 (in game, build 71427).
local GAME_ICON = "Interface\\Glues\\Common\\Glues-WoW-Logo"
local GAME_ICON_HEIGHT, GAME_ICON_WIDTH = 14, 28
local GAME_ICON_TEXT = "|T" .. GAME_ICON .. ":" .. GAME_ICON_HEIGHT .. ":" .. GAME_ICON_WIDTH .. "|t"

-- A character's name in its class colour, with its ruleset in pale grey: "Name Surname (Normal)".
-- nameOnly leaves the ruleset out (the picker button: the menu below it shows the ruleset).
local function CharacterName(key, nameOnly)
  local char = ns.LookupChar(key)
  if not char then
    return tostring(key)
  end
  local text = ns.ClassColored(char.name or key, char.class)
  if char.ruleset and not nameOnly then
    local ruleset = char.ruleset .. (char.ruleset == "Hardcore" and char.selfFound and ", Self-Found" or "")
    text = text .. " " .. SOFT .. "(" .. ruleset .. ")|r"
  end
  return text
end

-- The game's Achievements window art (Blizzard_AchievementUI), referenced by path.
local ART = "Interface\\AchievementFrame\\UI-Achievement-"
local STAT_BUTTONS = ART .. "Stat-Buttons" -- header banner and the two row stripes
local PLUS_MINUS = ART .. "PlusMinus"
-- Left of each stat row: the square with the star of a stat that's on the Dashboard.
local GUTTER = 20
local PAGE_SHIFT = 10 -- the stat rows' area starts this much left of the other pages
-- The game's menu arrow, after a search result's section title: a click opens it.
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"
local BACKGROUND_ATLAS = "UI-Background-Rock-Brown"

local inspectButton -- "Inspect target", at the top right
local window, scrollFrame, content, pickerButton, removeButton, menu, searchBox, summaryButton
local hardcoreButton -- the button after the real categories
local comingButton, feedbackButton, settingsButton -- the buttons beside the X
local frameButtons = {} -- all the buttons beside the X, from the X outwards
local summary -- the summary page: { frame, tagline, teaser, shift, tiles = { ... }, countsTitle, counts = { ... } }
local coming -- the "Coming next" page: { frame, scroll, list, headers, rows }
local feedback -- the "Feedback" page: { frame, texts, boxes }
local settings -- the "Settings" page, see CreateSettings
local RefreshSummary -- defined with the summary page, below
local RefreshSettings, LeaveSettings -- defined with the Settings page, below
local categoryButtons = {}
local lines = {} -- reused row frames on the right
local menuButtons = {} -- reused entries of the character menu
local menuEntries, menuOffset = {}, 0 -- the menu's entries, and how many are scrolled past
local categoryList -- the scroll frame holding the category buttons
local refreshLoop = 0 -- bumped on every show, so only the newest refresh loop keeps running

-- What's shown. selectedChar: a key of CountlessDB.chars, or false for all characters.
-- selectedCategory: an index into categories, SUMMARY for the summary page, COMING for the
-- "Coming next" page or SETTINGS for the Settings page.
local SUMMARY = 0
local COMING = -1
local SETTINGS = -2
local HARDCORE = -3 -- the Hardcore page: it lists stats of other categories again
ns.PERFORMANCE_PAGE = -4 -- the Performance page, opened by the button below the categories
ns.FEEDBACK_PAGE = -5
local selectedChar, selectedCategory
local removeArmed = false
local expanded = {} -- [metric id] = true while its per-character rows are shown
local searchText = "" -- lowercased and trimmed; "" when not searching

-- Categories in the order of ns.METRICS, each with its sections and metrics in order.
local function BuildCategories()
  local categories, byName = {}, {}
  for _, metric in ipairs(ns.METRICS) do
    -- Hardcore and Performance have pages of their own, not a place in the list.
    if metric.category ~= "Hardcore" and metric.category ~= "Performance" then
      local category = byName[metric.category]
      if not category then
        category = { name = metric.category, sections = {}, byName = {} }
        byName[metric.category] = category
        categories[#categories + 1] = category
      end
      -- By name: the game's statistics come after all the others.
      local section = category.byName[metric.section]
      if not section then
        section = { name = metric.section, metrics = {} }
        category.byName[metric.section] = section
        category.sections[#category.sections + 1] = section
      end
      section.metrics[#section.metrics + 1] = metric
    end
  end
  return categories
end

local categories
-- PageOf(categoryName): the page a category's sections are on (a selectedCategory), or nil if
-- it can't be opened now.
local PageOf

local function CharKey()
  if selectedChar == false then
    return nil
  end
  return selectedChar
end

-- Whether a stat has a value for a character (charKey nil: any character): the game has one,
-- or Countless has started counting it (then a missing count is 0). Without one it shows "--".
function ns.HasValue(charKey, metric, value)
  if value ~= nil then
    return true
  end
  -- No total for all characters, but a character may have a value: "per character".
  if metric.kind == "none" and charKey == nil then
    return select(3, ns.GetStat(nil, metric.id)) == true
  end
  if metric.gameOnly or metric.noZero then
    return false
  end
  return ns.GetSince(charKey, metric.id) ~= nil
end

-- Whether a stat's row shows 0 ("Hide stats that are 0"). "--", "per character" and a "top" stat's
-- name aren't 0.
function ns.IsZero(metric, value, noValue)
  if noValue or metric.top or metric.format == "luck" -- "Cursed (0)" is not a zero
    or (value == nil and (metric.gameOnly or metric.kind == "none")) then
    return false
  end
  if type(value) == "table" then
    for _, count in pairs(value) do
      if not metric.total or count ~= 0 then
        return false
      end
    end
    return true
  end
  -- As shown, rounded: whole numbers, or one decimal.
  return (value or 0) < (metric.format == "decimal" and 0.05 or 0.5)
end

-- The name with the biggest count (ties: the first key, as in the tooltip's list), or nil.
local function Biggest(counts)
  local best
  for name, count in pairs(counts) do
    if not best or count > counts[best] or (count == counts[best] and name < best) then
      best = name
    end
  end
  return best
end

-- KB as "812 KB" or "5.9 MB".
function ns.FormatMemory(value)
  local kb = math.floor(value + 0.5)
  return kb < 1024 and ns.FormatNumber(kb) .. " KB" or string.format("%.1f MB", value / 1024)
end

-- The text shown for a stat's value. noValue: show "--" (see ns.HasValue).
function ns.FormatStat(metric, value, holder, noValue, gameName)
  if value == nil then
    if metric.kind == "none" and noValue == false then
      return SOFT .. "per character|r"
    end
    if metric.gameOnly or noValue then
      return GREY .. "--|r" -- like the game: no value (yet)
    end
    value = metric.kind == "keyed" and {} or 0
  end
  local text
  if metric.top then
    local name = Biggest(value)
    if not name then
      return GREY .. "--|r" -- nothing made yet
    end
    text = metric.nameFormat(name) .. " (" .. ns.FormatNumber(value[name]) .. ")"
  elseif metric.total then
    local sum = 0
    for _, count in pairs(value) do
      sum = sum + count
    end
    text = ns.FormatNumber(sum)
  elseif metric.kind == "keyed" then
    text = ns.FormatNumber(ns.CountKeys(value))
  elseif metric.format == "money" then
    text = ns.FormatCoins(value)
  elseif metric.format == "time" then
    text = ns.FormatDuration(value)
  elseif metric.format == "distance" then
    text = ns.FormatNumber(math.floor(value + 0.5)) .. " yd"
  elseif metric.format == "luck" then
    text = (value > 50 and "Blessed" or "Cursed") .. " (" .. math.floor(value + 0.5) .. ")"
  elseif metric.format == "ms" then
    if value > 0 and value < 0.0005 then
      text = "<0.001 ms"
    else
      text = string.format(value < 0.9995 and "%.3f ms" or "%.1f ms", value)
    end
  elseif metric.format == "fps" then
    text = ns.FormatNumber(math.floor(value + 0.5))
  elseif metric.format == "ping" then
    text = ns.FormatNumber(math.floor(value + 0.5)) .. " ms"
  elseif metric.format == "memory" then
    text = ns.FormatMemory(value)
  elseif metric.format == "memoryOfAll" then
    -- "2.0 MB of 454 MB", the total in whole MB as the game's memory is big enough for that.
    local all = value < 10240 and ns.FormatMemory(value) or ns.FormatNumber(math.floor(value / 1024 + 0.5)) .. " MB"
    text = ns.FormatMemory(ns.MemoryInUse() or 0) .. " of " .. all
  elseif metric.format == "percent" then
    text = ns.FormatNumber(value) .. "%"
  elseif metric.format == "decimal" then
    text = string.format("%.1f", value)
  else
    text = ns.FormatNumber(value)
  end
  if gameName then
    text = text .. " (" .. gameName .. ")"
  end
  if holder then
    text = text .. " " .. SOFT .. "(" .. holder .. ")|r"
  end
  return text
end

-- Summary page ---------------------------------------------------------------------------

-- The stats the summary shows, chosen by the player (right-click a stat), saved in the profile.
-- There are two sets: your own, and one for players you inspect, which can only hold stats the
-- game has for them (ns.IsInspectable). Until the player changes a set, its default. Unknown
-- IDs (a metric removed later) are skipped.
local SUMMARY_MAX = 8
local SUMMARY_SETS = {
  own = {
    setting = "summary",
    default = {
      "sessionTime", "levelUps", "questsCompleted", "deaths", "zones", "fights", "mostMoney", "jumps",
    },
  },
  inspect = {
    setting = "inspectSummary",
    default = {
      "kills", "deaths", "questsCompleted", "mostMoney", "killingBlows", "bossKills", "flights", "hearthstones",
    },
  },
}

-- The chosen metric IDs (a list, in order), for inspected players if inspect. Never nil.
function ns.SummaryIDs(inspect)
  local set = SUMMARY_SETS[inspect and "inspect" or "own"]
  return ns.Profile()[set.setting] or set.default
end

local function Inspecting()
  return selectedChar == ns.COMPARED_KEY
end

local function SummaryIndex(id)
  for i, chosen in ipairs(ns.SummaryIDs(Inspecting())) do
    if chosen == id then
      return i
    end
  end
end

-- A set's IDs in a new list, to change and save.
local function CopySummary(inspect)
  local ids = {}
  for _, chosen in ipairs(ns.SummaryIDs(inspect)) do
    -- Drop IDs of metrics that no longer exist (they'd take a place nobody can see), but keep
    -- Picks of WoW's own statistics while the game's list hasn't arrived.
    if ns.METRIC_BY_ID[chosen] or (chosen:match("^wow%d+$") and not ns.WowStatsListed()) then
      ids[#ids + 1] = chosen
    end
  end
  return ids
end

local function SaveSummary(ids, inspect)
  ns.Profile()[SUMMARY_SETS[inspect and "inspect" or "own"].setting] = ids
end

-- Swaps two stats of a set, or without a target moves the first one last.
function ns.MoveSummary(id, targetId, inspect)
  local ids = CopySummary(inspect)
  local from, to
  for i, chosen in ipairs(ids) do
    if chosen == id then
      from = i
    end
    if chosen == targetId then
      to = i
    end
  end
  -- Onto itself: nothing changes, so the default list isn't saved as the player's own.
  if not from or id == targetId or (targetId and not to) then
    return
  end
  if to then
    ids[from], ids[to] = ids[to], ids[from]
  else
    table.remove(ids, from)
    ids[#ids + 1] = id
  end
  SaveSummary(ids, inspect)
end

-- Adds a stat to a summary set, or removes it if it's there. Returns false if it's full.
function ns.ToggleSummary(id, inspect)
  local ids = CopySummary(inspect)
  local at
  for i, chosen in ipairs(ids) do
    if chosen == id then
      at = i
    end
  end
  if at then
    table.remove(ids, at)
  elseif #ids >= SUMMARY_MAX then
    return false
  elseif inspect and not (ns.METRIC_BY_ID[id] and ns.IsInspectable(ns.METRIC_BY_ID[id])) then
    return true -- nothing to add: the window doesn't show such a stat while inspecting
  else
    ids[#ids + 1] = id
  end
  SaveSummary(ids, inspect)
  return true
end

-- Whether a stat counts in "Countless in numbers": every one the window can show, so not one
-- that stays hidden until it has a value (onlyWithValue), and none of the performance numbers,
-- which aren't about playing.
function ns.IsCounted(metric)
  return metric.category ~= "Performance"
    and (not metric.onlyWithValue or select(3, ns.GetStat(nil, metric.id)) == true)
end

-- What a stat shows for a character (nil: all characters): "value", "zero" or "none" ("--").
function ns.Shows(metric, key)
  local value = ns.GetStat(key, metric.id)
  local noValue = not ns.HasValue(key, metric, value)
  if noValue or (metric.top and not (value and next(value))) then
    return "none"
  end
  return ns.IsZero(metric, value, noValue) and "zero" or "value"
end

-- Of the counted stats, how many show a value, 0 and "--" for all characters together. One with
-- no total ("per character") goes by the best that any character has.
function ns.ValueCounts()
  local counts = { value = 0, zero = 0, none = 0 }
  for _, metric in ipairs(ns.METRICS) do
    if ns.IsCounted(metric) then
      local shows
      if metric.kind == "none" and ns.GetStat(nil, metric.id) == nil then
        shows = "none"
        for key in pairs(CountlessDB.chars) do
          local own = ns.Shows(metric, key)
          if own == "value" or shows == "none" then
            shows = own
          end
        end
      else
        shows = ns.Shows(metric, nil)
      end
      counts[shows] = counts[shows] + 1
    end
  end
  return counts.value, counts.zero, counts.none
end

-- How many metrics there are: in total, counted by Countless itself, and with a value from
-- the game (its statistics, /played, the character's level). A metric can be both.
function ns.MetricCounts()
  local total, own, game = 0, 0, 0
  for _, metric in ipairs(ns.METRICS) do
    if ns.IsCounted(metric) then
      total = total + 1
      if not metric.gameOnly then
        own = own + 1
      end
      if metric.gameOnly or metric.game or metric.gameSource then
        game = game + 1
      end
    end
  end
  return total, own, game
end

-- Stat tooltips -------------------------------------------------------------------------------

-- In a block of its own: Lua allows a file 200 locals at a time, and this one is near it.
local ShowStatTooltip, ShowShareTooltip, HideTooltip
do
  local WHITE, GOLD_RGB, GREY_RGB = { 1, 1, 1 }, { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }
  local RED, GREEN = { 1, 0.3, 0.3 }, { 0, 1, 0 }

  -- A tooltip is a list of groups, each a list of lines, shown with an empty line between two
  -- groups. A group without lines is left out, with its empty line.
  local function Text(group, color, text, wrap)
    group[#group + 1] = { text = text, color = color, wrap = wrap }
  end

  -- A label on the left and its value on the right.
  local function Pair(group, color, label, value)
    group[#group + 1] = { text = label, color = color, value = value }
  end

  local function ShowGroups(owner, groups)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local added = false
    for _, group in ipairs(groups) do
      if #group > 0 then
        if added then
          GameTooltip:AddLine(" ")
        end
        added = true
        for _, l in ipairs(group) do
          local r, g, b = 1, 1, 1
          if l.color then
            r, g, b = l.color[1], l.color[2], l.color[3]
          end
          if l.value then
            GameTooltip:AddDoubleLine(l.text, l.value, r, g, b, 1, 1, 1)
          else
            GameTooltip:AddLine(l.text, r, g, b, l.wrap)
          end
        end
      end
    end
    GameTooltip:Show()
  end

  -- The stat's name (with whose it is) and, right under it, what it counts. A character's row
  -- only warns about the language: the stat's row above explains.
  local function TitleGroup(metric, line, inspecting)
    local group = {}
    Text(group, WHITE, metric.label)
    if line.charKey then
      Text(group, nil, CharacterName(line.charKey)) -- its own colour codes
    else
      if line.holder then
        Text(group, WHITE, "Character: " .. line.holder)
      end
      Text(group, GOLD_RGB, metric.about, true)
    end
    if metric.language == "english" and not ns.IsEnglishClient() then
      Text(group, RED, (inspecting and "Not read" or "Not counted")
        .. " in your game client's language: needs English", true)
    end
    return group
  end

  -- How much a worked-out number is worth (metric.basis), under the title.
  local function BasisGroup(metric, key)
    local group = {}
    local text = metric.basis and metric.basis(key)
    if text then
      Text(group, GREY_RGB, text, true)
    end
    return group
  end

  -- The biggest names of a "keyed" stat.
  local function ListGroup(metric, key)
    local group = {}
    if metric.kind ~= "keyed" then
      return group
    end
    local entries = {}
    for name, count in pairs(ns.GetStat(key, metric.id) or {}) do
      entries[#entries + 1] = { name = name, count = count }
    end
    table.sort(entries, function(a, b)
      if a.count ~= b.count then
        return a.count > b.count
      end
      return a.name < b.name
    end)
    for i = 1, math.min(TOOLTIP_TOP, #entries) do
      local count = metric.format == "time" and ns.FormatDuration(entries[i].count) or ns.FormatNumber(entries[i].count)
      local name = entries[i].name
      if type(metric.nameFormat) == "function" then
        name = metric.nameFormat(name)
      elseif metric.nameFormat then
        name = metric.nameFormat:format(name)
      end
      Pair(group, WHITE, name, count)
    end
    if #entries > TOOLTIP_TOP then
      Text(group, GREY_RGB, "and " .. (#entries - TOOLTIP_TOP) .. " more")
    end
    return group
  end

  -- Where the number comes from and since when.
  local function NumbersGroup(metric, key)
    local group = {}
    local value, _, fromGame, name = ns.GetStat(key, metric.id)
    if fromGame or metric.gameOnly then
      local source = "Lifetime, from " .. (metric.gameSource or "the game") .. " " .. GAME_ICON_TEXT
      Pair(group, GREY_RGB, source, fromGame and ns.FormatStat(metric, value, nil, false, name) or "no value yet")
    end
    if metric.gameOnly or metric.noSince then
      return group
    end
    local since, latest = ns.GetSince(key, metric.id)
    if since then
      if fromGame then
        Pair(group, GREY_RGB, "Counted by Countless", ns.FormatStat(metric, (ns.GetOwnStat(key, metric.id))))
      end
      Pair(group, GREY_RGB, "Counting since", ns.FormatDay(since))
      if latest and ns.FormatDay(latest) ~= ns.FormatDay(since) then
        Pair(group, GREY_RGB, "Some characters since", ns.FormatDay(latest))
      end
      local coverage = ns.GetCoverage(key, metric.id)
      if coverage then
        Pair(group, GREY_RGB, "Covers", ns.FormatCoverage(coverage) .. " of played time")
      end
    elseif not fromGame then
      Pair(group, GREY_RGB, "Counting since", "your next login")
    end
    return group
  end

  -- Another player: only the game's statistics, with yours to compare.
  local function CompareGroup(metric)
    local group = {}
    local value, _, _, name = ns.GetStat(ns.COMPARED_KEY, metric.id)
    Pair(group, GREY_RGB, CharacterName(ns.COMPARED_KEY, true) .. " " .. GAME_ICON_TEXT,
      value == nil and "no value" or ns.FormatStat(metric, value, nil, nil, name))
    local mine, _, mineFromGame, myName = ns.GetStat(ns.charKey, metric.id)
    Pair(group, GREY_RGB, "You" .. (mineFromGame and " " .. GAME_ICON_TEXT or ""),
      ns.FormatStat(metric, mine, nil, not ns.HasValue(ns.charKey, metric, mine), myName))
    return group
  end

  -- What isn't counted or may surprise, and what the client's language means for it.
  local function NoteGroup(metric)
    local group = {}
    if metric.note then
      Text(group, GREY_RGB, metric.note, true)
    end
    if metric.language == "english" and ns.IsEnglishClient() then
      Text(group, GREY_RGB, "Only works in an English game client.", true)
    elseif metric.named then
      Text(group, GREY_RGB, "The name is in your client's language.", true)
    elseif metric.language == "names" then
      Text(group, GREY_RGB, "Names are in your client's language. Switching language starts new entries.", true)
    end
    return group
  end

  local function ClickGroup(metric, line)
    local group = {}
    if line.isTile then
      Text(group, GREEN, "Drag to move it")
    end
    if line.isTile and ns.SourceHidden(metric) then
      Text(group, GREY, metric.category == "Performance" and "Hidden in Settings"
        or "Hidden from its category in Settings")
    elseif line.isTile then
      Text(group, GREEN, metric.category == "Performance" and "Click to open the Performance page"
        or "Click to open its category")
    elseif line.canExpand and metric.details then
      Text(group, GREEN, expanded[metric.id] and "Click to close" or "Click to open")
    elseif line.canExpand then
      Text(group, GREEN, expanded[metric.id] and "Click to hide the characters" or "Click to compare characters")
    end
    -- While inspecting, only stats the game has for that player go on the Dashboard.
    if not line.charKey and (not Inspecting() or ns.IsInspectable(metric)) then
      Text(group, GREEN, SummaryIndex(metric.id) and "Right-click to remove from the Dashboard"
        or "Right-click to show on the Dashboard")
    end
    return group
  end

  -- A row's or tile's tooltip: for the character the row shows (a per-character row), else the
  -- picker's.
  function ShowStatTooltip(line)
    local metric = line.metric
    if not metric then
      return
    end
    if line.detail then
      -- A row under an opened one: a number or range of /roll, a level. Without details of its
      -- own the row says it all.
      if not line.detail.tooltip then
        GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
        GameTooltip:Hide()
        return
      end
      local title, pairsGroup = {}, {}
      Text(title, WHITE, line.detail.label)
      for _, pair in ipairs(line.detail.tooltip) do
        Pair(pairsGroup, WHITE, pair[1], pair[2])
      end
      ShowGroups(line, { title, pairsGroup })
      return
    end
    local key = line.charKey or CharKey()
    if not line.charKey and metric.category == "Performance" then
      key = nil -- this computer's, also while another character or player is shown
    end
    if line.charKey then
      ShowGroups(line, {
        TitleGroup(metric, line),
        BasisGroup(metric, key),
        ListGroup(metric, key),
        NumbersGroup(metric, key),
      })
    elseif key == ns.COMPARED_KEY then
      ShowGroups(line, {
        TitleGroup(metric, line, true),
        ListGroup(metric, key),
        CompareGroup(metric),
        ClickGroup(metric, line),
      })
    else
      ShowGroups(line, {
        TitleGroup(metric, line),
        BasisGroup(metric, key),
        ListGroup(metric, key),
        NumbersGroup(metric, key),
        NoteGroup(metric),
        ClickGroup(metric, line),
      })
    end
  end

  function HideTooltip()
    GameTooltip:Hide()
  end

  function ShowShareTooltip(line)
    local title, times, notes = {}, {}, {}
    Text(title, WHITE, "Played time counted")
    Text(title, GOLD_RGB, "How much of the time played (/played) Countless has been loaded for.", true)
    Pair(times, GREY_RGB, "Counted by Countless", ns.FormatDuration(line.counted))
    Pair(times, GREY_RGB, "Played (/played)", ns.FormatDuration(line.played))
    if line.all then
      Text(notes, GREY_RGB, "Only characters you've logged in to with Countless, as of their last login.", true)
    end
    Text(notes, GREY_RGB, "Stats added later cover less: see each stat's tooltip.", true)
    ShowGroups(line, { title, times, notes })
  end
end

-- Stat rows -----------------------------------------------------------------------------------

-- Leaves the search and shows the section on its category's page, scrolled to it. A search can
-- show a few of a section's stats; the page shows the ones around them too.
local function OpenSection(link)
  local page = PageOf(link.category)
  if not page then
    return
  end
  ns.ClearSearch()
  if page == ns.PERFORMANCE_PAGE then
    ns.OpenPerformance()
  else
    selectedCategory = page
    ns.RefreshWindow()
  end
  local top = 0
  for i, line in ipairs(lines) do
    if line:IsShown() and not line.metric and line.title:GetText() == link.section then
      top = (i - 1) * ROW_HEIGHT
      break
    end
  end
  -- Not past the page's end. The scrollbar learns the new page's height a frame later, and
  -- would hold the scroll to the old one until then: set it again.
  local function Scroll()
    scrollFrame:SetVerticalScroll(math.max(0, math.min(top, content:GetHeight() - scrollFrame:GetHeight())))
  end
  Scroll()
  C_Timer.After(0, Scroll)
end

local function OnLineClick(line, button)
  if line.link then
    if button ~= "RightButton" then
      OpenSection(line.link)
    end
    return
  end
  if button == "RightButton" then
    if line.metric and not line.charKey and not line.detail then
      if ns.ToggleSummary(line.metric.id, Inspecting()) then
        ns.RefreshWindow()
      else
        ns.Print("The Dashboard shows at most " .. SUMMARY_MAX .. " stats. Right-click one there to remove it.")
      end
      if GameTooltip:IsOwned(line) then
        ShowStatTooltip(line)
      end
    end
    return
  end
  if line.canExpand then
    expanded[line.metric.id] = not expanded[line.metric.id] or nil
    ns.RefreshWindow()
    if GameTooltip:IsOwned(line) then
      ShowStatTooltip(line)
    end
  end
end

-- A texture from UI-Achievement-Stat-Buttons with the given texture coordinates.
local function StatButtonsTexture(line, left, right, top, bottom)
  local tex = line:CreateTexture(nil, "BACKGROUND")
  tex:SetTexture(STAT_BUTTONS)
  tex:SetTexCoord(left, right, top, bottom)
  return tex
end

-- Section header: the banner, as in the game's AchievementStatTemplate.
function ns.CreateBanner(line)
  line.bannerLeft = StatButtonsTexture(line, 0, 0.08984375, 0, 0.1796875)
  line.bannerLeft:SetSize(23, 23)
  line.bannerLeft:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, -1)
  line.bannerRight = StatButtonsTexture(line, 0.91015625, 1, 0, 0.1796875)
  line.bannerRight:SetSize(23, 23)
  line.bannerRight:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, -1)
  line.bannerMiddle = StatButtonsTexture(line, 0.08984375, 0.91015625, 0, 0.1796875)
  line.bannerMiddle:SetHeight(23)
  line.bannerMiddle:SetPoint("TOPLEFT", line.bannerLeft, "TOPRIGHT")
  line.bannerMiddle:SetPoint("TOPRIGHT", line.bannerRight, "TOPLEFT")
  line.title = line:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  line.title:SetPoint("CENTER", line, "CENTER", 0, 0)
end

local function Unpin(line)
  if line.metric then
    ns.ToggleSummary(line.metric.id, Inspecting())
    GameTooltip:Hide()
    ns.RefreshWindow()
  end
end

-- A row on the right: a section header (banner with a centred title), a stat (label left,
-- value right, +/- to expand), or one character's value under an expanded stat.
local function GetLine(i)
  local line = lines[i]
  if not line then
    line = CreateFrame("Button", nil, content)
    line:SetHeight(ROW_HEIGHT)
    line:SetPoint("TOPLEFT", content, "TOPLEFT", GUTTER, -(i - 1) * ROW_HEIGHT)
    line:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(i - 1) * ROW_HEIGHT)
    ns.CreateBanner(line)
    -- Stat row: a stripe, set per row (light or dark).
    line.stripe = line:CreateTexture(nil, "BACKGROUND")
    line.stripe:SetTexture(STAT_BUTTONS)
    line.stripe:SetAllPoints(line)
    -- Per-character row: a darker band; gold for the character being viewed.
    line.band = line:CreateTexture(nil, "BACKGROUND")
    line.band:SetAllPoints(line)
    line.toggle = line:CreateTexture(nil, "ARTWORK")
    line.toggle:SetTexture(PLUS_MINUS)
    line.toggle:SetSize(15, 15)
    line.toggle:SetPoint("LEFT", line, "LEFT", 5, 0)
    line.label = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    line.label:SetJustifyH("LEFT")
    line.label:SetWordWrap(false)
    line.value = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    line.value:SetPoint("RIGHT", line, "RIGHT", -8, 0)
    line.value:SetJustifyH("RIGHT")
    line.gameIcon = line:CreateTexture(nil, "OVERLAY")
    line.gameIcon:SetTexture(GAME_ICON)
    line.gameIcon:SetSize(GAME_ICON_WIDTH, GAME_ICON_HEIGHT)
    line.star = ns.CreatePin(line, Unpin)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- A search result's section title: an arrow after it, lit while hovered.
    line.arrow = line:CreateTexture(nil, "OVERLAY")
    line.arrow:SetTexture(ARROW)
    line.arrow:SetSize(16, 16)
    line.arrow:SetPoint("LEFT", line.title, "RIGHT", 2, 0)
    line.hover = line:CreateTexture(nil, "HIGHLIGHT")
    line.hover:SetAllPoints(line)
    line.hover:SetColorTexture(1, 0.82, 0, 0.2)
    line:SetScript("OnClick", OnLineClick)
    line:SetScript("OnEnter", function(self)
      if self.link then
        self.title:SetTextColor(1, 1, 1)
      else
        ShowStatTooltip(self)
      end
    end)
    line:SetScript("OnLeave", function(self)
      if self.link then
        self.title:SetTextColor(1, 0.82, 0)
      end
      HideTooltip()
    end)
    lines[i] = line
  end
  line:Show()
  return line
end

local function ShowBanner(line, shown)
  line.bannerLeft:SetShown(shown)
  line.bannerMiddle:SetShown(shown)
  line.bannerRight:SetShown(shown)
  line.title:SetShown(shown)
end

local function PlaceLabel(line, x)
  line.label:ClearAllPoints()
  line.label:SetPoint("LEFT", line, "LEFT", x, 0)
end

-- The game's logo marks a number from the game, and a stat only WoW counts also while it shows
-- "--": it fills in by itself.
local function ShowsLogo(metric, value, fromGame)
  return fromGame == true or (value == nil and metric.gameOnly == true)
end

-- Shows or hides a row's star (left of the row); the game's logo goes after the name.
local function SetStar(line, shown)
  line.star:SetShown(shown)
  line.gameIcon:ClearAllPoints()
  line.gameIcon:SetPoint("LEFT", line.label, "RIGHT", 4, 0)
end

-- The width a font string needs for its text on one line, or nil if the client can't say.
local function TextWidth(fontString)
  if not fontString then
    return nil
  end
  for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
    local width = fontString[method] and fontString[method](fontString)
    if type(width) == "number" and width > 0 then
      return width
    end
  end
  return nil
end

-- Cuts a row's name off with "..." where it would run into the value (the tooltip has it in full).
-- Call it once the texts and the logo are set. Returns false if the name was cut.
local function FitLabel(line, x)
  line.label:SetWidth(0) -- as wide as its text
  local label, value = TextWidth(line.label), TextWidth(line.value)
  if not (label and value) then
    return true
  end
  local room = content:GetWidth() - GUTTER - x - value - 16 -- 8 right of the value, 8 between the two
  if line.gameIcon:IsShown() then
    room = room - GAME_ICON_WIDTH - 4
  end
  if label <= room then
    return true
  end
  line.label:SetWidth(math.max(room, 40))
  return false
end

-- Makes a section header a link to its page (SetHeader undoes it: the row is reused).
local function SetLink(line, link)
  line.link = link
  line.arrow:Show()
  line.hover:Show()
  -- A row can turn into a link under the mouse, as a search is typed.
  line.title:SetTextColor(1, line:IsMouseOver() and 1 or 0.82, line:IsMouseOver() and 1 or 0)
end

local function SetHeader(line, text)
  line.link = nil
  line.arrow:Hide()
  line.hover:Hide()
  line.title:SetTextColor(1, 0.82, 0)
  line.metric, line.charKey, line.canExpand, line.viewed, line.detail = nil, nil, false, nil, nil
  ShowBanner(line, true)
  line.title:SetText(text)
  line.label:SetText("")
  line.value:SetText("")
  SetStar(line, false)
  line.gameIcon:Hide()
  line.stripe:Hide()
  line.band:Hide()
  line.toggle:Hide()
end

-- Every other row light, like the game's (UI-Achievement-Stat-Buttons stripes).
local function SetStripe(stripe, light)
  if light then
    stripe:SetTexCoord(0, 1, 0.1875, 0.3671875)
    stripe:SetBlendMode("BLEND")
    stripe:SetAlpha(1)
  else
    stripe:SetTexCoord(0, 1, 0.375, 0.5390625)
    stripe:SetBlendMode("ADD")
    stripe:SetAlpha(0.5)
  end
  stripe:Show()
end

-- A line of pale text in the middle, when there are no rows to show.
local function SetMessage(line, text)
  SetHeader(line, SOFT .. text .. "|r")
  ShowBanner(line, false)
  line.title:Show()
end

local function SetStat(line, metric, light, canExpand, value, holder, fromGame, noValue, name)
  line.link = nil
  line.arrow:Hide()
  line.hover:Hide()
  line.metric, line.charKey, line.canExpand, line.viewed, line.detail = metric, nil, canExpand, nil, nil
  line.holder = nil
  ShowBanner(line, false)
  line.band:Hide()
  SetStripe(line.stripe, light)
  local x = canExpand and 24 or 8
  PlaceLabel(line, x)
  if canExpand then
    -- Plus to expand, minus to collapse (UI-Achievement-PlusMinus).
    if expanded[metric.id] then
      line.toggle:SetTexCoord(0.5, 1, 0, 0.25)
    else
      line.toggle:SetTexCoord(0, 0.5, 0, 0.25)
    end
    line.toggle:Show()
  else
    line.toggle:Hide()
  end
  line.label:SetText(metric.label)
  line.value:SetText(ns.FormatStat(metric, value, holder, noValue, name))
  SetStar(line, SummaryIndex(metric.id) ~= nil)
  line.gameIcon:SetShown(ShowsLogo(metric, value, fromGame))
  if not FitLabel(line, x) and holder then
    -- No room for whose record it is: the tooltip says it instead.
    line.holder = holder
    line.value:SetText(ns.FormatStat(metric, value, nil, noValue, name))
    FitLabel(line, x)
  end
end

local function SetCharacterLine(line, metric, entry)
  line.link = nil
  line.arrow:Hide()
  line.hover:Hide()
  line.metric, line.charKey, line.canExpand, line.detail = metric, entry.key, false, nil
  ShowBanner(line, false)
  line.stripe:Hide()
  line.toggle:Hide()
  -- The Performance page looks the same whoever is picked.
  line.viewed = entry.key == selectedChar and metric.category ~= "Performance"
  if line.viewed then
    line.band:SetColorTexture(1, 0.82, 0, 0.3)
  else
    line.band:SetColorTexture(0, 0, 0, 0.35)
  end
  line.band:Show()
  PlaceLabel(line, CHILD_INDENT)
  line.label:SetText(entry.name)
  line.value:SetText(ns.FormatStat(metric, entry.value, nil, entry.noValue, entry.valueName))
  SetStar(line, false)
  line.gameIcon:SetShown(ShowsLogo(metric, entry.value, entry.fromGame))
  FitLabel(line, CHILD_INDENT)
end

-- One of a metric's own rows (a rolled number, a level, a death, a spell), indented like a character's row.
local function SetDetailLine(line, metric, detail)
  line.link = nil
  line.arrow:Hide()
  line.hover:Hide()
  line.metric, line.charKey, line.canExpand, line.viewed, line.detail = metric, nil, false, nil, detail
  ShowBanner(line, false)
  line.stripe:Hide()
  line.toggle:Hide()
  line.band:SetColorTexture(0, 0, 0, 0.35)
  line.band:Show()
  PlaceLabel(line, CHILD_INDENT)
  line.label:SetText(detail.label)
  line.value:SetText(detail.value)
  SetStar(line, false)
  line.gameIcon:Hide()
  FitLabel(line, CHILD_INDENT)
end

-- A value's place in the per-character list: bigger first, no value last.
local function SortValue(metric, value)
  if value == nil then
    return -math.huge
  elseif metric.kind == "keyed" then
    return ns.CountKeys(value)
  end
  return value
end

-- Characters that share their name and realm with another: shown with their level too, so
-- they can be told apart. Returns { [key] = true }.
local function Namesakes()
  local byName, namesakes = {}, {}
  for key, char in pairs(CountlessDB.chars) do
    local id = (char.name or key) .. "-" .. (char.realm or "") .. "-" .. (char.ruleset or "")
    if byName[id] then
      namesakes[byName[id]], namesakes[key] = true, true
    end
    byName[id] = key
  end
  return namesakes
end

-- Orders character keys by name, then ruleset, then realm, then key.
local function ByName(a, b)
  local ca, cb = CountlessDB.chars[a], CountlessDB.chars[b]
  local na, nb = ca.name or a, cb.name or b
  if na ~= nb then
    return na < nb
  end
  local sa, sb = ca.ruleset or "", cb.ruleset or ""
  if sa ~= sb then
    return sa < sb
  end
  local ra, rb = ca.realm or "", cb.realm or ""
  if ra ~= rb then
    return ra < rb
  end
  return a < b
end

-- Every character's value for a metric, biggest first, then by name.
local function CharacterEntries(metric)
  local realm = ns.char and ns.char.realm
  local namesakes = Namesakes()
  local entries = {}
  for key, char in pairs(CountlessDB.chars) do
    local value, _, fromGame, valueName = ns.GetStat(key, metric.id)
    local name = CharacterName(key)
    local details = {}
    if char.realm and char.realm ~= realm then
      details[#details + 1] = char.realm
    end
    if namesakes[key] and char.level then
      details[#details + 1] = "level " .. char.level
    end
    if #details > 0 then
      name = name .. " " .. SOFT .. table.concat(details, ", ") .. "|r"
    end
    entries[#entries + 1] = {
      key = key,
      sortName = char.name or key,
      name = name,
      value = value,
      valueName = valueName,
      fromGame = fromGame,
      noValue = not ns.HasValue(key, metric, value),
      order = SortValue(metric, value),
    }
  end
  table.sort(entries, function(a, b)
    if a.order ~= b.order then
      return a.order > b.order
    end
    if a.sortName ~= b.sortName then
      return a.sortName < b.sortName
    end
    return a.key < b.key
  end)
  return entries
end

local function CountCharacters()
  local n = 0
  for _ in pairs(CountlessDB.chars) do
    n = n + 1
  end
  return n
end

-- Whether a Settings checkbox hides this stat by where its number comes from. It's fixed per stat:
-- one with the game's number is WoW's, also when Countless counts it too. Never while inspecting
-- (everything there is WoW's). Both ticked (an edited profile) counts as neither.
function ns.SourceHidden(metric)
  local profile = ns.Profile()
  if metric.category == "Performance" then
    return profile.hidePerformance and true or false -- its own checkbox, and only that
  end
  if Inspecting() or (profile.hideWow and profile.hideOwn) then
    return false
  end
  local fromWow = metric.gameOnly or metric.game or metric.gameSource
  if fromWow then
    return profile.hideWow and true or false
  end
  return profile.hideOwn and true or false
end

-- Whether a stat has a row at all. While inspecting, only the ones the game has for other players.
function ns.Offered(metric)
  if metric.category == "Performance" then
    return true -- about this computer, also while inspecting
  end
  if Inspecting() then
    return ns.IsInspectable(metric)
      and (not metric.onlyWithValue or ns.GetStat(ns.COMPARED_KEY, metric.id) ~= nil)
  end
  return not metric.onlyWithValue or select(3, ns.GetStat(nil, metric.id)) == true
end

local function Visible(metric)
  return ns.Offered(metric) and not ns.SourceHidden(metric)
end

local function HasVisible(category)
  for _, section in ipairs(category.sections) do
    for _, metric in ipairs(section.metrics) do
      if Visible(metric) then
        return true
      end
    end
  end
  return false
end

-- Every section with a match for the text (lowercased) in any category, all of a section's stats
-- when its section or category name matches; each knows where it is, for the link to its page.
-- Also returns whether a Settings checkbox hides a match.
local function SearchSections(text)
  local function Matches(name)
    return name ~= nil and name:lower():find(text, 1, true) ~= nil
  end
  local shown, searched = {}, {}
  local hidden = false -- a match that a Settings checkbox hides
  for i, category in ipairs(categories) do
    searched[i] = category
  end
  searched[#searched + 1] = select(2, ns.HardcorePage())
  searched[#searched + 1] = ns.PerformancePage()
  for _, category in ipairs(searched) do
    local categoryMatches = Matches(category.name)
    for _, section in ipairs(category.sections) do
      local sectionMatches = categoryMatches or Matches(section.name)
      local metrics = {}
      for _, metric in ipairs(section.metrics) do
        if ns.Offered(metric) and (sectionMatches or Matches(metric.label)) then
          if ns.SourceHidden(metric) then
            hidden = true
          else
            metrics[#metrics + 1] = metric
          end
        end
      end
      if #metrics > 0 then
        shown[#shown + 1] = {
          name = category.name .. ": " .. section.name,
          metrics = metrics,
          category = category.name,
          section = section.name,
        }
      end
    end
  end
  return shown, hidden
end

function PageOf(categoryName)
  if categoryName == "Hardcore" then
    return ns.HardcoreShown() and HARDCORE or nil
  end
  if categoryName == "Performance" then
    return ns.PERFORMANCE_PAGE
  end
  for i, category in ipairs(categories) do
    if category.name == categoryName then
      return i
    end
  end
end

-- The sections to show: the selected category's, or while searching, the matches.
local function ShownSections()
  if searchText ~= "" then
    return SearchSections(searchText)
  end
  local shown = {}
  local category = selectedCategory == HARDCORE and ns.HardcorePage()
    or selectedCategory == ns.PERFORMANCE_PAGE and ns.PerformancePage() or categories[selectedCategory]
  -- All characters: only what's Hardcore's own, or normal characters' numbers would be mixed in.
  local ownOnly = selectedCategory == HARDCORE and CharKey() == nil
  for _, section in ipairs(category.sections) do
    local metrics = {}
    for _, metric in ipairs(section.metrics) do
      if Visible(metric) and (not ownOnly or metric.category == "Hardcore") then
        metrics[#metrics + 1] = metric
      end
    end
    if #metrics > 0 then
      shown[#shown + 1] = { name = section.name, metrics = metrics }
    end
  end
  return shown
end

local function RefreshStats()
  local hideEmpty, hideZero = ns.Profile().hideEmpty, ns.Profile().hideZero
  local zeroHidden = false
  local key = CharKey()
  -- With one character there's nothing to compare.
  local several = CountCharacters() > 1
  local canExpand = several and key ~= ns.COMPARED_KEY
  local n = 0
  local sections, hidden = ShownSections()
  for _, section in ipairs(sections) do
    local shownInSection = 0
    for _, metric in ipairs(section.metrics) do
      -- Performance: this computer's, whoever is shown, and never hidden for having no value.
      local performance = metric.category == "Performance"
      local rowKey, expandable, hide, noZeros = key, canExpand, hideEmpty, hideZero
      if performance then
        rowKey, expandable, hide, noZeros = nil, several and not metric.live, false, false
      end
      local value, holder, fromGame, name = ns.GetStat(rowKey, metric.id)
      local noValue = not ns.HasValue(rowKey, metric, value)
      local zero = noZeros and ns.IsZero(metric, value, noValue)
      zeroHidden = zeroHidden or zero
      if not (hide and noValue or zero) then
        if shownInSection == 0 then
          n = n + 1
          SetHeader(GetLine(n), section.name)
          if section.category and PageOf(section.category) then
            SetLink(GetLine(n), section)
          end
        end
        shownInSection = shownInSection + 1
        n = n + 1
        if metric.details then
          local canOpen = value ~= nil and value ~= 0
          SetStat(GetLine(n), metric, shownInSection % 2 == 1, canOpen, value, holder, fromGame, noValue, name)
          -- Built only for an open row: this runs every second while the window is open.
          if canOpen and expanded[metric.id] then
            for _, detail in ipairs(metric.details(ns.GetRolls(key), key)) do
              n = n + 1
              SetDetailLine(GetLine(n), metric, detail)
            end
          end
        else
          SetStat(GetLine(n), metric, shownInSection % 2 == 1, expandable, value, holder, fromGame, noValue, name)
        end
        if expandable and expanded[metric.id] and not metric.details then
          for _, entry in ipairs(CharacterEntries(metric)) do
            if not (hide and entry.noValue or noZeros and ns.IsZero(metric, entry.value, entry.noValue)) then
              n = n + 1
              SetCharacterLine(GetLine(n), metric, entry)
            end
          end
        end
      end
    end
  end
  if n == 0 then
    n = 1
    local message = "No stats with a value yet"
    if zeroHidden then
      message = searchText ~= "" and "Matching stats are hidden in Settings" or "These stats are hidden in Settings"
    elseif searchText ~= "" then
      message = #sections > 0 and "No matching stats have a value yet"
        or hidden and "Matching stats are hidden in Settings"
        or "No stats match"
    end
    SetMessage(GetLine(1), message)
  end
  for i = n + 1, #lines do
    lines[i]:Hide()
    lines[i].link = nil
    lines[i].metric, lines[i].charKey, lines[i].canExpand, lines[i].detail = nil, nil, false, nil
  end
  content:SetHeight(math.max(1, n * ROW_HEIGHT))
end

-- Sets the picker's text and fits the button to it (see PICKER_MAX_WIDTH).
local function SetPickerText(text)
  pickerButton:SetText(text)
  local fontString = pickerButton:GetFontString()
  local needed = TextWidth(fontString)
  if not needed then
    return
  end
  local width = math.min(PICKER_MAX_WIDTH, math.max(PICKER_MIN_WIDTH, needed + PICKER_PADDING))
  pickerButton:SetWidth(width)
  fontString:SetWidth(width - PICKER_PADDING + 10)
  fontString:SetWordWrap(false)
end

-- Greys a category button out (it does nothing when clicked), or puts it back.
local function SetUnavailable(button, unavailable)
  button.unavailable = unavailable
  button.background:SetAlpha(unavailable and 0.45 or 1)
  button.highlight:SetAlpha(unavailable and 0 or 1)
  if unavailable then
    button.text:SetTextColor(0.5, 0.5, 0.5)
  else
    button.text:SetTextColor(1, 0.82, 0) -- GameFontNormal's gold
  end
end

-- Whether the target is a player you could inspect (/cl inspect checks the rest).
local function CanInspectTarget()
  return UnitExists("target") and UnitIsPlayer("target") and not UnitIsUnit("target", "player") and true or false
end

-- Greys "Inspect target" without a player to inspect, and puts it next to the Remove button
-- when that one shows.
local function RefreshInspectButton()
  inspectButton:SetEnabled(CanInspectTarget())
  inspectButton:ClearAllPoints()
  if removeButton:IsShown() then
    inspectButton:SetPoint("RIGHT", removeButton, "LEFT", -4, 0)
  else
    inspectButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -INSET - 8, -35)
  end
end

-- The Hardcore page needs a character to show and a stat the checkboxes leave.
function ns.HardcoreShown()
  return ns.HardcoreAvailable(CharKey(), Inspecting()) and HasVisible((ns.HardcorePage()))
end

-- Why a greyed category has nothing.
function ns.NothingHereText()
  return Inspecting() and "The game has no statistics here for other players." or "Its stats are hidden in Settings."
end

local function RefreshHeader()
  local text
  if selectedChar == false then
    text = "All characters"
  else
    text = ns.LookupChar(selectedChar) and CharacterName(selectedChar, true) or "?"
    if selectedChar == ns.COMPARED_KEY then
      text = "Inspecting: " .. text
    end
  end
  SetPickerText(text)
  removeButton:SetShown(selectedChar ~= false and selectedChar ~= ns.charKey)
  if selectedChar == ns.COMPARED_KEY then
    removeButton:SetText("Stop inspecting")
  else
    removeButton:SetText(removeArmed and "Click again to remove" or "Remove character")
  end
  RefreshInspectButton()
  -- While searching, the results come from every category: none is lit.
  for i = 1, #categories do
    local button = categoryButtons[i]
    SetUnavailable(button, not HasVisible(categories[i]))
    button.selected:SetShown(searchText == "" and i == selectedCategory)
  end
  summaryButton.selected:SetShown(searchText == "" and selectedCategory == SUMMARY)
  SetUnavailable(hardcoreButton, not ns.HardcoreShown())
  hardcoreButton.selected:SetShown(searchText == "" and selectedCategory == HARDCORE)
end

-- Redraws everything shown. Also adds the session time so far, so time stats are current.
function ns.RefreshWindow()
  if not (window and window:IsShown()) then
    return
  end
  if selectedChar and not ns.LookupChar(selectedChar) then
    selectedChar = ns.charKey or false
  end
  ns.FlushSession()
  if selectedCategory > SUMMARY and not (categories[selectedCategory] and HasVisible(categories[selectedCategory])) then
    selectedCategory = SUMMARY -- a category with nothing to show for an inspected player
  elseif selectedCategory == HARDCORE and not ns.HardcoreShown() then
    selectedCategory = SUMMARY
  elseif selectedCategory == ns.PERFORMANCE_PAGE and ns.PerformanceHidden() then
    selectedCategory = SUMMARY
  end
  -- After Settings or a profile switch may have hidden or shown it.
  ns.StartPerformanceSampling()
  ns.RefreshPerformanceButton()
  RefreshHeader()
  -- Exactly one of the summary, the "Coming next" page, Settings and the stats is shown; a
  -- search always shows stats.
  local onSummary = searchText == "" and selectedCategory == SUMMARY
  local onComing = searchText == "" and selectedCategory == COMING
  summary.frame:SetShown(onSummary)
  coming.frame:SetShown(onComing)
  local onSettings = searchText == "" and selectedCategory == SETTINGS
  settings.frame:SetShown(onSettings)
  local onFeedback = searchText == "" and selectedCategory == ns.FEEDBACK_PAGE
  feedback.frame:SetShown(onFeedback)
  scrollFrame:SetShown(not onSummary and not onComing and not onSettings and not onFeedback)
  if onSummary then
    RefreshSummary()
  elseif onSettings then
    RefreshSettings()
  elseif not onComing and not onFeedback then
    RefreshStats()
  end
end

-- Summary page: big tiles ------------------------------------------------------------------

local TILE_COLUMNS, TILE_HEIGHT, TILE_GAP = 2, 58, 8
local COUNT_HEIGHT = 64
local SHARE_HEIGHT = 30 -- the box under the counts (room for two lines of text): the share of played time counted
local TEASER_SHIFT = 32 -- how far the tiles and counts move down for the Hardcore teaser line

-- The first font object the client has, so a missing one falls back instead of erroring.
local function FontObject(...)
  for i = 1, select("#", ...) do
    local name = select(i, ...)
    if _G[name] then
      return name
    end
  end
end

-- A dark box with a thin gold edge, the parchment of the game's achievement buttons inside.
local function Box(parent)
  local box = CreateFrame("Button", nil, parent)
  local edge = box:CreateTexture(nil, "BACKGROUND", nil, -2)
  edge:SetAllPoints(box)
  edge:SetColorTexture(0.6, 0.45, 0.15, 0.9)
  local fill = box:CreateTexture(nil, "BACKGROUND", nil, -1)
  fill:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
  fill:SetColorTexture(0.08, 0.06, 0.04, 0.92)
  local parchment = box:CreateTexture(nil, "BACKGROUND")
  parchment:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
  parchment:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
  parchment:SetTexture(ART .. "Parchment-Horizontal")
  parchment:SetAlpha(0.25)
  local highlight = box:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints(box)
  highlight:SetColorTexture(1, 0.82, 0, 0.08)
  box.value = box:CreateFontString(nil, "OVERLAY", FontObject("GameFontHighlightHuge", "GameFontHighlightLarge",
    "GameFontNormalLarge"))
  box.label = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  return box
end

local function OnTileClick(tile, button)
  summary.picker:Hide()
  if not tile.metric then
    menu:Hide()
    GameTooltip:Hide()
    summary.picker.Open()
    return
  end
  if button == "RightButton" then
    ns.ToggleSummary(tile.metric.id, Inspecting())
    GameTooltip:Hide()
    ns.RefreshWindow()
    return
  end
  -- Left-click: open the stat's category, unless a Settings checkbox hides the stat there.
  if ns.SourceHidden(tile.metric) then
    return
  end
  if tile.metric.category == "Performance" then
    ns.OpenPerformance()
    return
  end
  if tile.metric.category == "Hardcore" and ns.HardcoreAvailable(CharKey(), Inspecting()) then
    selectedCategory = HARDCORE
    scrollFrame:SetVerticalScroll(0)
    ns.RefreshWindow()
    return
  end
  for i, category in ipairs(categories) do
    if category.name == tile.metric.category then
      selectedCategory = i
      scrollFrame:SetVerticalScroll(0)
      ns.RefreshWindow()
      return
    end
  end
end

-- Drag a tile onto another and the two swap places; onto an empty one, it moves last;
-- anywhere else, nothing changes. A tile registers the drag, so the window doesn't move.
local function OnTileDragStart(tile)
  summary.picker:Hide()
  if tile.metric then
    summary.dragged = tile.metric.id
    tile:SetAlpha(0.4)
    GameTooltip:Hide()
  end
end

local function OnTileDragStop()
  local id = summary.dragged
  summary.dragged = nil
  if not id then
    return
  end
  for _, target in ipairs(summary.tiles) do
    if target:IsMouseOver() then
      ns.MoveSummary(id, target.metric and target.metric.id, Inspecting())
      break
    end
  end
  ns.RefreshWindow()
end

local function ShowTileTooltip(tile)
  if tile.metric then
    ShowStatTooltip(tile)
    return
  end
  if tile.info then
    GameTooltip:SetOwner(tile, "ANCHOR_RIGHT")
    GameTooltip:AddLine(tile.label:GetText(), 1, 1, 1)
    GameTooltip:AddLine(tile.info, 1, 0.82, 0, true)
    for _, pair in ipairs(tile.pairs or {}) do
      GameTooltip:AddDoubleLine(pair[1], pair[2], 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
  end
end

-- A page that isn't stat rows (the Dashboard, Settings...): where the rows are, less the
-- squares left of them. Returns its width, set explicitly, unlike the anchored frame.
local function PlacePage(frame)
  frame:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", PAGE_SHIFT, 0)
  frame:SetPoint("BOTTOMRIGHT", scrollFrame, "BOTTOMRIGHT", 0, 0)
  return content:GetWidth() - PAGE_SHIFT
end

local function CreateSummary()
  -- Money is long (three numbers and three coins), so its tiles use a smaller font.
  local valueFont = FontObject("GameFontHighlightHuge", "GameFontHighlightLarge", "GameFontNormalLarge")
  local moneyFont = FontObject("GameFontHighlightLarge", "GameFontNormalLarge")
  local frame = CreateFrame("Frame", nil, window)
  local width = PlacePage(frame)
  summary = { frame = frame, tiles = {}, counts = {} }

  local tagline = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  tagline:SetPoint("TOP", frame, "TOP", 0, -6)
  tagline:SetText("How many times did I...?")
  summary.tagline = tagline
  summary.shift = 0

  -- The Hardcore teaser, under the tagline; the tiles move down while it shows.
  local teaser = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  teaser:SetPoint("TOP", tagline, "BOTTOM", 0, -4)
  teaser:SetWidth(width - 16)
  teaser:SetText("")
  teaser:Hide()
  summary.teaser = teaser

  local tileWidth = (width - TILE_GAP * (TILE_COLUMNS + 1)) / TILE_COLUMNS
  for i = 1, SUMMARY_MAX do
    local tile = Box(frame)
    local column, row = (i - 1) % TILE_COLUMNS, math.floor((i - 1) / TILE_COLUMNS)
    tile:SetSize(tileWidth, TILE_HEIGHT)
    tile.valueFont, tile.moneyFont = valueFont, moneyFont
    tile.isTile = true
    tile.x, tile.y = TILE_GAP + column * (tileWidth + TILE_GAP), -34 - row * (TILE_HEIGHT + TILE_GAP)
    tile:SetPoint("TOPLEFT", frame, "TOPLEFT", tile.x, tile.y)
    tile.value:SetPoint("TOP", tile, "TOP", 0, -8)
    tile.value:SetWidth(tileWidth - 2 * (GAME_ICON_WIDTH + 4)) -- clear of the game's logo in the corner
    tile.value:SetWordWrap(false)
    tile.label:SetPoint("BOTTOM", tile, "BOTTOM", 0, 8)
    tile.label:SetWidth(tileWidth - 34)
    tile.label:SetWordWrap(false)
    tile.gameIcon = tile:CreateTexture(nil, "OVERLAY")
    tile.gameIcon:SetTexture(GAME_ICON)
    tile.gameIcon:SetSize(GAME_ICON_WIDTH, GAME_ICON_HEIGHT)
    tile.gameIcon:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -4, -4)
    tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tile:SetScript("OnClick", OnTileClick)
    tile:RegisterForDrag("LeftButton")
    tile:SetScript("OnDragStart", OnTileDragStart)
    tile:SetScript("OnDragStop", OnTileDragStop)
    tile:SetScript("OnEnter", ShowTileTooltip)
    tile:SetScript("OnLeave", HideTooltip)
    summary.tiles[i] = tile
  end

  local rows = math.ceil(SUMMARY_MAX / TILE_COLUMNS)
  local countsTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge") -- like the tagline
  countsTitle.y = -34 - rows * (TILE_HEIGHT + TILE_GAP) - 2
  countsTitle:SetPoint("TOP", frame, "TOP", 0, countsTitle.y)
  countsTitle:SetText("Countless in numbers")
  summary.countsTitle = countsTitle
  local countsTop = -34 - rows * (TILE_HEIGHT + TILE_GAP) - 22
  local countWidth = (width - TILE_GAP * 5) / 4
  local countInfo = {
    { "Unique stats counted", "Every stat Countless shows, its own and the game's." },
    { "Counted by Countless", "Stats Countless counts itself. Some also have a lifetime number from the game." },
    { "From World of Warcraft", "Stats with a number from the game itself (its statistics, /played, your level). "
      .. "Some are counted by Countless too, so the two add up to more than the total." },
    { "With a value", "Stats that show something other than 0 or -- for all your characters together." },
  }
  for i, info in ipairs(countInfo) do
    local box = Box(frame)
    box:SetSize(countWidth, COUNT_HEIGHT)
    box.x, box.y = TILE_GAP + (i - 1) * (countWidth + TILE_GAP), countsTop
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", box.x, box.y)
    box.value:SetPoint("TOP", box, "TOP", 0, -10)
    box.label:SetPoint("BOTTOM", box, "BOTTOM", 0, 8)
    box.label:SetWidth(countWidth - 8)
    box.label:SetText(info[1])
    box.info = info[2]
    box:SetScript("OnEnter", ShowTileTooltip)
    box:SetScript("OnLeave", HideTooltip)
    summary.counts[i] = box
  end

  -- In a box like the tiles: gold text straight on the window's background is hard to read.
  local share = Box(frame)
  share:SetSize(width - TILE_GAP * 2, SHARE_HEIGHT)
  share.x, share.y = TILE_GAP, countsTop - COUNT_HEIGHT - 10
  share:SetPoint("TOPLEFT", frame, "TOPLEFT", share.x, share.y)
  share.text = share.label
  share.text:SetPoint("CENTER", share, "CENTER", 0, 0)
  share.text:SetWidth(width - TILE_GAP * 4) -- a long name wraps to a second line
  share:SetScript("OnEnter", ShowShareTooltip)
  share:SetScript("OnLeave", HideTooltip)
  summary.share = share
  -- The popup for an empty box lists what the search would, less the Dashboard's stats.
  local function PickerEntries(text)
    local entries = {}
    for _, section in ipairs((SearchSections(text))) do
      local header = { header = section.name }
      for _, metric in ipairs(section.metrics) do
        -- While inspecting, ToggleSummary refuses a stat the game has no number of theirs for.
        if not SummaryIndex(metric.id) and (not Inspecting() or ns.IsInspectable(metric)) then
          if header then
            entries[#entries + 1] = header
            header = nil
          end
          entries[#entries + 1] = { id = metric.id, label = metric.label }
        end
      end
    end
    return entries
  end

  local function PickerValue(id)
    local metric = ns.METRIC_BY_ID[id]
    local key = CharKey()
    if metric.category == "Performance" then
      key = nil
    end
    local value, _, _, name = ns.GetStat(key, id)
    return ns.FormatStat(metric, value, nil, not ns.HasValue(key, metric, value), name)
  end

  local function PickStat(id)
    summary.picker:Hide()
    if not ns.ToggleSummary(id, Inspecting()) then
      ns.Print("The Dashboard shows at most " .. SUMMARY_MAX .. " stats. Right-click one there to remove it.")
    end
    ns.RefreshWindow()
  end

  summary.picker = ns.CreatePicker(frame, PickerEntries, PickerValue, PickStat)
  frame:Hide()
  frame:SetScript("OnHide", function()
    summary.values = nil -- counted anew the next time the Dashboard opens
    summary.picker:Hide()
    summary.dragged = nil -- the drag never ends if the window closes under it
  end)
end

-- Shows or hides the teaser line and moves the tiles and counts to make room for it.
local function SetSummaryTeaser(text)
  local shift = text and TEASER_SHIFT or 0
  summary.teaser:SetText(text or "")
  summary.teaser:SetShown(text ~= nil)
  if shift == summary.shift then
    return
  end
  summary.shift = shift
  for _, tile in ipairs(summary.tiles) do
    tile:SetPoint("TOPLEFT", summary.frame, "TOPLEFT", tile.x, tile.y - shift)
  end
  summary.countsTitle:SetPoint("TOP", summary.frame, "TOP", 0, summary.countsTitle.y - shift)
  for _, box in ipairs(summary.counts) do
    box:SetPoint("TOPLEFT", summary.frame, "TOPLEFT", box.x, box.y - shift)
  end
  local share = summary.share
  share:SetPoint("TOPLEFT", summary.frame, "TOPLEFT", share.x, share.y - shift)
end

-- "Countless was there for 62% of my played time". Hidden until /played is known, and while
-- inspecting: another player has no /played, so no coverage.
local function RefreshShare(key)
  local line = summary.share
  local share, counted, played = ns.GetCoverage(key, "sessionTime")
  line:SetShown(share ~= nil)
  if not share then
    return
  end
  local whose = "all my characters'"
  if key == ns.charKey then
    whose = "my"
  elseif key then
    whose = CharacterName(key, true) .. "'s"
  end
  line.text:SetText("Countless was there for " .. ns.FormatCoverage(share) .. " of " .. whose .. " played time")
  line.counted, line.played, line.all = counted, played, key == nil
end

function RefreshSummary()
  local key = CharKey()
  local metrics = {}
  local inspect = Inspecting()
  -- The heading is about whoever is shown. The Hardcore teaser speaks to you: not while inspecting.
  local who = inspect and CharacterName(ns.COMPARED_KEY, true) or "I"
  summary.tagline:SetText("How many times did " .. who .. "...?")
  SetSummaryTeaser(not inspect and ns.HardcoreTeaser(ns.ServerNow(), ns.HasHardcoreCharacter()) or nil)
  for _, id in ipairs(ns.SummaryIDs(inspect)) do
    local metric = ns.METRIC_BY_ID[id]
    if metric and (not inspect or ns.IsInspectable(metric)) and #metrics < SUMMARY_MAX then
      metrics[#metrics + 1] = metric
    end
  end
  for i, tile in ipairs(summary.tiles) do
    local metric = metrics[i]
    tile.metric, tile.holder = metric, nil
    -- A performance stat shows what its page shows: this computer's, whoever is picked.
    local tileKey = key
    if metric and metric.category == "Performance" then
      tileKey = nil
    end
    local value, holder, fromGame, name
    if metric then
      value, holder, fromGame, name = ns.GetStat(tileKey, metric.id)
    end
    local long = metric and (metric.format == "money" or metric.format == "memoryOfAll" or metric.top
      or metric.format == "luck" or metric.kind == "none" or name) -- coins, words
    local font = long and tile.moneyFont or tile.valueFont
    if font then
      tile.value:SetFontObject(font)
    end
    if metric then
      tile.holder = holder -- whose record it is: named in the tooltip, there's no room on the tile
      tile.value:SetText(ns.FormatStat(metric, value, nil, not ns.HasValue(tileKey, metric, value), name))
      tile.label:SetText(metric.label)
      tile.gameIcon:SetShown(ShowsLogo(metric, value, fromGame))
      tile:SetAlpha(metric.id == summary.dragged and 0.4 or 1)
    else
      tile.value:SetText(SOFT .. "+|r")
      tile.label:SetText(SOFT .. (i == #metrics + 1 and "Click to add a stat" or "") .. "|r")
      tile.gameIcon:Hide()
      tile:SetAlpha(0.85)
    end
  end
  -- The counts are about Countless, not the inspected player.
  summary.countsTitle:SetShown(not inspect)
  for _, box in ipairs(summary.counts) do
    box:SetShown(not inspect)
  end
  local total, own, fromGame = ns.MetricCounts()
  summary.counts[1].value:SetText(ns.FormatNumber(total))
  summary.counts[2].value:SetText(ns.FormatNumber(own))
  summary.counts[3].value:SetText(ns.FormatNumber(fromGame))
  -- Counting values reads every stat: when the Dashboard opens, then at most every 10 seconds.
  local now = GetTime()
  if not inspect and (not summary.values or now - summary.valuesAt >= 10) then
    summary.values, summary.valuesAt = { ns.ValueCounts() }, now
  end
  local withValue, zeros, dashes = unpack(summary.values or { 0, 0, 0 })
  summary.counts[4].value:SetText(ns.FormatNumber(withValue))
  summary.counts[4].pairs = { { "Showing 0", ns.FormatNumber(zeros) }, { "Showing --", ns.FormatNumber(dashes) } }
  RefreshShare(key)
  if summary.picker:IsShown() then
    summary.picker.Refresh()
  end
end

-- "Settings" page --------------------------------------------------------------------------

local NAME_HINT = "Starts as a copy of the one you use now."
local NAME_ERRORS = {
  empty = "Type a name first.",
  long = "Use " .. ns.PROFILE_MAX_LETTERS .. " letters or fewer.",
  taken = "There is already a profile with that name.",
}

-- A profile's name as text: a "|" would start a colour code or a texture.
local function Escaped(name)
  return (name:gsub("|", "||"))
end

-- "Testy Tester, 3 others", or "not used".
local function UsedBy(keys)
  if #keys == 0 then
    return "not used"
  end
  local char = ns.LookupChar(keys[1])
  local text = char and char.name or tostring(keys[1])
  if #keys > 1 then
    text = text .. ", " .. (#keys - 1) .. (#keys == 2 and " other" or " others")
  end
  return text
end

local function DisarmDelete()
  settings.armed = nil
end

local function CreateProfileFromBox()
  local ok, why = ns.CreateProfile(settings.nameBox:GetText())
  if not ok then
    settings.message:SetText(NAME_ERRORS[why] and "|cffff6060" .. NAME_ERRORS[why] .. "|r" or NAME_HINT)
    return
  end
  DisarmDelete()
  settings.message:SetText(NAME_HINT)
  settings.nameBox:ClearFocus()
  settings.nameBox:SetText(settings.nameBox.filled or "")
  ns.RefreshWindow()
end

local function OnDeleteClick()
  local name = ns.ProfileName()
  if name == ns.DEFAULT_PROFILE then
    return
  end
  if settings.armed ~= name then
    settings.armed = name
    ns.RefreshWindow()
    local armed = {} -- this click's own token: a later one gets its full 5 seconds
    settings.armedBy = armed
    C_Timer.After(5, function()
      if settings.armedBy == armed and settings.armed then
        DisarmDelete()
        ns.RefreshWindow()
      end
    end)
    return
  end
  DisarmDelete()
  ns.DeleteProfile(name)
  ns.RefreshWindow()
end

local function ProfileRow(i)
  local row = settings.rows[i]
  if row then
    return row
  end
  local list = settings.list
  row = CreateFrame("Button", nil, list)
  row:SetHeight(PROFILE_ROW_HEIGHT)
  row:SetPoint("TOPLEFT", list, "TOPLEFT", 6, -6 - (i - 1) * PROFILE_ROW_HEIGHT)
  row:SetPoint("TOPRIGHT", list, "TOPRIGHT", -6, -6 - (i - 1) * PROFILE_ROW_HEIGHT)
  row.selected = row:CreateTexture(nil, "BACKGROUND")
  row.selected:SetAllPoints(row)
  row.selected:SetColorTexture(1, 0.82, 0, 0.2)
  local highlight = row:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints(row)
  highlight:SetColorTexture(1, 1, 1, 0.1)
  local half = settings.width / 2
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
  row.name:SetWidth(half - 20)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.users = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.users:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row.users:SetWidth(half - 20)
  row.users:SetJustifyH("RIGHT")
  row.users:SetWordWrap(false)
  row:SetScript("OnClick", function(self)
    DisarmDelete()
    ns.UseProfile(self.profile)
    ns.RefreshWindow()
  end)
  settings.rows[i] = row
  return row
end

function RefreshSettings()
  local char = ns.char
  local name = char and char.name or ""
  settings.who:SetText("Profile for " .. name)

  local profiles = ns.ProfileList()
  local shown = math.min(#profiles, PROFILE_ROWS)
  settings.offset = math.max(0, math.min(settings.offset, #profiles - shown))
  local current = ns.ProfileName()
  for i = 1, shown do
    local profile, row = profiles[settings.offset + i], ProfileRow(i)
    row.profile = profile.name
    row.name:SetText(Escaped(profile.name))
    row.users:SetText(UsedBy(profile.chars))
    row.selected:SetShown(profile.name == current)
    row:Show()
  end
  for i = shown + 1, #settings.rows do
    settings.rows[i]:Hide()
  end
  settings.list:SetHeight(12 + shown * PROFILE_ROW_HEIGHT)

  -- Fill in the character's name, unless the player is typing or has typed something else.
  local box = settings.nameBox
  if not box:HasFocus() and (box:GetText() or "") == (box.filled or "") then
    box.filled = name
    box:SetText(name)
  end
  settings.delete:SetEnabled(current ~= ns.DEFAULT_PROFILE)
  settings.delete:SetText(settings.armed == current and "Click again to delete" or "Delete profile")
  local profile = ns.Profile()
  settings.hideEmptyCheck:SetChecked(profile.hideEmpty and true or false)
  settings.hideZeroCheck:SetChecked(profile.hideZero and true or false)
  settings.hideWowCheck:SetChecked(profile.hideWow and not profile.hideOwn and true or false)
  settings.hideOwnCheck:SetChecked(profile.hideOwn and not profile.hideWow and true or false)
  settings.hidePerformanceCheck:SetChecked(profile.hidePerformance and true or false)
  settings.minimapCheck:SetChecked(CountlessDB.settings.minimap.hide and true or false)
end

-- Releases the keyboard and forgets a half-finished delete (the page or the window closed).
function LeaveSettings()
  if settings then
    settings.nameBox:ClearFocus()
    settings.message:SetText(NAME_HINT)
    DisarmDelete()
  end
end

local function CreateNameBox(parent)
  local template = ns.Template("InputBoxTemplate")
  local box = CreateFrame("EditBox", nil, parent, template)
  box:SetSize(190, ADDRESS_HEIGHT)
  box:SetAutoFocus(false)
  box:SetMaxLetters(ns.PROFILE_MAX_LETTERS)
  box:SetFontObject("GameFontHighlightSmall")
  if not template then
    box:SetTextInsets(6, 6, 0, 0)
    local background = box:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(box)
    background:SetColorTexture(0, 0, 0, 0.5)
  end
  box:SetScript("OnTextChanged", function(_, userInput)
    if userInput then
      settings.message:SetText(NAME_HINT)
    end
  end)
  box:SetScript("OnEnterPressed", CreateProfileFromBox)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  return box
end

-- Same place as the summary. Each part hangs below the one before, so the list can grow.
local function CreateSettings()
  local frame = CreateFrame("Frame", nil, window)
  local width = PlacePage(frame)
  settings = { frame = frame, rows = {}, offset = 0, width = width - 24 }

  local last
  local function Below(region, gap, x)
    x = x or 0
    if last then
      region:SetPoint("TOPLEFT", last.region, "BOTTOMLEFT", x - last.x, -gap)
    else
      region:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + x, -gap)
    end
    last = { region = region, x = x }
    return region
  end
  local function Line(fontObject, text, gap)
    local fs = frame:CreateFontString(nil, "OVERLAY", fontObject)
    fs:SetText(text)
    return Below(fs, gap)
  end

  Line("GameFontNormalLarge", "Settings", 8)
  settings.who = Line("GameFontNormal", "", 10)
  local list = ns.CreateBackdropFrame(nil, frame)
  list:SetWidth(width - 24)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    settings.offset = settings.offset - delta
    ns.RefreshWindow()
  end)
  settings.list = Below(list, 6)
  Line("GameFontHighlightSmall", "Click a profile to use it on this character.", 4)

  local label = Line("GameFontNormal", "New profile:", 14)
  settings.nameBox = CreateNameBox(frame)
  settings.nameBox:SetPoint("LEFT", label, "RIGHT", 12, 0)
  settings.create = ns.CreateButton(frame, 80, "Create", CreateProfileFromBox)
  settings.create:SetPoint("LEFT", settings.nameBox, "RIGHT", 8, 0)
  settings.message = Line("GameFontHighlightSmall", NAME_HINT, 8)
  settings.delete = Below(ns.CreateButton(frame, 160, "Delete profile", OnDeleteClick), 8)

  Line("GameFontNormal", "Saved in this profile", 16)
  settings.hideEmptyCheck = Below(ns.CreateCheck(frame, "Hide stats with no value", function(checked)
    ns.Profile().hideEmpty = checked
    ns.RefreshWindow()
  end), 4)
  local function CheckTooltip(check, title, info)
    check:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(title, 1, 1, 1)
      GameTooltip:AddLine(info, 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    check:SetScript("OnLeave", HideTooltip)
  end
  settings.hideZeroCheck = Below(ns.CreateCheck(frame, "Hide stats that are 0", function(checked)
    ns.Profile().hideZero = checked
    ns.RefreshWindow()
  end), 0)
  -- Both would leave nothing: ticking one unticks the other.
  local function SourceCheck(title, key, other, info)
    local check = Below(ns.CreateCheck(frame, title, function(checked)
      local profile = ns.Profile()
      profile[key] = checked
      if checked then
        profile[other] = false
      end
      ns.RefreshWindow()
    end), 0)
    CheckTooltip(check, title, info)
    return check
  end
  settings.hideWowCheck = SourceCheck("Hide stats from WoW", "hideWow", "hideOwn",
    "Also hides stats that both count, such as deaths and quests completed.")
  settings.hideOwnCheck = SourceCheck("Hide stats from Countless", "hideOwn", "hideWow",
    "Leaves the stats with WoW's own number.")
  settings.hidePerformanceCheck = Below(ns.CreateCheck(frame, "Hide performance", function(checked)
    ns.Profile().hidePerformance = checked
    ns.RefreshWindow()
  end), 0)
  CheckTooltip(settings.hidePerformanceCheck, "Hide performance",
    "Hides the FPS, ping and memory button and its page. Countless then stops reading them, "
    .. "so their records pause.")
  Line("GameFontNormal", "For all characters", 12)
  settings.minimapCheck = Below(ns.CreateCheck(frame, "Hide the minimap icon", function(checked)
    ns.SetMinimapButtonShown(not checked)
  end), 4)

  frame:Hide()
  frame:SetScript("OnHide", LeaveSettings) -- after Hide: creating the page is not leaving it
end

-- "Coming next" page ------------------------------------------------------------------------

-- A box showing an address to copy: click it, then Ctrl+C. Typing can't change it.
local function CreateAddressBox(parent, url, width)
  local box = CreateFrame("EditBox", nil, parent, ns.Template("InputBoxTemplate"))
  box:SetSize(width, ADDRESS_HEIGHT)
  box:SetAutoFocus(false)
  box:SetFontObject("GameFontHighlightSmall")
  if not ns.Template("InputBoxTemplate") then
    box:SetTextInsets(6, 6, 0, 0)
    local background = box:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(box)
    background:SetColorTexture(0, 0, 0, 0.5)
  end
  box.url = url
  box:SetText(url)
  box:SetCursorPosition(0)
  box:SetScript("OnTextChanged", function(self, userInput)
    if userInput then -- typed or pasted: put the address back
      self:SetText(self.url)
      self:HighlightText()
    end
  end)
  local function SelectAll(self)
    self:HighlightText()
  end
  box:SetScript("OnEditFocusGained", SelectAll)
  box:SetScript("OnMouseUp", SelectAll) -- a click in a box that already has focus only moves the cursor
  local function Leave(self)
    self:ClearFocus()
  end
  box:SetScript("OnEscapePressed", Leave)
  box:SetScript("OnEnterPressed", Leave)
  return box
end

-- Releases the keyboard if one of the address boxes holds it.
local function ClearFeedbackFocus()
  if feedback then
    for _, box in ipairs(feedback.boxes) do
      box:ClearFocus()
    end
  end
end

-- A scroll frame with the game's scrollbar, or the mouse wheel without it. The scrollbar sits
-- outside the frame on the right. Returns the frame and its scroll child.
local function CreateScroll(name, parent, width)
  local template = ns.Template("UIPanelScrollFrameTemplate")
  local scroll = CreateFrame("ScrollFrame", name, parent, template)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(width, 1)
  scroll:SetScrollChild(child)
  if not template then
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
      local new = self:GetVerticalScroll() - delta * ROW_HEIGHT * 3
      self:SetVerticalScroll(math.max(0, math.min(new, self:GetVerticalScrollRange())))
    end)
  end
  return scroll, child
end

-- Texts stacked under each other from the top of parent, so none overlaps.
-- Each text is added to texts.
local function TextStack(parent, width, texts)
  local last

  local function Add(fontObject, text, gap)
    local fs = parent:CreateFontString(nil, "OVERLAY", fontObject)
    if last then
      fs:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
    else
      fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -8)
    end
    fs:SetWidth(width - 24)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    texts[#texts + 1] = fs
    last = fs
    return fs
  end

  -- Puts a frame below the last text; the next text goes below it.
  local function AddFrame(frame, gap)
    frame:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
    last = frame
  end

  return Add, AddFrame
end

-- Same place and style as the summary. The planned stats scroll.
local function CreateComing()
  local frame = CreateFrame("Frame", nil, window)
  local width = PlacePage(frame)
  coming = { frame = frame, texts = {} }

  local scroll, list = CreateScroll("CountlessComingScrollFrame", frame, width)
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
  coming.scroll, coming.list = scroll, list

  -- Like a stat page: a banner per group, then its lines as striped rows.
  local title = list:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", list, "TOPLEFT", 12, -8)
  title:SetText("Coming next")
  coming.headers, coming.rows = {}, {}
  local y = 32
  local function Line()
    local line = CreateFrame("Frame", nil, list)
    line:SetHeight(ROW_HEIGHT)
    line:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
    line:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -y)
    y = y + ROW_HEIGHT
    return line
  end
  for _, group in ipairs(ns.COMING) do
    local header = Line()
    ns.CreateBanner(header)
    header.title:SetText(group.title)
    coming.headers[#coming.headers + 1] = header
    for i, item in ipairs(group.items) do
      local row = Line()
      local stripe = row:CreateTexture(nil, "BACKGROUND")
      stripe:SetTexture(STAT_BUTTONS)
      stripe:SetAllPoints(row)
      SetStripe(stripe, i % 2 == 1)
      row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
      row.label:SetText(item)
      coming.rows[#coming.rows + 1] = row
    end
  end
  list:SetSize(width, y + 8)
  frame:Hide()
end

-- An X that closes: the game's close button, or a plain one without the template.
local function CreateCloseButton(parent, onClick)
  local template = ns.Template("UIPanelCloseButton")
  if not template then
    return ns.CreateButton(parent, 24, "X", onClick)
  end
  local close = CreateFrame("Button", nil, parent, template)
  close:SetScript("OnClick", onClick)
  return close
end

-- Where to send feedback: a page like the others, with one address box per link.
local function CreateFeedback()
  local frame = CreateFrame("Frame", nil, window)
  local width = PlacePage(frame)
  feedback = { frame = frame, texts = {}, boxes = {} }

  local AddItem, AddBox = TextStack(frame, width, feedback.texts)
  AddItem("GameFontNormalLarge", "Feedback", 0)
  AddItem("GameFontHighlight", "Missing a stat? Found a bug? Tell us.", 14)
  for _, entry in ipairs(ns.FeedbackLinks()) do
    AddItem("GameFontNormal", entry.label, 14)
    local box = CreateAddressBox(frame, entry.url, width - 24)
    AddBox(box, 4)
    feedback.boxes[#feedback.boxes + 1] = box
  end
  AddItem("GameFontHighlightSmall", "Click an address, then press Ctrl+C to copy it.", 14)

  frame:Hide()
  frame:SetScript("OnHide", ClearFeedbackFocus) -- or the keyboard stays captured
end

-- Frame buttons ----------------------------------------------------------------------------

-- A button in the top frame, left of the X and of the frame buttons made before it: its icon (a
-- texture path, or else a text). Hovering it says its name and what it's for.
local function CreateFrameButton(close, icon, name, info, onClick)
  local button = ns.CreateButton(window, FRAME_BUTTON_WIDTH, "", onClick)
  local inset = (FRAME_BUTTON_WIDTH - FRAME_BUTTON_ICON) / 2
  if icon:find("^Interface") then
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetSize(FRAME_BUTTON_ICON, FRAME_BUTTON_ICON)
    button.icon:SetTexture(icon)
  else
    button.icon = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    button.icon:SetWidth(FRAME_BUTTON_ICON)
    button.icon:SetText(icon)
  end
  button.icon:SetPoint("LEFT", button, "LEFT", inset, 0)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(name, 1, 1, 1)
    GameTooltip:AddLine(info, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", HideTooltip)
  local right = frameButtons[#frameButtons]
  -- The game's X has empty space around it: overlap it a little.
  local offset = right and 0 or (ns.Template("UIPanelCloseButton") and 2 or -2)
  button:SetPoint("RIGHT", right or close, "LEFT", offset, 0)
  frameButtons[#frameButtons + 1] = button
  return button
end

local function ShowComing()
  menu:Hide()
  selectedCategory = COMING
  ns.ClearSearch()
  scrollFrame:SetVerticalScroll(0)
  coming.scroll:SetVerticalScroll(0)
  ns.RefreshWindow()
end

local function ShowSettings()
  menu:Hide()
  selectedCategory = SETTINGS
  settings.offset = 0
  DisarmDelete()
  ns.ClearSearch()
  ns.RefreshWindow()
end

function ns.OpenPerformance()
  selectedCategory = ns.PERFORMANCE_PAGE
  ns.ClearSearch()
  scrollFrame:SetVerticalScroll(0)
  ns.RefreshWindow()
end

-- The performance button: opens its page, or from there goes back to the Dashboard.
function ns.TogglePerformance()
  menu:Hide()
  if selectedCategory == ns.PERFORMANCE_PAGE and searchText == "" then
    selectedCategory = SUMMARY
    ns.RefreshWindow()
  else
    ns.OpenPerformance()
  end
end

local function ShowFeedback()
  menu:Hide()
  selectedCategory = ns.FEEDBACK_PAGE
  ns.ClearSearch()
  ns.RefreshWindow()
end

-- "Settings", "Coming next" and "Feedback", left of the X.
local function CreateFrameButtons(close)
  feedbackButton = CreateFrameButton(close, FEEDBACK_ICON, "Feedback",
    "Where to report a bug or ask for a stat.", ShowFeedback)
  comingButton = CreateFrameButton(close, "!", "Coming next",
    "The stats planned next.", ShowComing)
  settingsButton = CreateFrameButton(close, SETTINGS_ICON, "Settings",
    "Profiles, what to hide, and the minimap icon.", ShowSettings)
end

-- Character menu ---------------------------------------------------------------------------

local function Select(charKey)
  selectedChar = charKey
  summary.picker:Hide() -- its list is for whoever was shown
  removeArmed = false
  menu:Hide()
  ns.RefreshWindow()
end

-- Rulesets in the order of the game's ruleset choice screen; others after them, unknown last.
local RULESET_ORDER = { Normal = 1, PvP = 2, Roleplay = 3, ["Roleplay PvP"] = 4 }
local UNKNOWN_RULESET = "Unknown ruleset" -- saved before rulesets were, not logged in since

local function RulesetOrder(ruleset)
  if ruleset == nil then
    return math.huge, ""
  end
  return RULESET_ORDER[ruleset] or 100, ruleset
end

-- The menu: characters grouped under a header per ruleset, this character first in its group,
-- then the others by name; "All characters" last. Each entry is a character key, false for
-- all characters, or { header = text }.
local function MenuEntries()
  local groups, names = {}, {}
  for key, char in pairs(CountlessDB.chars) do
    local ruleset = char.ruleset or UNKNOWN_RULESET
    if not groups[ruleset] then
      groups[ruleset] = {}
      names[#names + 1] = ruleset
    end
    table.insert(groups[ruleset], key)
  end
  table.sort(names, function(a, b)
    local oa, na = RulesetOrder(a ~= UNKNOWN_RULESET and a or nil)
    local ob, nb = RulesetOrder(b ~= UNKNOWN_RULESET and b or nil)
    if oa ~= ob then
      return oa < ob
    end
    return na < nb
  end)
  local entries = {}
  for _, ruleset in ipairs(names) do
    entries[#entries + 1] = { header = ruleset }
    local keys = groups[ruleset]
    table.sort(keys, function(a, b)
      if (a == ns.charKey) ~= (b == ns.charKey) then
        return a == ns.charKey
      end
      return ByName(a, b)
    end)
    for _, key in ipairs(keys) do
      entries[#entries + 1] = key
    end
  end
  if ns.compared then
    entries[#entries + 1] = { header = "Inspected (this session)" }
    entries[#entries + 1] = ns.COMPARED_KEY
  end
  entries[#entries + 1] = false
  return entries
end

local function MenuButton(i)
  local button = menuButtons[i]
  if not button then
    button = CreateFrame("Button", nil, menu)
    button:SetHeight(MENU_ROW_HEIGHT)
    button:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (i - 1) * MENU_ROW_HEIGHT)
    button:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -6 - MENU_ARROW_SIZE, -6 - (i - 1) * MENU_ROW_HEIGHT)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
    button.highlight:SetAllPoints(button)
    button.highlight:SetColorTexture(1, 1, 1, 0.1)
    button:SetScript("OnClick", function(self)
      if self.key ~= nil then -- headers aren't clickable
        Select(self.key)
      end
    end)
    menuButtons[i] = button
  end
  return button
end

-- Shows one menu entry on a button. Returns the text's indent.
local function SetMenuEntry(button, entry)
  local indent = 4
  if type(entry) == "table" then
    button.key, button.header = nil, entry.header
    button.text:SetText(GOLD .. entry.header .. "|r")
  else
    button.key, button.header = entry, nil
    if entry == false then
      button.text:SetText("All characters")
    else
      indent = MENU_INDENT
      local char = ns.LookupChar(entry)
      local details = (char.realm or "") .. (char.level and ", level " .. char.level or "")
      if entry == ns.charKey then
        details = details .. ", this character"
      elseif entry == ns.COMPARED_KEY then
        details = "game statistics only"
      end
      -- The header above already names the ruleset.
      button.text:SetText(CharacterName(entry, true) .. " " .. GREY .. details .. "|r")
    end
  end
  button.highlight:SetShown(button.header == nil)
  button.text:ClearAllPoints()
  button.text:SetPoint("LEFT", button, "LEFT", indent, 0)
  return indent
end

-- Shows the menu's entries from menuOffset on, at most MENU_MAX_ROWS of them.
local function RenderMenu()
  local rows = math.min(#menuEntries, MENU_MAX_ROWS)
  menuOffset = math.max(0, math.min(menuOffset, #menuEntries - rows))
  for i = 1, rows do
    local button = MenuButton(i)
    SetMenuEntry(button, menuEntries[menuOffset + i])
    button:Show()
  end
  for i = rows + 1, #menuButtons do
    menuButtons[i]:Hide()
  end
  menu.up:SetShown(menuOffset > 0)
  menu.down:SetShown(menuOffset + rows < #menuEntries)
  menu:SetHeight(12 + rows * MENU_ROW_HEIGHT)
end

local function ScrollMenu(rows)
  menuOffset = menuOffset + rows
  RenderMenu()
end

local function ShowMenu()
  menuEntries = MenuEntries()
  -- As wide as the widest entry, scrolled or not.
  local widest = 0
  local measure = MenuButton(1)
  for i, entry in ipairs(menuEntries) do
    local indent = SetMenuEntry(measure, entry)
    widest = math.max(widest, (TextWidth(measure.text) or 0) + indent)
    if entry == selectedChar then
      -- Open scrolled so the character being viewed is in sight.
      menuOffset = math.max(0, i - MENU_MAX_ROWS)
    end
  end
  menu:SetWidth(math.max(MENU_MIN_WIDTH, widest + 20 + MENU_ARROW_SIZE))
  RenderMenu()
  ClearFeedbackFocus() -- or typing would go to an address box behind the menu
  menu:Show()
end

-- The menu's scroll arrows, at its top and bottom right; shown only when there's more that way.
local function CreateMenuArrow(direction)
  local arrow = CreateFrame("Button", nil, menu)
  arrow:SetSize(MENU_ARROW_SIZE, MENU_ARROW_SIZE)
  local name = direction < 0 and "Up" or "Down"
  arrow:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Up")
  arrow:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Down")
  arrow:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Highlight", "ADD")
  if direction < 0 then
    arrow:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -5, -6)
  else
    arrow:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -5, 6)
  end
  arrow:SetScript("OnClick", function()
    ScrollMenu(direction * 3)
  end)
  arrow:Hide()
  return arrow
end

-- Forgets the inspected player, and an answer still on its way, and goes back to your own stats.
local function EndInspect()
  ns.CancelInspect()
  ns.ClearCompared()
  if selectedChar == ns.COMPARED_KEY then
    selectedChar = ns.charKey or false
  end
end

local function OnRemoveClick()
  if selectedChar == ns.COMPARED_KEY then
    EndInspect()
    Select(ns.charKey or false)
    return
  end
  if not removeArmed then
    removeArmed = true
    RefreshHeader()
    -- Disarm after a few seconds, unless something else changed it meanwhile.
    local armedFor = selectedChar
    C_Timer.After(5, function()
      if removeArmed and selectedChar == armedFor then
        removeArmed = false
        if window:IsShown() then
          RefreshHeader()
        end
      end
    end)
    return
  end
  local key = selectedChar
  local char = CountlessDB.chars[key]
  local label = tostring(key)
  if char and char.name then
    label = char.name .. (char.realm and "-" .. char.realm or "")
    if char.ruleset then
      label = label .. " (" .. char.ruleset .. ")"
    end
  end
  summary.values = nil
  if ns.RemoveCharacter(key) then
    ns.Print("Removed " .. label .. ".")
  end
  Select(ns.charKey or false)
end

-- Building the window -----------------------------------------------------------------------

local function SavePosition()
  local point, _, relativePoint, x, y = window:GetPoint()
  local saved = CountlessDB.settings.window
  saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
end

-- A texture of the game's Achievements art. coords: { left, right, top, bottom } or nil.
local function Art(parent, layer, file, coords)
  local tex = parent:CreateTexture(nil, layer)
  tex:SetTexture(ART .. file)
  if coords then
    tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
  end
  return tex
end

-- The Achievements window's frame: wood border, rock background, metal inner border with
-- joints, and carved wood corners (positions and coordinates as in Blizzard_AchievementUI.xml).
local function DecorateWindow()
  if window.SetBackdrop then
    window:SetBackdrop({ edgeFile = ART .. "WoodBorder", edgeSize = 64, tileEdge = true })
  end
  local background = window:CreateTexture(nil, "BACKGROUND", nil, -1)
  background:SetPoint("TOPLEFT", window, "TOPLEFT", 16, -16)
  background:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 16)
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(BACKGROUND_ATLAS) then
    background:SetAtlas(BACKGROUND_ATLAS)
  else
    background:SetColorTexture(0.12, 0.09, 0.06, 1)
  end

  local left = Art(window, "ARTWORK", "MetalBorder-Left", { 0, 1, 0, 0.87 })
  left:SetWidth(16)
  left:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -28)
  left:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 14, 28)
  local right = Art(window, "ARTWORK", "MetalBorder-Left", { 1, 0, 0.87, 0 })
  right:SetWidth(16)
  right:SetPoint("TOPRIGHT", window, "TOPRIGHT", -13, -28)
  right:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -13, 28)
  local top = Art(window, "ARTWORK", "MetalBorder-Top", { 0.87, 0, 0, 1 })
  top:SetHeight(16)
  top:SetPoint("TOPLEFT", window, "TOPLEFT", 28, -12)
  top:SetPoint("TOPRIGHT", window, "TOPRIGHT", -28, -12)
  local bottom = Art(window, "ARTWORK", "MetalBorder-Top", { 0, 0.87, 1, 0 })
  bottom:SetHeight(16)
  bottom:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 28, 13)
  bottom:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -28, 13)

  local corners = {
    -- point, joint x, y, joint coords, wood x, y, wood coords
    { "TOPLEFT", 9, -7, { 1, 0, 1, 0 }, 4, -2, { 0, 1, 0, 1 } },
    { "TOPRIGHT", -8, -7, { 0, 1, 1, 0 }, -4, -2, { 1, 0, 0, 1 } },
    { "BOTTOMLEFT", 9, 8, { 1, 0, 0, 1 }, 4, 3, { 0, 1, 1, 0 } },
    { "BOTTOMRIGHT", -8, 8, { 0, 1, 0, 1 }, -4, 3, { 1, 0, 1, 0 } },
  }
  for _, c in ipairs(corners) do
    local joint = Art(window, "OVERLAY", "MetalBorder-Joint", c[4])
    joint:SetSize(32, 32)
    joint:SetPoint(c[1], window, c[1], c[2], c[3])
    local wood = Art(window, "OVERLAY", "WoodBorder-Corner", c[7])
    wood:SetSize(64, 64)
    wood:SetPoint(c[1], window, c[1], c[5], c[6])
  end

  -- Left: parchment behind the categories, with the Achievements watermark.
  local parchment = Art(window, "ARTWORK", "Parchment", { 0, 0.5, 0, 1 })
  parchment:SetWidth(LEFT_WIDTH)
  parchment:SetPoint("TOPLEFT", window, "TOPLEFT", INSET, -TOP)
  parchment:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", INSET, INSET)
  local watermark = Art(window, "ARTWORK", "AchievementWatermark")
  watermark:SetDrawLayer("ARTWORK", 1)
  watermark:SetSize(LEFT_WIDTH, LEFT_WIDTH)
  watermark:SetPoint("BOTTOMLEFT", parchment, "BOTTOMLEFT")

  -- Right: the Statistics background behind the rows.
  local stats = Art(window, "ARTWORK", "StatsBackground")
  stats:SetPoint("TOPLEFT", window, "TOPLEFT", INSET + LEFT_WIDTH + 6, -TOP)
  stats:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -INSET, INSET)
end

-- A category, as the game's bronze-framed category button.
-- i: the category's index (SUMMARY for the summary page); slot: its place in the list.
local function CreateCategoryButton(i, name, parent, slot)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(LEFT_WIDTH - 16, ROW_HEIGHT)
  button:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(slot - 1) * CATEGORY_STEP)
  local background = Art(button, "BACKGROUND", "Category-Background", { 0, 0.6640625, 0, 1 })
  button.background = background
  background:SetHeight(32)
  background:SetPoint("TOPLEFT", button, "TOPLEFT")
  background:SetPoint("TOPRIGHT", button, "TOPRIGHT")
  -- Lit while selected, and while hovered (the game's highlight texture).
  button.selected = Art(button, "ARTWORK", "Category-Highlight", { 0, 0.6640625, 0, 1 })
  button.selected:SetBlendMode("ADD")
  button.selected:SetPoint("TOPLEFT", button, "TOPLEFT")
  button.selected:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, -7)
  local highlight = Art(button, "HIGHLIGHT", "Category-Highlight", { 0, 0.6640625, 0, 1 })
  highlight:SetBlendMode("ADD")
  button.highlight = highlight
  highlight:SetPoint("TOPLEFT", button, "TOPLEFT")
  highlight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, -7)
  local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("LEFT", button, "LEFT", 14, 1)
  text:SetJustifyH("LEFT")
  text:SetText(name)
  button.text = text
  button:SetScript("OnClick", function(self)
    if self.unavailable then
      return
    end
    selectedCategory = i
    ns.ClearSearch()
    scrollFrame:SetVerticalScroll(0) -- start the category at its top
    coming.scroll:SetVerticalScroll(0)
    ns.RefreshWindow()
  end)
  return button
end

-- How far the category list scrolls with this many categories (0: they all fit).
function ns.CategoryScrollRange(count)
  local shown = HEIGHT - CATEGORY_TOP - CATEGORY_BOTTOM
  local needed = count * CATEGORY_STEP - (CATEGORY_STEP - ROW_HEIGHT) + CATEGORY_ART_BELOW
  return math.max(0, needed - shown)
end

-- The button for categories[i], in the slot after the Dashboard's.
local function AddCategoryButton(i, child)
  local category = categories[i]
  local button = CreateCategoryButton(i, category.name, child, i + 1)
  button:SetScript("OnEnter", function(self)
    if self.unavailable then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(category.name, 1, 1, 1)
      GameTooltip:AddLine(ns.NothingHereText(), 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end
  end)
  button:SetScript("OnLeave", HideTooltip)
  categoryButtons[i] = button
end

-- Puts Hardcore after the categories, and sets how far the list scrolls.
local function LayoutCategoryList(child)
  hardcoreButton:ClearAllPoints()
  hardcoreButton:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(#categories + 1) * CATEGORY_STEP)
  local slots = #categories + 2 -- the summary first, Hardcore last
  child:SetSize(LEFT_WIDTH - 16, slots * CATEGORY_STEP + CATEGORY_ART_BELOW)
  local range = ns.CategoryScrollRange(slots)
  categoryList.range = range
  if range > 0 then
    categoryList:EnableMouseWheel(true)
    categoryList:SetScript("OnMouseWheel", function(self, delta)
      local new = self:GetVerticalScroll() - delta * CATEGORY_STEP
      self:SetVerticalScroll(math.max(0, math.min(new, range)))
    end)
  end
end

-- The category buttons, in a frame that clips them at the bottom and scrolls with the
-- mouse wheel when they don't all fit.
local function CreateCategoryList()
  categoryList = CreateFrame("ScrollFrame", nil, window)
  categoryList:SetPoint("TOPLEFT", window, "TOPLEFT", INSET + 8, -CATEGORY_TOP)
  categoryList:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", INSET + 8, CATEGORY_BOTTOM)
  categoryList:SetWidth(LEFT_WIDTH - 16)
  local child = CreateFrame("Frame", nil, categoryList)
  categoryList:SetScrollChild(child)
  summaryButton = CreateCategoryButton(SUMMARY, "Dashboard", child, 1)
  for i = 1, #categories do
    AddCategoryButton(i, child)
  end
  -- Hardcore: greyed, with a tooltip, until there's a Hardcore character to show.
  hardcoreButton = CreateCategoryButton(HARDCORE, "Hardcore", child, #categories + 2)
  hardcoreButton:SetScript("OnEnter", function(self)
    if not self.unavailable then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local text = (Inspecting() or ns.HardcoreAvailable(CharKey(), false)) and { "Hardcore", ns.NothingHereText() }
      or ns.HardcoreTooltipLines(ns.ServerNow())
    for n, line in ipairs(text) do
      if n == 1 then
        GameTooltip:AddLine(line, 1, 1, 1)
      else
        GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true)
      end
    end
    GameTooltip:Show()
  end)
  hardcoreButton:SetScript("OnLeave", HideTooltip)
  LayoutCategoryList(child)
  -- The game's list of statistics arrived, or grew.
  ns.OnWowStatsChanged = function()
    categories = BuildCategories()
    for n = #categoryButtons + 1, #categories do
      AddCategoryButton(n, child)
    end
    -- "More from WoW", the last one, goes away if a longer list can place its statistics.
    for n, button in ipairs(categoryButtons) do
      button:SetShown(categories[n] ~= nil)
    end
    LayoutCategoryList(child)
  end
end

-- Search ----------------------------------------------------------------------------------

-- Ends a search (clicking a category does this too).
function ns.ClearSearch()
  if searchBox then
    searchBox:SetText("")
    searchBox:ClearFocus()
  end
  searchText = ""
end

-- The search box above the categories. The text stays until cleared.
local function CreateSearchBox()
  searchBox = ns.CreateSearchBox("CountlessWindowSearchBox", window, LEFT_WIDTH - 30, function(text)
    if text ~= searchText then
      searchText = text
      scrollFrame:SetVerticalScroll(0)
      ns.RefreshWindow()
    end
  end)
  searchBox:SetPoint("TOPLEFT", window, "TOPLEFT", INSET + 16, -TOP - 8)
end

local function CreateScrollArea()
  local left = INSET + LEFT_WIDTH + 10 - PAGE_SHIFT
  -- The template's scrollbar sits outside the frame on the right: leave room for it.
  local right = ns.Template("UIPanelScrollFrameTemplate") and INSET + 24 or INSET + 4
  scrollFrame, content = CreateScroll("CountlessWindowScrollFrame", window, WIDTH - left - right)
  scrollFrame:SetPoint("TOPLEFT", window, "TOPLEFT", left, -TOP - 4)
  scrollFrame:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -right, INSET + 4)
end

local function CreateWindow()
  categories = BuildCategories()
  selectedCategory = SUMMARY
  if selectedChar == nil then
    selectedChar = ns.charKey or false
  end

  window = CreateFrame("Frame", "CountlessWindow", UIParent, ns.Template("BackdropTemplate"))
  window:SetSize(WIDTH, HEIGHT)
  local saved = CountlessDB.settings.window
  window:SetPoint(saved.point or "CENTER", UIParent, saved.relativePoint or "CENTER", saved.x or 0, saved.y or 0)
  window:SetFrameStrata("DIALOG")
  window:SetToplevel(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  window:SetMovable(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePosition()
  end)
  -- Escape closes it, like the game's own windows (if the client has this list).
  if UISpecialFrames then
    table.insert(UISpecialFrames, "CountlessWindow")
  end
  DecorateWindow()

  -- Title on a banner, centred at the top (the game's "recent" header art).
  local banner = Art(window, "ARTWORK", "RecentHeader", { 0, 1, 0, 0.71875 })
  banner:SetDrawLayer("ARTWORK", 2)
  banner:SetSize(220, 24)
  banner:SetPoint("TOP", window, "TOP", 0, -34)
  local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("CENTER", banner, "CENTER", 0, 0)
  title:SetText("Countless")

  local close = CreateCloseButton(window, function()
    window:Hide()
  end)
  close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -6, -6)
  CreateFrameButtons(close)

  pickerButton = ns.CreateButton(window, 200, "", function()
    summary.picker:Hide()
    if menu:IsShown() then
      menu:Hide()
    else
      ShowMenu()
    end
  end)
  pickerButton:SetPoint("TOPLEFT", window, "TOPLEFT", INSET + 8, -35)

  removeButton = ns.CreateButton(window, 150, "Remove character", OnRemoveClick)
  removeButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -INSET - 8, -35)
  inspectButton = ns.CreateButton(window, 120, "Inspect target", function()
    menu:Hide()
    ns.CompareWith("target")
  end)
  window:RegisterEvent("PLAYER_TARGET_CHANGED")
  window:SetScript("OnEvent", function()
    if window:IsShown() then
      RefreshInspectButton()
    end
  end)

  menu = ns.CreateBackdropFrame(nil, window)
  menu:SetWidth(MENU_MIN_WIDTH)
  menu:SetPoint("TOPLEFT", pickerButton, "BOTTOMLEFT", 0, -2)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:EnableMouse(true)
  menu:EnableMouseWheel(true)
  menu:SetScript("OnMouseWheel", function(_, delta)
    ScrollMenu(-delta)
  end)
  menu.up = CreateMenuArrow(-1)
  menu.down = CreateMenuArrow(1)
  menu:Hide()

  CreateSearchBox()
  CreateScrollArea() -- before the category list: its buttons scroll the stats to the top
  CreateSummary()
  CreateComing()
  CreateSettings()
  CreateFeedback()
  CreateCategoryList()
  ns.CreatePerformanceButton(window, INSET + 8)

  window:Hide() -- before the scripts below: creating the window is not closing it
  menu:Hide()
  window:SetScript("OnShow", function()
    summary.values = nil
    ns.ReadGameStats()
    -- Refresh now, then every second while open (session time and gold keep changing).
    refreshLoop = refreshLoop + 1
    local loop = refreshLoop
    local function Tick()
      if loop == refreshLoop and window:IsShown() then
        ns.ReadCPU()
        ns.ReadMemory() -- its own limit: not every second
        ns.RefreshWindow()
        C_Timer.After(1, Tick)
      end
    end
    Tick()
  end)
  window:SetScript("OnHide", function()
    menu:Hide()
    removeArmed = false
    ClearFeedbackFocus() -- or the keyboard stays captured
    LeaveSettings()
    -- Closing the window ends inspecting. Hidden with the whole interface (Alt+Z), it stays open.
    if not window:IsShown() then
      EndInspect()
    end
  end)
end

-- Opens the window on the inspected player (called when their statistics arrive).
function ns.ShowCompared()
  if not window then
    CreateWindow()
  end
  window:Show()
  selectedCategory = SUMMARY
  Select(ns.COMPARED_KEY)
end

function ns.ToggleWindow()
  if not window then
    CreateWindow()
  end
  window:SetShown(not window:IsShown())
end

-- For tests: the window's parts.
function ns.GetWindowParts()
  return {
    window = window,
    lines = lines,
    picker = pickerButton,
    menu = menu,
    menuButtons = menuButtons,
    removeButton = removeButton,
    inspectButton = inspectButton,
    categoryButtons = categoryButtons,
    summaryButton = summaryButton,
    hardcoreButton = hardcoreButton,
    comingButton = comingButton,
    settingsButton = settingsButton,
    settings = settings,
    feedbackButton = feedbackButton,
    summary = summary,
    coming = coming,
    feedback = feedback,
    categoryList = categoryList,
    scrollFrame = scrollFrame,
    searchBox = searchBox,
    hideEmptyCheck = settings and settings.hideEmptyCheck,
  }
end
