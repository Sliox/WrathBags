-- UI/Editor.lua
-- Editor visual de categorías personalizadas. Permite crear/renombrar/reordenar/
-- borrar categorías, asignarles una clase de ítem, y añadir ítems concretos
-- arrastrándolos (o soltándolos con el cursor) sobre la fila.
-- No usa frames seguros (no hay uso de ítems), así que no hay restricciones de
-- combate aquí.
local _, ns = ...
local UI = ns.UI
local Cats = ns.Categories
local BAGANATOR_ASSET = "Interface\\AddOns\\WrathBags\\Assets\\Baganator\\"
local DARK_BACKDROP = {
  bgFile = BAGANATOR_ASSET .. "Skins\\dark-backgroundfile",
  edgeFile = BAGANATOR_ASSET .. "Skins\\dark-edgefile",
  tile = true, tileSize = 32, edgeSize = 9,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local PAD = 12
local ROW_H = 24
local HEADER = 30
local FOOTER = 34
local WIDTH = 440

local panel
local rows, rowPool = {}, {}

----------------------------------------------------------------------
-- Popup para nombrar (crear/renombrar)
----------------------------------------------------------------------
StaticPopupDialogs["WRATHBAGS_NAME_CATEGORY"] = {
  text = "Nombre de la categoría:",
  button1 = ACCEPT,
  button2 = CANCEL,
  hasEditBox = 1,
  maxLetters = 32,
  OnShow = function(self)
    local box = _G[self:GetName() .. "EditBox"]
    box:SetText(self.data and self.data.default or "")
    box:HighlightText()
  end,
  OnAccept = function(self)
    local box = _G[self:GetName() .. "EditBox"]
    if self.data and self.data.cb then self.data.cb(box:GetText()) end
  end,
  EditBoxOnEnterPressed = function(self)
    local p = self:GetParent()
    if p.data and p.data.cb then p.data.cb(self:GetText()) end
    p:Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
  timeout = 0, whileDead = 1, hideOnEscape = 1, exclusive = 1,
}

local function askName(default, cb)
  StaticPopup_Show("WRATHBAGS_NAME_CATEGORY", nil, nil, { cb = cb, default = default })
end

----------------------------------------------------------------------
-- Helpers de datos
----------------------------------------------------------------------
local classes
local function classList()
  if not classes then classes = { GetAuctionItemClasses() } end
  return classes
end

local function itemCount(match)
  local n = 0
  if match.items then for _ in pairs(match.items) do n = n + 1 end end
  return n
end

local function changed()
  UI.EditorRefresh()
  UI.Refresh()      -- re-agrupa las bolsas con las categorías nuevas
end

local function addCursorItem(cat)
  if not CursorHasItem() then return end
  local kind, itemID = GetCursorInfo()
  if kind == "item" and itemID then
    cat.match.items = cat.match.items or {}
    cat.match.items[itemID] = true
    ClearCursor()
    changed()
  end
end

local function move(cat, dir)
  local list = Cats.list
  for i, c in ipairs(list) do
    if c == cat then
      local j = i + dir
      if j >= 1 and j <= #list then list[i], list[j] = list[j], list[i] end
      break
    end
  end
  changed()
end

local function del(cat)
  local list = Cats.list
  for i, c in ipairs(list) do
    if c == cat then tremove(list, i); break end
  end
  changed()
end

----------------------------------------------------------------------
-- Filas (pool)
----------------------------------------------------------------------
local function smallButton(parent, text, w)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetWidth(w or 22)
  b:SetHeight(20)
  b:SetText(text)
  return b
end

local function makeRow()
  local r = CreateFrame("Button", nil, panel)
  r:SetHeight(ROW_H)
  r:SetWidth(WIDTH - PAD * 2)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  -- Soltar/clicar con un ítem en el cursor lo añade; clic derecho limpia ítems.
  r:SetScript("OnReceiveDrag", function(self) addCursorItem(self.cat) end)
  r:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      self.cat.match.items = nil
      changed()
    else
      addCursorItem(self.cat)
    end
  end)

  local name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  name:SetPoint("LEFT", 2, 0); name:SetWidth(96); name:SetJustifyH("LEFT")
  r.name = name

  local cls = smallButton(r, "", 104)
  cls:SetPoint("LEFT", 102, 0)
  cls:SetScript("OnClick", function()
    local list = classList()
    local cur = r.cat.match.classIndex or 0
    local nxt = cur + 1
    if nxt > #list then nxt = 0 end
    r.cat.match.classIndex = (nxt == 0) and nil or nxt
    changed()
  end)
  r.cls = cls

  local cnt = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  cnt:SetPoint("LEFT", 212, 0); cnt:SetWidth(56); cnt:SetJustifyH("LEFT")
  r.cnt = cnt

  -- Botones a la derecha: renombrar, subir, bajar, borrar (texto ASCII para que
  -- renderice en cualquier fuente del cliente).
  local rename = smallButton(r, "Ren", 34)
  rename:SetPoint("RIGHT", -98, 0)
  rename:SetScript("OnClick", function()
    askName(r.cat.name, function(text)
      if text and text ~= "" then r.cat.name = text; changed() end
    end)
  end)

  local up = smallButton(r, "Sub", 32)
  up:SetPoint("RIGHT", -64, 0)
  up:SetScript("OnClick", function() move(r.cat, -1) end)

  local down = smallButton(r, "Baj", 32)
  down:SetPoint("RIGHT", -30, 0)
  down:SetScript("OnClick", function() move(r.cat, 1) end)

  local x = smallButton(r, "X", 24)
  x:SetPoint("RIGHT", 0, 0)
  x:SetScript("OnClick", function() del(r.cat) end)

  return r
