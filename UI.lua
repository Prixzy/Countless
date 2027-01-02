-- Shared UI helpers: formatting and frame building. Loaded before Core.lua.
local _, ns = ...

-- The addon's own icon, inline in a button's or menu entry's text.
ns.ICON_TEXT = "|TInterface\\AddOns\\Countless\\Media\\icon:14:14|t"

function ns.FormatMoney(copper)
  copper = math.floor(copper + 0.5)
  local sign = ""
  if copper < 0 then
    sign, copper = "-", -copper
  end
  local gold = math.floor(copper / 10000)
  local silver = math.floor((copper % 10000) / 100)
  local str = sign
  if gold > 0 then
    str = str .. gold .. "g "
  end
  if silver > 0 or gold > 0 then
    str = str .. silver .. "s "
  end
  return str .. (copper % 100) .. "c"
end

-- Money with the game's coin icons; plain "1g 2s 3c" where those aren't available.
function ns.FormatCoins(copper)
  copper = math.floor(copper + 0.5)
  if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString and copper >= 0 then
    return C_CurrencyInfo.GetCoinTextureString(copper)
  end
  return ns.FormatMoney(copper)
end

-- 1234567 -> "1,234,567" (the game's separator where available).
function ns.FormatNumber(n)
  n = math.floor(n + 0.5)
  if BreakUpLargeNumbers then
    return BreakUpLargeNumbers(n)
  end
  local s = tostring(math.abs(n))
  local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return (n < 0 and "-" or "") .. formatted
end

-- Seconds -> "2d 3h 14m", "3h 14m", "14m 5s" or "5s".
function ns.FormatDuration(sec)
  sec = math.max(0, math.floor(sec + 0.5))
  local d, h = math.floor(sec / 86400), math.floor(sec % 86400 / 3600)
  local m, s = math.floor(sec % 3600 / 60), sec % 60
  if d > 0 then
    return string.format("%dd %dh %dm", d, h, m)
  elseif h > 0 then
    return string.format("%dh %dm", h, m)
  elseif m > 0 then
    return string.format("%dm %ds", m, s)
  end
  return s .. "s"
end

-- A time() value -> "15 Dec 2026, 20:53".
function ns.FormatDate(t)
  return date("%d %b %Y, %H:%M", t)
end

-- A time() value -> "15 Dec 2026".
function ns.FormatDay(t)
  return date("%d %b %Y", t)
end

-- "|cffrrggbbName|r" in the class colour, or the plain name if the class isn't known.
function ns.ClassColored(name, classFile)
  local color = classFile and C_ClassColor and C_ClassColor.GetClassColor(classFile)
  if not color then
    return name
  end
  local r, g, b = math.floor(color.r * 255), math.floor(color.g * 255), math.floor(color.b * 255)
  return string.format("|cff%02x%02x%02x%s|r", r, g, b, name)
end

-- XML templates aren't in the ForeverAPI reference, so only use one the client says it has.
function ns.Template(name)
  if DoesTemplateExist and DoesTemplateExist(name) then
    return name
  end
  return nil
end

-- Tooltip-style background, if the frame supports backdrops.
function ns.ApplyBackdrop(frame)
  if not frame.SetBackdrop then
    return
  end
  frame:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  frame:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
  frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
end

function ns.CreateBackdropFrame(name, parent)
  local frame = CreateFrame("Frame", name, parent, ns.Template("BackdropTemplate"))
  ns.ApplyBackdrop(frame)
  return frame
end

function ns.CreateButton(parent, width, text, onClick)
  local b = CreateFrame("Button", nil, parent, ns.Template("UIPanelButtonTemplate"))
  b:SetWidth(width)
  b:SetHeight(22)
  if not b:GetFontString() then
    -- No template: make a plain text button.
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
  end
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

-- A checkbox with a label. Without the template it falls back to a button showing [x] / [ ].
function ns.CreateCheck(parent, label, onClick)
  local template = ns.Template("UICheckButtonTemplate")
  local cb
  if template then
    cb = CreateFrame("CheckButton", nil, parent, template)
    cb:SetWidth(20)
    cb:SetHeight(20)
    local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetText(label)
    cb:SetScript("OnClick", function(self)
      onClick(self:GetChecked() and true or false)
    end)
  else
    cb = CreateFrame("Button", nil, parent)
    cb:SetWidth(150)
    cb:SetHeight(20)
    cb:SetNormalFontObject("GameFontHighlightSmall")
    local checked = false
    cb.SetChecked = function(self, v)
      checked = v and true or false
      self:SetText((checked and "[x] " or "[  ] ") .. label)
    end
    cb:SetScript("OnClick", function(self)
      self:SetChecked(not checked)
      onClick(checked)
    end)
    cb:SetChecked(false)
  end
  return cb
end

-- The game's search box (magnifier, "Search" hint, clear button) if the client has the template,
-- otherwise a plain box with its own hint. onText gets what's typed, trimmed and lowercased;
-- Enter and Escape leave the box, and Escape also calls onEscape.
function ns.CreateSearchBox(name, parent, width, onText, onEscape)
  local template = ns.Template("SearchBoxTemplate")
  -- Named: older versions of the template find their parts by the box's name.
  local box = CreateFrame("EditBox", name, parent, template)
  box:SetSize(width, 20)
  box:SetAutoFocus(false)
  box:SetMaxLetters(40)
  local function Changed(self)
    onText((self:GetText() or ""):lower():match("^%s*(.-)%s*$"))
  end
  local function Leave(self)
    self:ClearFocus()
  end
  local function Escape(self)
    self:ClearFocus()
    if onEscape then
      onEscape()
    end
  end
  if template then
    -- Keep the template's own handlers (clear button, hint): add to them.
    box:HookScript("OnTextChanged", Changed)
    box:HookScript("OnEnterPressed", Leave)
    if onEscape then
      box:HookScript("OnEscapePressed", Escape)
    end
    return box
  end
  box:SetFontObject("GameFontHighlightSmall")
  box:SetTextInsets(6, 6, 0, 0)
  local background = box:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints(box)
  background:SetColorTexture(0, 0, 0, 0.5)
  local hint = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  hint:SetPoint("LEFT", box, "LEFT", 6, 0)
  hint:SetText("|cff888888Search|r")
  box.hint = hint
  local function UpdateHint(self)
    hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
  end
  box:SetScript("OnTextChanged", function(self)
    UpdateHint(self)
    Changed(self)
  end)
  box:SetScript("OnEditFocusGained", UpdateHint)
  box:SetScript("OnEditFocusLost", UpdateHint)
  box:SetScript("OnEnterPressed", Leave)
  box:SetScript("OnEscapePressed", Escape)
  return box
end
