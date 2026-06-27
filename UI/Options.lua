-- UI/Options.lua
-- Panel de opciones registrado en las Opciones de Interfaz de Blizzard. Reúne
-- los ajustes que ya existían sueltos (toggles + columnas + escala). Los cambios
-- se aplican al instante.
local _, ns = ...
local UI = ns.UI

local controls = {}   -- {sync = fn} para refrescar desde config al abrir

local panel = CreateFrame("Frame", "WrathBagsOptions", UIParent)
panel.name = "WrathBags"

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("WrathBags")

local seq = 0
local function nextName(p) seq = seq + 1; return "WrathBagsOpt" .. p .. seq end

-- Checkbox con etiqueta manual (independiente del template).
local function checkbox(label, x, y, get, set)
  local c = CreateFrame("CheckButton", nextName("Chk"), panel, "UICheckButtonTemplate")
  c:SetPoint("TOPLEFT", x, y)
  local fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetPoint("LEFT", c, "RIGHT", 4, 0)
  fs:SetText(label)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  controls[#controls + 1] = { sync = function() c:SetChecked(get()) end }
  return c
end

-- Slider con etiqueta dinámica.
local function slider(labelFmt, x, y, minV, maxV, step, get, set)
  local s = CreateFrame("Slider", nextName("Sld"), panel, "OptionsSliderTemplate")
  s:SetPoint("TOPLEFT", x, y)
  s:SetWidth(220)
  s:SetMinMaxValues(minV, maxV)
  s:SetValueStep(step)
  _G[s:GetName() .. "Low"]:SetText(minV)
  _G[s:GetName() .. "High"]:SetText(maxV)
  local text = _G[s:GetName() .. "Text"]
  s:SetScript("OnValueChanged", function(self, val)
    text:SetText(labelFmt:format(val))
    set(val)
  end)
  controls[#controls + 1] = { sync = function()
    local v = get()
    s:SetValue(v)
    text:SetText(labelFmt:format(v))
  end }
  return s
end

local function db() return ns.Config.db end

-- Toggles
checkbox("Vista por categorías", 16, -50,
  function() return db().grouped end,
  function(v) db().grouped = v; UI.Refresh() end)

checkbox("Conteos por personaje en tooltips", 16, -80,
  function() return db().tooltipCounts end,
  function(v) db().tooltipCounts = v end)

checkbox("Auto-vender basura en el mercader", 16, -110,
  function() return db().autoSellJunk end,
  function(v) db().autoSellJunk = v end)

checkbox("Bloquear posición de la ventana", 16, -140,
  function() return db().locked end,
  function(v) db().locked = v end)

-- Sliders
slider("Columnas: %d", 20, -190, 8, 20, 1,
  function() return db().columns or 12 end,
  function(v) db().columns = floor(v + 0.5); UI.Refresh() end)

slider("Escala: %.2f", 20, -240, 0.7, 1.5, 0.05,
  function() return db().scale or 1 end,
  function(v) db().scale = v; if UI.ApplyScale then UI.ApplyScale() end end)

-- Sincroniza los controles desde config al mostrar el panel.
local function refresh()
  if not ns.Config.db then return end
  for _, ctrl in ipairs(controls) do ctrl.sync() end
end
panel.refresh = refresh
panel:SetScript("OnShow", refresh)

if InterfaceOptions_AddCategory then
  InterfaceOptions_AddCategory(panel)
end

function UI.OpenOptions()
  -- Bug clásico de Blizzard: hay que llamarlo dos veces para que abra bien.
  InterfaceOptionsFrame_OpenToCategory(panel)
  InterfaceOptionsFrame_OpenToCategory(panel)
end
