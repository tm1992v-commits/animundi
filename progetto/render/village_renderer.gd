# SPDX-License-Identifier: AGPL-3.0-or-later
class_name VillageRenderer
extends Node2D
## Disegna il villaggio in isometrico low-poly, nello stile approvato: le case
## sono sprite della fabbrica (`assets/sprite/case/`: Kenney CC0, Fantasy Town
## Kit montato e reso in Blender) a 0,6 della scala del foglio, come ha scelto
## Carmelo nella prova 7a; piazza lastricata; magazzino con il mucchio di cibo
## che cresce con la scorta; cantieri con la casa non finita.
##
## Tutto è statico: un MeshInstance2D per chunk (solo per i chunk che hanno
## qualcosa da mostrare) con i triangoli colorati ai vertici dentro
## `MeshPainter`, più un `HouseLayer` per chunk con le case disegnate come
## ritagli del foglio (un nodo per chunk, mai uno per casa). Mesh e sprite si
## rifanno **solo quando il villaggio cambia** (una casa nuova, un cantiere che
## avanza, la scorta che passa al mucchio dopo, la notte che scalda il tono
## delle case, un luogo sacro o maledetto che nasce o svanisce): guardare non
## costa niente a ogni fotogramma.
##
## Legge soltanto i dati pubblici di `LifeSystem` (`village_info`, `houses`),
## quelli di `BeliefSystem` (`places`) e l'orologio; non tocca mai lo stato
## della simulazione.

## La piazza è un lastricato di 3×3 caselle attorno al centro del villaggio.
const PLAZA_RADIUS: int = 1
## Scatti del mucchio di cibo: la scorta è divisa in mucchi di questa misura,
## così il disegno cambia qualche volta al giorno e non a ogni unità di cibo.
const STOCK_STEP: int = 100
## Ora in cui si accendono le finestre e ora in cui si spengono.
const NIGHT_FROM_HOUR: int = 20
const NIGHT_TO_HOUR: int = 6

## Case: fogli di sprite della fabbrica (uno per tipo di casa) e scala del
## disegno. La scala del JSON fa cadere il modulo della casa dentro una casella
## del gioco; 0,6 è quella scelta da Carmelo nella prova 7a («case Kenney a
## scala 0,6»). I fogli dei cantieri sono a parte: la casa non finita.
const HOUSE_SHEET_FOLDER: String = "res://assets/sprite/case/"
const HOUSE_SHEETS: PackedStringArray = ["casa_legno", "casa_pietra", "casa_intonaco"]
const HOUSE_SITE_SHEET: String = "casa_cantiere"
const HOUSE_SPRITE_SCALE: float = 0.6
## La casa come sprite: tipo e direzione arrivano dal villaggio (li sceglie la
## simulazione), quindi il disegno non decide niente.
## Di notte le case si scaldano di tono (le finestre accese delle case disegnate
## a mano non ci sono più: lo sprite è un'immagine sola).
const HOUSE_NIGHT_TINT: Color = Color(1.0, 0.9, 0.68)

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

## Cantiere: la base di terra battuta (sopra ci vanno le fasi della casa) e le
## misure della casa che cresce.
const SITE_INSET: float = 0.18
## Fasi del cantiere, in quote di lavoro fatto: prima le fondamenta di pietra,
## poi le pareti che salgono, infine il tetto. Il disegno è a codice (poligoni
## nelle mesh dei chunk): niente nodo per cantiere, niente immagine nuova.
const SITE_FOUNDATION_FROM: float = 0.04
const SITE_WALLS_FROM: float = 0.18
const SITE_ROOF_FROM: float = 0.72
## Quante tacche di lavoro si distinguono: il disegno si rifà solo quando il
## cantiere passa da una tacca all'altra, non a ogni tick.
const SITE_PROGRESS_STEPS: int = 10
const SITE_FOUNDATION_COLOR: Color = Color("#9A968C")
const SITE_FOUNDATION_DARK: Color = Color("#7E7A72")
const SITE_WALL_HALF: float = 11.0
const SITE_WALL_EXTRA_HALF: float = 6.0
const SITE_WALL_HEIGHT: float = 17.0
const SITE_ROOF_HEIGHT: float = 8.0
const SITE_PLANK_COLOR: Color = Color("#A9743F")
const SITE_PLANK_DARK: Color = Color("#8A5B2E")
const SITE_PLANK_HALF: float = 3.2
const SITE_PLANK_THICK: float = 1.4
const SITE_PLANKS_MAX: int = 4

