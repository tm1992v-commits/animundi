# SPDX-License-Identifier: AGPL-3.0-or-later
class_name PeopleRenderer
extends Node2D
## Disegna le persone del villaggio come figurine geometriche nello stile
## dell'esempio: ombra a terra, corpo del colore dell'azione, testa color pelle.
## Bambini più piccoli, anziani un po' più chiari e più bassi, dondolio quando
## camminano (animazione da codice, con la fase presa da un hash puro dell'id).
##
## Nessun nodo per persona: un solo disegno per gruppo. I gruppi sono i chunk
## (`DepthOrder`: terreno, villaggio, persone), così l'ordine di profondità è
## quello del terreno e una persona dietro una collina non passa davanti.
## Dentro il gruppo le persone si disegnano dalla più lontana alla più vicina.
##
## Si disegnano solo le persone dentro lo schermo; le posizioni si leggono dai
## dati della simulazione e si inseguono con un'interpolazione morbida, così fra
## un tick e l'altro il passo non scatta. Non si crea e non si modifica niente
## nella simulazione: quello che si legge è solo letto.

## Figura (unità dell'esempio di stile ridotte al nostro quadretto): ombra,
## corpo e testa.
const BODY_HEIGHT: float = 9.5
const BODY_HALF: float = 2.5
const BODY_SHOULDER_HALF: float = 2.0
const HEAD_RADIUS: float = 2.5
const HEAD_CENTER_Y: float = -12.0
const SHADOW_CENTER: Vector2 = Vector2(2.6, 0.0)
const SHADOW_RADII: Vector2 = Vector2(4.2, 1.5)
const SHADOW_COLOR: Color = Color(0.16, 0.26, 0.14, 0.55)
const SHADOW_SEGMENTS: int = 8
const SKIN: Color = Color("#FFE0B8")   # 255, 224, 184
const SKIN_LIGHT: Color = Color(1.0, 1.0, 1.0)

## Bambini e anziani: misura e chiarezza.
const CHILD_AGE: int = 8
const ELDER_AGE: int = 60
const CHILD_SCALE: float = 0.68
const ELDER_SCALE: float = 0.94
const ELDER_LIGHTNESS: float = 0.3

## Colori del corpo per azione, nello stesso ordine di `LifePopulation.ACTION_*`
## (dall'esempio di stile: rosso, blu, giallo, viola, poi due tinte nostre).
const ACTION_COLORS: Array[Color] = [
	Color("#8C93A8"),   # none: fermo, grigio-azzurro
	Color("#D1495B"),   # eat: rosso
	Color("#4070C8"),   # collect: blu
	Color("#E8B43C"),   # sleep: giallo
	Color("#7850A0"),   # socialize: viola
	Color("#6E8B4A"),   # idle: verde oliva
]

## Dondolio del passo: ampiezza in pixel, velocità in radianti al secondo.
const WALK_BOB: float = 0.9
const WALK_SWAY: float = 0.45
const WALK_SPEED: float = 9.0
## Sali dell'hash per la fase di ogni persona.
const SALT_WALK_PHASE: int = 41

## Interpolazione morbida: quanto in fretta la figura raggiunge la casella vera
## (1/s) e oltre quanti passi si salta direttamente (alle velocità alte).
const SMOOTHING: float = 14.0
const SNAP_CELLS: float = 2.5
## Margine (pixel) attorno allo schermo entro cui una persona si disegna lo
## stesso: una figura alta non deve sparire appena esce.
const VISIBLE_MARGIN: float = 24.0

## Evidenziazione: anello ai piedi e freccia sopra la testa.
const SELECT_COLOR: Color = Color("#FFD973")
const SELECT_RING_RADII: Vector2 = Vector2(6.5, 2.4)
const SELECT_RING_WIDTH: float = 1.4
const SELECT_ARROW_HALF: float = 3.2
const SELECT_ARROW_HEIGHT: float = 5.0
const SELECT_ARROW_GAP: float = 3.0

## Dati della vita da disegnare (solo lettura).
var life: LifeSystem = null
## Terreno: serve all'altezza delle caselle e alla divisione in chunk (solo letto).
var terrain: TerrainSystem = null
## Orologio: serve solo all'età mostrata (bambini e anziani).
var clock: WorldClock = null
## Camera: se c'è, si disegnano solo le persone dentro lo schermo.
var camera: Camera2D = null
## Persona scelta (evidenziata); -1 = nessuna.
var selected_id: int = -1
## Vero se si limitano le persone a quelle dentro lo schermo (i test lo spengono).
var cull_to_screen: bool = true

## Quante persone sono state disegnate nell'ultimo fotogramma.
var drawn_last_frame: int = 0
## Tempo speso l'ultimo fotogramma a preparare i gruppi e a disegnarli (µs):
## servono alla misura delle prestazioni, non al gioco.
var update_usec_last_frame: int = 0
var draw_usec_total: int = 0
var draw_samples: int = 0

