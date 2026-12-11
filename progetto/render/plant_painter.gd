# SPDX-License-Identifier: AGPL-3.0-or-later
class_name PlantPainter
extends RefCounted
## Le piante commestibili della natura (cespugli di bacche e alberi da frutto)
## nello stile approvato da Carmelo (`esempi/esempio_piante.py`): ombra a terra,
## tre «sfere» low-poly per il cespuglio, chioma esagonale per l'albero, fiori in
## primavera, frutti in estate, pochi in autunno, rami con la neve d'inverno.
##
## Chi disegna non crea nodi: questa classe riempie gli array di vertici e colori
## della mesh del chunk in cui la pianta si trova (`TerrainRenderer`), così una
## pianta costa come un albero del terreno e si ridisegna solo quando cambia la
## stagione o quando il suo cibo passa da «c'è» a «non c'è».
##
## Tutto qui è puro e statico: le differenze fra una pianta e l'altra vengono da
## un hash di (x, y), mai da un generatore casuale, così il disegno è identico a
## ogni esecuzione e non tocca lo stato del mondo.

## Unità dell'esempio di stile (il suo `k`), già ridotta al nostro quadretto
## largo 48 pixel: `k = 1.0` vuol dire «pixel dell'esempio come sono».
const UNIT: float = 1.0
## Quante piante su dieci sono alberi da frutto (le altre sono cespugli).
const TREE_SHARE: float = 0.3
## Misura della singola pianta: viene dall'hash, non dal caso.
const SCALE_MIN: float = 0.9
const SCALE_MAX: float = 1.15
## Spostamento massimo dal centro della casella, in caselle.
const OFFSET: float = 0.12

## Ombra del cespuglio: dal rettangolo dell'esempio, in unità della figura.
const BUSH_SHADOW_CENTER: Vector2 = Vector2(5.0, 0.5)
const BUSH_SHADOW_RADII: Vector2 = Vector2(11.0, 3.5)
## Le tre «sfere» del cespuglio: centro e raggio.
const BUSH_BLOB_CENTERS: PackedVector2Array = [
	Vector2(-6.0, -7.0), Vector2(6.0, -8.0), Vector2(0.0, -14.0),
]
const BUSH_BLOB_RADII: PackedFloat32Array = [8.0, 8.0, 9.0]
const BUSH_SIDES: int = 8
const BUSH_FLATTEN: float = 0.8
## Fette illuminate (in alto) e in ombra (in basso) delle sfere.
const BUSH_LIGHT_SLICE_FROM: int = 5
const BUSH_LIGHT_SLICE_TO: int = 7
const BUSH_DARK_SLICE_FROM: int = 1
const BUSH_DARK_SLICE_TO: int = 3
const SLICE_LIGHT: float = 1.18
const SLICE_DARK: float = 0.78
## Rametti d'inverno: angoli (rispetto alla verticale) e misura.
const BARE_BRANCH_ANGLES: PackedFloat32Array = [-0.9, -0.3, 0.3, 0.9]
const BARE_BRANCH_REACH: float = 14.0
const BARE_BRANCH_RISE: float = 16.0
const BARE_BRANCH_HALF: float = 1.0
## Neve sopra la pianta spoglia: centro e raggi, in unità della figura.
const SNOW_CENTER: Vector2 = Vector2(0.0, -19.0)
const SNOW_RADII: Vector2 = Vector2(9.0, 4.0)

## Albero da frutto: ombra, tronco e chioma.
const TREE_SHADOW_CENTER: Vector2 = Vector2(13.0, 1.0)
const TREE_SHADOW_RADII: Vector2 = Vector2(13.0, 4.0)
const TREE_TRUNK_HALF: float = 2.5
const TREE_TRUNK_HEIGHT: float = 16.0
const TREE_CROWN_CENTER: Vector2 = Vector2(0.0, -28.0)
const TREE_CROWN_RADIUS: float = 15.0
const TREE_CROWN_SIDES: int = 6
const TREE_CROWN_FLATTEN: float = 0.85
const TREE_CROWN_ANGLE: float = 0.3
const TREE_SNOW_CENTER: Vector2 = Vector2(0.0, -32.0)
const TREE_SNOW_RADII: Vector2 = Vector2(12.0, 4.0)