## Luoghi sacri e maledetti: un cerchio di pietre con, al centro, una piccola
## fiamma dorata (sacro) oppure una macchia viola-grigia con pietre scure
## (maledetto). Misure in pixel, scelte per leggersi anche a 480×320.
const PLACE_RING_SIDE: float = 20.0
const PLACE_RING_FLATTEN: float = 0.5
const PLACE_RING_STONES: int = 8
const PLACE_STONE_WIDTH: float = 2.0
const PLACE_STONE_MIN_HEIGHT: float = 5.0
const PLACE_STONE_HEIGHT_STEP: float = 1.2
const PLACE_FLAME_HEIGHT: float = 16.0
const PLACE_FLAME_WIDTH: float = 3.2
const CURSED_PATCH_X: float = 21.0
const CURSED_PATCH_Y: float = 9.0

## Lastricato della piazza: misura del quadretto e del bordo più scuro.
const PAVING_INSET: float = 0.06
const PAVING_RIM: float = 0.1
## Strade: terra battuta chiara, come il lastricato ma più calda e senza bordo
## netto; si disegnano sotto tutto il resto.
const ROAD_INSET: float = 0.1
const ROAD_LIGHT: Color = Color("#C9B48C")
const ROAD_DARK: Color = Color("#B29C74")

# --- colori (dall'esempio di stile) ----------------------------------------
const PAVING_LIGHT: Color = Color("#D9D2C2")
const PAVING_DARK: Color = Color("#C0B8A4")
const WAREHOUSE_ROOF_LIGHT: Color = Color("#8C5A3C")
const WAREHOUSE_ROOF_DARK: Color = Color("#6E4229")
const WAREHOUSE_WALL: Color = Color("#C8A97A")
const WAREHOUSE_WALL_DARK: Color = Color("#A88A5C")
const HEAP_LIGHT: Color = Color("#E0B44C")
const HEAP_DARK: Color = Color("#B98C2E")
const SITE_DIRT: Color = Color("#8A6A46")
## Luogo sacro: pietre chiare e fiamma dorata.
const SACRED_STONE_LIGHT: Color = Color("#EFE7D2")
const SACRED_STONE_DARK: Color = Color("#CFC4A8")
const SACRED_FLAME: Color = Color("#F0B03A")
const SACRED_FLAME_CORE: Color = Color("#FFE49A")
## Luogo maledetto: pietre scure e macchia viola-grigia sul terreno.
const CURSED_STONE_LIGHT: Color = Color("#4E4858")
const CURSED_STONE_DARK: Color = Color("#37323F")
const CURSED_GROUND: Color = Color("#5C4E63")
const CURSED_GROUND_DARK: Color = Color("#483E50")

## Le case di un chunk come ritagli del foglio della fabbrica: le disegna il
## nodo stesso (un nodo per chunk, mai uno per casa) e solo quando il villaggio
## cambia.
class HouseLayer extends Node2D:
	## Una voce per casa: profondità (`x + y`), x, texture, rettangolo sullo
	## schermo e ritaglio nel foglio.
	var cells: Array[Dictionary] = []

	func _draw() -> void:
		for cell: Dictionary in cells:
			var texture: Texture2D = cell["texture"]
			var rect: Rect2 = cell["rect"]
			var region: Rect2 = cell["region"]
			draw_texture_rect_region(texture, rect, region)

