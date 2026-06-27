-- UI/SearchAll.lua
-- Búsqueda en TODOS los personajes cacheados: agrupa por personaje los ítems
-- que coinciden con la consulta (mismo lenguaje que la búsqueda normal).
-- Resultados de solo lectura (botones con bag/slot nil).
local _, ns = ...
local UI = ns.UI
local Cache = ns.Cache
local Const = ns.Const
local BAGANATOR_ASSET = "Interface\\AddOns\\WrathBags\\Assets\\Baganator\\"
local DARK_BACKDROP = {
  bgFile = BAGANATOR_ASSET .. "Skins\\dark-backgroundfile",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 32, edgeSize = 9,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local PAD = 12
local HEADER = 46
local SECTION_H = 16
local COLS = 8
local step = Const.SLOT_SIZE + Const.SLOT_GAP
local panel, child
local btns, hdrs, hdrPool = {}, {}, {}

local function classColor(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
if not c then return name end
  return ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, name)
end

local function releaseAll()
  for i = #btns, 1, -1 do UI.ReleaseButton(btns[i]); btns[i] = nil end
  for i = #hdrs, 1, -1 do hdrs[i]:Hide(); tinsert(hdrPool, hdrs[i]); hdrs[i] = nil end
end

local function acquireHeader()
  local h = tremove(hdrPool)
if not h then
    h = child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetJustifyH("LEFT")
  end
  h:Show()
  tinsert(hdrs, h)
  return h
end

-- Agrega por itemID los ítems del modelo que coinciden (sumando cantidades).
local function gatherMatches(model, tokens)
  local byId = {}
for _, data in pairs(model) do
    for s = 1, data.size do
      local it = data.slots[s]
if it and it.id and ns.Search.Match(it, tokens) then
        local e = byId[it.id]
if e then
          e.count = e.count + (it.count or 1)
        else
          byId[it.id] = { link = it.link, icon = it.icon, name = it.name,
                          quality = it.quality, id = it.id, count = it.count or 1 }
        end
      end
    end
  end
  local list = {}
for _, e in pairs(byId) do list[#list + 1] = e end
  table.sort(list, function(a, b)
    if a.quality ~= b.quality then return a.quality > b.quality end
    return (a.name or "") < (b.name or "")
  end)
  return list
end

function UI.SearchAllRefresh()
  if not panel or not panel:IsShown() then return end
  if InCombatLockdown() then return end   -- no posicionar frames seguros en combate
  releaseAll()

  local tokens = ns.Search.Parse(panel.query)
if not tokens then child:SetHeight(1); return end

  -- Dibuja una sección (cabecera + grid) y devuelve la nueva y.
  local function renderGroup(labelText, list, y)
    local h = acquireHeader()
h:ClearAllPoints()
    h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    h:SetText(labelText .. ("  |cff808080(%d)|r"):format(#list))
    y = y + SECTION_H
    for k, e in ipairs(list) do
      local b = UI.AcquireButton(child)
b:ClearAllPoints()
      b:SetPoint("TOPLEFT", child, "TOPLEFT",
        ((k - 1) % COLS) * step, -(y + floor((k - 1) / COLS) * step))
      b:SetItem(nil, nil, e)   -- solo lectura
      tinsert(btns, b)
    end
    return y + ceil(#list / COLS) * step + 8
  end

  local y = 0
-- Personajes (el actual usa el inventario vivo).
  for _, c in ipairs(Cache.GetCharList()) do
    local model = c.current and Cache.live or Cache.GetCharModel(c.realm, c.name)
if model then
      local list = gatherMatches(model, tokens)
if #list > 0 then y = renderGroup(classColor(c.name, c.class), list, y) end
    end
  end
  -- Bancos de hermandad.
  for _, g in ipairs(Cache.GetGuildList()) do
    local model = Cache.GetGuildModel(g.key)
if model then
      local list = gatherMatches(model, tokens)
if #list > 0 then y = renderGroup("|cff40ff40" .. g.name .. "|r", list, y) end
    end
  end

  child:SetHeight(y > 0 and y or 1)
end

local function build()
  local f = CreateFrame("Frame", "WrathBagsSearchAll", UIParent)
f:SetFrameStrata("DIALOG")
  f:SetWidth(COLS * step + PAD * 2 + 24)
  f:SetHeight(380)
  f:SetPoint("CENTER", -160, 0)
  f:SetBackdrop(DARK_BACKDROP)
  f:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
  f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  local titleFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
titleFS:SetPoint("TOPLEFT", PAD, -10)
  titleFS:SetText("Buscar en todos los personajes")

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 2, 2)

  local box = CreateFrame("EditBox", "WrathBagsSearchAllBox", f, "InputBoxTemplate")
box:SetHeight(20)
  box:SetPoint("TOPLEFT", PAD + 8, -26)
  box:SetPoint("TOPRIGHT", -PAD, -26)
  box:SetAutoFocus(true)
  box:SetScript("OnTextChanged", function(self)
    panel.query = self:GetText()
    UI.SearchAllRefresh()
  end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  f.box = box

  local scroll = CreateFrame("ScrollFrame", "WrathBagsSearchAllScroll", f, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", PAD, -HEADER)
  scroll:SetPoint("BOTTOMRIGHT", -30, PAD)
  child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(COLS * step)
  child:SetHeight(1)
  scroll:SetScrollChild(child)

  f:Hide()
  return f
end

function UI.SearchAllToggle(query)
  if not panel then panel = build() end
  if panel:IsShown() and not query then
    panel:Hide()
    return
  end
  panel:Show()
  if query and query ~= "" then
    panel.box:SetText(query)   -- dispara OnTextChanged -> refresh
  else
    UI.SearchAllRefresh()
  end
  panel.box:SetFocus()
end
