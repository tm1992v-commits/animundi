# SPDX-License-Identifier: AGPL-3.0-or-later
class_name VillageRenderer
extends Node2D
## Disegna il villaggio in isometrico low-poly, nello stile approvato: case con
## pareti chiara e scura, tetto a due falde rosso, finestra gialla che si accende
## di notte; piazza lastricata; magazzino con il mucchio di cibo che cresce con
## la scorta; cantieri delle case in costruzione.
##
## Tutto è statico: un MeshInstance2D per chunk (solo per i chunk che hanno
## qualcosa da mostrare), con i triangoli colorati ai vertici dentro
## `MeshPainter`. Le mesh si rifanno **solo quando il villaggio cambia** (una
## casa nuova, un cantiere che avanza, la scorta che passa al mucchio dopo, la
## notte che accende le finestre): guardare non costa niente a ogni fotogramma.
##
## Legge soltanto i dati pubblici di `LifeSystem` (`village_info`, `houses`) e
## l'orologio; non tocca mai lo stato della simulazione.

## La piazza è un lastricato di 3×3 caselle attorno al centro del villaggio.
const PLAZA_RADIUS: int = 1
## Scatti del mucchio di cibo: la scorta è divisa in mucchi di questa misura,
## così il disegno cambia qualche volta al giorno e non a ogni unità di cibo.
const STOCK_STEP: int = 100
## Ora in cui si accendono le finestre e ora in cui si spengono.
const NIGHT_FROM_HOUR: int = 20
const NIGHT_TO_HOUR: int = 6

## Casa: misure in pixel dell'esempio di stile (il suo `k` = 2), ridotte a
## questa scala. Il tetto è a due falde, la finestra guarda lo spettatore.
const HOUSE_SCALE: float = 0.7
const HOUSE_SHADOW_POINTS: PackedVector2Array = [
	Vector2(2.0, 0.0), Vector2(26.0, -2.0), Vector2(30.0, 4.0), Vector2(6.0, 6.0),
]
const HOUSE_WALL_LEFT: PackedVector2Array = [
	Vector2(-12.0, -6.0), Vector2(0.0, 0.0), Vector2(0.0, -14.0), Vector2(-12.0, -20.0),
]
const HOUSE_WALL_RIGHT: PackedVector2Array = [
	Vector2(0.0, 0.0), Vector2(12.0, -6.0), Vector2(12.0, -20.0), Vector2(0.0, -14.0),
]
const HOUSE_ROOF_LEFT: PackedVector2Array = [
	Vector2(-13.0, -19.0), Vector2(0.0, -32.0), Vector2(0.0, -13.0),
]
const HOUSE_ROOF_RIGHT: PackedVector2Array = [
	Vector2(0.0, -32.0), Vector2(13.0, -19.0), Vector2(0.0, -13.0),
]
const HOUSE_WINDOW_TOP_LEFT: Vector2 = Vector2(3.0, -10.0)
const HOUSE_WINDOW_SIZE: Vector2 = Vector2(3.5, 5.0)
const HOUSE_DOOR_TOP_LEFT: Vector2 = Vector2(-7.0, -7.0)
const HOUSE_DOOR_SIZE: Vector2 = Vector2(3.5, 7.0)

## Magazzino: più largo di una casa, con il mucchio di cibo a fianco.
const WAREHOUSE_SCALE: float = 0.9
const WAREHOUSE_WALL_LEFT: PackedVector2Array = [
	Vector2(-14.0, -7.0), Vector2(0.0, 0.0), Vector2(0.0, -15.0), Vector2(-14.0, -22.0),
]
const WAREHOUSE_WALL_RIGHT: PackedVector2Array = [
	Vector2(0.0, 0.0), Vector2(14.0, -7.0), Vector2(14.0, -22.0), Vector2(0.0, -15.0),
]
const WAREHOUSE_ROOF_LEFT: PackedVector2Array = [
	Vector2(-15.0, -21.0), Vector2(0.0, -30.0), Vector2(0.0, -14.0),
]
const WAREHOUSE_ROOF_RIGHT: PackedVector2Array = [
	Vector2(0.0, -30.0), Vector2(15.0, -21.0), Vector2(0.0, -14.0),
]
## Mucchio del cibo: base e altezza (l'altezza cresce con la scorta).
const HEAP_HALF_WIDTH: float = 8.0
const HEAP_MIN_HEIGHT: float = 1.5
const HEAP_MAX_HEIGHT: float = 13.0