## Il villaggio da disegnare (solo letto).
var life: LifeSystem = null
## Le credenze: se ci sono, si disegnano i luoghi sacri e maledetti (solo letto).
var belief: BeliefSystem = null
## Orologio del mondo: serve all'ora (finestre accese) e alla stagione (ombre).
var clock: WorldClock = null
## Mappa del terreno: serve all'altezza delle caselle dove poggia il villaggio.
var map: TerrainMap = null
## Vero quando le finestre sono accese.
var night: bool = false

var _meshes: Array[MeshInstance2D] = []
## Un livello di disegno delle case per chunk (stessa profondità del villaggio).
var _house_layers: Array[HouseLayer] = []
## I fogli delle case finite e quello del cantiere ({} se manca).
var _house_sheets: Array[Dictionary] = []
var _site_sheet: Dictionary = {}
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

## Aggancia i dati del villaggio (e, se c'è, il blocco delle credenze per i
## luoghi) e prepara un nodo mesh per ogni chunk.
func setup(life_system: LifeSystem, terrain_system: TerrainSystem,
		belief_system: BeliefSystem = null) -> void:
	life = life_system
	belief = belief_system
	for mesh_instance: MeshInstance2D in _meshes:
		mesh_instance.free()
	_meshes.clear()
	for layer: HouseLayer in _house_layers:
		layer.free()
	_house_layers.clear()
	_load_house_sheets()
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
			# Le case come sprite: stessa profondità del villaggio, sopra i
			# poligoni (piazza, magazzino, luoghi), sotto le persone.
			var layer: HouseLayer = HouseLayer.new()
			layer.z_index = DepthOrder.z_for(chunk, _chunks_per_side, DepthOrder.VILLAGE)
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(layer)
			_house_layers.append(layer)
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

## Vero di notte (le case si scaldano di tono, il magazzino resta com'è).
func _is_night() -> bool:
	if clock == null:
		return night
	var hour: int = clock.hour()
	return hour >= NIGHT_FROM_HOUR or hour < NIGHT_TO_HOUR

## Tutto ciò che cambia il disegno del villaggio: posizioni, cantieri, mucchio
## del cibo a scatti, giorno o notte e luoghi sacri o maledetti.
func _signature_of() -> String:
	var info: Dictionary = life.village_info()
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%d,%d" % [int(info["plaza_x"]), int(info["plaza_y"])])
	parts.append("%d,%d" % [int(info["warehouse_x"]), int(info["warehouse_y"])])
	parts.append("%d" % _stock_step(info))
	parts.append("%d" % (1 if night else 0))
	parts.append("roads:%d" % int(info.get("roads", 0)))
	for house: Dictionary in life.houses():
		parts.append("%d,%d,%d,%s,%d,%d,%d,%d" % [int(house["x"]), int(house["y"]),
				1 if bool(house["building"]) else 0, str(house.get("type", "")),
				int(house.get("direction", 0)), int(house.get("cells", 1)),
				int(house.get("door_x", -1)),
				_site_step(float(house.get("progress", 1.0)))])
	if belief != null:
		for place: Dictionary in belief.places():
			parts.append("place:%d:%s:%d:%d" % [int(place["id"]), str(place["kind"]),
					int(place["x"]), int(place["y"])])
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
	var per_chunk_cells: Dictionary = {}
	_append_roads(per_chunk)
	_append_plaza(per_chunk)
	_append_warehouse(per_chunk)
	_append_houses(per_chunk, per_chunk_cells)
	_append_places(per_chunk)
	_built = per_chunk
	_show_house_cells(per_chunk_cells)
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

## Nomi dei fogli delle case caricati, in ordine, con il cantiere in fondo (per
## i test e le foto).
func house_sheet_names() -> PackedStringArray:
	var nomi: PackedStringArray = PackedStringArray()
	for sheet: Dictionary in _house_sheets:
		nomi.append(str(sheet["name"]))
	if not _site_sheet.is_empty():
		nomi.append(str(_site_sheet["name"]))
	return nomi

