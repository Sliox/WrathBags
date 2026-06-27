-- Sorting/Sort.lua
-- Ordenado de bolsas para 3.3.5a. Los movimientos de ítems son ASÍNCRONOS (el
-- servidor confirma cada cambio vía BAG_UPDATE/ITEM_LOCK_CHANGED), así que no se
-- puede leer el estado actualizado dentro del mismo frame. Por eso usamos una
-- máquina de estados que ejecuta UNA acción por pasada y se reprograma hasta
-- que el inventario queda estable. Es algo más lento pero a prueba de balas.
local _, ns = ...
local Sort = {}
ns.Sort = Sort
local Const = ns.Const
local Util = ns.Util
local Cache = ns.Cache

local FAMILY_GENERAL = 0
local MAX_PASSES = 400

local running = false
local passes = 0
local activeBags = {}   -- bolsas del "scope" en curso (no se mezclan entre sí)
local activeIsBank = false
local queue = {}        -- scopes pendientes tras el actual

-- Filtra una lista de IDs a las bolsas "normales" (familia 0). Las especiales
-- (munición, herborista…) se respetan: meter un ítem que no admiten falla. La
-- mochila (0) y el contenedor de banco (-1) son siempre generales.
local function familyGeneralBags(ids)
  local list = {}
  for _, bag in ipairs(ids) do
    if (GetContainerNumSlots(bag) or 0) > 0 then
      if bag == Const.BACKPACK or bag == Const.BANK_CONTAINER then
        tinsert(list, bag)
      else
        local _, family = GetContainerNumFreeSlots(bag)
        if (family or 0) == FAMILY_GENERAL then
          tinsert(list, bag)
        end
      end
    end
  end
  return list
end

-- Lee todas las ranuras (ocupadas y vacías) en orden de bolsa/slot.
local function readSlots()
  local out = {}
  for _, bag in ipairs(activeBags) do
    local n = GetContainerNumSlots(bag) or 0
    for s = 1, n do
      local link = GetContainerItemLink(bag, s)
      if link then
        local _, count, locked = GetContainerItemInfo(bag, s)
        local name, _, quality, _, _, class, subclass, stack = GetItemInfo(link)
        out[#out + 1] = {
          bag = bag, slot = s, link = link,
          id = tonumber(link:match("item:(%d+)")),
          count = count or 1, stack = stack or 1, locked = locked,
          quality = quality or 1, name = name or "",
          class = class or "", subclass = subclass or "",
        }
      else
        out[#out + 1] = { bag = bag, slot = s }   -- vacía
      end
    end
  end
  return out
end

-- Orden total y estable: calidad desc, tipo, subtipo, nombre, id, cantidad desc.
local function compare(a, b)
  if a.quality ~= b.quality then return a.quality > b.quality end
  if a.class ~= b.class then return a.class < b.class end
  if a.subclass ~= b.subclass then return a.subclass < b.subclass end
  if a.name ~= b.name then return a.name < b.name end
  if a.id ~= b.id then return a.id < b.id end
  return a.count > b.count
end

local function anyLocked(list)
  for _, e in ipairs(list) do
    if e.link and e.locked then return true end
  end
  return false
end

-- Intercambia el contenido de dos ranuras usando el cursor.
local function swap(a, b)
  PickupContainerItem(a.bag, a.slot)                 -- cursor = item de A
  PickupContainerItem(b.bag, b.slot)                 -- suelta en B; cursor = lo que había en B
  if CursorHasItem() then
    PickupContainerItem(a.bag, a.slot)               -- lo de B va a A (ya vacía)
  end
end

local step  -- fwd

local function reschedule()
  Util.After(0.1, step)
end

-- Pasa al siguiente scope de la cola; si no hay, termina.
local function advanceScope()
  if #queue > 0 then
    local nextScope = tremove(queue, 1)
    activeBags = familyGeneralBags(nextScope.ids)
    activeIsBank = nextScope.isBank or false
    passes = 0
    reschedule()
  else
    running = false
    ns.Print("ordenado completado.")
  end
end

step = function()
  if not running then return end
  if InCombatLockdown() then
    ns.Print("ordenado cancelado: en combate.")
    running = false
    return
  end
  -- No se puede mover en el banco si se cerró a mitad: salta ese scope.
  if activeIsBank and not Cache.bankOpen then
    return advanceScope()
  end
  passes = passes + 1
  if passes > MAX_PASSES then
    ns.Print("ordenado detenido (tope de pasadas).")
    running = false
    return
  end

  local list = readSlots()

  -- Esperar a que no haya ítems bloqueados (movimientos en vuelo).
  if anyLocked(list) then return reschedule() end

  -- (1) Fusionar stacks parciales del mismo ítem.
  for i = 1, #list do
    local a = list[i]
    if a.link and a.count < a.stack then
      for j = i + 1, #list do
        local b = list[j]
        if b.link and b.id == a.id and b.count < b.stack then
          PickupContainerItem(a.bag, a.slot)
          PickupContainerItem(b.bag, b.slot)          -- fusiona hasta el tope
          if CursorHasItem() then                     -- sobrante: de vuelta a A
            PickupContainerItem(a.bag, a.slot)
          end
          return reschedule()
        end
      end
    end
  end

  -- (2) Ordenar: colocar items[k] (orden deseado) en la ranura list[k].
  --     Comparamos por VALOR (id+count) para que ítems idénticos no hagan loop.
  local items = {}
  for _, e in ipairs(list) do
    if e.link then items[#items + 1] = e end
  end
  table.sort(items, compare)

  for k = 1, #items do
    local dst = list[k]
    local want = items[k]
    local placed = dst.link and dst.id == want.id and dst.count == want.count
    if not placed then
      -- El ítem deseado existe en una ranura posterior (invariante del algoritmo).
      for j = k + 1, #list do
        local c = list[j]
        if c.link and c.id == want.id and c.count == want.count then
          swap(dst, c)
          return reschedule()
        end
      end
    end
  end

  -- Nada que mover en este scope: pasa al siguiente (o termina).
  advanceScope()
end

-- scope: "bags" (bolsas), "bank" (solo banco) o nil/"all" (ambos si procede).
function Sort.Start(scope)
  if running then return end
  if InCombatLockdown() then
    ns.Print("no se puede ordenar en combate.")
    return
  end

  queue = {}
  if scope ~= "bank" then
    queue[#queue + 1] = { ids = Const.BAG_IDS, isBank = false }
  end
  if (scope == "bank" or scope == nil or scope == "all") and Cache.bankOpen then
    queue[#queue + 1] = { ids = Const.BANK_BAG_IDS, isBank = true }
  end
  if #queue == 0 then return end

  local first = tremove(queue, 1)
  activeBags = familyGeneralBags(first.ids)
  activeIsBank = first.isBank
  running = true
  passes = 0
  step()
end
