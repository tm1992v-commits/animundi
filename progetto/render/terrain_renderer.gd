# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainRenderer
extends Node2D
## Disegna l'isola in isometrico low-poly: un MeshInstance2D per chunk, ognuno
## con un ArrayMesh fatto di triangoli colorati ai vertici.
##
## Legge soltanto la mappa e l'orologio del mondo: non cambia lo stato della
## simulazione e non tocca mai `world.rng`. Le decorazioni (alberi, rocce,
## riflessi) si scelgono con un hash puro della casella, quindi sono identiche
## a ogni esecuzione.
##
## Ogni fotogramma ricostruisce solo i chunk che il terreno dichiara cambiati
## (`take_dirty_chunks`); al cambio di stagione li rifà tutti.

## L'acqua sta piatta poco sopra il livello del mare (come nell'esempio).
const WATER_SURFACE: float = 0.6
## Fondo dei fianchi esterni: oltre il bordo la mappa ha uno spessore.
const EDGE_BASE: float = -2.0
## Probabilità delle decorazioni: vengono dall'hash puro, non dal caso.
const TREE_CHANCE_FOREST: float = 0.75
const TREE_CHANCE_GRASS: float = 0.06
const ROCK_CHANCE: float = 0.3
const GLINT_CHANCE: float = 0.25
## Alberi: misure in pixel moltiplicate per la scala della pianta (0.8 - 1.2).
const TREE_SCALE_MIN: float = 0.8
const TREE_SCALE_MAX: float = 1.2
## Spostamento massimo del tronco dal centro della casella, in caselle.
const TREE_OFFSET: float = 0.2
const TREE_APEX: float = 30.0
const TREE_CROWN_BASE: float = 6.0
const TREE_CROWN_HALF: float = 10.0
const TREE_CROWN_INNER_X: float = 2.0
const TREE_CROWN_INNER_Y: float = 8.0
const TREE_TRUNK_HALF: float = 1.5
const TREE_TRUNK_HEIGHT: float = 8.0
const TREE_SHADOW_X: float = 14.0
const TREE_SHADOW_HALF_X: float = 7.0
const TREE_SHADOW_HALF_Y: float = 3.0
const SHADOW_SEGMENTS: int = 8
## Rocce: profilo del corpo e cima illuminata, in pixel dal centro della casella.
const ROCK_BODY_POINTS: PackedVector2Array = [
	Vector2(-7.0, 0.0), Vector2(-3.0, -8.0), Vector2(6.0, -5.0), Vector2(8.0, 0.0),
]
const ROCK_CAP_POINTS: PackedVector2Array = [
	Vector2(-3.0, -8.0), Vector2(6.0, -5.0), Vector2(1.0, -1.0),
]
## Riflesso sull'acqua: segmento sul tetto della casella, spessore in pixel.
const GLINT_FROM: float = 0.3
const GLINT_TO: float = 0.7
const GLINT_MIDDLE: float = 0.5
const GLINT_THICKNESS: float = 1.5
## Neve sulle cime: il tetto bianco lascia fuori questa frazione di casella.
const SNOW_INSET: float = 0.3
## Nella chioma l'hash sceglie la seconda tinta sopra questa soglia.
const LEAF_ALTERNATE_FROM: float = 0.6

## Il terreno da disegnare (solo letto).
var terrain: TerrainSystem = null
## Orologio del mondo: serve solo a sapere la stagione (solo letto).
var clock: WorldClock = null
## Stagione con cui sono state costruite le mesh attuali.
var season: int = TerrainPalette.SEASON_SPRING
## Chunk ricostruiti nell'ultimo fotogramma (per i test e per misurare il costo).
var rebuilt_chunks_last_frame: int = 0

var _meshes: Array[MeshInstance2D] = []
var _chunk_count: int = 0
var _built_season: int = -1
var _rebuild_all: bool = true

## Aggancia il terreno da disegnare e prepara un nodo per ogni chunk.
@warning_ignore("integer_division")
func setup(terrain_system: TerrainSystem) -> void:
	terrain = terrain_system
	for mesh_instance: MeshInstance2D in _meshes:
		mesh_instance.free()
	_meshes.clear()
	_chunk_count = 0
	if terrain != null and terrain.map != null:
		_chunk_count = terrain.map.chunk_count()
		var per_side: int = terrain.map.chunks_per_side()
		for chunk: int in range(_chunk_count):
			var origin: Vector2i = terrain.map.chunk_origin(chunk)
			var mesh_instance: MeshInstance2D = MeshInstance2D.new()
			mesh_instance.position = Iso.tile_to_screen(float(origin.x), float(origin.y), 0.0)
			# I chunk più lontani (x + y piccolo) si disegnano prima.
			mesh_instance.z_index = (chunk % per_side) + (chunk / per_side)
			add_child(mesh_instance)
			_meshes.append(mesh_instance)
	season = _current_season()
	_built_season = -1
	_rebuild_all = true

