# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainPalette
extends RefCounted
## Colori del terreno: quelli dell'esempio di stile, con una versione per
## stagione, la tinta dei fianchi (fianco sinistro chiaro, destro scuro) e una
## piccola variazione di luce per casella che dà l'effetto low-poly.
##
## Tutto qui dentro è puro: solo costanti e funzioni statiche. La variazione
## per casella viene da un hash intero di (x, y), mai da un generatore casuale,
## così l'aspetto è identico a ogni esecuzione.

const SEASON_SPRING: int = 0
const SEASON_SUMMER: int = 1
const SEASON_AUTUMN: int = 2
const SEASON_WINTER: int = 3
const SEASON_COUNT: int = 4

## Luce per casella: fattore minimo e ampiezza (low-poly, come l'esempio).
const VARIATION_MIN: float = 0.94
const VARIATION_RANGE: float = 0.12
## Tinta dei fianchi: sinistro (chiaro) e destro (scuro).
const SIDE_LIGHT: float = 0.85
const SIDE_DARK: float = 0.62
## L'ombra degli alberi è il colore del prato/foresta scurito.
const SHADOW_TINT: float = 0.68
## La metà destra della chioma è la stessa tinta scurita (come l'esempio).
const LEAF_SHADE: float = 0.75

# --- primavera: i colori dell'esempio di stile ---
const WATER_SPRING: Color = Color("#3A80BE")   # 58, 128, 190
const SAND_SPRING: Color = Color("#DECE8E")    # 222, 206, 142
const GRASS_SPRING: Color = Color("#70B252")   # 112, 178, 82
const FOREST_SPRING: Color = Color("#4C9242")  # 76, 146, 66
const HILL_SPRING: Color = Color("#90AC68")    # 144, 172, 104
const ROCK_SPRING: Color = Color("#8C867E")    # 140, 134, 126
const SNOW_SPRING: Color = Color("#ECF0F6")    # 236, 240, 246

# --- estate: terra un po' più gialla, acqua più viva ---
const WATER_SUMMER: Color = Color("#3E86CA")   # 62, 134, 202
const SAND_SUMMER: Color = Color("#E6D69A")    # 230, 214, 154
const GRASS_SUMMER: Color = Color("#7EB64E")   # 126, 182, 78
const FOREST_SUMMER: Color = Color("#56984A")  # 86, 152, 74
const HILL_SUMMER: Color = Color("#98B060")    # 152, 176, 96
const ROCK_SUMMER: Color = Color("#928C80")    # 146, 140, 128
const SNOW_SUMMER: Color = Color("#F0F4FA")    # 240, 244, 250

# --- autunno: prato e foresta verso arancio e marrone ---
const WATER_AUTUMN: Color = Color("#3A78AE")   # 58, 120, 174
const SAND_AUTUMN: Color = Color("#DCC88C")    # 220, 200, 140
const GRASS_AUTUMN: Color = Color("#BA9242")   # 186, 146, 66
const FOREST_AUTUMN: Color = Color("#A66834")  # 166, 104, 52
const HILL_AUTUMN: Color = Color("#9C7C48")    # 156, 124, 72
const ROCK_AUTUMN: Color = Color("#8C8074")    # 140, 128, 116
const SNOW_AUTUMN: Color = Color("#E8ECF2")    # 232, 236, 242

# --- inverno: prato e foresta sotto bianco-azzurro, acqua più scura ---
const WATER_WINTER: Color = Color("#2C6098")   # 44, 96, 152
const SAND_WINTER: Color = Color("#CECECC")    # 206, 206, 204
const GRASS_WINTER: Color = Color("#DBE6EE")   # 219, 230, 238
const FOREST_WINTER: Color = Color("#A8C0CE")  # 168, 192, 206
const HILL_WINTER: Color = Color("#C8D6E2")    # 200, 214, 226
const ROCK_WINTER: Color = Color("#969CA6")    # 150, 156, 166
const SNOW_WINTER: Color = Color("#F5F8FC")    # 245, 248, 252