var _layers: Array[PersonLayer] = []
## Posizione mostrata (in caselle, anche frazionaria) di ogni persona.
var _shown_x: PackedFloat32Array = PackedFloat32Array()
var _shown_y: PackedFloat32Array = PackedFloat32Array()
## Fase del dondolio di ogni persona (radianti).
var _walk_phase: PackedFloat32Array = PackedFloat32Array()

## Un gruppo di persone dello stesso chunk: un solo `_draw` per tutte.
class PersonLayer:
	extends Node2D
	## Punto ai piedi di ogni figura, colori, misura, dondolio e scelta.
	var positions: PackedVector2Array = PackedVector2Array()
	var bodies: PackedColorArray = PackedColorArray()
	var skins: PackedColorArray = PackedColorArray()
	var sizes: PackedFloat32Array = PackedFloat32Array()
	var bobs: PackedVector2Array = PackedVector2Array()
	var selected: PackedByteArray = PackedByteArray()
	var depths: PackedFloat32Array = PackedFloat32Array()
	## Chi misura il tempo del disegno (facoltativo).
	var owner_renderer: PeopleRenderer = null

	func clear() -> void:
		positions.clear()
		bodies.clear()
		skins.clear()
		sizes.clear()
		bobs.clear()
		selected.clear()
		depths.clear()

	func is_empty() -> bool:
		return positions.is_empty()

	## Ordina dal più lontano al più vicino (x + y crescente): chi sta davanti si
	## disegna dopo e copre chi sta dietro.
	func sort_by_depth() -> void:
		var index: int = 1
		while index < depths.size():
			var step: int = index
			while step > 0 and depths[step - 1] > depths[step]:
				_swap(step - 1, step)
				step -= 1
			index += 1

	func _swap(a: int, b: int) -> void:
		var depth: float = depths[a]
		depths[a] = depths[b]
		depths[b] = depth
		var position: Vector2 = positions[a]
		positions[a] = positions[b]
		positions[b] = position
		var body: Color = bodies[a]
		bodies[a] = bodies[b]
		bodies[b] = body
		var skin: Color = skins[a]
		skins[a] = skins[b]
		skins[b] = skin
		var size: float = sizes[a]
		sizes[a] = sizes[b]
		sizes[b] = size
		var bob: Vector2 = bobs[a]
		bobs[a] = bobs[b]
		bobs[b] = bob
		var chosen: int = selected[a]
		selected[a] = selected[b]
		selected[b] = chosen

	func _draw() -> void:
		var started: int = Time.get_ticks_usec()
		for index: int in range(positions.size()):
			var feet: Vector2 = positions[index]
			var scale: float = sizes[index]
			var at: Vector2 = feet + bobs[index]
			_draw_ellipse(feet + SHADOW_CENTER * scale, SHADOW_RADII * scale, SHADOW_COLOR)
			_draw_body(at, scale, bodies[index])
			draw_circle(at + Vector2(0.0, HEAD_CENTER_Y * scale), HEAD_RADIUS * scale,
					skins[index])
			if selected[index] != 0:
				_draw_selection(at, scale)
		if owner_renderer != null:
			owner_renderer.note_draw_time(Time.get_ticks_usec() - started)

	## Corpo a trapezio (spalle un po' più strette dei fianchi) come l'esempio.
	func _draw_body(at: Vector2, scale: float, color: Color) -> void:
		var half: float = BODY_HALF * scale
		var shoulder: float = BODY_SHOULDER_HALF * scale
		var top: float = at.y - BODY_HEIGHT * scale
		var shape: PackedVector2Array = PackedVector2Array([
			Vector2(at.x - shoulder, top),
			Vector2(at.x + shoulder, top),
			Vector2(at.x + half, at.y),
			Vector2(at.x - half, at.y),
		])
		draw_colored_polygon(shape, color)

	func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in range(SHADOW_SEGMENTS):
			var angle: float = TAU * float(step) / float(SHADOW_SEGMENTS)
			points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
		draw_colored_polygon(points, color)

	## Anello ai piedi e freccia che dondola sopra la testa: la persona scelta si
	## trova subito anche in mezzo alla folla.
	func _draw_selection(at: Vector2, scale: float) -> void:
		var ring: PackedVector2Array = PackedVector2Array()
		for step: int in range(SHADOW_SEGMENTS + 1):
			var angle: float = TAU * float(step) / float(SHADOW_SEGMENTS)
			ring.append(at + Vector2(cos(angle) * SELECT_RING_RADII.x * scale,
					sin(angle) * SELECT_RING_RADII.y * scale))
		draw_polyline(ring, SELECT_COLOR, SELECT_RING_WIDTH)
		var tip_y: float = at.y - (BODY_HEIGHT + HEAD_RADIUS * 2.0 + SELECT_ARROW_GAP) * scale
		var arrow: PackedVector2Array = PackedVector2Array([
			Vector2(at.x, tip_y + SELECT_ARROW_HEIGHT * scale),
			Vector2(at.x - SELECT_ARROW_HALF * scale, tip_y),
			Vector2(at.x + SELECT_ARROW_HALF * scale, tip_y),
		])
		draw_colored_polygon(arrow, SELECT_COLOR)