## Puntini (fiori, bacche, frutti): raggio e zona in cui cadono, in unità della
## figura; le posizioni vengono dall'hash della casella e dell'indice del punto.
const DOT_RADIUS: float = 1.8
const DOT_SPREAD_X: float = 11.0
const DOT_SPREAD_Y: float = 9.0
const DOT_BUSH_SPREAD_X: float = 12.0
const DOT_BUSH_Y_FROM: float = -20.0
const DOT_BUSH_Y_TO: float = -3.0
## Vertici di un puntino: due triangoli.
const DOT_VERTICES: int = 6

# --- colori dell'esempio, in unità 0..1 ------------------------------------
const BUSH_LEAVES_SPRING: Color = Color("#469646")   # 70, 150, 70
const BUSH_LEAVES_SUMMER: Color = Color("#34803A")   # 52, 128, 58
const BUSH_LEAVES_AUTUMN: Color = Color("#967832")   # 150, 120, 50
const BUSH_BARE: Color = Color("#786450")            # 120, 100, 80
const TREE_CROWN_SPRING: Color = Color("#5AA050")    # 90, 160, 80
const TREE_CROWN_SUMMER: Color = Color("#3C8C3C")    # 60, 140, 60
const TREE_CROWN_AUTUMN: Color = Color("#C47828")    # 196, 120, 40
const TRUNK_COLOR: Color = Color("#64462C")          # 100, 70, 44
const BRANCH_COLOR: Color = Color("#6E553C")         # 110, 85, 60
const SNOW_COLOR: Color = Color("#F0F4FA")           # 240, 244, 250
const BERRY_RED: Color = Color("#D6283C")            # 214, 40, 60
const BERRY_FEW: Color = Color("#AA2832")            # 170, 40, 50
const FLOWER_WHITE: Color = Color("#FFF5FA")         # 255, 245, 250
const FLOWER_PINK: Color = Color("#FAC8DC")          # 250, 200, 220
const FRUIT_ORANGE: Color = Color("#EC9628")         # 236, 150, 40
const FRUIT_FEW: Color = Color("#C85A1E")            # 200, 90, 30

## Sali dell'hash: uno per ogni scelta, così non si influenzano.
const SALT_KIND: int = 21
const SALT_SCALE: int = 22
const SALT_OFFSET_X: int = 23
const SALT_OFFSET_Y: int = 24
const SALT_DOT: int = 25

## Vero se la pianta della casella (x, y) è un albero da frutto: lo decide
## l'hash puro della casella, quindi la scelta non cambia mai.
static func is_fruit_tree(x: int, y: int) -> bool:
	return TerrainPalette.hash01(x, y, SALT_KIND) < TREE_SHARE

## Misura della pianta della casella (SCALE_MIN .. SCALE_MAX).
static func plant_scale(x: int, y: int) -> float:
	return SCALE_MIN + (SCALE_MAX - SCALE_MIN) * TerrainPalette.hash01(x, y, SALT_SCALE)

## Quanti puntini (fiori, bacche o frutti) porta la pianta in una stagione.
static func dot_count(season: int) -> int:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return 10
		TerrainPalette.SEASON_AUTUMN:
			return 3
		TerrainPalette.SEASON_WINTER:
			return 0
		_:
			return 7

## Vero se in questa stagione la pianta può mostrare i suoi puntini: d'inverno
## no (spoglia), e una pianta senza cibo non mostra niente in nessuna stagione.
static func shows_dots(season: int, has_food: bool) -> bool:
	return has_food and dot_count(season) > 0

## Colore dei puntini in una stagione (l'inverno non ne ha).
static func dot_color(season: int) -> Color:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return BERRY_RED
		TerrainPalette.SEASON_AUTUMN:
			return BERRY_FEW
		TerrainPalette.SEASON_WINTER:
			return SNOW_COLOR
		_:
			return FLOWER_WHITE

## Colore delle foglie (o dei rami secchi) in una stagione.
static func leaves_color(season: int) -> Color:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return BUSH_LEAVES_SUMMER
		TerrainPalette.SEASON_AUTUMN:
			return BUSH_LEAVES_AUTUMN
		TerrainPalette.SEASON_WINTER:
			return BUSH_BARE
		_:
			return BUSH_LEAVES_SPRING

## Quanti frutti porta l'albero da frutto in una stagione (d'inverno niente).
static func tree_dot_count(season: int) -> int:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return 7
		TerrainPalette.SEASON_AUTUMN:
			return 3
		TerrainPalette.SEASON_WINTER:
			return 0
		_:
			return 9

