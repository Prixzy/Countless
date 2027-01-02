-- The Dashboard's own widgets: the square beside a stat row that's on the Dashboard, and the
-- popup that picks a stat for an empty box. They know nothing about stats: Window.lua says
-- what to list and what a click does.
local _, ns = ...

local PIN_SIZE = 18
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" -- the yellow star raid marker
local TRASH = "Interface\\AddOns\\Countless\\Media\\trash"
local WIDTH, ROWS, ROW_HEIGHT = 380, 14, 20
local LIST_TOP = 66 -- below the title and the search box
local ARROW_SIZE = 16

-- Beside a row whose stat is on the Dashboard: a square with a star, which turns into a trash
-- can while hovered; a click takes the stat off.
-- onClick(line) takes the stat off.
function ns.CreatePin(line, onClick)
  local pin = CreateFrame("Button", nil, line)
  pin:SetSize(PIN_SIZE, PIN_SIZE)
  pin:SetPoint("RIGHT", line, "LEFT", -2, 0)
  local edge = pin:CreateTexture(nil, "BACKGROUND", nil, -1)
  edge:SetAllPoints(pin)
  edge:SetColorTexture(0.9, 0.7, 0.2, 1)
  local fill = pin:CreateTexture(nil, "BACKGROUND")
  fill:SetPoint("TOPLEFT", pin, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", -1, 1)
  fill:SetColorTexture(0.08, 0.06, 0.04, 1)
  pin.icon = pin:CreateTexture(nil, "ARTWORK")
  pin.icon:SetTexture(STAR)
  pin.icon:SetSize(13, 13)
  pin.icon:SetPoint("CENTER", pin, "CENTER", 0, 0)
  pin.trash = pin:CreateTexture(nil, "ARTWORK")
  pin.trash:SetTexture(TRASH)
  pin.trash:SetSize(14, 14)
  pin.trash:SetPoint("CENTER", pin, "CENTER", 0, 0)
  local function Hover(over)
    pin.icon:SetShown(not over)
    pin.trash:SetShown(over)
    edge:SetColorTexture(over and 1 or 0.9, over and 0.25 or 0.7, over and 0.2 or 0.2, 1)
  end
  Hover(false)
  pin:SetScript("OnEnter", function(self)
    Hover(true)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Remove from the Dashboard", 1, 1, 1)
    GameTooltip:Show()
  end)
  pin:SetScript("OnLeave", function()
    Hover(false)
    GameTooltip:Hide()
  end)
  pin:SetScript("OnHide", function()
    Hover(false)
  end)
  pin:SetScript("OnClick", function()
    onClick(line)
  end)
  return pin
end

-- parent: the frame the popup covers the middle of. entries(text): what to list for the typed
-- text (lowercased), in order, each { header = title } or { label = , id = }. value(id): the
-- text shown on a stat's right. pick(id): a stat was clicked. Returns the popup, hidden.
function ns.CreatePicker(parent, entries, value, pick)
  local picker = ns.CreateBackdropFrame(nil, parent)
  picker:SetSize(WIDTH, LIST_TOP + ROWS * ROW_HEIGHT + 10)
  picker:SetPoint("TOP", parent, "TOP", 0, -20)
  picker:SetFrameStrata("FULLSCREEN_DIALOG")
  picker:EnableMouse(true) -- or a click would go through to the box behind
  local list, offset, text = {}, 0, ""
  picker.rows = {}

  local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOP", picker, "TOP", 0, -12)
  title:SetText("Add to the Dashboard")

  local function Render()
    local rows = math.min(#list, ROWS)
    offset = math.max(0, math.min(offset, #list - rows))
    for i = 1, ROWS do
      local row, entry = picker.rows[i], list[offset + i]
      row.entry = entry
      row:SetShown(entry ~= nil)
      if entry then
        row.label:SetText(entry.header and ("|cffffd100" .. entry.header .. "|r") or entry.label)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", row, "LEFT", entry.header and 4 or 16, 0)
        row.label:SetPoint("RIGHT", row.value, "LEFT", -8, 0) -- a long name is cut off there
        row.value:SetText(entry.header and "" or value(entry.id))
        row.highlight:SetShown(not entry.header)
      end
    end
    picker.up:SetShown(offset > 0)
    picker.down:SetShown(offset + rows < #list)
    picker.none:SetShown(#list == 0)
  end

  local function Rebuild()
    list = entries(text)
    offset = 0
    Render()
  end

  local function Scroll(rows)
    offset = offset + rows
    Render()
  end

  local close = CreateFrame("Button", nil, picker, ns.Template("UIPanelCloseButton"))
  if not ns.Template("UIPanelCloseButton") then
    close:SetSize(24, 22)
    close:SetNormalFontObject("GameFontNormal")
    close:SetText("X")
  end
  close:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function()
    picker:Hide()
  end)
  picker.close = close

  picker.search = ns.CreateSearchBox("CountlessPickerSearchBox", picker, WIDTH - 34, function(typed)
    if typed ~= text then
      text = typed
      Rebuild()
    end
  end, function()
    picker:Hide()
  end)
  picker.search:SetPoint("TOPLEFT", picker, "TOPLEFT", 20, -38)

  for i = 1, ROWS do
    local row = CreateFrame("Button", nil, picker)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -LIST_TOP - (i - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -12 - ARROW_SIZE, -LIST_TOP - (i - 1) * ROW_HEIGHT)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints(row)
    row.highlight:SetColorTexture(1, 0.82, 0, 0.2)
    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.value:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.value:SetJustifyH("RIGHT")
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
      if self.entry and not self.entry.header then
        pick(self.entry.id)
      end
    end)
    picker.rows[i] = row
  end

  local function Arrow(direction)
    local arrow = CreateFrame("Button", nil, picker)
    arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
    local name = direction < 0 and "Up" or "Down"
    arrow:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Up")
    arrow:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Down")
    arrow:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Highlight", "ADD")
    if direction < 0 then
      arrow:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -8, -LIST_TOP)
    else
      arrow:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, 10)
    end
    arrow:SetScript("OnClick", function()
      Scroll(direction * (ROWS - 2))
    end)
    return arrow
  end
  picker.up, picker.down = Arrow(-1), Arrow(1)
  picker:EnableMouseWheel(true)
  picker:SetScript("OnMouseWheel", function(_, delta)
    Scroll(-delta * 3)
  end)

  picker.none = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  picker.none:SetPoint("TOP", picker, "TOP", 0, -LIST_TOP - 12)
  picker.none:SetText("No stats match")

  -- Each time it opens: an empty search, from the top.
  function picker.Open()
    text = ""
    picker.search:SetText("")
    Rebuild()
    picker:Show()
  end
  picker.Refresh = Render
  picker:SetScript("OnHide", function()
    picker.search:ClearFocus() -- or typing would still go to it
  end)
  picker:Hide()
  return picker
end