func _ready() -> void:
	_build_layers()

func _process(delta: float) -> void:
	update_people(delta)

## Costruisce un gruppo (nodo) per ogni chunk, con lo `z_index` delle persone.
func _build_layers() -> void:
	for layer: PersonLayer in _layers:
		layer.free()
	_layers.clear()
	if terrain == null or terrain.map == null:
		return
	var per_side: int = terrain.map.chunks_per_side()
	for chunk: int in range(terrain.map.chunk_count()):
		var layer: PersonLayer = PersonLayer.new()
		layer.z_index = DepthOrder.z_for(chunk, per_side, DepthOrder.PEOPLE)
		layer.owner_renderer = self
		add_child(layer)
		_layers.append(layer)

## Aggancia i dati da disegnare (il terreno serve anche all'altezza e ai chunk).
func setup(life_system: LifeSystem, terrain_system: TerrainSystem,
		world_clock: WorldClock) -> void:
	life = life_system
	terrain = terrain_system
	clock = world_clock
	_shown_x = PackedFloat32Array()
	_shown_y = PackedFloat32Array()
	_walk_phase = PackedFloat32Array()
	_build_layers()

## Sceglie la persona da evidenziare; un id che non esiste toglie la scelta.
func select(id: int) -> void:
	selected_id = id if life != null and life.population.exists(id) else -1

## Sceglie la persona da evidenziare solo se è ancora viva.
func select_alive(id: int) -> void:
	selected_id = id if life != null and life.population.is_alive(id) else -1

## Posizione mostrata (in caselle, anche frazionaria) della persona `id`: è
## quella disegnata, interpolata fra un tick e l'altro. (-1, -1) se l'id non
## esiste; serve alla camera che segue una persona.
func shown_cell(id: int) -> Vector2:
	if id < 0 or id >= _shown_x.size():
		return Vector2(-1.0, -1.0)
	return Vector2(_shown_x[id], _shown_y[id])

## Punto ai piedi della persona `id` in coordinate del mondo: è lo stesso che si
## disegna, quindi la camera che la segue punta sempre sulla figurina. (-1, -1)
## se l'id non esiste.
func shown_screen_position(id: int) -> Vector2:
	if id < 0 or id >= _shown_x.size() or terrain == null or terrain.map == null:
		return Vector2(-1.0, -1.0)
	return _screen_point(terrain.map, _shown_x[id], _shown_y[id])

## Punto sullo schermo (coordinate del mondo) di una casella frazionaria, alla
## quota della casella più vicina.
func _screen_point(map: TerrainMap, cell_x_float: float, cell_y_float: float) -> Vector2:
	var cell_x: int = clampi(roundi(cell_x_float), 0, map.size - 1)
	var cell_y: int = clampi(roundi(cell_y_float), 0, map.size - 1)
	return Iso.tile_to_screen(cell_x_float + Iso.CELL_CENTER, cell_y_float + Iso.CELL_CENTER,
			float(map.get_height(cell_x, cell_y)))

## Fotografia di quello che è stato disegnato: un dizionario per persona, con il
## chunk in cui è finita, il punto ai piedi, i colori, la misura e la scelta.
## Serve ai test e alle misure; il gioco non la chiama.
func entries_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for chunk: int in range(_layers.size()):
		var layer: PersonLayer = _layers[chunk]
		for index: int in range(layer.positions.size()):
			result.append({
				"chunk": chunk,
				"x": layer.positions[index].x,
				"y": layer.positions[index].y,
				"body": layer.bodies[index],
				"skin": layer.skins[index],
				"size": layer.sizes[index],
				"selected": layer.selected[index] != 0,
				"depth": layer.depths[index],
			})
	return result