## La casa che il villaggio ha su (x, y): nome del foglio, direzione (quale dei
## fotogrammi del foglio) e misura sullo schermo. Il tipo e la direzione li
## sceglie la simulazione e stanno nel villaggio: qui si leggono soltanto. {}
## se su quella casella non c'è una casa o un cantiere.
func house_choice(x: int, y: int) -> Dictionary:
	if life == null:
		return {}
	for house: Dictionary in life.houses():
		if int(house["x"]) != x or int(house["y"]) != y:
			continue
		var sheet: Dictionary = _site_sheet if bool(house["building"]) \
				else _house_sheet_named(str(house.get("type", "")))
		if sheet.is_empty():
			return {}
		return {
			"sheet": str(sheet["name"]),
			"direction": int(house.get("direction", 0)),
			"size": Vector2(sheet["frame"]) * float(sheet["scale"]) * HOUSE_SPRITE_SCALE,
		}
	return {}

## Il tono con cui si disegnano le case adesso: bianco di giorno (il colore del
## foglio), caldo di notte.
func house_tint() -> Color:
	return HOUSE_NIGHT_TINT if night else Color.WHITE

## Quante case (finite e in costruzione) sono disegnate come sprite: serve ai
## test per sapere che nessuna casa resta senza.
func house_sprite_count() -> int:
	var totale: int = 0
	for layer: HouseLayer in _house_layers:
		totale += layer.cells.size()
	return totale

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

## Le case abitate (una per casa finita) e i cantieri aperti: le case sono
## ritagli del foglio della fabbrica, i cantieri tengono la terra battuta e ci
## mettono sopra la casa non finita. Tipo, direzione e ingombro (una casa di
## pietra è lunga due caselle) arrivano dal villaggio: qui si legge e si disegna.
func _append_houses(per_chunk: Dictionary, cells: Dictionary) -> void:
	for house: Dictionary in life.houses():
		var x: int = int(house["x"])
		var y: int = int(house["y"])
		var direction: int = int(house.get("direction", 0))
		var footprint: int = maxi(1, int(house.get("cells", 1)))
		var ground: Variant = _footprint_ground(x, y, footprint, direction)
		if ground == null:
			continue
		if bool(house["building"]):
			_append_build_site(per_chunk, x, y, footprint, direction)
			var progress: float = float(house.get("progress", 0.0))
			if progress < SITE_WALLS_FROM:
				# Le fondamenta le disegna il foglio del cantiere; appena le pareti
				# cominciano a salire il cantiere cresce a codice.
				var site_sheet: Dictionary = _site_sheet
				if not site_sheet.is_empty():
					_add_house_sprite(cells, map.chunk_of(x, y), x, y, ground, site_sheet,
							int(house.get("direction", 0)))
			_append_build_stage(per_chunk, map.chunk_of(x, y), ground, footprint,
					progress, int(house.get("wood", 0)))
			continue
		var sheet: Dictionary = _house_sheet_named(str(house.get("type", "")))
		if sheet.is_empty():
			continue
		_add_house_sprite(cells, map.chunk_of(x, y), x, y, ground, sheet, direction)

## Il punto sullo schermo del centro dell'ingombro di una casa (una casella, o
## due per la casa di pietra), all'altezza della casella più alta.
func _footprint_ground(x: int, y: int, cells: int, direction: int) -> Variant:
	var center: Vector2 = LifeVillage.footprint_center(Vector2i(x, y), cells, direction)
	if map == null or not map.in_bounds(floori(center.x), floori(center.y)):
		return null
	var height: float = float(map.get_height(floori(center.x), floori(center.y)))
	for cell: Vector2i in LifeVillage.footprint(Vector2i(x, y), cells, direction):
		if map.in_bounds(cell.x, cell.y):
			height = maxf(height, float(map.get_height(cell.x, cell.y)))
	return Iso.tile_to_screen(center.x, center.y, height)