## Vero se l'albero ha la chioma: d'inverno è spoglio e mostra solo i rami.
static func has_crown(season: int) -> bool:
	return season != TerrainPalette.SEASON_WINTER

## Colore della chioma dell'albero (d'inverno non si usa: vale `has_crown`).
static func crown_color(season: int) -> Color:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return TREE_CROWN_SUMMER
		TerrainPalette.SEASON_AUTUMN:
			return TREE_CROWN_AUTUMN
		TerrainPalette.SEASON_WINTER:
			return BUSH_BARE
		_:
			return TREE_CROWN_SPRING

## Colore dei frutti dell'albero (in primavera sono fiori).
static func fruit_color(season: int) -> Color:
	match season:
		TerrainPalette.SEASON_SUMMER:
			return FRUIT_ORANGE
		TerrainPalette.SEASON_AUTUMN:
			return FRUIT_FEW
		TerrainPalette.SEASON_WINTER:
			return SNOW_COLOR
		_:
			return FLOWER_PINK

## Disegna la pianta della casella (x, y) nella mesh del suo chunk: `ground` è il
## punto sullo schermo del centro della casella all'altezza `z`, `origin_screen`
## è l'angolo del chunk (i vertici si scrivono relativi a quello), `top_color` è
## il colore del tetto della casella (serve al colore dell'ombra).
static func append_plant(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2, season: int, has_food: bool,
		top_color: Color) -> void:
	var scale: float = plant_scale(x, y)
	var base: Vector2 = Iso.cell_center_to_screen(x, y, z) - origin_screen
	base += Vector2(
			(TerrainPalette.hash01(x, y, SALT_OFFSET_X) - 0.5) * 2.0 * OFFSET * Iso.TILE_WIDTH,
			(TerrainPalette.hash01(x, y, SALT_OFFSET_Y) - 0.5) * 2.0 * OFFSET * Iso.TILE_HEIGHT)
	var shadow: Color = TerrainPalette.shadow_color(top_color)
	if is_fruit_tree(x, y):
		_append_fruit_tree(vertices, colors, base, scale, season, has_food, shadow, x, y)
	else:
		_append_bush(vertices, colors, base, scale, season, has_food, shadow, x, y)

## Cespuglio di bacche: ombra, tre sfere con la fetta illuminata e quella in
## ombra, i puntini in alto; d'inverno rami secchi e neve.
static func _append_bush(vertices: Array[Vector2], colors: Array[Color], base: Vector2,
		scale: float, season: int, has_food: bool, shadow: Color, x: int, y: int) -> void:
	var unit: float = UNIT * scale
	MeshPainter.append_ellipse(vertices, colors,
			base + BUSH_SHADOW_CENTER * unit, BUSH_SHADOW_RADII * unit, shadow)
	var leaves: Color = leaves_color(season)
	if season == TerrainPalette.SEASON_WINTER:
		_append_bare_branches(vertices, colors, base, unit, BARE_BRANCH_REACH, BARE_BRANCH_RISE,
				SNOW_CENTER, SNOW_RADII)
		return
	for blob: int in range(BUSH_BLOB_CENTERS.size()):
		var center: Vector2 = base + BUSH_BLOB_CENTERS[blob] * unit
		var radius: float = BUSH_BLOB_RADII[blob] * unit
		var points: Array[Vector2] = MeshPainter.regular_polygon(center, radius, BUSH_SIDES,
				BUSH_FLATTEN)
		MeshPainter.push_polygon(vertices, colors, points, leaves)
		MeshPainter.push_polygon(vertices, colors,
				MeshPainter.polygon_slice(points, BUSH_LIGHT_SLICE_FROM, BUSH_LIGHT_SLICE_TO, center),
				TerrainPalette.darkened(leaves, SLICE_LIGHT))
		MeshPainter.push_polygon(vertices, colors,
				MeshPainter.polygon_slice(points, BUSH_DARK_SLICE_FROM, BUSH_DARK_SLICE_TO, center),
				TerrainPalette.darkened(leaves, SLICE_DARK))
	if not shows_dots(season, has_food):
		return
	var color: Color = dot_color(season)
	for dot: int in range(dot_count(season)):
		var at: Vector2 = base + Vector2(
				(TerrainPalette.hash01(x, y, SALT_DOT + dot) - 0.5) * 2.0 * DOT_BUSH_SPREAD_X,
				lerpf(DOT_BUSH_Y_FROM, DOT_BUSH_Y_TO,
						TerrainPalette.hash01(x, y, SALT_DOT + 32 + dot))) * unit
		_append_dot(vertices, colors, at, DOT_RADIUS * unit, color)

