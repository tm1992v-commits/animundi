# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainRenderer
extends Node2D
## Disegna l'isola in isometrico low-poly: per ogni chunk due MeshInstance2D —
## il terreno (con alberi, rocce e riflessi) e le piante commestibili della
## natura — ognuna con un ArrayMesh fatto di triangoli colorati ai vertici.
##
## Perché due mesh: rifare il terreno di un chunk costa una quindicina di
## millisecondi (1024 caselle), le sue piante meno di uno. Il cibo di una pianta
## cambia spesso (qualcuno raccoglie), quindi la mesh delle piante si rifà da
## sola; il terreno si rifà solo quando cambia davvero il terreno o la stagione.
## In nessun caso si crea un nodo per pianta.
##
## Legge soltanto la mappa, l'orologio e i dati della natura: non cambia lo
## stato della simulazione e non tocca mai `world.rng`. Le decorazioni si
## scelgono con un hash puro della casella, quindi sono identiche a ogni
## esecuzione.
##
## Non si ridisegna mai per niente: ogni fotogramma si rifanno soltanto i chunk
## che il terreno dichiara cambiati e quelli che contengono una pianta il cui
## cibo è passato da «c'è» a «non c'è» (o viceversa). Al cambio di stagione tutti
## i chunk hanno colori nuovi, quindi si rifanno **al massimo due per
## fotogramma**, prima quelli che si vedono: il gioco non si blocca per un
## attimo solo.
##
## L'ordine di profondità viene da `DepthOrder`: il chunk più avanti (x + y più
## grande) si disegna dopo, quindi sta sopra.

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
## Quanti chunk si rifanno al massimo in un fotogramma al cambio di stagione.
const MAX_CHUNKS_PER_FRAME: int = 2

## Il terreno da disegnare (solo letto).
var terrain: TerrainSystem = null
## Orologio del mondo: serve a sapere la stagione e a non ricontrollare le
## piante quando il mondo non è avanzato (solo letto).
var clock: WorldClock = null
## La natura del mondo: fornisce le piante da disegnare nelle mesh (solo letto).
var nature: NatureSystem = null
## Camera che guarda il mondo: serve a rifare prima i chunk che si vedono.
var camera: Camera2D = null
## Stagione con cui sono state costruite le mesh attuali.
var season: int = TerrainPalette.SEASON_SPRING
## Chunk ricostruiti nell'ultimo fotogramma (per i test e per misurare il costo).
var rebuilt_chunks_last_frame: int = 0

var _meshes: Array[MeshInstance2D] = []
## Una mesh per chunk per le sole piante (si rifà spesso e costa poco).
var _plant_meshes: Array[MeshInstance2D] = []
var _chunk_count: int = 0
var _built_season: int = -1
## Chunk da rifare per intero (terreno e piante), in ordine di disegno.
var _pending: PackedInt32Array = PackedInt32Array()
## Chunk di cui rifare solo la mesh delle piante.
var _pending_plants: PackedInt32Array = PackedInt32Array()
## Casella -> indice della pianta, e chunk -> indici delle sue piante.
var _plant_cell: Dictionary = {}
var _plants_by_chunk: Dictionary = {}
## Per ogni pianta: 1 se ha cibo (e quindi mostra fiori o frutti), 0 se no.
var _plant_has_food: PackedByteArray = PackedByteArray()
var _plant_count_seen: int = -1
## Ultimo tick controllato: se il mondo non è avanzato le piante non cambiano.
var _last_tick: int = -1