## Aggiunge una casa come ritaglio del foglio nel chunk `chunk`, con l'ancora
## dei piedi sul centro della casella. La scala è quella del JSON (una casella
## di gioco) moltiplicata per `HOUSE_SPRITE_SCALE`.
func _add_house_sprite(cells: Dictionary, chunk: int, x: int, y: int, foot: Vector2,
		sheet: Dictionary, direction: int) -> void:
	var frame: Vector2 = sheet["frame"]
	var scale_sprite: float = float(sheet["scale"]) * HOUSE_SPRITE_SCALE
	var ancora: Vector2 = sheet["anchor"]
	var direzioni: Array = sheet["cells"]
	var fotogrammi: Array = direzioni[direction]
	var origine: Array = fotogrammi[0]
	if not cells.has(chunk):
		var vuoto: Array[Dictionary] = []
		cells[chunk] = vuoto
	var sprites: Array[Dictionary] = cells[chunk]
	sprites.append({
		"depth": DepthOrder.depth_key(float(x), float(y)),
		"x": x,
		"texture": sheet["texture"],
		"rect": Rect2(foot - ancora * scale_sprite, frame * scale_sprite),
		"region": Rect2(Vector2(float(origine[0]), float(origine[1])), frame),
	})

## Mette le case disegnate nei livelli dei chunk, dal fondo verso lo spettatore
## (la profondità è quella di `DepthOrder`) e con il tono della notte.
func _show_house_cells(cells: Dictionary) -> void:
	for chunk: int in range(_house_layers.size()):
		var layer: HouseLayer = _house_layers[chunk]
		var sprites: Array[Dictionary] = []
		if cells.has(chunk):
			sprites = cells[chunk]
		sprites.sort_custom(_sprite_before)
		layer.cells = sprites
		layer.self_modulate = house_tint()
		layer.queue_redraw()

## Ordine delle case dentro un chunk: prima quelle più in alto sullo schermo
## (dietro), a parità prima quella più a sinistra.
static func _sprite_before(a: Dictionary, b: Dictionary) -> bool:
	if float(a["depth"]) != float(b["depth"]):
		return float(a["depth"]) < float(b["depth"])
	return int(a["x"]) < int(b["x"])

## Il foglio della casa di quel tipo ({} se non è fra quelli caricati).
func _house_sheet_named(type_name: String) -> Dictionary:
	for sheet: Dictionary in _house_sheets:
		if str(sheet["name"]) == type_name:
			return sheet
	return {}

## Carica i fogli delle case (JSON + PNG) dalla cartella del gioco. Il PNG si
## legge come file e non dal sistema di importazione: così il disegno funziona
## anche con `--headless` e senza i file `.import`.
func _load_house_sheets() -> void:
	_house_sheets.clear()
	for nome: String in HOUSE_SHEETS:
		var sheet: Dictionary = _read_house_sheet(nome)
		if not sheet.is_empty():
			_house_sheets.append(sheet)
	_site_sheet = _read_house_sheet(HOUSE_SITE_SHEET)

## Un foglio della fabbrica: nome, immagine (con mipmap), misura del fotogramma,
## ancora dei piedi, scala del JSON e posizione dei quattro fotogrammi.
## {} se il file manca o è illeggibile (lo dice `push_error`).
func _read_house_sheet(nome: String) -> Dictionary:
	var base: String = HOUSE_SHEET_FOLDER + nome
	var testo: String = FileAccess.get_file_as_string(base + ".json")
	var grezzo: PackedByteArray = FileAccess.get_file_as_bytes(base + ".png")
	if testo.is_empty() or grezzo.is_empty():
		push_error("foglio della casa mancante: %s (json o png)" % base)
		return {}
	var dati: Variant = JSON.parse_string(testo)
	var immagine: Image = Image.new()
	if not (dati is Dictionary) or immagine.load_png_from_buffer(grezzo) != OK:
		push_error("foglio della casa illeggibile: %s" % base)
		return {}
	var data: Dictionary = dati
	var anims: Variant = data.get("anims")
	if not (anims is Dictionary):
		push_error("foglio della casa senza animazioni: %s" % base)
		return {}
	var anim: Variant = (anims as Dictionary).get("still")
	if not (anim is Dictionary):
		push_error("foglio della casa senza l'animazione «still»: %s" % base)
		return {}
	var cells: Variant = (anim as Dictionary).get("cells")
	if not (cells is Array) or (cells as Array).is_empty():
		push_error("foglio della casa senza fotogrammi: %s" % base)
		return {}
	var ancora: Variant = data.get("anchor")
	if not (ancora is Array) or (ancora as Array).size() < 2:
		push_error("foglio della casa senza ancora: %s" % base)
		return {}
	immagine.generate_mipmaps()
	var piedi: Array = ancora
	return {
		"name": nome,
		"texture": ImageTexture.create_from_image(immagine),
		"frame": Vector2(float(data["frame_w"]), float(data["frame_h"])),
		"anchor": Vector2(float(piedi[0]), float(piedi[1])),
		"scale": float(data.get("scale", 1.0)),
		"dirs": (cells as Array).size(),
		"cells": cells,
	}

