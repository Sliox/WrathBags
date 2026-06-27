-- UI/Currency.lua
-- Panel de monedas/divisas y texto compacto de monedas vigiladas.
local _, ns = ...
local UI = ns.UI

local BAGANATOR_ASSET = "Interface\\AddOns\\WrathBags\\Assets\\Baganator\\"
local DARK_BACKDROP = {
  bgFile = BAGANATOR_ASSET .. "Skins\\dark-backgroundfile",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 32, edgeSize = 9,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local PAD = 12
local ROW_H = 18
local SECTION_H = 18

local panel, child
local rows, rowPool = {}, {}
local headers, headerPool = {}, {}

function UI.CurrencyWatchedText()
  local parts = {}
  for i = 1, GetCurrencyListSize() do
    local _, isHeader, _, _, isWatched, count, _, icon = GetCurrencyListInfo(i)
    if not isHeader and isWatched and count and icon then
      parts[#parts + 1] = ("|T%s:14:14:0:0|t%d"):format(icon, count)
    end
  end
  if #parts == 0 then return "" end
  return "   " .. table.concat(parts, "  ")
end

local function classColor(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not c then return name end
  return ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, name)
end

local function acquireRow()
  local r = tremove(rowPool)
  if not r then
    r = CreateFrame("Frame", nil, child)
    r:SetHeight(ROW_H)
    r:EnableMouse(true)
    local l = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("LEFT", 6, 0); l:SetJustifyH("LEFT"); l:SetWidth(180)
    r.l = l
    local rt = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rt:SetPoint("RIGHT", -6, 0); rt:SetJustifyH("RIGHT")
    r.r = rt
    r:SetScript("OnEnter", function(self)
      if not self.data then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.title or "")
      local total = 0
      for _, e in ipairs(self.data) do
        total = total + e.count
        GameTooltip:AddDoubleLine(classColor(e.name, e.class), tostring(e.count), nil, nil, nil, 1, 1, 1)
      end
      GameTooltip:AddDoubleLine("Total cuenta", tostring(total), 1, 0.82, 0, 1, 1, 1)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  r:Show()
  tinsert(rows, r)
  return r
end

local function acquireHeader()
  local h = tremove(headerPool)
  if not h then
    h = CreateFrame("Button", nil, child)
    h:SetHeight(SECTION_H)
    local ind = h:CreateTexture(nil, "OVERLAY")
    ind:SetWidth(16); ind:SetHeight(16); ind:SetPoint("LEFT", 2, 0)
    h.ind = ind
    local fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("LEFT", 20, 0); fs:SetTextColor(1, 0.82, 0)
    h.text = fs
    h:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    h:SetScript("OnClick", function(self)
      local c = ns.Config.db.curCollapsed
      c[self.sec] = (not c[self.sec]) or nil
      UI.CurrencyRefresh()
    end)
  end
  h:Show()
  tinsert(headers, h)
  return h
end

local function liberateAll()
  for i = #rows, 1, -1 do rows[i].data = nil; rows[i]:Hide(); tinsert(rowPool, rows[i]); rows[i] = nil end
  for i = #headers, 1, -1 do headers[i]:Hide(); tinsert(headerPool, headers[i]); headers[i] = nil end
end

local function build()
  local f = CreateFrame("Frame", "WrathBagsCurrency", UIParent)
  f:SetFrameStrata("DIALOG")
  f:SetWidth(320); f:SetHeight(420)
  f:SetPoint("CENTER", -240, 0)
  f:SetBackdrop(DARK_BACKDROP)
  f:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
  f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOP", 0, -10)
  title:SetTextColor(1, 0.82, 0)
  title:SetText("Monedas")

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)

  local search = CreateFrame("EditBox", "WrathBagsCurrencySearch", f, "InputBoxTemplate")
  search:SetHeight(18); search:SetAutoFocus(false)
  search:SetPoint("TOPLEFT", PAD + 6, -34)
  search:SetPoint("TOPRIGHT", -PAD - 4, -34)
  search:SetScript("OnTextChanged", function(box)
    UI.curSearch = box:GetText():lower()
    UI.CurrencyRefresh()
  end)
  search:SetScript("OnEscapePressed", function(box) box:SetText(""); box:ClearFocus() end)

  local scroll = CreateFrame("ScrollFrame", "WrathBagsCurrencyScroll", f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", PAD, -58)
  scroll:SetPoint("BOTTOMRIGHT", -28, PAD)
  child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(280); child:SetHeight(1)
  scroll:SetScrollChild(child)

  f:Hide()
  return f
end

local function matches(name)
  local q = UI.curSearch
  if not q or q == "" then return true end
  return name and name:lower():find(q, 1, true) and true or false
end

local function buildSections()
  local sections = {}

  local watched = {}
  for i = 1, GetCurrencyListSize() do
    local name, isHeader, _, _, isW, count, _, icon = GetCurrencyListInfo(i)
    if not isHeader and isW and name then
      watched[#watched + 1] = { name = name, icon = icon, count = count or 0 }
    end
  end
  if #watched > 0 then sections[#sections + 1] = { name = "Seguidas", items = watched } end

  local section
  for i = 1, GetCurrencyListSize() do
    local name, isHeader, _, _, _, count, _, icon = GetCurrencyListInfo(i)
    if isHeader then
      section = { name = name or "-", items = {} }
      sections[#sections + 1] = section
    elseif name and section then
      section.items[#section.items + 1] = { name = name, icon = icon, count = count or 0 }
    end
  end

  local pvp = { name = "PvP", items = {} }
  local honor = GetHonorCurrency and GetHonorCurrency() or 0
  local arena = GetArenaCurrency and GetArenaCurrency() or 0
  if honor > 0 then pvp.items[#pvp.items + 1] = { name = "Honor", count = honor } end
  if arena > 0 then pvp.items[#pvp.items + 1] = { name = "Puntos de arena", count = arena } end
  if #pvp.items > 0 then sections[#sections + 1] = pvp end

  return sections
end

function UI.CurrencyRefresh()
  if not panel or not panel:IsShown() then return end
  if ns.Currencies then ns.Currencies.Scan() end
  liberateAll()

  local acc = {}
  if ns.Currencies then
    for _, m in ipairs(ns.Currencies.GetAccount()) do acc[m.name] = m.perChar end
  end

  local collapsed = ns.Config.db.curCollapsed
  local y = 0
  for _, sec in ipairs(buildSections()) do
    local visible = {}
    for _, it in ipairs(sec.items) do
      if matches(it.name) then visible[#visible + 1] = it end
    end
    if #visible > 0 then
      local isCollapsed = collapsed[sec.name]
      local h = acquireHeader()
      h.sec = sec.name
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
      h:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -y)
      h.ind:SetTexture(isCollapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
      h.text:SetText(("%s |cff808080(%d)|r"):format(sec.name, #visible))
      y = y + SECTION_H

      if not isCollapsed then
        for _, it in ipairs(visible) do
          local r = acquireRow()
          r:ClearAllPoints()
          r:SetPoint("TOPLEFT", child, "TOPLEFT", 8, -y)
          r:SetPoint("TOPRIGHT", child, "TOPRIGHT", -8, -y)
          r.l:SetText(it.icon and ("|T%s:14:14:0:0|t %s"):format(it.icon, it.name) or it.name)
          r.r:SetText(it.count)
          r.title = it.name
          r.data = acc[it.name]
          y = y + ROW_H
        end
      end
    end
  end

  child:SetHeight(y > 0 and y or 1)
end

function UI.CurrencyToggle()
  if not panel then panel = build() end
  if panel:IsShown() then
    panel:Hide()
  else
    panel:Show()
    UI.CurrencyRefresh()
  end
end