## Cantiere: la base di terra battuta e i pali di legno.
const SITE_INSET: float = 0.18
const SITE_POST_HEIGHT: float = 9.0
const SITE_POST_HALF: float = 1.0

## Lastricato della piazza: misura del quadretto e del bordo più scuro.
const PAVING_INSET: float = 0.06
const PAVING_RIM: float = 0.1

# --- colori (dall'esempio di stile) ----------------------------------------
const WALL_LIGHT: Color = Color("#E8DCC2")     # 232, 220, 194
const WALL_DARK: Color = Color("#C4B698")      # 196, 182, 152
const ROOF_LIGHT: Color = Color("#BA563E")     # 186, 86, 62
const ROOF_DARK: Color = Color("#96402E")      # 150, 64, 46
const WINDOW_LIT: Color = Color("#FFD678")     # 255, 214, 120
const WINDOW_DARK: Color = Color("#4A5568")
const DOOR_COLOR: Color = Color("#6B4A2E")
const PAVING_LIGHT: Color = Color("#D9D2C2")
const PAVING_DARK: Color = Color("#C0B8A4")
const WAREHOUSE_ROOF_LIGHT: Color = Color("#8C5A3C")
const WAREHOUSE_ROOF_DARK: Color = Color("#6E4229")
const WAREHOUSE_WALL: Color = Color("#C8A97A")
const WAREHOUSE_WALL_DARK: Color = Color("#A88A5C")
const HEAP_LIGHT: Color = Color("#E0B44C")
const HEAP_DARK: Color = Color("#B98C2E")
const SITE_DIRT: Color = Color("#8A6A46")
const SITE_POST: Color = Color("#7A5A3A")

## Il villaggio da disegnare (solo letto).
var life: LifeSystem = null
## Orologio del mondo: serve all'ora (finestre accese) e alla stagione (ombre).
var clock: WorldClock = null
## Mappa del terreno: serve all'altezza delle caselle dove poggia il villaggio.
var map: TerrainMap = null
## Vero quando le finestre sono accese.
var night: bool = false

var _meshes: Array[MeshInstance2D] = []
var _chunks_per_side: int = 0
## Firma del villaggio disegnato: se non cambia, non si rifà niente.
var _signature: String = ""
## Ultimo tick guardato: il villaggio cambia solo quando il mondo avanza.
var _last_tick: int = -1
var _season: int = TerrainPalette.SEASON_SPRING
## Vertici e colori dell'ultima costruzione, per chunk (servono ai test).
var _built: Dictionary = {}
## Quante volte si sono rifatte le mesh da quando è stato agganciato il villaggio.
var rebuilds: int = 0

## Aggancia i dati del villaggio e prepara un nodo mesh per ogni chunk.
func setup(life_system: LifeSystem, terrain_system: TerrainSystem) -> void:
	life = life_system
	for mesh_instance: MeshInstance2D in _meshes:
		mesh_instance.free()
	_meshes.clear()
	_chunks_per_side = 0
	map = null
	if terrain_system != null:
		map = terrain_system.map
	if map != null:
		_chunks_per_side = map.chunks_per_side()
		for chunk: int in range(map.chunk_count()):
			var mesh_instance: MeshInstance2D = MeshInstance2D.new()
			mesh_instance.z_index = DepthOrder.z_for(chunk, _chunks_per_side, DepthOrder.VILLAGE)
			add_child(mesh_instance)
			_meshes.append(mesh_instance)
	_signature = ""
	_last_tick = -1
	_built = {}
	rebuilds = 0
	refresh(true)

func _process(_delta: float) -> void:
	refresh(false)

## Rifà le mesh del villaggio se qualcosa è cambiato (o sempre, con `force`).
func refresh(force: bool = false) -> void:
	if life == null or map == null:
		return
	if clock != null:
		if not force and clock.tick == _last_tick:
			return
		_last_tick = clock.tick
		night = _is_night()
		_season = clock.season()
	var signature: String = _signature_of()
	if not force and signature == _signature:
		return
	_signature = signature
	_rebuild()

