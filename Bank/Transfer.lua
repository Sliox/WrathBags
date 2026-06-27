-- Bank/Transfer.lua
-- Transferencias bolsas -> banco. Usa movimientos por cursor (PickupContainerItem),
-- que NO son acción protegida (a diferencia de UseContainerItem para depositar),
-- así que funcionan desde código de addon. Máquina de estados: una acción por
-- pasada, reprogramada hasta vaciar lo transferible (igual que el ordenado).
--   "all"     -> deposita todo lo de las bolsas (familia 0)
--   "restock" -> deposita solo ítems que YA existen en el banco
local _, ns = ...
local Bank = {}
ns.Bank = Bank
local Const = ns.Const
local Util = ns.Util
local Cache = ns.Cache

local running, passes, mode = false, 0, nil
local MAX_PASSES = 800

function Bank.AtBank() return Cache.bankOpen end

-- Bolsas del personaje de familia 0 (la mochila siempre).
local function sourceBags()
  local list = {}
  for _, bag in ipairs(Const.BAG_IDS) do
    if bag == Const.BACKPACK then
      list[#list + 1] = bag
    elseif (GetContainerNumSlots(bag) or 0) > 0 then
      local _, fam = GetContainerNumFreeSlots(bag)
      if (fam or 0) == 0 then list[#list + 1] = bag end
    end
  end
  return list
end

-- Contenedores de banco generales (familia 0): -1 y bolsas de banco normales.
local function bankBags()
  local list = {}
  for _, bag in ipairs(Const.BANK_BAG_IDS) do
    if (GetContainerNumSlots(bag) or 0) > 0 then
      if bag == Const.BANK_CONTAINER then
        list[#list + 1] = bag
      else
        local _, fam = GetContainerNumFreeSlots(bag)
        if (fam or 0) == 0 then list[#list + 1] = bag end
      end
    end
  end
  return list
end

-- Conjunto de itemIDs presentes en el banco (para restock).
local function bankItemIds()
  local ids = {}
  for _, bag in ipairs(bankBags()) do
    for s = 1, GetContainerNumSlots(bag) or 0 do
      local link = GetContainerItemLink(bag, s)
      if link then ids[tonumber(link:match("item:(%d+)"))] = true end
    end
  end
  return ids
end

-- Destino en el banco: una pila parcial del mismo ítem (para fusionar) o, si no,
-- la primera ranura libre.
local function bankTargetFor(id, stack)
  local firstFree
  for _, bag in ipairs(bankBags()) do
    for s = 1, GetContainerNumSlots(bag) or 0 do
      local link = GetContainerItemLink(bag, s)
      if not link then
        if not firstFree then firstFree = { bag = bag, slot = s } end
      elseif id and tonumber(link:match("item:(%d+)")) == id then
        local _, count = GetContainerItemInfo(bag, s)
        if (count or 0) < (stack or 1) then return { bag = bag, slot = s } end
      end
    end
  end
  return firstFree
end

local step

local function step_impl()
  if not running then return end
  if InCombatLockdown() then ns.Print("transferencia cancelada: en combate."); running = false; return end
  if not Cache.bankOpen then running = false; return end
  passes = passes + 1
  if passes > MAX_PASSES then running = false; return end

  local restockIds = (mode == "restock") and bankItemIds() or nil

  for _, bag in ipairs(sourceBags()) do
    for s = 1, GetContainerNumSlots(bag) or 0 do
      local link = GetContainerItemLink(bag, s)
      if link then
        local _, _, locked = GetContainerItemInfo(bag, s)
        local id = tonumber(link:match("item:(%d+)"))
        local want = (mode == "all") or (restockIds and id and restockIds[id])
        if want and not locked then
          local _, _, _, _, _, _, _, stack = GetItemInfo(link)
          local target = bankTargetFor(id, stack)
          if target then
            PickupContainerItem(bag, s)
            PickupContainerItem(target.bag, target.slot)
            if CursorHasItem() then PickupContainerItem(bag, s) end  -- sobrante vuelve
            Util.After(0.12, step)
            return
          end
        end
      end
    end
  end

  running = false
  ns.Print(mode == "all" and "depósito completado." or "restock completado.")
end
step = step_impl

function Bank.Deposit(m)
  if running then return end
  if not Cache.bankOpen then ns.Print("abre el banco primero."); return end
  if InCombatLockdown() then ns.Print("no se puede en combate."); return end
  mode = m
  running = true
  passes = 0
  step()
end