func _process(_delta: float) -> void:
	rebuilt_chunks_last_frame = 0
	if terrain == null or terrain.map == null:
		return
	var current: int = _current_season()
	if current != _built_season:
		season = current
		_built_season = current
		_rebuild_all = true
	if _rebuild_all:
		# Stagione nuova (o mondo nuovo): tutti i chunk hanno colori nuovi.
		var _dropped: PackedInt32Array = terrain.take_dirty_chunks()
		_rebuild_all = false
		for chunk: int in range(_chunk_count):
			_rebuild_chunk(chunk)
			rebuilt_chunks_last_frame += 1
		return
	for chunk: int in terrain.take_dirty_chunks():
		_rebuild_chunk(chunk)
		rebuilt_chunks_last_frame += 1

## Rettangolo del mondo che contiene tutta l'isola disegnata (cime comprese).
func world_bounds() -> Rect2:
	if terrain == null or terrain.map == null:
		return Rect2()
	return Iso.map_screen_rect(terrain.map.size, terrain.max_height())

## Vertici e colori della mesh di un chunk, senza toccare la scena: serve al
## disegno e ai test. Restituisce [PackedVector2Array, PackedColorArray] con un
## vertice ogni tre di un triangolo, in coordinate locali al chunk.
func build_chunk_arrays(chunk: int, season_id: int) -> Array:
	var vertices: Array[Vector2] = []
	var colors: Array[Color] = []
	if terrain != null and terrain.map != null:
		var map: TerrainMap = terrain.map
		var origin: Vector2i = map.chunk_origin(chunk)
		if origin.x >= 0:
			var width: int = mini(map.chunk_size, map.size - origin.x)
			var height_cells: int = mini(map.chunk_size, map.size - origin.y)
			var origin_screen: Vector2 = Iso.tile_to_screen(float(origin.x), float(origin.y), 0.0)
			# Dal fondo verso lo spettatore: prima le caselle con x + y piccolo.
			for diagonal: int in range(width + height_cells - 1):
				for local_x: int in range(width):
					var local_y: int = diagonal - local_x
					if local_y < 0 or local_y >= height_cells:
						continue
					_append_cell(vertices, colors, map, origin.x + local_x,
							origin.y + local_y, origin_screen, season_id)
	return [PackedVector2Array(vertices), PackedColorArray(colors)]

## Aggiunge una casella: fianchi visibili, tetto e decorazioni.
func _append_cell(vertices: Array[Vector2], colors: Array[Color], map: TerrainMap,
		x: int, y: int, origin_screen: Vector2, season_id: int) -> void:
	var cell_height: int = map.get_height(x, y)
	var biome_id: int = map.get_biome(x, y)
	var water: bool = biome_id == TerrainMap.BIOME_WATER
	var z: float = maxf(float(cell_height), WATER_SURFACE) if water else float(cell_height)
	var top_color: Color = TerrainPalette.cell_color(biome_id, season_id, x, y)
	# Fianco verso lo spettatore sul lato y + 1 (chiaro) e su x + 1 (scuro);
	# sul bordo esterno della mappa il fianco scende comunque, per lo spessore.
	if y + 1 < map.size:
		var base_y: float = maxf(float(map.get_height(x, y + 1)), 0.0)
		if not water and z > base_y:
			_append_side(vertices, colors, x, y, 0, 1, z, base_y, biome_id, true, origin_screen)
	else:
		_append_side(vertices, colors, x, y, 0, 1, z, EDGE_BASE, biome_id, true, origin_screen)
	if x + 1 < map.size:
		var base_x: float = maxf(float(map.get_height(x + 1, y)), 0.0)
		if not water and z > base_x:
			_append_side(vertices, colors, x, y, 1, 0, z, base_x, biome_id, false, origin_screen)
	else:
		_append_side(vertices, colors, x, y, 1, 0, z, EDGE_BASE, biome_id, false, origin_screen)
	# Tetto.
	var top: Array[Vector2] = [
		_local(Iso.tile_to_screen(float(x), float(y), z), origin_screen),
		_local(Iso.tile_to_screen(float(x + 1), float(y), z), origin_screen),
		_local(Iso.tile_to_screen(float(x + 1), float(y + 1), z), origin_screen),
		_local(Iso.tile_to_screen(float(x), float(y + 1), z), origin_screen),
	]
	_push_polygon(vertices, colors, top, top_color)
	if water:
		_append_glint(vertices, colors, x, y, z, origin_screen)
	elif biome_id == TerrainMap.BIOME_ROCK:
		_append_rock(vertices, colors, x, y, z, origin_screen)
	elif biome_id == TerrainMap.BIOME_SNOW:
		_append_snow_cap(vertices, colors, x, y, z, origin_screen)
	var tree_chance: float = 0.0
	if biome_id == TerrainMap.BIOME_FOREST:
		tree_chance = TREE_CHANCE_FOREST
	elif biome_id == TerrainMap.BIOME_GRASS:
		tree_chance = TREE_CHANCE_GRASS
	if tree_chance > 0.0 and TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE) < tree_chance:
		_append_tree(vertices, colors, x, y, z, origin_screen, season_id, top_color)

