-- Tracking/GuildBank.lua
-- Cachea el banco de hermandad. Patrón seguro "cachear la pestaña visible":
-- leemos la pestaña actual cuando llegan sus datos (GUILDBANKBAGSLOTS_CHANGED);
-- según el usuario navega entre pestañas, todas se van cacheando. No spameamos
-- QueryGuildBankTab (evita sobrescribir pestañas no cargadas con vacíos).
local _, ns = ...
local Cache = ns.Cache
local Events = ns.Events

local function guildKey()
  local guild = GetGuildInfo("player")
  if not guild then return nil end
  return GetRealmName() .. "::" .. guild, guild, GetRealmName()
end

local function rebuildSummary(rec)
  local summary = {}
  for _, tab in pairs(rec.tabs) do
    for _, e in pairs(tab) do
      if e then
        local id = tonumber(e[1]:match("item:(%d+)"))
        if id then summary[id] = (summary[id] or 0) + (e[2] or 1) end
      end
    end
  end
  rec.summary = summary
end

local pendingShow = false   -- mostrar la vista en cuanto haya datos cacheados

local function scanCurrentTab()
  local key, guild, realm = guildKey()
  if not key then return end
  local tab = GetCurrentGuildBankTab()
  if not tab or tab == 0 then return end

  local size = MAX_GUILDBANK_SLOTS_PER_TAB or 98
  local slots = {}
  for s = 1, size do
    local link = GetGuildBankItemLink(tab, s)
    local _, count = GetGuildBankItemInfo(tab, s)
    slots[s] = link and { link, count or 1 } or false
  end

  WRATHBAGS_DATA.guilds = WRATHBAGS_DATA.guilds or {}
  local rec = WRATHBAGS_DATA.guilds[key] or { name = guild, realm = realm, tabs = {} }
  rec.tabs[tab] = slots
  local tname, ticon = GetGuildBankTabInfo(tab)
  rec.tabInfo = rec.tabInfo or {}
  rec.tabInfo[tab] = { name = tname, icon = ticon }
  rebuildSummary(rec)
  rec.updated = time()
  WRATHBAGS_DATA.guilds[key] = rec

  Events.Fire("CACHE_UPDATED")   -- refresca la ventana si se está viendo
  if pendingShow then            -- ya hay datos: muestra la vista del banco
    pendingShow = false
    Events.Fire("GUILD_BANK_OPENED", key, guild)
  end
end

Events.On("GUILDBANKFRAME_OPENED", function()
  Cache.guildOpen = true
  pendingShow = true
  scanCurrentTab()
end)
Events.On("GUILDBANKBAGSLOTS_CHANGED", scanCurrentTab)
Events.On("GUILDBANK_UPDATE_TABS", scanCurrentTab)
Events.On("GUILDBANKFRAME_CLOSED", function()
  Cache.guildOpen = false
  pendingShow = false
  Events.Fire("GUILD_BANK_CLOSED")
end)
