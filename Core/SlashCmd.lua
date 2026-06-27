-- SlashCmd.lua
-- /wb  y  /wrathbags
local _, ns = ...

SLASH_WRATHBAGS1 = "/wb"
SLASH_WRATHBAGS2 = "/wrathbags"

SlashCmdList["WRATHBAGS"] = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

  if msg == "debug" then
    ns.Config.db.debug = not ns.Config.db.debug
    ns.Print("debug:", ns.Config.db.debug and "ON" or "OFF")
  elseif msg == "lock" then
    ns.Config.db.locked = not ns.Config.db.locked
    ns.Print("ventana", ns.Config.db.locked and "bloqueada" or "desbloqueada")
  elseif msg:match("^cols%s+%d+$") then
    local n = tonumber(msg:match("(%d+)"))
    ns.Config.db.columns = n
    ns.Print("columnas:", n)
    ns.UI.Refresh()
  elseif msg == "sort" then
    ns.Sort.Start()
  elseif msg == "cat" then
    ns.Config.db.grouped = not ns.Config.db.grouped
    ns.UI.Refresh()
    ns.Print("vista:", ns.Config.db.grouped and "categorías" or "lista")
  elseif msg == "cats" then
    ns.UI.EditorToggle()
  elseif msg == "tips" then
    ns.Config.db.tooltipCounts = not ns.Config.db.tooltipCounts
    ns.Print("conteos en tooltip:", ns.Config.db.tooltipCounts and "ON" or "OFF")
  elseif msg == "options" or msg == "config" then
    ns.UI.OpenOptions()
  elseif msg == "cur" or msg == "money" then
    ns.UI.CurrencyToggle()
  elseif msg == "find" or msg:match("^find%s+") then
    ns.UI.SearchAllToggle(msg:match("^find%s+(.+)$"))
  elseif msg == "sell" then
    ns.Junk.SellAll()
  elseif msg == "deposit" then
    ns.Bank.Deposit("all")
  elseif msg == "restock" then
    ns.Bank.Deposit("restock")
  elseif msg == "autosell" then
    ns.Config.db.autoSellJunk = not ns.Config.db.autoSellJunk
    ns.Print("auto-vender basura:", ns.Config.db.autoSellJunk and "ON" or "OFF")
  elseif msg == "" or msg == "toggle" then
    ns.UI.Toggle()
  else
    ns.Print("comandos: |cffffff00toggle|r, |cffffff00find [texto]|r, |cffffff00options|r, |cffffff00cur|r, |cffffff00cat|r, |cffffff00cats|r, |cffffff00tips|r, |cffffff00sell|r, |cffffff00autosell|r, |cffffff00sort|r, |cffffff00cols N|r, |cffffff00lock|r, |cffffff00debug|r")
  end
end
