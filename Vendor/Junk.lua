-- Vendor/Junk.lua
-- Venta de basura (ítems grises) en el mercader. Vender con UseContainerItem
-- desde código de addon SÍ funciona en 3.3.5a (no lanza hechizo, a diferencia
-- de USAR un ítem). Vendemos con throttle (una por tick) para no saturar.
local _, ns = ...
local Junk = {}
ns.Junk = Junk
local Const = ns.Const
local Util = ns.Util
local Events = ns.Events

function Junk.AtMerchant()
  return MerchantFrame and MerchantFrame:IsShown()
end

-- Lista de ranuras con basura vendible (calidad gris + precio de venta > 0).
local function gatherJunk()
  local list = {}
  for _, bag in ipairs(Const.BAG_IDS) do
    local n = GetContainerNumSlots(bag) or 0
    for s = 1, n do
      local link = GetContainerItemLink(bag, s)
      if link then
        local _, count, _, quality = GetContainerItemInfo(bag, s)
        local sell = select(11, GetItemInfo(link))   -- precio de venta
        if quality == 0 and sell and sell > 0 then
          list[#list + 1] = { bag = bag, slot = s, value = sell * (count or 1) }
        end
      end
    end
  end
  return list
end

function Junk.Count()
  return #gatherJunk()
end

function Junk.SellAll()
  if not Junk.AtMerchant() then
    ns.Print("abre un mercader para vender basura.")
    return
  end
  local list = gatherJunk()
  if #list == 0 then
    ns.Print("no hay basura que vender.")
    return
  end

  local total = 0
  for _, j in ipairs(list) do total = total + j.value end

  local i = 0
  local function step()
    i = i + 1
    local j = list[i]
    if not j then
      ns.Print("basura vendida por", Util.FormatMoney(total))
      return
    end
    if Junk.AtMerchant() then
      UseContainerItem(j.bag, j.slot)   -- vende
    end
    Util.After(0.15, step)
  end
  step()
end

-- Auto-venta al abrir el mercader (si está activada en config).
Events.On("MERCHANT_SHOW", function()
  if ns.Config.db and ns.Config.db.autoSellJunk then
    Junk.SellAll()
  end
end)
