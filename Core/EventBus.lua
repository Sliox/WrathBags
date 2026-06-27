-- EventBus.lua
-- Pub/sub central. Dos tipos de mensajes:
--   * Eventos del juego (BAG_UPDATE, BANKFRAME_OPENED…): se registran en el frame.
--   * Mensajes internos del addon (p.ej. "BAGS_CHANGED"): los disparamos nosotros.
-- Las ráfagas de BAG_UPDATE se coalescen en un único "BAGS_CHANGED" (no hay
-- BAG_UPDATE_DELAYED en 3.3.5a).
local _, ns = ...
local Events = ns.Events
local Util = ns.Util

local frame = CreateFrame("Frame")
local listeners = {}   -- mensaje -> { fn, fn, ... }

local function dispatch(message, ...)
  local list = listeners[message]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], message, ...)
    if not ok then ns.Print("|cffff5555error en listener", message, ":|r", err) end
  end
end

-- Suscribirse a un mensaje (de juego o interno). Devuelve la propia fn.
function Events.On(message, fn)
  listeners[message] = listeners[message] or {}
  tinsert(listeners[message], fn)
  -- Si parece un evento real del juego (MAYÚSCULAS), lo registramos.
  if message == message:upper() and message:find("^[A-Z]") then
    pcall(frame.RegisterEvent, frame, message)
  end
  return fn
end

-- Disparar un mensaje interno manualmente.
function Events.Fire(message, ...)
  dispatch(message, ...)
end

frame:SetScript("OnEvent", function(_, event, ...)
  dispatch(event, ...)
end)

----------------------------------------------------------------------
-- Coalescing de cambios de inventario -> mensaje interno "BAGS_CHANGED".
-- Cualquier módulo que quiera refrescarse escucha "BAGS_CHANGED", no los
-- eventos crudos.
----------------------------------------------------------------------
local function flagChanged()
  Util.Debounce("bags_changed", 0.1, function()
    Events.Fire("BAGS_CHANGED")
  end)
end

for _, e in ipairs({
  "BAG_UPDATE",
  "ITEM_LOCK_CHANGED",
  "PLAYERBANKSLOTS_CHANGED",
  "PLAYERBANKBAGSLOTS_CHANGED",
  "BAG_UPDATE_COOLDOWN",
}) do
  Events.On(e, flagChanged)
end