## Vero se a quest'ora le finestre sono accese.
func _is_night() -> bool:
	if clock == null:
		return night
	var hour: int = clock.hour()
	return hour >= NIGHT_FROM_HOUR or hour < NIGHT_TO_HOUR

## Tutto ciò che cambia il disegno del villaggio: posizioni, cantieri, mucchio
## del cibo a scatti, finestre accese o spente.
func _signature_of() -> String:
	var info: Dictionary = life.village_info()
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%d,%d" % [int(info["plaza_x"]), int(info["plaza_y"])])
	parts.append("%d,%d" % [int(info["warehouse_x"]), int(info["warehouse_y"])])
	parts.append("%d" % _stock_step(info))
	parts.append("%d" % (1 if night else 0))
	for house: Dictionary in life.houses():
		parts.append("%d,%d,%d" % [int(house["x"]), int(house["y"]),
				1 if bool(house["building"]) else 0])
	return "|".join(parts)

## Scatto del mucchio di cibo: quanti mucchi pieni ci stanno nella scorta.
static func _stock_step(info: Dictionary) -> int:
	var capacity: int = maxi(1, int(info.get("stock_capacity", 1)))
	var ratio: float = clampf(float(info.get("stock", 0)) / float(capacity), 0.0, 1.0)
	return roundi(ratio * float(capacity) / float(STOCK_STEP))

## Costruisce i triangoli di ogni chunk che ha qualcosa dentro e li mette nelle
## mesh. I chunk senza niente restano vuoti.
func _rebuild() -> void:
	rebuilds += 1
	var per_chunk: Dictionary = {}
	_append_plaza(per_chunk)
	_append_warehouse(per_chunk)
	_append_houses(per_chunk)
	_built = per_chunk
	for chunk: int in range(_meshes.size()):
		_meshes[chunk].mesh = null
		var arrays: Array = per_chunk.get(chunk, [])
		if arrays.is_empty():
			continue
		var vertices: Array[Vector2] = arrays[0]
		var colors: Array[Color] = arrays[1]
		if vertices.is_empty():
			continue
		var mesh_arrays: Array = []
		mesh_arrays.resize(Mesh.ARRAY_MAX)
		mesh_arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array(vertices)
		mesh_arrays[Mesh.ARRAY_COLOR] = PackedColorArray(colors)
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_arrays)
		_meshes[chunk].mesh = mesh

## Vertici e colori del chunk costruiti l'ultima volta ([] se non ha niente):
## serve ai test per guardare dentro il disegno senza aprire una finestra.
func built_arrays(chunk: int) -> Array:
	if not _built.has(chunk):
		return []
	return _built[chunk]

## Tutti i chunk che hanno qualcosa dentro, in ordine.
func built_chunks() -> PackedInt32Array:
	var chunks: Array[int] = []
	for key: Variant in _built:
		chunks.append(int(key))
	chunks.sort()
	var result: PackedInt32Array = PackedInt32Array()
	for chunk: int in chunks:
		result.append(chunk)
	return result

## Vertici e colori del chunk `chunk`, creandoli se è la prima cosa che ci finisce.
func _arrays_for(per_chunk: Dictionary, chunk: int) -> Array:
	if chunk < 0:
		return [[], []]
	if not per_chunk.has(chunk):
		var vertices: Array[Vector2] = []
		var colors: Array[Color] = []
		per_chunk[chunk] = [vertices, colors]
	return per_chunk[chunk]

## Punto sullo schermo del centro della casella (x, y), all'altezza del terreno;
## null se la casella non è sulla mappa.
func _ground(x: int, y: int) -> Variant:
	if map == null or not map.in_bounds(x, y):
		return null
	return Iso.cell_center_to_screen(x, y, float(map.get_height(x, y)))

## Colore del tetto della casella: serve a scurire l'ombra degli edifici.
func _cell_color(x: int, y: int) -> Color:
	if map == null or not map.in_bounds(x, y):
		return TerrainPalette.FALLBACK_COLOR
	return TerrainPalette.cell_color(map.get_biome(x, y), _season, x, y)

