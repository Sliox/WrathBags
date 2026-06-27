-- Config.lua
-- Acceso a SavedVariables. Los globals se materializan tras ADDON_LOADED;
-- aquí sólo dejamos los defaults y un Init() que se llama desde el arranque.
local _, ns = ...
local Config = ns.Config
local Util = ns.Util

Config.defaults = {
  debug = false,
  columns = ns.Const.COLS_DEFAULT,
  grouped = true,        -- vista por categorías (vs. lista en grid continuo)
  collapsed = {},        -- categorías plegadas (por nombre)
  curCollapsed = {},     -- secciones de monedas plegadas
  tooltipCounts = true,  -- conteos por personaje en el tooltip de ítems
  autoSellJunk = false,  -- vender grises automáticamente al abrir el mercader
  locked = false,        -- bloquear posición de la ventana
  scale = 1.0,
  point = nil,           -- posición guardada { point, x, y }
}

-- Se invoca cuando WRATHBAGS_CONFIG ya existe (post ADDON_LOADED).
function Config.Init()
  WRATHBAGS_CONFIG = WRATHBAGS_CONFIG or {}
  WRATHBAGS_DATA = WRATHBAGS_DATA or {}     -- caché multi-personaje
  WRATHBAGS_CHAR = WRATHBAGS_CHAR or {}     -- estado por personaje

  Config.db = Util.ApplyDefaults(WRATHBAGS_CONFIG, Config.defaults)
  Config.data = WRATHBAGS_DATA
  Config.char = WRATHBAGS_CHAR

  -- Las categorías NO van por ApplyDefaults (re-añadiría las borradas por el
  -- usuario): se siembran una sola vez dentro de Categories.Init.
  if ns.Categories then ns.Categories.Init() end
end
