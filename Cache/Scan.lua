-- Cache/Scan.lua
-- Backend de inventario (semilla del sistema tipo Syndicator).
-- Escanea bolsas/banco/equipo del personaje actual a un modelo en memoria
-- (ns.Cache.live) y persiste un resumen por personaje en WRATHBAGS_DATA, para
-- poder mostrar inventarios offline de otros personajes más adelante.
local _, ns = ...
local Cache = ns.Cache
local Const = ns.Const
local Events = ns.Events
local Util = ns.Util

-- Modelo en vivo del personaje actual.
-- live[bagID] = { size = n, slots = { [slot] = item|false } }
Cache.live = {}
Cache.bankOpen = false

local function isBankBag(bag)
  for _, b in ipairs(Const.BANK_BAG_IDS) do
    if b == bag then return true end
  end
  return false
end

function Cache.ContainerSize(bag)
  local size = GetContainerNumSlots(bag) or 0
  if size == 0 and Cache.bankOpen and bag == Const.BANK_CONTAINER then
    return _G.NUM_BANKGENERIC_SLOTS or 28
  end
  return size
end

local function bankInventorySlot(slot)
  return slot + (_G.BANK_CONTAINER_INVENTORY_OFFSET or 39)
end

function Cache.ContainerItemLink(bag, slot)
  local link = GetContainerItemLink(bag, slot)
  if not link and Cache.bankOpen and bag == Const.BANK_CONTAINER then
    link = GetInventoryItemLink("player", bankInventorySlot(slot))
  end
  return link
end

function Cache.EmptyBankModel()
  local slots = {}
  for slot = 1, (_G.NUM_BANKGENERIC_SLOTS or 28) do
    slots[slot] = false
  end
  return {
    [Const.BANK_CONTAINER] = {
      size = _G.NUM_BANKGENERIC_SLOTS or 28,
      slots = slots,
    },
  }
end

-- item = { link, id, count, quality, icon, name }
local function readSlot(bag, slot)
  local isBankContainer = Cache.bankOpen and bag == Const.BANK_CONTAINER
  local link = Cache.ContainerItemLink(bag, slot)
  if not link then return false end
  local icon, count, _, quality = GetContainerItemInfo(bag, slot)
  if isBankContainer and not icon then
    local inv = bankInventorySlot(slot)
    icon = _G.GetInventoryItemTexture and _G.GetInventoryItemTexture("player", inv)
    count = _G.GetInventoryItemCount and _G.GetInventoryItemCount("player", inv)
  end
  local name, _, q2 = GetItemInfo(link)
  local id = tonumber(link:match("item:(%d+)"))
  return {
    link = link,
    id = id,
    count = count or 1,
    quality = quality or q2 or 1,
    icon = icon,
    name = name,
  }
end

-- Escanea un único contenedor. Devuelve true si tenía ranuras.
function Cache.ScanBag(bag)
  local size = Cache.ContainerSize(bag)
  if size == 0 then
    Cache.live[bag] = nil
    return false
  end
  local slots = {}
  for slot = 1, size do
    slots[slot] = readSlot(bag, slot)
  end
  Cache.live[bag] = { size = size, slots = slots }
  return true
end

-- Lista de contenedores a escanear según el contexto (banco abierto o no).
local function activeBags()
  local list = {}
  for _, b in ipairs(Const.BAG_IDS) do tinsert(list, b) end
  if Cache.bankOpen then
    for _, b in ipairs(Const.BANK_BAG_IDS) do tinsert(list, b) end
  end
  return list
end

-- Escaneo completo del personaje actual.
function Cache.ScanAll()
  for _, bag in ipairs(activeBags()) do
    Cache.ScanBag(bag)
  end
  Cache.money = GetMoney()
  Cache.UpdateNew()
end

----------------------------------------------------------------------
-- Ítems nuevos: marca los itemIDs cuya cantidad ha subido desde la última vez.
----------------------------------------------------------------------
Cache.newItems = {}
local newBaseline   -- id -> count de referencia

local function liveSummary()
  local s = {}
  for _, data in pairs(Cache.live) do
    for slot = 1, data.size do
      local it = data.slots[slot]
      if it and it.id then s[it.id] = (s[it.id] or 0) + (it.count or 1) end
    end
  end
  return s
end

-- Compara con la referencia y marca los que aumentaron como "nuevos".
function Cache.UpdateNew()
  local cur = liveSummary()
  if newBaseline then
    for id, c in pairs(cur) do
      if c > (newBaseline[id] or 0) then Cache.newItems[id] = true end
    end
  end
  newBaseline = cur
end

-- "Visto": limpia las marcas y reinicia la referencia (al cerrar la ventana).
function Cache.AcknowledgeNew()
  wipe(Cache.newItems)
  newBaseline = liveSummary()
end

----------------------------------------------------------------------
-- Persistencia por personaje (resumen ligero link/count)
----------------------------------------------------------------------
local function charKey()
  local name = UnitName("player")
  local realm = GetRealmName()
  return realm, name
end

