-- Tracking/Tooltips.lua
-- Añade a los tooltips de ítems cuántos tienes en total y por personaje,
-- usando la caché de WRATHBAGS_DATA (estilo Syndicator).
local _, ns = ...
local Cache = ns.Cache

local function classColor(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not c then return name end
  return ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, name)
end

local function addCounts(tt)
  if not (ns.Config.db and ns.Config.db.tooltipCounts) then return end
  if tt.wbDone then return end          -- evita duplicar líneas si se re-dibuja
  local _, link = tt:GetItem()
  if not link then return end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return end

  local curRealm, curName = GetRealmName(), UnitName("player")
  local entries, total = {}, 0
  for realm, chars in pairs(WRATHBAGS_DATA or {}) do
    for name, rec in pairs(chars) do
      local me = (realm == curRealm and name == curName)
      local base = me and Cache.LiveCount(id) or (rec.summary and rec.summary[id]) or 0
      local mail = rec.mailSummary and rec.mailSummary[id] or 0
      local c = base + mail
      if c > 0 then
        total = total + c
        entries[#entries + 1] = { name = name, count = c, class = rec.class, me = me }
      end
    end
  end

  -- Bancos de hermandad cacheados.
  local guilds = {}
  if WRATHBAGS_DATA and WRATHBAGS_DATA.guilds then
    for _, rec in pairs(WRATHBAGS_DATA.guilds) do
      local c = rec.summary and rec.summary[id]
      if c and c > 0 then
        total = total + c
        guilds[#guilds + 1] = { name = rec.name or "Hermandad", count = c }
      end
    end
  end

  tt.wbDone = true
  if total == 0 then return end

  table.sort(entries, function(a, b)
    if a.me ~= b.me then return a.me end       -- el personaje actual primero
    return a.count > b.count
  end)

  tt:AddLine(" ")
  tt:AddLine(("|cff66ccffWrathBags|r  (%d en total)"):format(total))
  for _, e in ipairs(entries) do
    tt:AddDoubleLine(classColor(e.name, e.class), tostring(e.count), nil, nil, nil, 1, 1, 1)
  end
  for _, g in ipairs(guilds) do
    tt:AddDoubleLine("|cff40ff40" .. g.name .. "|r", tostring(g.count), nil, nil, nil, 1, 1, 1)
  end
  tt:Show()   -- recalcula el alto con las líneas nuevas
end

local function clear(tt)
  tt.wbDone = nil
end

GameTooltip:HookScript("OnTooltipSetItem", addCounts)
GameTooltip:HookScript("OnTooltipCleared", clear)
if ItemRefTooltip then       -- tooltips de enlaces en el chat
  ItemRefTooltip:HookScript("OnTooltipSetItem", addCounts)
  ItemRefTooltip:HookScript("OnTooltipCleared", clear)
end
