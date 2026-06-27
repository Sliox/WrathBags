-- Constants.lua
-- Identificadores de contenedores y datos fijos del cliente 3.3.5a.
local _, ns = ...
local C = ns.Const

-- IDs de bolsas del jugador: 0 = mochila, 1..4 = bolsas equipadas.
-- (En 3.3.5a NUM_BAG_SLOTS = 4.)
C.BACKPACK = 0
C.BAG_IDS = { 0, 1, 2, 3, 4 }

-- Banco: -1 = contenedor general del banco (28 ranuras),
-- 5..11 = las 7 bolsas de banco comprables.
C.BANK_CONTAINER = BANK_CONTAINER or -1
C.BANK_BAG_IDS = { -1, 5, 6, 7, 8, 9, 10, 11 }

-- Llavero (-2). Lo dejamos definido aunque la v0.1 no lo muestre.
C.KEYRING = KEYRING_CONTAINER or -2

-- Tamaño visual de cada ranura (px) y separación del grid (estilo Baganator:
-- iconos ~37 con separación pequeña para un grid compacto).
C.SLOT_SIZE = 37
C.SLOT_GAP = 2
C.COLS_DEFAULT = 12

-- Colores de calidad: usamos la tabla del cliente si existe.
C.QualityColor = ITEM_QUALITY_COLORS or {}
