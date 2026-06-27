-- Namespace.lua
-- Tabla privada compartida por todos los ficheros del addon.
-- En WoW, `...` dentro de un fichero de addon entrega (addonName, sharedTable).
local addonName, ns = ...

ns.name = addonName
ns.version = GetAddOnMetadata and GetAddOnMetadata(addonName, "Version") or "0.1.0"

-- Submódulos (se rellenan en sus respectivos ficheros).
ns.Util = ns.Util or {}
ns.Const = ns.Const or {}
ns.Events = ns.Events or {}
ns.Config = ns.Config or {}
ns.Cache = ns.Cache or {}
ns.UI = ns.UI or {}

-- Log sencillo a chat con prefijo coloreado.
function ns.Print(...)
  local prefix = "|cff66ccffWrathBags|r:"
  DEFAULT_CHAT_FRAME:AddMessage(prefix .. " " .. strjoin(" ", tostringall(...)))
end

-- Debug condicional (se activa con /wb debug).
function ns.Debug(...)
  if ns.Config and ns.Config.db and ns.Config.db.debug then
    ns.Print("|cff888888[dbg]|r", ...)
  end
end
