-- Util.lua
-- Utilidades version-safe para 3.3.5a: en este cliente NO existen C_Timer,
-- SetSize, ni los pools modernos. Aquí reimplementamos lo que necesitamos.
local _, ns = ...
local Util = ns.Util

----------------------------------------------------------------------
-- Timers sobre un único OnUpdate (sustituye a C_Timer.After)
----------------------------------------------------------------------
local driver = CreateFrame("Frame")
local pending = {}      -- lista de { at = tiempo, fn = callback }
local debounces = {}    -- key -> tiempo objetivo (para After con clave)

driver:SetScript("OnUpdate", function()
  if not next(pending) and not next(debounces) then return end
  local now = GetTime()

  -- Timers de un solo disparo.
  for i = #pending, 1, -1 do
    local t = pending[i]
    if now >= t.at then
      tremove(pending, i)
      local ok, err = pcall(t.fn)
      if not ok then ns.Print("|cffff5555error en timer:|r", err) end
    end
  end

  -- Debounces con clave (sólo dispara el último programado).
  for key, info in pairs(debounces) do
    if now >= info.at then
      debounces[key] = nil
      local ok, err = pcall(info.fn)
      if not ok then ns.Print("|cffff5555error en debounce:|r", err) end
    end
  end
end)

-- Ejecuta fn pasados `delay` segundos.
function Util.After(delay, fn)
  tinsert(pending, { at = GetTime() + (delay or 0), fn = fn })
end

-- Coalescing: reprograma fn bajo `key`; si llega otra llamada antes de
-- disparar, se reinicia el contador. Ideal para ráfagas de BAG_UPDATE.
function Util.Debounce(key, delay, fn)
  debounces[key] = { at = GetTime() + (delay or 0.1), fn = fn }
end

----------------------------------------------------------------------
-- Helpers de tabla
----------------------------------------------------------------------
function Util.tcount(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- Copia profunda de defaults dentro de dst (no pisa lo que ya exista).
function Util.ApplyDefaults(dst, defaults)
  for k, v in pairs(defaults) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      Util.ApplyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
  return dst
end

----------------------------------------------------------------------
-- Formato de dinero (oro/plata/cobre) con iconos de moneda
----------------------------------------------------------------------
local GOLD = "|cffffffff%d|r|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|cffffffff%d|r|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|cffffffff%d|r|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

function Util.FormatMoney(copper)
  copper = copper or 0
  local g = floor(copper / 10000)
  local s = floor((copper % 10000) / 100)
  local c = copper % 100
  local out = {}
  if g > 0 then tinsert(out, GOLD:format(g)) end
  if g > 0 or s > 0 then tinsert(out, SILVER:format(s)) end
  tinsert(out, COPPER:format(c))
  return table.concat(out, " ")
end