## La tacca di lavoro di un cantiere: il disegno si rifà solo quando cambia.
static func _site_step(progress: float) -> int:
	return roundi(clampf(progress, 0.0, 1.0) * float(SITE_PROGRESS_STEPS))

## Cantiere: la casa che cresce. Prima le fondamenta di pietra e la legna
## portata dai muratori, poi le pareti che salgono con il lavoro fatto, infine il
## tetto (a quel punto la casa è quasi pronta e lo sprite arriva il giorno dopo).
func _append_build_stage(per_chunk: Dictionary, chunk: int, base: Vector2, cells: int,
		progress: float, wood: int) -> void:
	var work: float = clampf(progress, 0.0, 1.0)
	var half: float = SITE_WALL_HALF + SITE_WALL_EXTRA_HALF * float(maxi(1, cells) - 1)
	if work >= SITE_FOUNDATION_FROM:
		_append_foundation(per_chunk, chunk, base, half)
	_append_planks(per_chunk, chunk, base, half, wood)
	if work < SITE_WALLS_FROM:
		return
	var rise: float = clampf((work - SITE_WALLS_FROM) / (1.0 - SITE_WALLS_FROM), 0.0, 1.0)
	var height: float = SITE_WALL_HEIGHT * (0.25 + 0.75 * rise)
	var dy: float = half * 0.5
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var left: PackedVector2Array = PackedVector2Array([
		base,
		base + Vector2(-half, -dy),
		base + Vector2(-half, -dy - height),
		base + Vector2(0.0, -height),
	])
	var right: PackedVector2Array = PackedVector2Array([
		base,
		base + Vector2(0.0, -height),
		base + Vector2(half, -dy - height),
		base + Vector2(half, -dy),
	])
	MeshPainter.push_polygon(arrays[0], arrays[1], left, WAREHOUSE_WALL)
	MeshPainter.push_polygon(arrays[0], arrays[1], right, WAREHOUSE_WALL_DARK)
	if work < SITE_ROOF_FROM:
		return
	var roof: float = SITE_ROOF_HEIGHT * clampf((work - SITE_ROOF_FROM)
			/ (1.0 - SITE_ROOF_FROM), 0.0, 1.0)
	MeshPainter.push_triangle(arrays[0], arrays[1],
			base + Vector2(-half, -dy - height),
			base + Vector2(0.0, -height - roof),
			base + Vector2(0.0, -height), WAREHOUSE_ROOF_LIGHT)
	MeshPainter.push_triangle(arrays[0], arrays[1],
			base + Vector2(0.0, -height - roof),
			base + Vector2(half, -dy - height),
			base + Vector2(0.0, -height), WAREHOUSE_ROOF_DARK)

## Fondamenta: una lastra di pietra chiara dentro l'ingombro del cantiere.
func _append_foundation(per_chunk: Dictionary, chunk: int, base: Vector2,
		half: float) -> void:
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var low: Vector2 = base + Vector2(-half, -half * 0.5)
	MeshPainter.push_polygon(arrays[0], arrays[1], PackedVector2Array([
		low,
		low + Vector2(half * 2.0, 0.0),
		low + Vector2(half * 2.0, half),
		low + Vector2(0.0, half),
	]), SITE_FOUNDATION_COLOR)
	MeshPainter.push_polygon(arrays[0], arrays[1], PackedVector2Array([
		low + Vector2(half * 0.5, half * 0.25),
		low + Vector2(half * 1.5, half * 0.25),
		low + Vector2(half * 1.5, half * 0.75),
		low + Vector2(half * 0.5, half * 0.75),
	]), SITE_FOUNDATION_DARK)