## Aggiunge un poligono (punti in pixel, già relativi al punto di appoggio) al
## chunk che contiene la casella (x, y).
func _add_polygon(per_chunk: Dictionary, chunk: int, base: Vector2,
		points: PackedVector2Array, color: Color, scale: float) -> void:
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var moved: Array[Vector2] = []
	for point: Vector2 in points:
		moved.append(base + point * scale)
	MeshPainter.push_polygon(arrays[0], arrays[1], moved, color)

## Piazza: un lastricato chiaro di 3×3 caselle attorno al centro del villaggio,
## con un bordo più scuro per casella (l'acqua resta com'è).
func _append_plaza(per_chunk: Dictionary) -> void:
	var info: Dictionary = life.village_info()
	var plaza_x: int = int(info["plaza_x"])
	var plaza_y: int = int(info["plaza_y"])
	if plaza_x < 0 or plaza_y < 0:
		return
	for offset_y: int in range(-PLAZA_RADIUS, PLAZA_RADIUS + 1):
		for offset_x: int in range(-PLAZA_RADIUS, PLAZA_RADIUS + 1):
			var x: int = plaza_x + offset_x
			var y: int = plaza_y + offset_y
			if map == null or not map.in_bounds(x, y):
				continue
			if map.get_biome(x, y) == TerrainMap.BIOME_WATER:
				continue
			var chunk: int = map.chunk_of(x, y)
			var z: float = float(map.get_height(x, y))
			var low: float = PAVING_INSET
			var high: float = 1.0 - PAVING_INSET
			var rim: float = low + PAVING_RIM
			_add_tile(per_chunk, chunk, x, y, z, low, high, PAVING_DARK)
			_add_tile(per_chunk, chunk, x, y, z, rim, 1.0 - rim,
					TerrainPalette.darkened(PAVING_LIGHT,
							TerrainPalette.cell_variation(x, y)))

## Un quadrato di lastricato sul tetto della casella, fra le frazioni `low` e
## `high` della casella (in coordinate di casella).
func _add_tile(per_chunk: Dictionary, chunk: int, x: int, y: int, z: float,
		low: float, high: float, color: Color) -> void:
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var points: Array[Vector2] = [
		Iso.tile_to_screen(float(x) + low, float(y) + low, z),
		Iso.tile_to_screen(float(x) + high, float(y) + low, z),
		Iso.tile_to_screen(float(x) + high, float(y) + high, z),
		Iso.tile_to_screen(float(x) + low, float(y) + high, z),
	]
	MeshPainter.push_polygon(arrays[0], arrays[1], points, color)

## Magazzino: pareti di legno, tetto scuro e il mucchio di cibo che cresce con
## la scorta (a scatti, così il disegno non cambia a ogni unità di cibo).
func _append_warehouse(per_chunk: Dictionary) -> void:
	var info: Dictionary = life.village_info()
	var x: int = int(info["warehouse_x"])
	var y: int = int(info["warehouse_y"])
	var ground: Variant = _ground(x, y)
	if ground == null:
		return
	var chunk: int = map.chunk_of(x, y)
	var base: Vector2 = ground
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var shadow: Color = TerrainPalette.shadow_color(_cell_color(x, y))
	MeshPainter.append_ellipse(arrays[0], arrays[1],
			base + Vector2(8.0, 1.0) * WAREHOUSE_SCALE,
			Vector2(20.0, 6.0) * WAREHOUSE_SCALE, shadow)
	_add_polygon(per_chunk, chunk, base, WAREHOUSE_WALL_LEFT, WAREHOUSE_WALL, WAREHOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, WAREHOUSE_WALL_RIGHT, WAREHOUSE_WALL_DARK,
			WAREHOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, WAREHOUSE_ROOF_LEFT, WAREHOUSE_ROOF_LIGHT,
			WAREHOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, WAREHOUSE_ROOF_RIGHT, WAREHOUSE_ROOF_DARK,
			WAREHOUSE_SCALE)
	_append_heap(per_chunk, chunk, base, info)