## Rilegge le posizioni e riempie i gruppi. `delta` è il tempo reale trascorso,
## usato solo per l'interpolazione morbida e per il dondolio.
func update_people(delta: float) -> void:
	update_usec_last_frame = 0
	drawn_last_frame = 0
	if life == null or terrain == null or terrain.map == null:
		for layer: PersonLayer in _layers:
			layer.clear()
		return
	var started: int = Time.get_ticks_usec()
	var map: TerrainMap = terrain.map
	var population: LifePopulation = life.population
	_ensure_capacity(population.count())
	for layer: PersonLayer in _layers:
		layer.clear()
	var ids: PackedInt32Array = life.alive_ids()
	var tick: int = 0 if clock == null else clock.tick
	var visible: Rect2 = _visible_rect()
	var cull: bool = cull_to_screen and visible.size.x > 0.0
	var grown: Rect2 = visible.grow(VISIBLE_MARGIN) if cull else visible
	for id: int in ids:
		var goal: Vector2 = Vector2(float(population.pos_x[id]), float(population.pos_y[id]))
		var shown: Vector2 = _smooth_position(id, goal, delta)
		# Dondolio solo mentre la figura si muove davvero: con il mondo fermo le
		# persone stanno ferme e una foto è identica alla successiva.
		var walking: bool = population.target_x[id] >= 0 \
				and shown.distance_squared_to(goal) > 0.0001
		var phase: float = _walk_phase[id]
		if walking and delta > 0.0:
			phase = fmod(phase + delta * WALK_SPEED, TAU)
			_walk_phase[id] = phase
		var cell_x: int = clampi(roundi(shown.x), 0, map.size - 1)
		var cell_y: int = clampi(roundi(shown.y), 0, map.size - 1)
		var point: Vector2 = _screen_point(map, shown.x, shown.y)
		if cull and not grown.has_point(point):
			continue
		var chunk: int = map.chunk_of(cell_x, cell_y)
		if chunk < 0 or chunk >= _layers.size():
			continue
		var layer: PersonLayer = _layers[chunk]
		var age: int = population.age_years(id, tick)
		var scale: float = 1.0
		var skin: Color = SKIN
		if age < CHILD_AGE:
			scale = CHILD_SCALE
		elif age >= ELDER_AGE:
			scale = ELDER_SCALE
			skin = SKIN.lerp(SKIN_LIGHT, ELDER_LIGHTNESS)
		var action_id: int = clampi(int(population.action[id]), 0, ACTION_COLORS.size() - 1)
		var bob: Vector2 = Vector2.ZERO
		if walking:
			bob = Vector2(sin(phase * 0.5) * WALK_SWAY, -absf(sin(phase)) * WALK_BOB) * scale
		layer.positions.append(point)
		layer.bodies.append(ACTION_COLORS[action_id])
		layer.skins.append(skin)
		layer.sizes.append(scale)
		layer.bobs.append(bob)
		layer.selected.append(1 if id == selected_id else 0)
		layer.depths.append(DepthOrder.depth_key(shown.x, shown.y))
		drawn_last_frame += 1
	for layer: PersonLayer in _layers:
		layer.sort_by_depth()
		layer.queue_redraw()
	update_usec_last_frame = Time.get_ticks_usec() - started

## Posizione mostrata della persona `id`, inseguendo `goal` con un passo morbido
## (e saltando direttamente se la distanza è troppa, come alle velocità alte).
func _smooth_position(id: int, goal: Vector2, delta: float) -> Vector2:
	var shown: Vector2 = Vector2(_shown_x[id], _shown_y[id])
	if delta <= 0.0 or shown.is_equal_approx(goal):
		shown = goal
	elif shown.distance_to(goal) > SNAP_CELLS:
		shown = goal
	else:
		shown = shown.lerp(goal, 1.0 - exp(-SMOOTHING * delta))
	_shown_x[id] = shown.x
	_shown_y[id] = shown.y
	return shown

## Fa crescere le tabelle delle posizioni mostrate quando nasce una persona.
func _ensure_capacity(total: int) -> void:
	if _shown_x.size() >= total:
		return
	var missing: int = total - _shown_x.size()
	for _step: int in range(missing):
		var id: int = _shown_x.size()
		var start_x: float = 0.0
		var start_y: float = 0.0
		if life != null and life.population.exists(id):
			start_x = float(life.population.pos_x[id])
			start_y = float(life.population.pos_y[id])
		_shown_x.append(start_x)
		_shown_y.append(start_y)
		_walk_phase.append(TAU * TerrainPalette.hash01(id, 0, SALT_WALK_PHASE))

## Rettangolo del mondo che la camera sta guardando; vuoto se non c'è camera.
func _visible_rect() -> Rect2:
	if camera == null:
		return Rect2()
	var view: Vector2 = camera.get_viewport_rect().size
	var zoom: Vector2 = camera.zoom
	if zoom.x <= 0.0 or zoom.y <= 0.0:
		return Rect2()
	var size: Vector2 = Vector2(view.x / zoom.x, view.y / zoom.y)
	return Rect2(camera.get_screen_center_position() - size * 0.5, size)

## Somma il tempo speso a disegnare un gruppo (per la misura delle prestazioni).
func note_draw_time(usec: int) -> void:
	draw_usec_total += usec
	draw_samples += 1