## Aggancia il terreno da disegnare e prepara i nodi mesh di ogni chunk.
@warning_ignore("integer_division")
func setup(terrain_system: TerrainSystem) -> void:
	terrain = terrain_system
	for mesh_instance: MeshInstance2D in _meshes:
		mesh_instance.free()
	_meshes.clear()
	for mesh_instance: MeshInstance2D in _plant_meshes:
		mesh_instance.free()
	_plant_meshes.clear()
	_chunk_count = 0
	_pending = PackedInt32Array()
	_pending_plants = PackedInt32Array()
	_plant_cell.clear()
	_plants_by_chunk.clear()
	_plant_has_food = PackedByteArray()
	_plant_count_seen = -1
	_last_tick = -1
	if terrain != null and terrain.map != null:
		_chunk_count = terrain.map.chunk_count()
		var per_side: int = terrain.map.chunks_per_side()
		for chunk: int in range(_chunk_count):
			var origin: Vector2i = terrain.map.chunk_origin(chunk)
			var mesh_instance: MeshInstance2D = MeshInstance2D.new()
			mesh_instance.position = Iso.tile_to_screen(float(origin.x), float(origin.y), 0.0)
			# I chunk più lontani (x + y piccolo) si disegnano prima.
			mesh_instance.z_index = DepthOrder.z_for(chunk, per_side, DepthOrder.TERRAIN)
			add_child(mesh_instance)
			_meshes.append(mesh_instance)
			var plant_mesh: MeshInstance2D = MeshInstance2D.new()
			plant_mesh.position = mesh_instance.position
			plant_mesh.z_index = DepthOrder.z_for(chunk, per_side, DepthOrder.PLANTS)
			add_child(plant_mesh)
			_plant_meshes.append(plant_mesh)
	season = _current_season()
	_built_season = -1
	_rebuild_plant_index()

func _process(_delta: float) -> void:
	rebuilt_chunks_last_frame = 0
	if terrain == null or terrain.map == null:
		return
	var current: int = _current_season()
	if _built_season < 0:
		# Primo disegno (o mondo nuovo): si costruisce tutto subito, come prima.
		season = current
		_built_season = current
		_rebuild_everything_now()
		return
	if current != _built_season:
		season = current
		_built_season = current
		_start_full_rebuild()
	_collect_changes()
	_rebuild_pending()

## Rettangolo del mondo che contiene tutta l'isola disegnata (cime comprese).
func world_bounds() -> Rect2:
	if terrain == null or terrain.map == null:
		return Rect2()
	return Iso.map_screen_rect(terrain.map.size, terrain.max_height())

## Rettangolo sullo schermo occupato dal chunk (cime comprese): serve a sapere
## quali chunk si vedono davvero.
func chunk_screen_rect(chunk: int) -> Rect2:
	if terrain == null or terrain.map == null or chunk < 0 or chunk >= _chunk_count:
		return Rect2()
	var map: TerrainMap = terrain.map
	var origin: Vector2i = map.chunk_origin(chunk)
	if origin.x < 0:
		return Rect2()
	var width: int = mini(map.chunk_size, map.size - origin.x)
	var height_cells: int = mini(map.chunk_size, map.size - origin.y)
	var left: float = Iso.tile_to_screen(float(origin.x), float(origin.y + height_cells), 0.0).x
	var right: float = Iso.tile_to_screen(float(origin.x + width), float(origin.y), 0.0).x
	var top: float = Iso.tile_to_screen(float(origin.x), float(origin.y),
			float(terrain.max_height())).y
	var bottom: float = Iso.tile_to_screen(float(origin.x + width),
			float(origin.y + height_cells), 0.0).y
	return Rect2(left, top, right - left, bottom - top)

## Rettangolo del mondo che la camera sta guardando; vuoto se non c'è camera.
func visible_world_rect() -> Rect2:
	if camera == null:
		return Rect2()
	var view: Vector2 = camera.get_viewport_rect().size
	var zoom: Vector2 = camera.zoom
	if zoom.x <= 0.0 or zoom.y <= 0.0:
		return Rect2()
	var size: Vector2 = Vector2(view.x / zoom.x, view.y / zoom.y)
	return Rect2(camera.get_screen_center_position() - size * 0.5, size)

## Chunk che si vedono adesso, in ordine crescente (senza camera: nessuno).
func visible_chunks() -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	var rect: Rect2 = visible_world_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return found
	for chunk: int in range(_chunk_count):
		if chunk_screen_rect(chunk).intersects(rect):
			found.append(chunk)
	return found

## Vertici e colori della mesh di un chunk come si vedono: prima il terreno, poi
## le sue piante. Serve ai test; il disegno usa le due parti separate.
func build_chunk_arrays(chunk: int, season_id: int) -> Array:
	var ground: Array = build_terrain_arrays(chunk, season_id)
	var plants: Array = build_plant_arrays(chunk, season_id)
	var vertices: PackedVector2Array = ground[0]
	var colors: PackedColorArray = ground[1]
	var plant_vertices: PackedVector2Array = plants[0]
	var plant_colors: PackedColorArray = plants[1]
	vertices.append_array(plant_vertices)
	colors.append_array(plant_colors)
	return [vertices, colors]

