-- Search/Query.lua
-- Parser y matcher de consultas, compartido por la búsqueda en la ventana y la
-- búsqueda global en todos los personajes.
--   texto      -> nombre (substring)
--   q:N | q:txt -> calidad (número exacto o nombre)
--   t:txt       -> tipo/subtipo localizado
--   ilvl:N|>N|<N-> nivel de objeto
local _, ns = ...
local Search = {}
ns.Search = Search

-- Devuelve la lista de tokens, o nil si la consulta está vacía.
function Search.Parse(q)
  if not q or q == "" then return nil end
  local tokens = {}
  for word in q:lower():gmatch("%S+") do
    local key, val = word:match("^(%a+):(.+)$")
    if key then
      tokens[#tokens + 1] = { key = key, val = val }
    else
      tokens[#tokens + 1] = { key = "name", val = word }
    end
  end
  return tokens
end

local function matchToken(item, t)
  local key, val = t.key, t.val
  if key == "name" then
    return item.name and item.name:lower():find(val, 1, true) and true or false
  elseif key == "q" then
    local num = tonumber(val)
    if num then return (item.quality or 1) == num end
    local qn = _G["ITEM_QUALITY" .. (item.quality or 1) .. "_DESC"]
    return qn and qn:lower():find(val, 1, true) and true or false
  elseif key == "t" then
    local _, _, _, _, _, itype, isub = GetItemInfo(item.link)
    local hay = ((itype or "") .. " " .. (isub or "")):lower()
    return hay:find(val, 1, true) and true or false
  elseif key == "ilvl" then
    local _, _, _, ilvl = GetItemInfo(item.link)
    ilvl = ilvl or 0
    local op, n = val:match("^([<>]?)(%d+)$")
    n = tonumber(n)
    if not n then return false end
    if op == ">" then return ilvl > n
    elseif op == "<" then return ilvl < n
    else return ilvl == n end
  end
  return true   -- clave desconocida: no filtra
end

function Search.Match(item, tokens)
  if not (item and item.link) then return false end
  for _, t in ipairs(tokens) do
    if not matchToken(item, t) then return false end
  end
  return true
end