## Albero da frutto: ombra, tronco, chioma con la fetta illuminata e in ombra e i
## frutti; d'inverno rami secchi e neve sulla cima.
static func _append_fruit_tree(vertices: Array[Vector2], colors: Array[Color],
		base: Vector2, scale: float, season: int, has_food: bool, shadow: Color,
		x: int, y: int) -> void:
	var unit: float = UNIT * scale
	MeshPainter.append_ellipse(vertices, colors,
			base + TREE_SHADOW_CENTER * unit, TREE_SHADOW_RADII * unit, shadow)
	var trunk_top: Vector2 = base + Vector2(0.0, -TREE_TRUNK_HEIGHT * unit)
	MeshPainter.push_quad(vertices, colors,
			base + Vector2(-TREE_TRUNK_HALF * unit, 0.0),
			base + Vector2(TREE_TRUNK_HALF * unit, 0.0),
			trunk_top + Vector2(TREE_TRUNK_HALF * unit, 0.0),
			trunk_top + Vector2(-TREE_TRUNK_HALF * unit, 0.0), TRUNK_COLOR)
	if not has_crown(season):
		_append_bare_branches(vertices, colors, trunk_top, unit, BARE_BRANCH_REACH,
				BARE_BRANCH_RISE, TREE_SNOW_CENTER - Vector2(0.0, TREE_TRUNK_HEIGHT),
				TREE_SNOW_RADII)
		return
	var leaves: Color = crown_color(season)
	var center: Vector2 = base + TREE_CROWN_CENTER * unit
	var points: Array[Vector2] = MeshPainter.regular_polygon(center,
			TREE_CROWN_RADIUS * unit, TREE_CROWN_SIDES, TREE_CROWN_FLATTEN, TREE_CROWN_ANGLE)
	MeshPainter.push_polygon(vertices, colors, points, leaves)
	MeshPainter.push_polygon(vertices, colors,
			MeshPainter.polygon_slice(points, 3, 5, center),
			TerrainPalette.darkened(leaves, SLICE_LIGHT))
	MeshPainter.push_polygon(vertices, colors,
			MeshPainter.polygon_slice(points, 0, 2, center),
			TerrainPalette.darkened(leaves, SLICE_DARK))
	if not shows_dots(season, has_food):
		return
	var fruit: Color = fruit_color(season)
	for dot: int in range(tree_dot_count(season)):
		var at: Vector2 = center + Vector2(
				(TerrainPalette.hash01(x, y, SALT_DOT + dot) - 0.5) * 2.0 * DOT_SPREAD_X,
				(TerrainPalette.hash01(x, y, SALT_DOT + 32 + dot) - 0.5) * 2.0 * DOT_SPREAD_Y) * unit
		_append_dot(vertices, colors, at, DOT_RADIUS * unit, fruit)

## Rami secchi e neve: è la pianta spoglia d'inverno.
static func _append_bare_branches(vertices: Array[Vector2], colors: Array[Color],
		base: Vector2, unit: float, reach: float, rise: float, snow_center: Vector2,
		snow_radii: Vector2) -> void:
	for angle: float in BARE_BRANCH_ANGLES:
		var tip: Vector2 = base + Vector2(sin(angle) * reach, -cos(angle) * rise) * unit
		var side: Vector2 = Vector2(BARE_BRANCH_HALF * unit, 0.0)
		MeshPainter.push_quad(vertices, colors, base - side, base + side, tip + side, tip - side,
				BRANCH_COLOR)
	MeshPainter.append_ellipse(vertices, colors, base + snow_center * unit,
			snow_radii * unit, SNOW_COLOR)

## Un puntino (fiore, bacca o frutto) come quadratino: due triangoli soltanto.
static func _append_dot(vertices: Array[Vector2], colors: Array[Color], center: Vector2,
		radius: float, color: Color) -> void:
	MeshPainter.push_rect(vertices, colors, center - Vector2(radius, radius),
			Vector2(radius * 2.0, radius * 2.0), color)