end

local function acquireRow()
  local r = tremove(rowPool) or makeRow()
  r:Show()
  tinsert(rows, r)
  return r
end

local function liberateRows()
  for i = #rows, 1, -1 do
    rows[i]:Hide()
    tinsert(rowPool, rows[i])
    rows[i] = nil
  end
end

----------------------------------------------------------------------
-- Construcción del panel
----------------------------------------------------------------------
local function build()
  local f = CreateFrame("Frame", "WrathBagsEditor", UIParent)
  f:SetFrameStrata("DIALOG")
  f:SetWidth(WIDTH)
  f:SetHeight(200)
  f:SetPoint("CENTER", 200, 0)
  f:SetBackdrop(DARK_BACKDROP)
  f:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
  f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", PAD, -10)
  title:SetText("Categorías de WrathBags")

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)

  local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", PAD, -HEADER + 4)
  hint:SetText("Arrastra un ítem a una fila para añadirlo · clic derecho: limpiar ítems")
  f.hint = hint

  local add = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  add:SetWidth(130); add:SetHeight(22)
  add:SetPoint("BOTTOMLEFT", PAD, 8)
  add:SetText("Añadir categoría")
  add:SetScript("OnClick", function()
    askName("Nueva", function(text)
      if text and text ~= "" then
        tinsert(Cats.list, { name = text, match = {} })
        changed()
      end
    end)
  end)

  local export = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  export:SetWidth(70); export:SetHeight(22)
  export:SetPoint("BOTTOMLEFT", PAD + 138, 8)
  export:SetText("Exportar")
  export:SetScript("OnClick", function() UI.CategoriesExport() end)

  local import = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  import:SetWidth(70); import:SetHeight(22)
  import:SetPoint("BOTTOMLEFT", PAD + 210, 8)
  import:SetText("Importar")
  import:SetScript("OnClick", function() UI.CategoriesImport() end)

  local reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  reset:SetWidth(90); reset:SetHeight(22)
  reset:SetPoint("BOTTOMRIGHT", -PAD, 8)
  reset:SetText("Restaurar")
  reset:SetScript("OnClick", function() Cats.Reset(); changed() end)

  f:Hide()
  return f
end

----------------------------------------------------------------------
-- Ventana de import/export (editbox multilínea con scroll)
----------------------------------------------------------------------
local io

local function buildIO()
  local f = CreateFrame("Frame", "WrathBagsIO", UIParent)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetWidth(440); f:SetHeight(300)
  f:SetPoint("CENTER", 0, 0)
  f:SetBackdrop(DARK_BACKDROP)
  f:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
  f:SetBackdropBorderColor(0.20, 0.20, 0.20, 1)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", PAD, -10)
  f.title = title

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)

  local sf = CreateFrame("ScrollFrame", "WrathBagsIOScroll", f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", PAD, -HEADER)
  sf:SetPoint("BOTTOMRIGHT", -32, 40)

  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  eb:SetFontObject(ChatFontNormal)
  eb:SetWidth(380)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sf:SetScrollChild(eb)
  f.eb = eb

  local apply = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  apply:SetWidth(100); apply:SetHeight(22)
  apply:SetPoint("BOTTOMRIGHT", -PAD, 8)
  apply:SetText("Aplicar")
  apply:SetScript("OnClick", function()
    local list, err = Cats.Import(f.eb:GetText())
    if list then
      Cats.ApplyImport(list)
      f:Hide()
      changed()
      ns.Print("categorías importadas:", #list)
    else
      ns.Print("|cffff5555importar:|r", err or "error")
    end
  end)
  f.apply = apply

  f:Hide()
  return f
end

function UI.CategoriesExport()
  if not io then io = buildIO() end
  io.title:SetText("Exportar — selecciona todo y Ctrl+C")
  io.apply:Hide()
  io.eb:SetText(Cats.Export())
  io.eb:HighlightText()
  io.eb:SetFocus()
  io:Show()
end

function UI.CategoriesImport()
  if not io then io = buildIO() end
  io.title:SetText("Importar — pega el texto y pulsa Aplicar")
  io.apply:Show()
  io.eb:SetText("")
  io.eb:SetFocus()
  io:Show()
end

----------------------------------------------------------------------
-- Refresco y toggle
----------------------------------------------------------------------
function UI.EditorRefresh()
  if not panel or not panel:IsShown() then return end
  liberateRows()

  local list = Cats.list or {}
  local y = HEADER + 14   -- bajo el título + la pista
  for _, cat in ipairs(list) do
    local r = acquireRow()
    r.cat = cat
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -y)
    r.name:SetText(cat.name)
    local ci = cat.match.classIndex
    r.cls:SetText(ci and (classList()[ci] or "?") or "— clase —")
    local n = itemCount(cat.match)
    r.cnt:SetText(n > 0 and (n .. " ítems") or "")
    y = y + ROW_H + 2
  end

  panel:SetHeight(y + FOOTER)
end

function UI.EditorShow()
  if not panel then panel = build() end
  panel:Show()
  UI.EditorRefresh()
end

function UI.EditorToggle()
  if panel and panel:IsShown() then panel:Hide() else UI.EditorShow() end
end