## Vertici e colori del terreno del chunk (decorazioni comprese), in coordinate
## locali al chunk.
func build_terrain_arrays(chunk: int, season_id: int) -> Array:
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

## Vertici e colori delle sole piante del chunk, in coordinate locali al chunk:
## si rifà questa mesh quando il cibo di una pianta compare o sparisce.
func build_plant_arrays(chunk: int, season_id: int) -> Array:
	var vertices: Array[Vector2] = []
	var colors: Array[Color] = []
	if nature == null or terrain == null or terrain.map == null or not _plants_by_chunk.has(chunk):
		return [PackedVector2Array(vertices), PackedColorArray(colors)]
	var map: TerrainMap = terrain.map
	var origin: Vector2i = map.chunk_origin(chunk)
	if origin.x < 0:
		return [PackedVector2Array(vertices), PackedColorArray(colors)]
	var origin_screen: Vector2 = Iso.tile_to_screen(float(origin.x), float(origin.y), 0.0)
	for plant: int in _plants_by_chunk[chunk]:
		var x: int = nature.plant_x[plant]
		var y: int = nature.plant_y[plant]
		if not map.in_bounds(x, y) or map.get_biome(x, y) == TerrainMap.BIOME_WATER:
			continue
		var z: float = float(map.get_height(x, y))
		var top_color: Color = TerrainPalette.cell_color(map.get_biome(x, y), season_id, x, y)
		PlantPainter.append_plant(vertices, colors, x, y, z, origin_screen, season_id,
				nature.plant_food[plant] > 0, top_color)
	return [PackedVector2Array(vertices), PackedColorArray(colors)]

## Aggiunge una casella: fianchi visibili, tetto, decorazioni e pianta.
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
	MeshPainter.push_polygon(vertices, colors, top, top_color)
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
	MeshPainter.push_polygon(vertices, colors, quad, TerrainPalette.side_color(biome_id, light))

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
	MeshPainter.push_polygon(vertices, colors, strip, TerrainPalette.WATER_GLINT)

## Roccia: sasso poligonale sul tetto della casella, con la cima illuminata.
func _append_rock(vertices: Array[Vector2], colors: Array[Color], x: int, y: int,
		z: float, origin_screen: Vector2) -> void:
	if TerrainPalette.hash01(x, y, TerrainPalette.SALT_ROCK) >= ROCK_CHANCE:
		return
	var center: Vector2 = _local(Iso.tile_to_screen(float(x) + Iso.CELL_CENTER,
			float(y) + Iso.CELL_CENTER, z), origin_screen)
	MeshPainter.push_polygon(vertices, colors,
			MeshPainter.offset_points(ROCK_BODY_POINTS, center), TerrainPalette.ROCK_BODY)
	MeshPainter.push_polygon(vertices, colors,
			MeshPainter.offset_points(ROCK_CAP_POINTS, center), TerrainPalette.ROCK_TOP)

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
	MeshPainter.push_polygon(vertices, colors, cap, TerrainPalette.SNOW_CAP)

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
	MeshPainter.append_ellipse(vertices, colors,
			base_point + Vector2(TREE_SHADOW_X * tree_scale, 0.0),
			Vector2(TREE_SHADOW_HALF_X * tree_scale, TREE_SHADOW_HALF_Y * tree_scale),
			TerrainPalette.shadow_color(top_color), SHADOW_SEGMENTS)
	var trunk: Array[Vector2] = [
		base_point + Vector2(-TREE_TRUNK_HALF * tree_scale, 0.0),
		base_point + Vector2(TREE_TRUNK_HALF * tree_scale, 0.0),
		base_point + Vector2(TREE_TRUNK_HALF * tree_scale, -TREE_TRUNK_HEIGHT * tree_scale),
		base_point + Vector2(-TREE_TRUNK_HALF * tree_scale, -TREE_TRUNK_HEIGHT * tree_scale),
	]
	MeshPainter.push_polygon(vertices, colors, trunk, TerrainPalette.TRUNK_COLOR)
	var apex: Vector2 = base_point + Vector2(0.0, -TREE_APEX * tree_scale)
	var left: Vector2 = base_point + Vector2(-TREE_CROWN_HALF * tree_scale,
			-TREE_CROWN_BASE * tree_scale)
	var right: Vector2 = base_point + Vector2(TREE_CROWN_HALF * tree_scale,
			-TREE_CROWN_BASE * tree_scale)
	var alternate: bool = TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE_LEAVES) \
			>= LEAF_ALTERNATE_FROM
	var leaves: Color = TerrainPalette.leaf_color(season_id, alternate)
	MeshPainter.push_triangle(vertices, colors, apex, right, left, leaves)
	var inner: Vector2 = base_point + Vector2(TREE_CROWN_INNER_X * tree_scale,
			-TREE_CROWN_INNER_Y * tree_scale)
	MeshPainter.push_triangle(vertices, colors, apex, right, inner,
			TerrainPalette.darkened(leaves, TerrainPalette.LEAF_SHADE))