function Cache.Persist()
  if not WRATHBAGS_DATA then return end
  local realm, name = charKey()
  WRATHBAGS_DATA[realm] = WRATHBAGS_DATA[realm] or {}

  local bags = {}
  local existing = WRATHBAGS_DATA[realm][name]
  if existing and existing.bags and not Cache.bankOpen then
    for bag, entries in pairs(existing.bags) do
      if isBankBag(bag) then
        bags[bag] = entries
      end
    end
  end
  for bag, data in pairs(Cache.live) do
    if Cache.bankOpen or not isBankBag(bag) then
      local entries = {}
      for slot = 1, data.size do
        local it = data.slots[slot]
        entries[slot] = it and { it.link, it.count } or false
      end
      bags[bag] = entries
    end
  end

  -- Resumen itemID -> cantidad total (para los conteos en tooltip de alts):
  -- bolsas/banco (lo de Cache.live) + objetos equipados.
  local summary = {}
  for _, data in pairs(Cache.live) do
    for slot = 1, data.size do
      local it = data.slots[slot]
      if it and it.id then
        summary[it.id] = (summary[it.id] or 0) + (it.count or 1)
      end
    end
  end
  for inv = 1, 19 do                       -- ranuras de equipo (1..19)
    local link = GetInventoryItemLink("player", inv)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then summary[id] = (summary[id] or 0) + 1 end
  end

  WRATHBAGS_DATA[realm][name] = {
    bags = bags,
    summary = summary,
    money = Cache.money,
    class = select(2, UnitClass("player")),
    updated = time(),
  }
end

-- Cantidad del ítem `id` en el inventario VIVO del personaje actual
-- (bolsas/banco + equipado).
function Cache.LiveCount(id)
  local n = 0
  for _, data in pairs(Cache.live) do
    for slot = 1, data.size do
      local it = data.slots[slot]
      if it and it.id == id then n = n + (it.count or 1) end
    end
  end
  for inv = 1, 19 do
    local link = GetInventoryItemLink("player", inv)
    if link and tonumber(link:match("item:(%d+)")) == id then n = n + 1 end
  end
  return n
end

----------------------------------------------------------------------
-- Lectura de la caché (para mostrar inventarios offline de otros personajes)
----------------------------------------------------------------------
local QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Lista ordenada de personajes cacheados. Marca cuál es el actual.
function Cache.GetCharList()
  local list = {}
  local curRealm, curName = GetRealmName(), UnitName("player")
  for realm, chars in pairs(WRATHBAGS_DATA or {}) do
    for name, rec in pairs(chars) do
      list[#list + 1] = {
        realm = realm, name = name, class = rec.class,
        updated = rec.updated,
        current = (realm == curRealm and name == curName),
      }
    end
  end
  table.sort(list, function(a, b)
    if a.realm ~= b.realm then return a.realm < b.realm end
    return a.name < b.name
  end)
  return list
end

-- Reconstruye un ítem a partir de {link,count} guardados.
function Cache.ItemFromLink(link, count)
  if not link then return false end
  local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(link)
  return {
    link = link, count = count or 1,
    name = name, quality = quality or 1,
    icon = icon or QUESTION_ICON,
    id = tonumber(link:match("item:(%d+)")),
  }
end

-- Lista ordenada de bancos de hermandad cacheados.
function Cache.GetGuildList()
  local list = {}
  if WRATHBAGS_DATA.guilds then
    for key, rec in pairs(WRATHBAGS_DATA.guilds) do
      list[#list + 1] = { key = key, name = rec.name or key }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
  end
  return list
end

-- Modelo de un banco de hermandad cacheado (cada pestaña = un "contenedor").
-- Devuelve model, order (lista de pestañas), label.
function Cache.GetGuildModel(key)
  local rec = WRATHBAGS_DATA.guilds and WRATHBAGS_DATA.guilds[key]
  if not rec then return nil end
  if not rec.tabs then return nil end
  local model, order = {}, {}
  local tabs = {}
  for tab in pairs(rec.tabs) do tabs[#tabs + 1] = tab end
  table.sort(tabs)
  local size = MAX_GUILDBANK_SLOTS_PER_TAB or 98
  for _, tab in ipairs(tabs) do
    local entries = rec.tabs[tab]
    local slots = {}
    for s = 1, size do
      local e = entries[s]
      slots[s] = e and Cache.ItemFromLink(e[1], e[2]) or false
    end
    model[tab] = { size = size, slots = slots }
    order[#order + 1] = tab
  end
  return model, order, rec.name, rec.tabInfo
end

-- Devuelve un modelo igual al de Cache.live pero desde datos persistidos.
function Cache.GetCharModel(realm, name)
  local rec = WRATHBAGS_DATA[realm] and WRATHBAGS_DATA[realm][name]
  if not rec or not rec.bags then return nil end
  local model = {}
  for bag, entries in pairs(rec.bags) do
    local size = 0
    for s in pairs(entries) do if s > size then size = s end end
    local slots = {}
    for s = 1, size do
      local e = entries[s]
      slots[s] = e and Cache.ItemFromLink(e[1], e[2]) or false
    end
    model[bag] = { size = size, slots = slots }
  end
  if not model[Const.BANK_CONTAINER] then
    model[Const.BANK_CONTAINER] = Cache.EmptyBankModel()[Const.BANK_CONTAINER]
  end
  return model, rec.money, rec.class
end

-- Refresco reactivo: cuando algo cambia, reescanea y avisa a la UI.
Events.On("BAGS_CHANGED", function()
  Cache.ScanAll()
  Cache.Persist()
  Events.Fire("CACHE_UPDATED")
end)

Events.On("BANKFRAME_OPENED", function()
  Cache.bankOpen = true
  Cache.ScanAll()
  Cache.Persist()
  Events.Fire("BANK_OPENED")
  Events.Fire("CACHE_UPDATED")
  Util.After(0, function()
    if not Cache.bankOpen then return end
    Cache.ScanAll()
    Cache.Persist()
    Events.Fire("CACHE_UPDATED")
  end)
  Util.After(0.2, function()
    if not Cache.bankOpen then return end
    Cache.ScanAll()
    Cache.Persist()
    Events.Fire("CACHE_UPDATED")
  end)
end)

Events.On("BANKFRAME_CLOSED", function()
  Cache.bankOpen = false
  Events.Fire("BANK_CLOSED")
end)

Events.On("PLAYER_MONEY", function()
  Cache.money = GetMoney()
  Events.Fire("MONEY_CHANGED")
end)