## La legna portata sul cantiere: qualche asse accatastata davanti alla casa,
## tante quante ne sono arrivate.
func _append_planks(per_chunk: Dictionary, chunk: int, base: Vector2, half: float,
		wood: int) -> void:
	if wood <= 0:
		return
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var count: int = clampi(wood, 1, SITE_PLANKS_MAX)
	var foot: Vector2 = base + Vector2(-half - SITE_PLANK_HALF, 0.0)
	for index: int in range(count):
		var lift: Vector2 = Vector2(0.0, -SITE_PLANK_THICK * float(index) * 0.9)
		MeshPainter.push_polygon(arrays[0], arrays[1], PackedVector2Array([
			foot + lift + Vector2(-SITE_PLANK_HALF, 0.0),
			foot + lift + Vector2(SITE_PLANK_HALF, 0.0),
			foot + lift + Vector2(SITE_PLANK_HALF, -SITE_PLANK_THICK),
			foot + lift + Vector2(-SITE_PLANK_HALF, -SITE_PLANK_THICK),
		]), SITE_PLANK_COLOR if index % 2 == 0 else SITE_PLANK_DARK)

## Cantiere: la terra battuta di tutte le caselle prenotate, sotto la casa non
## finita.
func _append_build_site(per_chunk: Dictionary, x: int, y: int, cells: int,
		direction: int) -> void:
	for cell: Vector2i in LifeVillage.footprint(Vector2i(x, y), cells, direction):
		if map == null or not map.in_bounds(cell.x, cell.y):
			continue
		var z: float = float(map.get_height(cell.x, cell.y))
		_add_tile(per_chunk, map.chunk_of(cell.x, cell.y), cell.x, cell.y, z, SITE_INSET,
				1.0 - SITE_INSET, SITE_DIRT)

## Le strade: terra battuta chiara sotto la piazza, le case e i cantieri, nello
## stile del lastricato ma senza bordo (nessun nodo per casella: finiscono nelle
## mesh dei chunk come tutto il resto).
func _append_roads(per_chunk: Dictionary) -> void:
	if life == null or map == null:
		return
	var plaza: Dictionary = life.village_info()
	var plaza_x: int = int(plaza["plaza_x"])
	var plaza_y: int = int(plaza["plaza_y"])
	for cell: Vector2i in life.road_cells():
		if not map.in_bounds(cell.x, cell.y):
			continue
		if absi(cell.x - plaza_x) <= PLAZA_RADIUS and absi(cell.y - plaza_y) <= PLAZA_RADIUS:
			continue
		var z: float = float(map.get_height(cell.x, cell.y))
		_add_tile(per_chunk, map.chunk_of(cell.x, cell.y), cell.x, cell.y, z, ROAD_INSET,
				1.0 - ROAD_INSET, ROAD_LIGHT)
		_add_tile(per_chunk, map.chunk_of(cell.x, cell.y), cell.x, cell.y, z, ROAD_INSET,
				ROAD_INSET + 0.12, ROAD_DARK)

## I luoghi sacri e maledetti vivi, nella fascia di profondità del villaggio (sotto
## le persone): un segno sobrio per ciascuno, costruito con gli stessi poligoni
## delle case.
func _append_places(per_chunk: Dictionary) -> void:
	if belief == null:
		return
	for place: Dictionary in belief.places():
		_append_place(per_chunk, place)

func _append_place(per_chunk: Dictionary, place: Dictionary) -> void:
	var x: int = int(place["x"])
	var y: int = int(place["y"])
	var ground: Variant = _ground(x, y)
	if ground == null:
		return
	var chunk: int = map.chunk_of(x, y)
	var base: Vector2 = ground
	if str(place["kind"]) == BeliefSystem.KIND_SACRED:
		_append_sacred_place(per_chunk, chunk, base)
	else:
		_append_cursed_place(per_chunk, chunk, base)