## Colore dei fianchi: terra per la terra, pietra per roccia e neve.
const SIDE_EARTH: Color = Color("#96704A")     # 150, 112, 74
const SIDE_STONE: Color = Color("#8C867E")     # 140, 134, 126

## Decorazioni: tronco, due verdi per stagione, rocce, riflessi, cime.
const TRUNK_COLOR: Color = Color("#5C4028")    # 92, 64, 40
const LEAF_SPRING: Color = Color("#2E783A")    # 46, 120, 58
const LEAF_SPRING_ALT: Color = Color("#408E3C") # 64, 142, 60
const LEAF_SUMMER: Color = Color("#3C8A34")    # 60, 138, 52
const LEAF_SUMMER_ALT: Color = Color("#529E3E") # 82, 158, 62
const LEAF_AUTUMN: Color = Color("#B06E2C")    # 176, 110, 44
const LEAF_AUTUMN_ALT: Color = Color("#C68C34") # 198, 140, 52
const LEAF_WINTER: Color = Color("#9CB6C8")    # 156, 182, 200
const LEAF_WINTER_ALT: Color = Color("#B4CAD8") # 180, 202, 216
const ROCK_BODY: Color = Color("#78746E")      # 120, 116, 110
const ROCK_TOP: Color = Color("#A09C96")       # 160, 156, 150
const WATER_GLINT: Color = Color("#8CC4EC")    # 140, 196, 236
const SNOW_CAP: Color = Color("#FFFFFF")       # 255, 255, 255

## Colore restituito per un id di bioma che non esiste.
const FALLBACK_COLOR: Color = Color("#FF00FF")

## Sali dell'hash: uno per ogni uso, così alberi e colori non si influenzano.
const SALT_COLOR: int = 1
const SALT_TREE: int = 2
const SALT_TREE_OFFSET_X: int = 3
const SALT_TREE_OFFSET_Y: int = 4
const SALT_TREE_SCALE: int = 5
const SALT_TREE_LEAVES: int = 6
const SALT_ROCK: int = 7
const SALT_GLINT: int = 8

## Maschera a 32 bit: l'hash resta sempre in un intervallo sicuro.
const HASH_MASK: int = 0xFFFFFFFF
## Moltiplicatori dell'hash (primi dispari, tutti sotto i 2^31).
const HASH_X: int = 73856093
const HASH_Y: int = 19349663
const HASH_SALT: int = 83492791
const HASH_MIX: int = 1274126177
## L'hash finale si legge sui 16 bit bassi.
const HASH_BITS: int = 0xFFFF
const HASH_BITS_SPAN: float = 65536.0

## Numero in [0, 1) ricavato dalla sola coppia (x, y) e da un sale: hash
## intero puro, uguale su ogni macchina e a ogni esecuzione.
static func hash01(x: int, y: int, salt: int) -> float:
	var h: int = ((x * HASH_X) ^ (y * HASH_Y) ^ (salt * HASH_SALT)) & HASH_MASK
	h = (h ^ (h >> 13)) & HASH_MASK
	h = (h * HASH_MIX) & HASH_MASK
	h = (h ^ (h >> 16)) & HASH_MASK
	return float(h & HASH_BITS) / HASH_BITS_SPAN

## Fattore di luce della casella (VARIATION_MIN .. VARIATION_MIN +
## VARIATION_RANGE).
static func cell_variation(x: int, y: int) -> float:
	return VARIATION_MIN + VARIATION_RANGE * hash01(x, y, SALT_COLOR)

## Colore di base del bioma in una stagione, senza variazione per casella.
static func biome_color(biome_id: int, season: int) -> Color:
	match season:
		SEASON_SUMMER:
			return _summer_color(biome_id)
		SEASON_AUTUMN:
			return _autumn_color(biome_id)
		SEASON_WINTER:
			return _winter_color(biome_id)
		_:
			return _spring_color(biome_id)

## Colore del tetto della casella (x, y), con la variazione low-poly.
static func cell_color(biome_id: int, season: int, x: int, y: int) -> Color:
	return darkened(biome_color(biome_id, season), cell_variation(x, y))

