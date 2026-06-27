-- Categories/Engine.lua
-- Motor de categorías personalizadas. Cada categoría tiene un `match` (spec):
-- el ítem encaja si cumple TODOS los campos presentes (AND). Se prueban en
-- orden y gana la primera. Lo que no encaja en ninguna personalizada cae al
-- agrupado automático por tipo (lo gestiona BagView).
--
-- Las reglas usan datos ESTABLES entre idiomas (equipable, calidad numérica,
-- índice de clase de subasta, lista de itemIDs), nunca strings localizados.
local _, ns = ...
local Categories = {}
ns.Categories = Categories

-- Conjunto por defecto (se siembra una vez; el usuario podrá editarlo luego).
local function defaults()
  return {
    { name = "Basura",  match = { quality = 0 } },       -- gris (calidad 0)
    { name = "Equipo",  match = { equippable = true } }, -- armas + armaduras + ...
  }
end

function Categories.Init()
  if not WRATHBAGS_CONFIG.categories then
    WRATHBAGS_CONFIG.categories = defaults()
  end
  Categories.list = WRATHBAGS_CONFIG.categories
end

-- Restaura el conjunto por defecto (lo usa el editor).
function Categories.Reset()
  WRATHBAGS_CONFIG.categories = defaults()
  Categories.list = WRATHBAGS_CONFIG.categories
end

-- Mapa: tipo localizado -> índice de clase de subasta (estable en 3.3.5a).
-- GetItemInfo y GetAuctionItemClasses comparten la misma fuente localizada, así
-- que esto resuelve la clase sin hardcodear strings de idioma.
local typeToIndex
local function classIndexOf(item)
  if not typeToIndex then
    typeToIndex = {}
    local classes = { GetAuctionItemClasses() }
    for i, n in ipairs(classes) do typeToIndex[n] = i end
  end
  local _, _, _, _, _, itype = GetItemInfo(item.link)
  return itype and typeToIndex[itype] or nil
end

local function matches(spec, item)
  if spec.equippable and not IsEquippableItem(item.link) then return false end
  if spec.quality ~= nil and (item.quality or 1) ~= spec.quality then return false end
  if spec.minQuality and (item.quality or 0) < spec.minQuality then return false end
  if spec.classIndex and classIndexOf(item) ~= spec.classIndex then return false end
  if spec.items and not (item.id and spec.items[item.id]) then return false end
  if spec.name and not (item.name and item.name:lower():find(spec.name, 1, true)) then
    return false
  end
  return true
end

-- Nombre de la categoría personalizada que encaja, o nil (=> tipo automático).
function Categories.Assign(item)
  if not Categories.list or not item or not item.link then return nil end
  for _, cat in ipairs(Categories.list) do
    if cat.match and next(cat.match) and matches(cat.match, item) then
      return cat.name
    end
  end
  return nil
end

-- Nombres en el orden configurado (para colocar las secciones personalizadas
-- arriba, antes de los grupos automáticos).
function Categories.OrderedNames()
  local names = {}
  if Categories.list then
    for _, cat in ipairs(Categories.list) do names[#names + 1] = cat.name end
  end
  return names
end

----------------------------------------------------------------------
-- Import / export (formato de texto propio, parseo SEGURO sin loadstring)
----------------------------------------------------------------------
local HEADER = "WRATHBAGS-CATS-1"

-- Codifica los caracteres que usamos como separadores.
local function enc(s)
  return (tostring(s or ""):gsub("[%%|\n\r]", function(c)
    return ("%%%02X"):format(c:byte())
  end))
end
local function dec(s)
  return (tostring(s or ""):gsub("%%(%x%x)", function(h)
    return string.char(tonumber(h, 16))
  end))
end

-- Serializa la lista de categorías a una cadena (una categoría por línea):
--   nombre|equip|quality|minQuality|classIndex|name|itemIDs(,)
function Categories.Export()
  local lines = { HEADER }
  for _, cat in ipairs(Categories.list or {}) do
    local m = cat.match or {}
    local ids = {}
    if m.items then
      for id in pairs(m.items) do ids[#ids + 1] = id end
      table.sort(ids)
    end
    lines[#lines + 1] = table.concat({
      enc(cat.name),
      m.equippable and "1" or "",
      m.quality ~= nil and tostring(m.quality) or "",
      m.minQuality and tostring(m.minQuality) or "",
      m.classIndex and tostring(m.classIndex) or "",
      m.name and enc(m.name) or "",
      table.concat(ids, ","),
    }, "|")
  end
  return table.concat(lines, "\n")
end

-- Divide una línea por "|" conservando campos vacíos.
local function splitPipe(s)
  local parts, idx = {}, 1
  while true do
    local p = s:find("|", idx, true)
    if p then
      parts[#parts + 1] = s:sub(idx, p - 1)
      idx = p + 1
    else
      parts[#parts + 1] = s:sub(idx)
      break
    end
  end
  return parts
end

-- Parsea una cadena exportada. Devuelve lista o nil,err. NO aplica.
function Categories.Import(text)
  if not text or text == "" then return nil, "texto vacío" end
  text = text:gsub("\r", "")
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  if lines[1] ~= HEADER then return nil, "formato no reconocido" end

  local result = {}
  for i = 2, #lines do
    if lines[i] ~= "" then
      local f = splitPipe(lines[i])
      local name = dec(f[1])
      if name ~= "" then
        local match = {}
        if f[2] == "1" then match.equippable = true end
        if f[3] and f[3] ~= "" then match.quality = tonumber(f[3]) end
        if f[4] and f[4] ~= "" then match.minQuality = tonumber(f[4]) end
        if f[5] and f[5] ~= "" then match.classIndex = tonumber(f[5]) end
        if f[6] and f[6] ~= "" then match.name = dec(f[6]) end
        if f[7] and f[7] ~= "" then
          local items = {}
          for id in f[7]:gmatch("%d+") do items[tonumber(id)] = true end
          if next(items) then match.items = items end
        end
        result[#result + 1] = { name = name, match = match }
      end
    end
  end

  if #result == 0 then return nil, "sin categorías válidas" end
  return result
end

-- Reemplaza el set actual por uno importado.
function Categories.ApplyImport(list)
  WRATHBAGS_CONFIG.categories = list
  Categories.list = list
end