## Fianco di una casella: `step_x`/`step_y` dicono verso quale vicino guarda.
func _append_side(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		step_x: int, step_y: int, z: float, base: float, biome_id: int, light: bool,
		origin_screen: Vector2) -> void:
	var near_x: float = float(x + step_x)
	var near_y: float = float(y + step_y)
	var far_x: float = float(x + step_x + (1 - step_x))
	var far_y: float = float(y + step_y + (1 - step_y))
	var quad: Array[Vector2] = [
		_local(Iso.tile_to_screen(near_x, near_y, z), origin_screen),
		_local(Iso.tile_to_screen(far_x, far_y, z), origin_screen),
		_local(Iso.tile_to_screen(far_x, far_y, base), origin_screen),
		_local(Iso.tile_to_screen(near_x, near_y, base), origin_screen),
	]
	_push_polygon(vertices, colors, quad, TerrainPalette.side_color(biome_id, light))

## Riflesso chiaro sull'acqua: una striscia corta sul tetto della casella.
func _append_glint(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2) -> void:
	if TerrainPalette.hash01(x, y, TerrainPalette.SALT_GLINT) >= GLINT_CHANCE:
		return
	var from: Vector2 = _local(Iso.tile_to_screen(float(x) + GLINT_FROM,
			float(y) + GLINT_MIDDLE, z), origin_screen)
	var to: Vector2 = _local(Iso.tile_to_screen(float(x) + GLINT_TO,
			float(y) + GLINT_MIDDLE, z), origin_screen)
	var down: Vector2 = Vector2(0.0, GLINT_THICKNESS)
	var strip: Array[Vector2] = [from, to, to + down, from + down]
	_push_polygon(vertices, colors, strip, TerrainPalette.WATER_GLINT)

## Roccia: sasso poligonale sul tetto della casella, con la cima illuminata.
func _append_rock(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2) -> void:
	if TerrainPalette.hash01(x, y, TerrainPalette.SALT_ROCK) >= ROCK_CHANCE:
		return
	var center: Vector2 = _local(Iso.tile_to_screen(float(x) + Iso.CELL_CENTER,
			float(y) + Iso.CELL_CENTER, z), origin_screen)
	_push_polygon(vertices, colors, _offset_points(ROCK_BODY_POINTS, center), TerrainPalette.ROCK_BODY)
	_push_polygon(vertices, colors, _offset_points(ROCK_CAP_POINTS, center), TerrainPalette.ROCK_TOP)

## Cima innevata: tetto più piccolo e bianco sopra la neve.
func _append_snow_cap(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2) -> void:
	var low: float = SNOW_INSET
	var high: float = 1.0 - SNOW_INSET
	var cap: Array[Vector2] = [
		_local(Iso.tile_to_screen(float(x) + low, float(y) + low, z), origin_screen),
		_local(Iso.tile_to_screen(float(x) + high, float(y) + low, z), origin_screen),
		_local(Iso.tile_to_screen(float(x) + high, float(y) + high, z), origin_screen),
		_local(Iso.tile_to_screen(float(x) + low, float(y) + high, z), origin_screen),
	]
	_push_polygon(vertices, colors, cap, TerrainPalette.SNOW_CAP)