static func _local(point: Vector2, origin_screen: Vector2) -> Vector2:
	return point - origin_screen

func _current_season() -> int:
	if clock == null:
		return season
	return clock.season()

# --- ricostruzione dei chunk -------------------------------------------------

## Primo disegno o mondo nuovo: tutti i chunk in un colpo (l'avvio lento è la
## voce O2 di `OTTIMIZZAZIONI.md`, non questa).
func _rebuild_everything_now() -> void:
	_pending = PackedInt32Array()
	_pending_plants = PackedInt32Array()
	var _dropped: PackedInt32Array = terrain.take_dirty_chunks()
	for chunk: int in range(_chunk_count):
		_rebuild_chunk(chunk)
		rebuilt_chunks_last_frame += 1

## Stagione nuova: si rifà tutto, ma due chunk per fotogramma e prima quelli
## che si vedono.
func _start_full_rebuild() -> void:
	_pending = PackedInt32Array()
	_pending_plants = PackedInt32Array()
	var _dropped: PackedInt32Array = terrain.take_dirty_chunks()
	_pending = _visible_first_order()

## Ordine di ricostruzione: prima i chunk che si vedono (dal centro della vista
## in fuori), poi gli altri dal più lontano.
func _visible_first_order() -> PackedInt32Array:
	var visible: PackedInt32Array = visible_chunks()
	var order: Array[int] = []
	var centre: Vector2 = visible_world_rect().get_center()
	var sorted_visible: Array[int] = []
	for chunk: int in visible:
		sorted_visible.append(chunk)
	sorted_visible.sort_custom(func(first: int, second: int) -> bool:
		var first_centre: Vector2 = chunk_screen_rect(first).get_center()
		var second_centre: Vector2 = chunk_screen_rect(second).get_center()
		return first_centre.distance_squared_to(centre) < second_centre.distance_squared_to(centre))
	for chunk: int in sorted_visible:
		order.append(chunk)
	for chunk: int in range(_chunk_count):
		if not visible.has(chunk):
			order.append(chunk)
	var result: PackedInt32Array = PackedInt32Array()
	result.resize(order.size())
	for i: int in range(order.size()):
		result[i] = order[i]
	return result

## Raccoglie i cambiamenti da ridisegnare: chunk sporchi del terreno e piante il
## cui cibo è comparso o sparito. Se il mondo non è avanzato non guarda niente.
func _collect_changes() -> void:
	if clock != null:
		if clock.tick == _last_tick:
			return
		_last_tick = clock.tick
	_scan_plants()
	for chunk: int in terrain.take_dirty_chunks():
		_enqueue(chunk)

## Confronta il cibo delle piante con quello già disegnato: solo quando una
## pianta passa da «con cibo» a «senza» (o viceversa) la mesh delle piante del
## suo chunk va rifatta.
func _scan_plants() -> void:
	if nature == null or terrain == null or terrain.map == null:
		return
	var count: int = nature.plant_count()
	if count != _plant_count_seen:
		_rebuild_plant_index()
		for chunk: int in _plants_by_chunk:
			_enqueue_plants(int(chunk))
		return
	var map: TerrainMap = terrain.map
	for plant: int in range(count):
		var has_food: int = 1 if nature.plant_food[plant] > 0 else 0
		if _plant_has_food[plant] == has_food:
			continue
		_plant_has_food[plant] = has_food
		_enqueue_plants(map.chunk_of(nature.plant_x[plant], nature.plant_y[plant]))

