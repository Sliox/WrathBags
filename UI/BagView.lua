-- UI/BagView.lua
-- Vistas de inventario. Hay DOS ventanas independientes, cada una con su propio
-- estado (botones, cabeceras, búsqueda): la mochila (bolsas 0-4) y el banco
-- (-1 y 5-11). La de la mochila además permite ver inventarios cacheados de
-- otros personajes / bancos de hermandad (solo lectura).
local _, ns = ...
local UI = ns.UI
local Const = ns.Const
local Cache = ns.Cache
local Events = ns.Events
local Util = ns.Util

local PAD = 10
local HEADER = 64       -- barra superior Baganator: iconos + busqueda
local FOOTER = 28       -- barra inferior (monedas + dinero + libres)
local SECTION_H = 18
local SECTION_GAP = 6

local dirty = false   -- cambios pendientes de pintar por estar en combate

----------------------------------------------------------------------
-- Utilidades comunes
----------------------------------------------------------------------
local function classColored(label, class)
  local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not cc then return label end
  return ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, label)
end

local function listOf(ids)
  local o = {}
  for _, b in ipairs(ids) do o[#o + 1] = b end
  return o
end

local function fullOrder()
  local o = listOf(Const.BAG_IDS)
  for _, b in ipairs(Const.BANK_BAG_IDS) do o[#o + 1] = b end
  return o
end

local function gatherItems(model, order)
  local list = {}
  for _, bag in ipairs(order) do
    local data = model[bag]
    if data then
      for slot = 1, data.size do
        if data.slots[slot] then
          list[#list + 1] = { item = data.slots[slot], bag = bag, slot = slot }
        end
      end
    end
  end
  return list
end

local ASSET = "Interface\\AddOns\\WrathBags\\Assets\\"
local BAGANATOR_ASSET = ASSET .. "Baganator\\"

-- Backdrop oscuro basado en el skin Dark de Baganator.
local DARK_BACKDROP = {
  bgFile = BAGANATOR_ASSET .. "Skins\\dark-backgroundfile",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 32, edgeSize = 9,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local CHIP_BACKDROP = {
  bgFile = BAGANATOR_ASSET .. "Skins\\dark-backgroundfile",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 32, edgeSize = 6,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
local SEARCH_BACKDROP = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 16, edgeSize = 6,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
-- Botón compacto oscuro (estilo de los controles de Baganator). SetText/Enable
-- siguen funcionando porque le damos un FontString y FontObjects.
local function chip(parent, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(20); b:SetWidth(w or 22)
  b:SetBackdrop(CHIP_BACKDROP)
  b:SetBackdropColor(0, 0, 0, 0.55)
  b:SetBackdropBorderColor(0.18, 0.18, 0.18, 1)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetNormalFontObject("GameFontHighlightSmall")
  b:SetHighlightFontObject("GameFontNormalSmall")
  b:SetDisabledFontObject("GameFontDisableSmall")
  b:SetScript("OnEnter", function(self) self:SetBackdropColor(0.15, 0.15, 0.15, 0.85) end)
  b:SetScript("OnLeave", function(self) self:SetBackdropColor(0, 0, 0, 0.55) end)
  return b
end
----------------------------------------------------------------------
-- Iconos y botones: layout/estados basados en BaganatorTooltipIconButton.
----------------------------------------------------------------------
local function setIcon(b, file, size)
  if not b.iconTex then
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetPoint("CENTER")
    b.iconTex = t
    b.parts[#b.parts + 1] = t
  end
  size = size or 16
  b.iconTex:SetWidth(size); b.iconTex:SetHeight(size)
  b.iconTex:SetTexture(file:find("\\", 1, true) and file or BAGANATOR_ASSET .. file)
end

local function iconBase(parent, tooltip)
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(32); b:SetHeight(22)
  b:SetBackdrop(CHIP_BACKDROP)
  b.parts = {}
  local function paint(state)
    if state == "hover" then
      b:SetBackdropColor(0.18, 0.18, 0.18, 0.88); b:SetBackdropBorderColor(0.36, 0.36, 0.36, 1)
    elseif state == "pressed" then
      b:SetBackdropColor(0.10, 0.10, 0.10, 0.9); b:SetBackdropBorderColor(0.46, 0.46, 0.46, 1)
    elseif state == "disabled" then
      b:SetBackdropColor(0, 0, 0, 0.18); b:SetBackdropBorderColor(0.12, 0.12, 0.12, 1)
    else
      b:SetBackdropColor(0, 0, 0, 0.55); b:SetBackdropBorderColor(0.18, 0.18, 0.18, 1)
    end
  end
  b.paint = paint
  paint("normal")
  b.SetIconAlpha = function(self, a)
    for _, t in ipairs(self.parts) do t:SetAlpha(a) end
  end
  b:SetScript("OnEnter", function(self)
    if self:IsEnabled() == 1 then paint("hover") end
    if tooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(tooltip); GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    paint(self:IsEnabled() == 1 and "normal" or "disabled"); GameTooltip:Hide()
  end)
  b:SetScript("OnMouseDown", function(self) if self:IsEnabled() == 1 then paint("pressed") end end)
  b:SetScript("OnMouseUp", function(self) paint(self:IsEnabled() == 1 and "hover" or "disabled") end)
  b:SetScript("OnDisable", function(self) paint("disabled"); self:SetIconAlpha(0.35) end)
  b:SetScript("OnEnable", function(self) paint("normal"); self:SetIconAlpha(1) end)
  return b
end

local function iconSort(parent)
  local b = iconBase(parent, "Ordenar")
  setIcon(b, "Sorting.tga", 17)
  return b
end

local function iconCustomise(parent, tip)
  local b = iconBase(parent, tip)
  setIcon(b, "Cog.tga", 17)
  return b
end

local function iconTransfer(parent)
  local b = iconBase(parent, "Transferir")
  setIcon(b, "Transfer.tga", 16)
  return b
end

local function iconBank(parent)
  local b = iconBase(parent, "Banco")
  setIcon(b, "Chest.tga", 16)
  return b
end

local function iconGuild(parent)
  local b = iconBase(parent, "Banco de hermandad")
  setIcon(b, "Guild.tga", 15)
  return b
end

local function iconAllCharacters(parent)
  local b = iconBase(parent, "Todos los personajes")
  setIcon(b, "All_Characters.tga", 16)
  return b
end

local function iconCurrency(parent)
  local b = iconBase(parent, "Monedas")
  setIcon(b, "Currency.tga", 15)
  return b
end

local function iconSavedSearches(parent)
  local b = iconBase(parent, "Busquedas guardadas")
  setIcon(b, "SavedSearches.tga", 14)
  return b
end

local function iconMode(parent)
  local b = iconBase(parent, "Vista")
  setIcon(b, "Bags.tga", 16)
  b.SetGrid = function(self, on)
    self.iconTex:SetTexture(on and (BAGANATOR_ASSET .. "Bags.tga") or (ASSET .. "list"))
  end
  return b
end

----------------------------------------------------------------------
-- Clase View
----------------------------------------------------------------------
local View = {}
View.__index = View

function View:Build()
  local f = CreateFrame("Frame", self.id, UIParent)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetBackdrop(DARK_BACKDROP)
  f:SetBackdropColor(0.05, 0.05, 0.05, 0.90)
  f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  local pointKey = self.pointKey
  f:SetScript("OnDragStart", function(fr)
    if not ns.Config.db.locked then fr:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(fr)
    fr:StopMovingOrSizing()
    local point, _, _, x, y = fr:GetPoint()
    ns.Config.db[pointKey] = { point = point, x = x, y = y }
  end)

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -1)

  local titleFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  titleFS:SetPoint("TOP", 0, -8)
  titleFS:SetTextColor(1, 0.82, 0)
  titleFS:SetText(self.title)
  f.titleFS = titleFS

  local customiseBtn = iconCustomise(f, "Personalizar")
  customiseBtn:SetPoint("TOPRIGHT", close, "TOPLEFT", 0, -1)
  customiseBtn:SetScript("OnClick", function() UI.EditorToggle() end)
  f.customiseBtn = customiseBtn

  local scopeArg = self.isBank and "bank" or "bags"
  local sortBtn = iconSort(f)
  sortBtn:SetPoint("RIGHT", customiseBtn, "LEFT", 0, 0)
  sortBtn:SetScript("OnClick", function() ns.Sort.Start(scopeArg) end)
  f.sortBtn = sortBtn

  local transferBtn = iconTransfer(f)
  transferBtn:SetPoint("RIGHT", sortBtn, "LEFT", 0, 0)
  transferBtn:SetScript("OnClick", function()
    if ns.Bank and ns.Bank.AtBank and ns.Bank.AtBank() then
      ns.Bank.Deposit("all")
    elseif ns.Junk and ns.Junk.AtMerchant and ns.Junk.AtMerchant() then
      ns.Junk.SellAll()
    end
  end)
  transferBtn:Hide()
  f.transferBtn = transferBtn

  local firstTop
  if not self.isBank and not self.isGuild then
    local bankBtn = iconBank(f)
    bankBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -1)
    bankBtn:SetScript("OnClick", function()
      UI.ToggleBank()
    end)
    firstTop = bankBtn

    local guildBtn = iconGuild(f)
    guildBtn:SetPoint("LEFT", bankBtn, "RIGHT", 0, 0)
    guildBtn:SetScript("OnClick", function()
      UI.ToggleBankGuild()
    end)

    local allBtn = iconAllCharacters(f)
    allBtn:SetPoint("LEFT", guildBtn, "RIGHT", 0, 0)
    allBtn:SetScript("OnClick", function() self:CycleChar() end)

    local modeBtn = iconMode(f)
    modeBtn:SetPoint("LEFT", allBtn, "RIGHT", 0, 0)
    modeBtn:SetScript("OnClick", function()
      ns.Config.db.grouped = not ns.Config.db.grouped
      UI.Refresh()
    end)
    modeBtn:SetGrid(ns.Config.db.grouped)
    f.modeBtn = modeBtn
  elseif self.isBank then
    local allBtn = iconAllCharacters(f)
    allBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -1)
    allBtn:SetScript("OnClick", function() self:CycleBankCharacter() end)
    firstTop = allBtn

    local guildBtn = iconGuild(f)
    guildBtn:SetPoint("LEFT", allBtn, "RIGHT", 0, 0)
    guildBtn:SetScript("OnClick", function() self:CycleBankGuild() end)

    local modeBtn = iconMode(f)
    modeBtn:SetPoint("LEFT", guildBtn, "RIGHT", 0, 0)
    modeBtn:SetScript("OnClick", function()
      ns.Config.db.grouped = not ns.Config.db.grouped
      UI.Refresh()
    end)
    modeBtn:SetGrid(ns.Config.db.grouped)
    f.modeBtn = modeBtn
  else
    local modeBtn = iconMode(f)
    modeBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -1)
    modeBtn:SetScript("OnClick", function()
      ns.Config.db.grouped = not ns.Config.db.grouped
      UI.Refresh()
    end)
    modeBtn:SetGrid(ns.Config.db.grouped)
    f.modeBtn = modeBtn
    firstTop = modeBtn
  end
  f.firstTopButton = firstTop

  local helpBtn = iconBase(f, nil)
  helpBtn:SetPoint("TOPRIGHT", -PAD, -29)
  setIcon(helpBtn, ASSET .. "help", 14)
  helpBtn:SetScript("OnEnter", function(self2)
    self2.paint("hover")
    GameTooltip:SetOwner(self2, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine("WrathBags", 1, 0.82, 0)
    GameTooltip:AddLine("Busqueda: q:4  /  t:arma  /  ilvl:>80", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("/wb find  /  buscar en todos los personajes", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("/wb cur  /  monedas", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  helpBtn:SetScript("OnLeave", function(self2) self2.paint("normal"); GameTooltip:Hide() end)

  local findBtn = iconBase(f, "Buscar en todos los personajes")
  findBtn:SetPoint("RIGHT", helpBtn, "LEFT", -3, 0)
  setIcon(findBtn, "Search.tga", 14)
  findBtn:SetScript("OnClick", function() UI.SearchAllToggle(f.search and f.search:GetText()) end)

  local savedBtn = iconSavedSearches(f)
  savedBtn:SetPoint("RIGHT", findBtn, "LEFT", -3, 0)
  savedBtn:Disable()

  local search = CreateFrame("EditBox", self.id .. "Search", f, "InputBoxTemplate")
  search:SetHeight(22); search:SetAutoFocus(false)
  search:SetBackdrop(SEARCH_BACKDROP)
  search:SetBackdropColor(0, 0, 0, 0.55)
  search:SetBackdropBorderColor(0.18, 0.18, 0.18, 1)
  if search.SetTextInsets then search:SetTextInsets(8, 8, 0, 0) end
  for _, suffix in ipairs({"Left", "Right", "Middle"}) do
    local region = _G[search:GetName() .. suffix]
    if region then region:Hide() end
  end
  search:SetPoint("TOPLEFT", PAD + 5, -28)
  search:SetPoint("RIGHT", savedBtn, "LEFT", -3, 0)
  search:SetScript("OnTextChanged", function(box)
    self.searchText = box:GetText():lower()
    self:ApplySearch()
  end)
  search:SetScript("OnEscapePressed", function(box) box:SetText(""); box:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
  search:SetScript("OnEnter", function(box)
    GameTooltip:SetOwner(box, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Busqueda", 1, 1, 1)
    GameTooltip:AddLine("texto = nombre", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("q:4  calidad (0-5)", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("t:arma  tipo/subtipo", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("ilvl:>80  nivel de objeto", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  search:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.search = search

  local currencyBtn = iconCurrency(f)
  currencyBtn:SetPoint("BOTTOMLEFT", PAD, 5)
  currencyBtn:SetScript("OnClick", function() UI.CurrencyToggle() end)
  f.currencyBtn = currencyBtn

  local free = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  free:SetPoint("LEFT", currencyBtn, "RIGHT", 5, 0)
  f.free = free

  if not self.isBank and not self.isGuild then
    local sellBtn = chip(f, 104)
    sellBtn:SetPoint("BOTTOM", -56, 6)
    sellBtn:SetText("Vender basura")
    sellBtn:SetScript("OnClick", function() ns.Junk.SellAll() end)
    sellBtn:Hide()
    f.sellBtn = sellBtn

    local depositBtn = chip(f, 84)
    depositBtn:SetPoint("BOTTOM", -52, 6)
    depositBtn:SetText("Depositar")
    depositBtn:SetScript("OnClick", function() ns.Bank.Deposit("all") end)
    depositBtn:Hide()
    f.depositBtn = depositBtn

    local restockBtn = chip(f, 72)
    restockBtn:SetPoint("LEFT", depositBtn, "RIGHT", 4, 0)
    restockBtn:SetText("Restock")
    restockBtn:SetScript("OnClick", function() ns.Bank.Deposit("restock") end)
    restockBtn:Hide()
    f.restockBtn = restockBtn

    local money = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    money:SetPoint("BOTTOMRIGHT", -PAD, 7)
    f.money = money

    local moneyHover = CreateFrame("Frame", nil, f)
    moneyHover:SetPoint("TOPLEFT", money, "TOPLEFT", -2, 2)
    moneyHover:SetPoint("BOTTOMRIGHT", money, "BOTTOMRIGHT", 2, -2)
    moneyHover:EnableMouse(true)
    moneyHover:SetScript("OnEnter", function(mh)
      local curRealm, curName = GetRealmName(), UnitName("player")
      local list, total = {}, 0
      for name, rec in pairs(WRATHBAGS_DATA[curRealm] or {}) do
        local m = (name == curName) and GetMoney() or (rec.money or 0)
        total = total + m
        list[#list + 1] = { name = name, money = m, class = rec.class }
      end
      table.sort(list, function(a, b) return a.money > b.money end)
      GameTooltip:SetOwner(mh, "ANCHOR_LEFT")
      GameTooltip:AddLine("Oro del reino", 1, 0.82, 0)
      GameTooltip:AddDoubleLine("Total", Util.FormatMoney(total), 1, 0.82, 0, 1, 1, 1)
      GameTooltip:AddLine(" ")
      for _, e in ipairs(list) do
        GameTooltip:AddDoubleLine(classColored(e.name, e.class), Util.FormatMoney(e.money), nil, nil, nil, 1, 1, 1)
      end
      GameTooltip:Show()
    end)
    moneyHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  local p = ns.Config.db[self.pointKey]
  if p then
    f:SetPoint(p.point, UIParent, p.point, p.x, p.y)
  else
    f:SetPoint("CENTER", self.isBank and -220 or 0, 0)
  end
  f:SetScale(ns.Config.db.scale or 1)
  f:Hide()
  return f
end

function View:LiberateButtons()
  for i = #self.buttons, 1, -1 do
    UI.ReleaseButton(self.buttons[i])
    self.buttons[i] = nil
  end
end

function View:AcquireHeader()
  local h = tremove(self.headerPool)
  if not h then
    h = CreateFrame("Button", nil, self.frame)
    h:SetHeight(SECTION_H)

    -- Línea divisoria por encima de la cabecera (estilo Baganator).
    local div = h:CreateTexture(nil, "ARTWORK")
    div:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
    div:SetVertexColor(0.5, 0.5, 0.55, 0.5)
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 0, 1)
    div:SetPoint("TOPRIGHT", 0, 1)
    h.div = div

    -- Indicador +/- (texturas estándar de Blizzard).
    local ind = h:CreateTexture(nil, "OVERLAY")
    ind:SetWidth(16); ind:SetHeight(16)
    ind:SetPoint("LEFT", 0, -1)
    h.ind = ind

    local fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("LEFT", 18, 0); fs:SetJustifyH("LEFT")
    fs:SetTextColor(1, 0.82, 0)        -- dorado
    h.text = fs

    h:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    h:SetScript("OnClick", function(self2)
      local c = ns.Config.db.collapsed
      c[self2.cat] = (not c[self2.cat]) or nil
      UI.Refresh()
    end)
  end
  h:Show()
  tinsert(self.headers, h)
  return h
end

function View:LiberateHeaders()
  for i = #self.headers, 1, -1 do
    self.headers[i]:Hide()
    tinsert(self.headerPool, self.headers[i])
    self.headers[i] = nil
  end
end

function View:PlaceButton(item, isLive, bag, slot, col, row, top, step)
  local btn = UI.AcquireButton(self.frame)
  btn:ClearAllPoints()
  btn:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD + col * step, -(top + row * step))
  btn:SetItem(isLive and bag or nil, isLive and slot or nil, item)
  tinsert(self.buttons, btn)
end

function View:LayoutFlat(model, isLive, cols, order)
  local step = Const.SLOT_SIZE + Const.SLOT_GAP
  local showEmpty = isLive or self.isBank
  local i = 0
  for _, bag in ipairs(order) do
    local data = model[bag]
    if data then
      for slot = 1, data.size do
        local item = data.slots[slot]
        -- En vivo mostramos las ranuras vacías (tu inventario). En vistas de
        -- solo lectura (otro personaje / banco de hermandad) las omitimos, para
        -- no pintar cientos de huecos y dejar el grid compacto.
        if showEmpty or item then
          self:PlaceButton(item, isLive, bag, slot, i % cols, floor(i / cols), HEADER, step)
          i = i + 1
        end
      end
    end
  end
  local rows = ceil(i / cols)
  if rows < 1 then rows = 1 end
  return PAD * 2 + cols * step - Const.SLOT_GAP,
         HEADER + rows * step - Const.SLOT_GAP + FOOTER
end

function View:LayoutGrouped(model, isLive, cols, order)
  local step = Const.SLOT_SIZE + Const.SLOT_GAP

  local cats = {}
  local empty = {}
  for _, e in ipairs(gatherItems(model, order)) do
    local _, _, _, _, _, itype, isub = GetItemInfo(e.item.link)
    e.subtype = isub or ""
    local key = ns.Categories.Assign(e.item) or itype or "Otros"
    cats[key] = cats[key] or {}
    tinsert(cats[key], e)
  end
  if isLive or self.isBank then
    for _, bag in ipairs(order) do
      local data = model[bag]
      if data then
        for slot = 1, data.size do
          if not data.slots[slot] then
            empty[#empty + 1] = { item = false, bag = bag, slot = slot }
          end
        end
      end
    end
  end

  local names, seen = {}, {}
  for _, n in ipairs(ns.Categories.OrderedNames()) do
    if cats[n] then names[#names + 1] = n; seen[n] = true end
  end
  local rest = {}
  for k in pairs(cats) do if not seen[k] then rest[#rest + 1] = k end end
  table.sort(rest, function(a, b)
    if a == "Otros" then return false end
    if b == "Otros" then return true end
    return a < b
  end)
  for _, k in ipairs(rest) do names[#names + 1] = k end

  local collapsed = ns.Config.db.collapsed
  local rowWidth = cols * step - Const.SLOT_GAP
  local y = HEADER
  for _, cat in ipairs(names) do
    local entries = cats[cat]
    local isCollapsed = collapsed[cat]

    local h = self:AcquireHeader()
    h.cat = cat
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD, -y)
    h:SetWidth(rowWidth)
    h.ind:SetTexture(isCollapsed
      and "Interface\\Buttons\\UI-PlusButton-Up"
      or "Interface\\Buttons\\UI-MinusButton-Up")
    h.text:SetText(("%s  |cff808080(%d)|r"):format(cat, #entries))
    if y > HEADER then h.div:Show() else h.div:Hide() end   -- sin línea en la primera
    y = y + SECTION_H

    if isCollapsed then
      y = y + SECTION_GAP
    else
      table.sort(entries, function(a, b)
        if a.subtype ~= b.subtype then return a.subtype < b.subtype end
        if a.item.quality ~= b.item.quality then return a.item.quality > b.item.quality end
        return (a.item.name or "") < (b.item.name or "")
      end)
      for k, e in ipairs(entries) do
        self:PlaceButton(e.item, isLive, e.bag, e.slot, (k - 1) % cols, floor((k - 1) / cols), y, step)
      end
      y = y + ceil(#entries / cols) * step + SECTION_GAP
    end
  end

  if #empty > 0 then
    local cat = "Espacios libres"
    local isCollapsed = collapsed[cat]

    local h = self:AcquireHeader()
    h.cat = cat
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD, -y)
    h:SetWidth(rowWidth)
    h.ind:SetTexture(isCollapsed
      and "Interface\\Buttons\\UI-PlusButton-Up"
      or "Interface\\Buttons\\UI-MinusButton-Up")
    h.text:SetText(("%s  |cff808080(%d)|r"):format(cat, #empty))
    if y > HEADER then h.div:Show() else h.div:Hide() end
    y = y + SECTION_H

    if isCollapsed then
      y = y + SECTION_GAP
    else
      for k, e in ipairs(empty) do
        self:PlaceButton(e.item, isLive, e.bag, e.slot, (k - 1) % cols, floor((k - 1) / cols), y, step)
      end
      y = y + ceil(#empty / cols) * step + SECTION_GAP
    end
  end

  local width = PAD * 2 + cols * step - Const.SLOT_GAP
  local height = y - SECTION_GAP + FOOTER
  local minH = HEADER + step + FOOTER
  return width, (height > minH and height or minH)
end

-- model, money, isLive, label, class, order
function View:Provider()
  if self.isBank then
    if self.viewChar and self.viewChar.guild then
      local model, order, label, tabInfo = Cache.GetGuildModel(self.viewChar.guild)
      if not model then self.viewChar = nil; return self:Provider() end
      return model, 0, false, "Banco de hermandad: " .. (label or self.viewChar.name or "Hermandad"), nil, order, tabInfo
    end
    if self.viewChar and self.viewChar.realm and self.viewChar.name then
      local model, money, class = Cache.GetCharModel(self.viewChar.realm, self.viewChar.name)
      if not model then self.viewChar = nil; return self:Provider() end
      return model, money or 0, false, "Banco de " .. self.viewChar.name, class, listOf(Const.BANK_BAG_IDS)
    end
    if Cache.bankOpen then
      return Cache.live, 0, true, "Banco de " .. UnitName("player"), select(2, UnitClass("player")), listOf(Const.BANK_BAG_IDS)
    end
    local realm, name = GetRealmName(), UnitName("player")
    local model, money, class = Cache.GetCharModel(realm, name)
    if model then
      return model, money or 0, false, "Banco de " .. name, class, listOf(Const.BANK_BAG_IDS)
    end
    return Cache.EmptyBankModel(), 0, false, "Banco de " .. name, select(2, UnitClass("player")), listOf(Const.BANK_BAG_IDS)
  end
  if self.isGuild then
    if not self.viewChar or not self.viewChar.guild then
      return {}, 0, false, self.title, nil, {}, nil
    end
    local model, order, label, tabInfo = Cache.GetGuildModel(self.viewChar.guild)
    if not model then return {}, 0, false, self.title, nil, {}, nil end
    return model, 0, false, "|cff40ff40" .. (label or "Hermandad") .. "|r", nil, order, tabInfo
  end
  if not self.viewChar then
    return Cache.live, (Cache.money or GetMoney()), true,
      UnitName("player"), select(2, UnitClass("player")), listOf(Const.BAG_IDS)
  end
  if self.viewChar.guild then
    local model, order, label, tabInfo = Cache.GetGuildModel(self.viewChar.guild)
    if not model then self.viewChar = nil; return self:Provider() end
    return model, 0, false, "|cff40ff40" .. (label or "Hermandad") .. "|r", nil, order, tabInfo
  end
  local model, money, class = Cache.GetCharModel(self.viewChar.realm, self.viewChar.name)
  if not model then self.viewChar = nil; return self:Provider() end
  return model, money or 0, false, self.viewChar.name, class, fullOrder()
end

-- Botones de pestaña para el banco de hermandad (columna a la derecha).
function View:HideGuildTabs()
  if not self.tabBtns then return end
  for i = #self.tabBtns, 1, -1 do
    self.tabBtns[i]:Hide()
    tinsert(self.tabPool, self.tabBtns[i])
    self.tabBtns[i] = nil
  end
end

function View:BuildGuildTabs(order, tabInfo)
  self.tabBtns = self.tabBtns or {}
  self.tabPool = self.tabPool or {}
  self:HideGuildTabs()
  for idx, tab in ipairs(order) do
    local b = tremove(self.tabPool)
    if not b then
      b = CreateFrame("Button", nil, self.frame)
      b:SetWidth(34); b:SetHeight(34)
      b:SetBackdrop(CHIP_BACKDROP)
      local icon = b:CreateTexture(nil, "ARTWORK")
      icon:SetPoint("TOPLEFT", 3, -3); icon:SetPoint("BOTTOMRIGHT", -3, 3)
      b.icon = icon
      b:SetScript("OnClick", function(btn) self.guildTab = btn.tab; self:Refresh() end)
      b:SetScript("OnEnter", function(btn)
        if btn.tabName then
          GameTooltip:SetOwner(btn, "ANCHOR_RIGHT"); GameTooltip:SetText(btn.tabName); GameTooltip:Show()
        end
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local info = tabInfo and tabInfo[tab]
    b.tab = tab
    b.tabName = (info and info.name) or ("Pestaña " .. tab)
    b.icon:SetTexture((info and info.icon) or "Interface\\Icons\\INV_Misc_Bag_10")
    b:SetBackdropColor(0.12, 0.12, 0.14, 0.9)
    if tab == self.guildTab then
      b:SetBackdropBorderColor(1, 0.82, 0, 1)
    else
      b:SetBackdropBorderColor(0.3, 0.3, 0.36, 1)
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self.frame, "TOPRIGHT", 3, -(HEADER + (idx - 1) * 38))
    b:Show()
    self.tabBtns[#self.tabBtns + 1] = b
  end
end

function View:Refresh()
  local f = self.frame
  if not f or not f:IsShown() then return end
  if InCombatLockdown() then dirty = true; return end
  self:LiberateButtons()
  self:LiberateHeaders()

  local model, money, isLive, label, class, order, tabInfo = self:Provider()

  -- Banco de hermandad: mostrar pestañas y solo la seleccionada.
  if self.viewChar and self.viewChar.guild and #order > 0 then
    if not self.guildTab or not model[self.guildTab] then self.guildTab = order[1] end
    self:BuildGuildTabs(order, tabInfo)
    order = { self.guildTab }
  else
    self:HideGuildTabs()
  end
  local cols = ns.Config.db.columns or Const.COLS_DEFAULT

  local width, height
  if ns.Config.db.grouped then
    width, height = self:LayoutGrouped(model, isLive, cols, order)
  else
    width, height = self:LayoutFlat(model, isLive, cols, order)
  end
  f:SetWidth(width)
  f:SetHeight(height)

  local free = 0
  for _, bag in ipairs(order) do
    local data = model[bag]
    if data then
      for s = 1, data.size do
        if not data.slots[s] then free = free + 1 end
      end
    end
  end
  f.free:SetText(free .. " libres")
  f.modeBtn:SetGrid(ns.Config.db.grouped)
  if isLive then
    f.sortBtn:Enable(); f.sortBtn:SetIconAlpha(1)
  else
    f.sortBtn:Disable(); f.sortBtn:SetIconAlpha(0.35)
  end

  if self.isBank then
    f.titleFS:SetText(classColored(label, class))
  elseif self.isGuild then
    f.titleFS:SetText(label or self.title)
  else
    f.titleFS:SetText(classColored(label, class) .. " bolsas")
  end

  local canSell = isLive and ns.Junk and ns.Junk.AtMerchant and ns.Junk.AtMerchant()
  local canDeposit = isLive and ns.Bank and ns.Bank.AtBank and ns.Bank.AtBank()
  if f.transferBtn then
    if (not self.isBank and not self.isGuild) and (canSell or canDeposit) then
      f.transferBtn:Show()
    else
      f.transferBtn:Hide()
    end
  end

  if not self.isBank and not self.isGuild then
    local moneyText = Util.FormatMoney(money)
    if isLive and UI.CurrencyWatchedText then
      moneyText = moneyText .. UI.CurrencyWatchedText()
    end
    f.money:SetText(moneyText)

    if canSell then
      f.sellBtn:Show()
    else
      f.sellBtn:Hide()
    end
    if canDeposit then
      f.depositBtn:Show(); f.restockBtn:Show()
    else
      f.depositBtn:Hide(); f.restockBtn:Hide()
    end
  end

  self:ApplySearch()
end

function View:ApplySearch()
  local tokens = ns.Search.Parse(self.searchText)
  for _, b in ipairs(self.buttons) do
    local on = (not tokens) or ns.Search.Match(b.item, tokens)
    b:SetAlpha(1)
    if b.SetFiltered then
      b:SetFiltered(not on)
    else
      SetItemButtonDesaturated(b, not on)
    end
  end
end

function View:Show()
  if not self.frame then self.frame = self:Build() end
  if not self.isBank and not self.isGuild then self.viewChar = nil end
  Cache.ScanAll()
  self.frame:Show()
  self:Refresh()
end

function View:Hide()
  if self.frame then self.frame:Hide() end
end

function View:Toggle()
  if self.frame and self.frame:IsShown() then self:Hide() else self:Show() end
end

-- Solo la ventana de mochila: cicla vivo -> personajes -> bancos de hermandad.
function View:CycleChar()
  local seq = { false }
  for _, c in ipairs(Cache.GetCharList()) do seq[#seq + 1] = c end

  local v = self.viewChar
  local cur = 1
  for idx, c in ipairs(seq) do
    if c == false then
      if not v then cur = idx; break end
    elseif v and not v.guild and v.realm == c.realm and v.name == c.name then
      cur = idx; break
    end
  end

  local nxt = seq[(cur % #seq) + 1]
  self.viewChar = nxt or nil
  self:Refresh()
end

function View:CycleBankCharacter()
  local seq = { false }
  for _, c in ipairs(Cache.GetCharList()) do seq[#seq + 1] = c end
  local v = self.viewChar
  local cur = 1
  for idx, c in ipairs(seq) do
    if c == false then
      if not v or v.guild then cur = idx; break end
    elseif v and not v.guild and v.realm == c.realm and v.name == c.name then
      cur = idx; break
    end
  end
  self.viewChar = seq[(cur % #seq) + 1] or nil
  self.guildTab = nil
  self:Refresh()
end

function View:CycleBankGuild()
  local guilds = Cache.GetGuildList()
  if #guilds == 0 then
    ns.Print("sin banco de hermandad cacheado")
    return
  end
  local cur = 0
  for idx, g in ipairs(guilds) do
    if self.viewChar and self.viewChar.guild == g.key then
      cur = idx
      break
    end
  end
  local g = guilds[(cur % #guilds) + 1]
  self.viewChar = { guild = g.key, name = g.name }
  self.guildTab = nil
  self:Refresh()
end

local function newView(opts)
  local v = setmetatable({}, View)
  v.id = opts.id
  v.title = opts.title
  v.isBank = opts.isBank
  v.pointKey = opts.pointKey
  v.buttons = {}
  v.headers = {}
  v.headerPool = {}
  v.searchText = ""
  v.viewChar = nil
  return v
end

----------------------------------------------------------------------
-- Instancias y API pública
----------------------------------------------------------------------
local bagView = newView({ id = "WrathBagsFrame", title = "WrathBags", isBank = false, pointKey = "point" })
local bankView = newView({ id = "WrathBagsBankFrame", title = "Banco", isBank = true, pointKey = "bankPoint" })
local guildView = newView({ id = "WrathBagsGuildFrame", title = "Banco de hermandad", pointKey = "guildPoint" })
guildView.isGuild = true

UI.bagView, UI.bankView, UI.guildView = bagView, bankView, guildView

function UI.Show() bagView:Show() end
function UI.Hide()
  bagView:Hide()
  Cache.AcknowledgeNew()   -- cerrar la mochila marca los nuevos como vistos
end
function UI.Toggle() bagView:Toggle() end
function UI.CycleChar() bagView:CycleChar() end

function UI.ToggleBank()
  if not bankView.frame then bankView.frame = bankView:Build() end
  if bankView.frame:IsShown() and not (bankView.viewChar and bankView.viewChar.guild) then
    bankView:Hide()
  else
    bankView.viewChar = nil
    bankView.guildTab = nil
    bankView:Show()
  end
end

function UI.ToggleBankGuild()
  if not bankView.frame then bankView.frame = bankView:Build() end
  local guilds = Cache.GetGuildList()
  if #guilds == 0 then
    ns.Print("sin banco de hermandad cacheado")
    return
  end
  if bankView.frame:IsShown() and bankView.viewChar and bankView.viewChar.guild then
    bankView:Hide()
  else
    bankView.viewChar = { guild = guilds[1].key, name = guilds[1].name }
    bankView.guildTab = nil
    bankView:Show()
  end
end

function UI.Refresh()
  bagView:Refresh()
  bankView:Refresh()
  guildView:Refresh()
end

function UI.ApplySearch()
  bagView:ApplySearch()
  bankView:ApplySearch()
  guildView:ApplySearch()
end

function UI.ApplyScale()
  local s = ns.Config.db.scale or 1
  if bagView.frame then bagView.frame:SetScale(s) end
  if bankView.frame then bankView.frame:SetScale(s) end
  if guildView.frame then guildView.frame:SetScale(s) end
end

----------------------------------------------------------------------
-- Eventos
----------------------------------------------------------------------
Events.On("CACHE_UPDATED", UI.Refresh)
Events.On("MONEY_CHANGED", function()
  if bagView.frame and bagView.frame:IsShown() and not bagView.viewChar then
    bagView.frame.money:SetText(Util.FormatMoney(Cache.money or GetMoney()))
  end
end)

Events.On("BANK_OPENED", function()
  bankView.viewChar = nil
  bankView.guildTab = nil
  bankView:Show()
end)
Events.On("BANK_CLOSED", function()
  bankView:Hide()
  bagView:Refresh()
end)
Events.On("MERCHANT_SHOW", UI.Refresh)
Events.On("MERCHANT_CLOSED", UI.Refresh)

-- Al abrir el banco de hermandad, mostrar su vista (con pestañas) en la ventana
-- de la mochila; al cerrarlo, volver al inventario vivo.
Events.On("GUILD_BANK_OPENED", function(_, key, name)
  if not bankView.frame then bankView.frame = bankView:Build() end
  bankView.viewChar = { guild = key, name = name }
  bankView.guildTab = nil
  bankView.frame:Show()
  bankView:Refresh()
end)
Events.On("GUILD_BANK_CLOSED", function()
  if bankView.viewChar and bankView.viewChar.guild then
    bankView:Hide()
  end
end)

Events.On("PLAYER_REGEN_ENABLED", function()
  if dirty then
    dirty = false
    UI.Refresh()
  end
end)