## Albero low-poly con ombra: tronco quadrato, chioma a triangolo e la metà
## destra in ombra (come l'esempio di stile).
func _append_tree(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2, season_id: int, top_color: Color) -> void:
	var offset_x: float = (TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE_OFFSET_X) - 0.5) \
			* 2.0 * TREE_OFFSET
	var offset_y: float = (TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE_OFFSET_Y) - 0.5) \
			* 2.0 * TREE_OFFSET
	var tree_scale: float = TREE_SCALE_MIN + (TREE_SCALE_MAX - TREE_SCALE_MIN) \
			* TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE_SCALE)
	var base_point: Vector2 = _local(Iso.tile_to_screen(float(x) + Iso.CELL_CENTER + offset_x,
			float(y) + Iso.CELL_CENTER + offset_y, z), origin_screen)
	_append_ellipse(vertices, colors, base_point + Vector2(TREE_SHADOW_X * tree_scale, 0.0),
			Vector2(TREE_SHADOW_HALF_X * tree_scale, TREE_SHADOW_HALF_Y * tree_scale),
			TerrainPalette.shadow_color(top_color))
	var trunk: Array[Vector2] = [
		base_point + Vector2(-TREE_TRUNK_HALF * tree_scale, 0.0),
		base_point + Vector2(TREE_TRUNK_HALF * tree_scale, 0.0),
		base_point + Vector2(TREE_TRUNK_HALF * tree_scale, -TREE_TRUNK_HEIGHT * tree_scale),
		base_point + Vector2(-TREE_TRUNK_HALF * tree_scale, -TREE_TRUNK_HEIGHT * tree_scale),
	]
	_push_polygon(vertices, colors, trunk, TerrainPalette.TRUNK_COLOR)
	var apex: Vector2 = base_point + Vector2(0.0, -TREE_APEX * tree_scale)
	var left: Vector2 = base_point + Vector2(-TREE_CROWN_HALF * tree_scale,
			-TREE_CROWN_BASE * tree_scale)
	var right: Vector2 = base_point + Vector2(TREE_CROWN_HALF * tree_scale,
			-TREE_CROWN_BASE * tree_scale)
	var alternate: bool = TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE_LEAVES) \
			>= LEAF_ALTERNATE_FROM
	var leaves: Color = TerrainPalette.leaf_color(season_id, alternate)
	_push_triangle(vertices, colors, apex, right, left, leaves)
	var inner: Vector2 = base_point + Vector2(TREE_CROWN_INNER_X * tree_scale,
			-TREE_CROWN_INNER_Y * tree_scale)
	_push_triangle(vertices, colors, apex, right, inner,
			TerrainPalette.darkened(leaves, TerrainPalette.LEAF_SHADE))

## Ellisse piena a spicchi, usata per l'ombra degli alberi.
func _append_ellipse(vertices: Array[Vector2], colors: Array[Color], center: Vector2,
		radii: Vector2, color: Color) -> void:
	var previous: Vector2 = center + Vector2(radii.x, 0.0)
	for step: int in range(1, SHADOW_SEGMENTS + 1):
		var angle: float = TAU * float(step) / float(SHADOW_SEGMENTS)
		var current: Vector2 = center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
		_push_triangle(vertices, colors, center, previous, current, color)
		previous = current

func _push_triangle(vertices: Array[Vector2], colors: Array[Color], a: Vector2, b: Vector2,
		c: Vector2, color: Color) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(color)
	colors.append(color)
	colors.append(color)

## Triangola un poligono convesso a ventaglio dal primo vertice.
func _push_polygon(vertices: Array[Vector2], colors: Array[Color], points: Array[Vector2],
		color: Color) -> void:
	for i: int in range(1, points.size() - 1):
		_push_triangle(vertices, colors, points[0], points[i], points[i + 1], color)

static func _offset_points(points: PackedVector2Array, center: Vector2) -> Array[Vector2]:
	var moved: Array[Vector2] = []
	for point: Vector2 in points:
		moved.append(center + point)
	return moved

static func _local(point: Vector2, origin_screen: Vector2) -> Vector2:
	return point - origin_screen

func _current_season() -> int:
	if clock == null:
		return season
	return clock.season()

func _rebuild_chunk(chunk: int) -> void:
	if chunk < 0 or chunk >= _meshes.size():
		return
	var arrays: Array = build_chunk_arrays(chunk, season)
	var vertices: PackedVector2Array = arrays[0]
	var colors: PackedColorArray = arrays[1]
	var mesh: ArrayMesh = ArrayMesh.new()
	if vertices.size() > 0:
		var mesh_arrays: Array = []
		mesh_arrays.resize(Mesh.ARRAY_MAX)
		mesh_arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh_arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_arrays)
	_meshes[chunk].mesh = mesh