## Luogo sacro: cerchio di pietre chiare e una piccola fiamma dorata al centro.
func _append_sacred_place(per_chunk: Dictionary, chunk: int, base: Vector2) -> void:
	_append_place_stones(per_chunk, chunk, base, SACRED_STONE_LIGHT, SACRED_STONE_DARK)
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var left: Vector2 = base + Vector2(-PLACE_FLAME_WIDTH, 0.0)
	var right: Vector2 = base + Vector2(PLACE_FLAME_WIDTH, 0.0)
	var tip: Vector2 = base + Vector2(0.0, -PLACE_FLAME_HEIGHT)
	MeshPainter.push_triangle(arrays[0], arrays[1], left, right, tip, SACRED_FLAME)
	var core_left: Vector2 = base + Vector2(-PLACE_FLAME_WIDTH * 0.45, 0.0)
	var core_right: Vector2 = base + Vector2(PLACE_FLAME_WIDTH * 0.45, 0.0)
	var core_tip: Vector2 = base + Vector2(0.0, -PLACE_FLAME_HEIGHT * 0.6)
	MeshPainter.push_triangle(arrays[0], arrays[1], core_left, core_right, core_tip,
			SACRED_FLAME_CORE)

## Luogo maledetto: una macchia viola-grigia sul terreno e pietre scure attorno.
func _append_cursed_place(per_chunk: Dictionary, chunk: int, base: Vector2) -> void:
	var arrays: Array = _arrays_for(per_chunk, chunk)
	MeshPainter.append_ellipse(arrays[0], arrays[1], base,
			Vector2(CURSED_PATCH_X, CURSED_PATCH_Y), CURSED_GROUND)
	MeshPainter.append_ellipse(arrays[0], arrays[1], base + Vector2(3.0, 1.0),
			Vector2(CURSED_PATCH_X * 0.5, CURSED_PATCH_Y * 0.45), CURSED_GROUND_DARK)
	_append_place_stones(per_chunk, chunk, base, CURSED_STONE_LIGHT, CURSED_STONE_DARK)

## Le pietre del cerchio, disegnate da dietro in avanti perché quelle davanti
## coprano quelle dietro (sono tutte nello stesso chunk).
func _append_place_stones(per_chunk: Dictionary, chunk: int, base: Vector2,
		light: Color, dark: Color) -> void:
	var feet: Array[Vector2] = []
	for stone: int in range(PLACE_RING_STONES):
		var angle: float = TAU * float(stone) / float(PLACE_RING_STONES)
		feet.append(base + Vector2(cos(angle) * PLACE_RING_SIDE,
				sin(angle) * PLACE_RING_SIDE * PLACE_RING_FLATTEN))
	feet.sort_custom(_stone_before)
	for index: int in range(feet.size()):
		var height: float = PLACE_STONE_MIN_HEIGHT \
				+ PLACE_STONE_HEIGHT_STEP * float(index % 3)
		_append_stone(per_chunk, chunk, feet[index], height, light, dark)

## Ordine delle pietre: prima quelle più in alto sullo schermo (dietro), a parità
## prima quella più a sinistra.
func _stone_before(a: Vector2, b: Vector2) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x

## Una pietra in piedi: due metà, chiara a sinistra e scura a destra.
func _append_stone(per_chunk: Dictionary, chunk: int, foot: Vector2, height: float,
		light: Color, dark: Color) -> void:
	var arrays: Array = _arrays_for(per_chunk, chunk)
	var left: Vector2 = foot + Vector2(-PLACE_STONE_WIDTH, 0.0)
	var right: Vector2 = foot + Vector2(PLACE_STONE_WIDTH, 0.0)
	var tip: Vector2 = foot + Vector2(0.0, -height)
	MeshPainter.push_triangle(arrays[0], arrays[1], left, foot, tip, light)
	MeshPainter.push_triangle(arrays[0], arrays[1], foot, right, tip, dark)
