-- Tracking/Mail.lua
-- Cachea los adjuntos de la bandeja de entrada (solo legibles en el buzón) en un
-- resumen por personaje, para sumarlos a los conteos de tooltip.
local _, ns = ...
local Events = ns.Events

local function scanMail()
  local realm, name = GetRealmName(), UnitName("player")
  local rec = WRATHBAGS_DATA[realm] and WRATHBAGS_DATA[realm][name]
  if not rec then return end

  local mail = {}
  for i = 1, GetInboxNumItems() do
    for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local link = GetInboxItemLink(i, j)
      if link then
        local _, _, count = GetInboxItem(i, j)   -- name, texture, count, ...
        local id = tonumber(link:match("item:(%d+)"))
        if id then mail[id] = (mail[id] or 0) + (count or 1) end
      end
    end
  end
  rec.mailSummary = mail
end

Events.On("MAIL_SHOW", scanMail)
Events.On("MAIL_INBOX_UPDATE", scanMail)