## Il mucchio di cibo accanto al magazzino: alto quanto la scorta (0..1).
func _append_heap(per_chunk: Dictionary, chunk: int, base: Vector2,
		info: Dictionary) -> void:
	var capacity: int = maxi(1, int(info.get("stock_capacity", 1)))
	var ratio: float = clampf(float(info.get("stock", 0)) / float(capacity), 0.0, 1.0)
	var height: float = HEAP_MIN_HEIGHT + (HEAP_MAX_HEIGHT - HEAP_MIN_HEIGHT) * ratio
	var foot: Vector2 = base + Vector2(24.0, 6.0) * WAREHOUSE_SCALE
	var half: float = HEAP_HALF_WIDTH * WAREHOUSE_SCALE
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var left: Vector2 = foot + Vector2(-half, 0.0)
	var right: Vector2 = foot + Vector2(half, 0.0)
	var top: Vector2 = foot + Vector2(0.0, -height)
	MeshPainter.push_triangle(arrays[0], arrays[1], left, right, top, HEAP_DARK)
	MeshPainter.push_triangle(arrays[0], arrays[1], left, foot, top, HEAP_LIGHT)

## Le case abitate (una per casa finita) e i cantieri aperti.
func _append_houses(per_chunk: Dictionary) -> void:
	for house: Dictionary in life.houses():
		var x: int = int(house["x"])
		var y: int = int(house["y"])
		if bool(house["building"]):
			_append_build_site(per_chunk, x, y)
		else:
			_append_house(per_chunk, x, y)

## Una casa come nell'esempio: ombra a terra, pareti chiara e scura, tetto a due
## falde, porta e finestra (gialla di notte, buia di giorno).
func _append_house(per_chunk: Dictionary, x: int, y: int) -> void:
	var ground: Variant = _ground(x, y)
	if ground == null:
		return
	var chunk: int = map.chunk_of(x, y)
	var base: Vector2 = ground
	var arrays: Array = _arrays_for(per_chunk, chunk)
	MeshPainter.push_polygon(arrays[0], arrays[1],
			MeshPainter.offset_points(HOUSE_SHADOW_POINTS, base), TerrainPalette.shadow_color(
					_cell_color(x, y)))
	_add_polygon(per_chunk, chunk, base, HOUSE_WALL_LEFT, WALL_LIGHT, HOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, HOUSE_WALL_RIGHT, WALL_DARK, HOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, HOUSE_ROOF_LEFT, ROOF_LIGHT, HOUSE_SCALE)
	_add_polygon(per_chunk, chunk, base, HOUSE_ROOF_RIGHT, ROOF_DARK, HOUSE_SCALE)
	MeshPainter.push_rect(arrays[0], arrays[1],
			base + Vector2(HOUSE_WINDOW_TOP_LEFT.x, HOUSE_WINDOW_TOP_LEFT.y) * HOUSE_SCALE,
			HOUSE_WINDOW_SIZE * HOUSE_SCALE, WINDOW_LIT if night else WINDOW_DARK)
	MeshPainter.push_rect(arrays[0], arrays[1],
			base + Vector2(HOUSE_DOOR_TOP_LEFT.x, HOUSE_DOOR_TOP_LEFT.y) * HOUSE_SCALE,
			HOUSE_DOOR_SIZE * HOUSE_SCALE, DOOR_COLOR)

## Cantiere: terra battuta e quattro pali, finché la casa non è finita.
func _append_build_site(per_chunk: Dictionary, x: int, y: int) -> void:
	var ground: Variant = _ground(x, y)
	if ground == null:
		return
	var chunk: int = map.chunk_of(x, y)
	var z: float = float(map.get_height(x, y))
	_add_tile(per_chunk, chunk, x, y, z, SITE_INSET, 1.0 - SITE_INSET, SITE_DIRT)
	var arrays: Array = _arrays_for(per_chunk, chunk)
	for corner: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75),
			Vector2(0.75, 0.75)]:
		var foot: Vector2 = Iso.tile_to_screen(float(x) + corner.x, float(y) + corner.y, z)
		MeshPainter.push_rect(arrays[0], arrays[1],
				foot + Vector2(-SITE_POST_HALF, -SITE_POST_HEIGHT),
				Vector2(SITE_POST_HALF * 2.0, SITE_POST_HEIGHT), SITE_POST)
