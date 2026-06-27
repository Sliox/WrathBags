-- Tracking/Currencies.lua
-- Cachea las monedas/divisas de cada personaje (emblemas, sellos, marcas… todo
-- lo de GetCurrencyListInfo) más honor y puntos de arena, y agrega por cuenta.
local _, ns = ...
local Currencies = {}
ns.Currencies = Currencies
local Events = ns.Events

-- Escanea las monedas del personaje actual y las guarda en su registro.
function Currencies.Scan()
  local realm, name = GetRealmName(), UnitName("player")
  local rec = WRATHBAGS_DATA[realm] and WRATHBAGS_DATA[realm][name]
  if not rec then return end

  local cur = {}
  for i = 1, GetCurrencyListSize() do
    local cname, isHeader, _, _, _, count, _, icon = GetCurrencyListInfo(i)
    if not isHeader and cname and count and count > 0 then
      cur[cname] = { count = count, icon = icon }
    end
  end
  local honor = GetHonorCurrency and GetHonorCurrency() or 0
  local arena = GetArenaCurrency and GetArenaCurrency() or 0
  if honor > 0 then cur["Honor"] = { count = honor } end
  if arena > 0 then cur["Puntos de arena"] = { count = arena } end

  rec.currencies = cur
end

-- Agrega por nombre a través de todos los personajes cacheados.
-- Devuelve lista ordenada: { name, icon, total, perChar = { {name, count, class} } }.
function Currencies.GetAccount()
  local map, order = {}, {}
  for _, chars in pairs(WRATHBAGS_DATA or {}) do
    for charName, rec in pairs(chars) do
      if rec.currencies then
        for cname, info in pairs(rec.currencies) do
          local c = info.count or 0
          if c > 0 then
            local m = map[cname]
            if not m then
              m = { name = cname, icon = info.icon, total = 0, perChar = {} }
              map[cname] = m
              order[#order + 1] = cname
            end
            if info.icon and not m.icon then m.icon = info.icon end
            m.total = m.total + c
            m.perChar[#m.perChar + 1] = { name = charName, count = c, class = rec.class }
          end
        end
      end
    end
  end

  table.sort(order)
  local list = {}
  for _, cname in ipairs(order) do
    local m = map[cname]
    table.sort(m.perChar, function(a, b) return a.count > b.count end)
    list[#list + 1] = m
  end
  return list
end

Events.On("PLAYER_LOGIN", Currencies.Scan)
Events.On("PLAYER_ENTERING_WORLD", Currencies.Scan)
Events.On("CURRENCY_DISPLAY_UPDATE", Currencies.Scan)
