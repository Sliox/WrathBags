-- Init.lua
-- Arranque: inicializa config tras ADDON_LOADED y enruta los toggles de bolsas
-- del usuario hacia WrathBags (sin contaminar el código seguro de Blizzard).
local addonName, ns = ...
local Events = ns.Events
local Cache = ns.Cache
local UI = ns.UI

-- Enrutamos la apertura de bolsas hacia WrathBags. IMPORTANTE: solo
-- reemplazamos los *toggles* que dispara el USUARIO (tecla B / barra de bolsas).
--
-- NO tocamos OpenBackpack/OpenAllBags/CloseBackpack/CloseAllBags/OpenBag: esas
-- las invoca el código SEGURO de Blizzard al abrir mercader/correo/banco
-- (MerchantFrame, MailFrame, ContainerFrame…). Como nuestros item buttons son
-- frames seguros, sustituir esas funciones contaminaría (taint) ese flujo y
-- Blizzard bloquearía la interacción (vender, comprar, etc.). El banco abre
-- nuestra ventana por el evento BANKFRAME_OPENED, sin taint.
local function hijackBagFunctions()
  ToggleAllBags = UI.Toggle
  ToggleBackpack = UI.Toggle
  ToggleBag = function() UI.Show() end   -- botón de bolsa concreta: abrir
end

-- Oculta las ventanas de bolsa por defecto de Blizzard (ContainerFrame1..13).
local function hideBlizzardBags()
  for i = 1, NUM_CONTAINER_FRAMES do
    local f = _G["ContainerFrame" .. i]
    if f and f:IsShown() then f:Hide() end
  end
end

-- Cuando Blizzard auto-abre las bolsas (mercader, correo, "abrir todo"), las
-- ocultamos y mostramos WrathBags en su lugar. Usamos hooksecurefunc (post-hook)
-- en vez de reemplazar la función: NO contamina el flujo seguro de Blizzard, así
-- que mercader/correo siguen funcionando.
local function installBagSuppression()
  local function reroute()
    hideBlizzardBags()
    UI.Show()
  end
  hooksecurefunc("OpenBackpack", reroute)   -- mercader, correo
  hooksecurefunc("OpenAllBags", reroute)    -- "abrir todas las bolsas"
end

Events.On("ADDON_LOADED", function(_, loaded)
  if loaded ~= addonName then return end
  ns.Config.Init()
  ns.Debug("config cargada")
end)

Events.On("PLAYER_LOGIN", function()
  Cache.ScanAll()
  Cache.Persist()
  hijackBagFunctions()
  installBagSuppression()
  ns.Print("v" .. ns.version .. " cargado.  /wb para abrir.")
end)