## Colore di un fianco: `light` sceglie il fianco chiaro (0.85) o scuro (0.62).
static func side_color(biome_id: int, light: bool) -> Color:
	var base: Color = SIDE_STONE if biome_id == TerrainMap.BIOME_ROCK \
			or biome_id == TerrainMap.BIOME_SNOW else SIDE_EARTH
	return darkened(base, SIDE_LIGHT if light else SIDE_DARK)

## Verde (o giallo, o bianco) delle foglie in una stagione; `alternate` sceglie
## la seconda tinta, come nell'esempio.
static func leaf_color(season: int, alternate: bool) -> Color:
	match season:
		SEASON_SUMMER:
			return LEAF_SUMMER_ALT if alternate else LEAF_SUMMER
		SEASON_AUTUMN:
			return LEAF_AUTUMN_ALT if alternate else LEAF_AUTUMN
		SEASON_WINTER:
			return LEAF_WINTER_ALT if alternate else LEAF_WINTER
		_:
			return LEAF_SPRING_ALT if alternate else LEAF_SPRING

## Colore dell'ombra di un albero: il tetto della casella, scurito.
static func shadow_color(top_color: Color) -> Color:
	return darkened(top_color, SHADOW_TINT)

## Moltiplica i canali di colore tenendoli dentro 0..1 e lasciando l'alfa.
static func darkened(color: Color, factor: float) -> Color:
	return Color(clampf(color.r * factor, 0.0, 1.0), clampf(color.g * factor, 0.0, 1.0),
			clampf(color.b * factor, 0.0, 1.0), color.a)

static func _spring_color(biome_id: int) -> Color:
	match biome_id:
		TerrainMap.BIOME_WATER:
			return WATER_SPRING
		TerrainMap.BIOME_SAND:
			return SAND_SPRING
		TerrainMap.BIOME_GRASS:
			return GRASS_SPRING
		TerrainMap.BIOME_FOREST:
			return FOREST_SPRING
		TerrainMap.BIOME_HILL:
			return HILL_SPRING
		TerrainMap.BIOME_ROCK:
			return ROCK_SPRING
		TerrainMap.BIOME_SNOW:
			return SNOW_SPRING
		_:
			return FALLBACK_COLOR

static func _summer_color(biome_id: int) -> Color:
	match biome_id:
		TerrainMap.BIOME_WATER:
			return WATER_SUMMER
		TerrainMap.BIOME_SAND:
			return SAND_SUMMER
		TerrainMap.BIOME_GRASS:
			return GRASS_SUMMER
		TerrainMap.BIOME_FOREST:
			return FOREST_SUMMER
		TerrainMap.BIOME_HILL:
			return HILL_SUMMER
		TerrainMap.BIOME_ROCK:
			return ROCK_SUMMER
		TerrainMap.BIOME_SNOW:
			return SNOW_SUMMER
		_:
			return FALLBACK_COLOR

static func _autumn_color(biome_id: int) -> Color:
	match biome_id:
		TerrainMap.BIOME_WATER:
			return WATER_AUTUMN
		TerrainMap.BIOME_SAND:
			return SAND_AUTUMN
		TerrainMap.BIOME_GRASS:
			return GRASS_AUTUMN
		TerrainMap.BIOME_FOREST:
			return FOREST_AUTUMN
		TerrainMap.BIOME_HILL:
			return HILL_AUTUMN
		TerrainMap.BIOME_ROCK:
			return ROCK_AUTUMN
		TerrainMap.BIOME_SNOW:
			return SNOW_AUTUMN
		_:
			return FALLBACK_COLOR

static func _winter_color(biome_id: int) -> Color:
	match biome_id:
		TerrainMap.BIOME_WATER:
			return WATER_WINTER
		TerrainMap.BIOME_SAND:
			return SAND_WINTER
		TerrainMap.BIOME_GRASS:
			return GRASS_WINTER
		TerrainMap.BIOME_FOREST:
			return FOREST_WINTER
		TerrainMap.BIOME_HILL:
			return HILL_WINTER
		TerrainMap.BIOME_ROCK:
			return ROCK_WINTER
		TerrainMap.BIOME_SNOW:
			return SNOW_WINTER
		_:
			return FALLBACK_COLOR