## Indice casella -> pianta, chunk -> piante e stato «con cibo» di ognuna: si
## rifà solo quando il numero di piante cambia (generazione o comando divino).
func _rebuild_plant_index() -> void:
	_plant_cell.clear()
	_plants_by_chunk.clear()
	if nature == null or terrain == null or terrain.map == null:
		_plant_has_food = PackedByteArray()
		_plant_count_seen = -1
		return
	var count: int = nature.plant_count()
	_plant_has_food.resize(count)
	var map: TerrainMap = terrain.map
	for plant: int in range(count):
		var x: int = nature.plant_x[plant]
		var y: int = nature.plant_y[plant]
		_plant_cell[Vector2i(x, y)] = plant
		_plant_has_food[plant] = 1 if nature.plant_food[plant] > 0 else 0
		var chunk: int = map.chunk_of(x, y)
		if chunk < 0:
			continue
		if not _plants_by_chunk.has(chunk):
			_plants_by_chunk[chunk] = PackedInt32Array()
		var list: PackedInt32Array = _plants_by_chunk[chunk]
		list.append(plant)
		_plants_by_chunk[chunk] = list
	_plant_count_seen = count

## Indice della pianta che sta su una casella, -1 se non c'è: serve
## all'interfaccia per sapere cosa cresce su una casella.
func plant_at(x: int, y: int) -> int:
	return int(_plant_cell.get(Vector2i(x, y), -1))

func _enqueue(chunk: int) -> void:
	if chunk < 0 or chunk >= _chunk_count or _pending.has(chunk):
		return
	_pending.append(chunk)

## Chunk di cui rifare solo le piante (costa molto meno che rifare il terreno).
func _enqueue_plants(chunk: int) -> void:
	if chunk < 0 or chunk >= _chunk_count or _pending_plants.has(chunk):
		return
	_pending_plants.append(chunk)

## Al massimo MAX_CHUNKS_PER_FRAME chunk per fotogramma, prima quelli da rifare
## per intero (la stagione) e poi le sole piante: il gioco resta fluido anche
## quando cambia la stagione.
func _rebuild_pending() -> void:
	var done: int = 0
	while done < MAX_CHUNKS_PER_FRAME and not _pending.is_empty():
		var chunk: int = _pending[0]
		_pending.remove_at(0)
		_rebuild_chunk(chunk)
		rebuilt_chunks_last_frame += 1
		done += 1
	while done < MAX_CHUNKS_PER_FRAME and not _pending_plants.is_empty():
		var chunk: int = _pending_plants[0]
		_pending_plants.remove_at(0)
		_rebuild_plant_chunk(chunk)
		rebuilt_chunks_last_frame += 1
		done += 1

## Il chunk per intero: terreno e piante (una stagione nuova cambia tutti e due).
func _rebuild_chunk(chunk: int) -> void:
	if chunk < 0 or chunk >= _meshes.size():
		return
	_apply_arrays(_meshes[chunk], build_terrain_arrays(chunk, season))
	_rebuild_plant_chunk(chunk)

## Solo la mesh delle piante di un chunk.
func _rebuild_plant_chunk(chunk: int) -> void:
	if chunk < 0 or chunk >= _plant_meshes.size():
		return
	_apply_arrays(_plant_meshes[chunk], build_plant_arrays(chunk, season))

## Mette vertici e colori in una mesh (o la svuota, se non c'è niente).
func _apply_arrays(mesh_instance: MeshInstance2D, arrays: Array) -> void:
	var vertices: PackedVector2Array = arrays[0]
	var colors: PackedColorArray = arrays[1]
	mesh_instance.mesh = null
	if vertices.is_empty():
		return
	var mesh_arrays: Array = []
	mesh_arrays.resize(Mesh.ARRAY_MAX)
	mesh_arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh_arrays[Mesh.ARRAY_COLOR] = colors
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_arrays)
	mesh_instance.mesh = mesh
