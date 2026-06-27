-- UI/ItemButton.lua
-- Fábrica + pool de botones de ítem. En 3.3.5a no hay CreateFramePool, así que
-- mantenemos nuestra propia lista de reutilización. Heredamos de
-- "ItemButtonTemplate" (existe en 3.3.5a) para obtener icono, contador,
-- NormalTexture y Cooldown gratis.
local _, ns = ...
local UI = ns.UI
local Const = ns.Const

local pool = {}      -- botones libres
local seq = 0        -- contador para nombres unicos
local BAGANATOR_ASSET = "Interface\\AddOns\\WrathBags\\Assets\\Baganator\\"

local function onEnter(self)
  -- Mirar un ítem nuevo lo marca como visto.
  if self.item and self.item.id and ns.Cache.newItems[self.item.id] then
    ns.Cache.newItems[self.item.id] = nil
    if self.glow then self.glow:Hide() end
  end
  -- ItemButtonTemplate ya trae HighlightTexture (hover automático); aquí solo
  -- el tooltip. En vivo usamos SetBagItem; offline (otro personaje) SetHyperlink.
  if self.bag then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(self.bag, self.slot)
    GameTooltip:Show()
  elseif self.link then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(self.link)
    GameTooltip:Show()
  end
end

local function onLeave(self)
  GameTooltip:Hide()
end

-- El click DERECHO (usar/equipar) lo maneja el sistema seguro vía atributos
-- (type2="item" + bag/slot), porque UseContainerItem es protegido en 3.3.5a.
-- Aquí, en PostClick (código inseguro permitido), solo gestionamos el click
-- IZQUIERDO: recoger/soltar y los modified-clicks (shift-link, ctrl-vestir…).
local function postClick(self, button)
  if button ~= "LeftButton" then return end
  local bag, slot = self.bag, self.slot
  if not bag then return end                       -- offline: solo lectura
  local link = GetContainerItemLink(bag, slot)
  if link and IsModifiedClick() and HandleModifiedItemClick(link) then return end
  PickupContainerItem(bag, slot)
end

local function onDrag(self)
  if self.bag then PickupContainerItem(self.bag, self.slot) end
end

local function create()
  seq = seq + 1
  local name = "WrathBagsItemButton" .. seq
  -- Herencia múltiple: ItemButtonTemplate (icono/contador/cooldown) +
  -- SecureActionButtonTemplate (para poder USAR ítems, acción protegida).
  local b = CreateFrame("Button", name, UIParent, "ItemButtonTemplate,SecureActionButtonTemplate")
  b:SetWidth(Const.SLOT_SIZE)        -- SetSize no existe en 3.3.5a
  b:SetHeight(Const.SLOT_SIZE)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")

  -- En 3.3.5a ItemButtonTemplate NO incluye un Cooldown (sí lo añade
  -- ContainerFrameItemButtonTemplate). Lo creamos nosotros igual que el
  -- ContainerFrame: un Cooldown que cubre el botón.
  local cd = CreateFrame("Cooldown", name .. "Cooldown", b, "CooldownFrameTemplate")

  -- Brillo de "ítem nuevo" (amarillo aditivo por encima del icono).
  local glow = b:CreateTexture(nil, "OVERLAY")
  glow:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
  glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 1, 0.2)
  glow:Hide()
  b.glow = glow

  -- Atajos a las regiones del template y piel clasica de Baganator.
  b.icon = _G[name .. "IconTexture"]
  b.icon:ClearAllPoints()
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
  b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  local slotBg = b:CreateTexture(nil, "BACKGROUND")
  slotBg:SetTexture(BAGANATOR_ASSET .. "classic-bag-slot")
  slotBg:SetPoint("CENTER", b.icon)
  slotBg:SetWidth(35); slotBg:SetHeight(35)
  b.slotBg = slotBg

  b.cooldown = cd
  b.normal = b:GetNormalTexture()
  b.normal:SetTexture(BAGANATOR_ASSET .. "Skins\\dark-icon-border")
  b.normal:ClearAllPoints()
  b.normal:SetPoint("CENTER", b)
  b.normal:SetWidth(39); b.normal:SetHeight(39)

  local searchOverlay = b:CreateTexture(nil, "OVERLAY")
  searchOverlay:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
  searchOverlay:SetVertexColor(0, 0, 0, 0.62)
  searchOverlay:SetAllPoints(b.icon)
  searchOverlay:Hide()
  b.searchOverlay = searchOverlay
  b.SetFiltered = function(self, filtered)
    if self.searchOverlay then self.searchOverlay:SetShown(filtered) end
    SetItemButtonDesaturated(self, filtered)
  end

  b:SetScript("OnEnter", onEnter)
  b:SetScript("OnLeave", onLeave)
  -- OJO: no usar SetScript("OnClick", …) en un botón seguro (machacaría el
  -- handler seguro). El click izquierdo se gestiona en PostClick.
  b:SetScript("PostClick", postClick)
  b:SetScript("OnDragStart", onDrag)
  b:SetScript("OnReceiveDrag", onDrag)
  return b
end

-- Pinta un ítem (o ranura vacía) en el botón.
-- bag/slot son nil en modo offline (datos cacheados, solo lectura).
local function setItem(self, bag, slot, item)
  self.bag, self.slot = bag, slot
  self.item = item              -- lo usa la búsqueda para resaltar
  self.link = item and item.link

  -- Atributos seguros para USAR con click derecho. SetAttribute en un frame
  -- protegido está bloqueado en combate; el relayout ya se difiere en combate
  -- (ver BagView), pero guardamos por seguridad.
  if not InCombatLockdown() then
    if bag then
      self:SetAttribute("type2", "item")
      self:SetAttribute("bag", bag)
      self:SetAttribute("slot", slot)
    else
      self:SetAttribute("type2", nil)   -- offline: sin acción de uso
    end
  end

  if item then
    SetItemButtonTexture(self, item.icon)
    SetItemButtonCount(self, item.count)
    local q = item.quality
    if q and q > 1 and Const.QualityColor[q] then
      local c = Const.QualityColor[q]
      self.normal:SetVertexColor(c.r, c.g, c.b)
    else
      self.normal:SetVertexColor(1, 1, 1)
    end
  else
    SetItemButtonTexture(self, nil)
    SetItemButtonCount(self, 0)
    self.normal:SetVertexColor(0.18, 0.18, 0.18)
  end
  if self.searchOverlay then self.searchOverlay:Hide() end

  -- Cooldown de la ranura (solo en vivo; offline no hay bag/slot real).
  if self.cooldown then
    if bag then
      local start, duration, enable = GetContainerItemCooldown(bag, slot)
      CooldownFrame_SetTimer(self.cooldown, start, duration, enable)
    else
      CooldownFrame_SetTimer(self.cooldown, 0, 0, 0)
    end
  end

  -- Brillo de ítem nuevo (solo inventario vivo).
  if self.glow then
    if bag and item and item.id and ns.Cache.newItems[item.id] then
      self.glow:Show()
    else
      self.glow:Hide()
    end
  end
end

-- API del pool.
function UI.AcquireButton(parent)
  local b = tremove(pool) or create()
  b.SetItem = setItem
  b:SetParent(parent)
  b:Show()
  return b
end

function UI.ReleaseButton(b)
  b.bag, b.slot = nil, nil
  b:Hide()
  b:ClearAllPoints()
  tinsert(pool, b)
end
