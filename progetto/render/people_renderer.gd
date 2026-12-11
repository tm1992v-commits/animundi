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

## Effetti dei poteri divini: durata in secondi di tempo reale (si vedono anche
## col mondo in pausa) e tipi, uno per evento `divine_*` del registro.
const EFFECT_SECONDS: float = 1.5
const EFFECT_HEAL: int = 0
const EFFECT_HARM: int = 1
const EFFECT_KILL: int = 2
const EFFECT_NONE: int = -1
## Nomi degli eventi del registro che accendono un effetto.
const EVENT_HEAL: String = "divine_heal"
const EVENT_HARM: String = "divine_harm"
const EVENT_KILL: String = "divine_kill"

## Guarisci: alone verde-dorato che pulsa attorno alla figurina, con scintille
## che salgono.
const HEAL_COLOR: Color = Color("#8FE06A")
const HEAL_GOLD: Color = Color("#FFE070")
const HEAL_SEGMENTS: int = 12
const HEAL_RING_RADII: Vector2 = Vector2(7.0, 3.0)
const HEAL_RING_CENTRE_Y: float = -6.0
const HEAL_GROWTH: float = 0.8
const HEAL_PULSES: float = 2.5
const HEAL_RING_WIDTH: float = 1.4
const HEAL_HALO_ALPHA: float = 0.30
const HEAL_SPARKS: int = 5
const HEAL_SPARK_RISE: float = 17.0
const HEAL_SPARK_SPREAD: float = 11.0
const HEAL_SPARK_HALF: float = 1.1
const HEAL_SPARK_HEIGHT: float = 2.4
const HEAL_SPARK_ALPHA: float = 0.9

## Ferisci: lampo rosso e figurina che trema un attimo.
const HARM_COLOR: Color = Color("#E23A3A")
const HARM_SEGMENTS: int = 10
const HARM_RADII: Vector2 = Vector2(3.8, 7.2)
const HARM_CENTRE_Y: float = -7.0
const HARM_FLASH_SECONDS: float = 0.7
const HARM_FLASH_ALPHA: float = 0.55
const SHAKE_SECONDS: float = 0.9
const SHAKE_SPEED: float = 46.0
const SHAKE_WIDTH: float = 1.6

## Elimina: lampo bianco-grigio e figurina che sfuma via.
const KILL_COLOR: Color = Color("#EDEDF2")
const KILL_RADII: Vector2 = Vector2(4.6, 8.8)
const KILL_CENTRE_Y: float = -7.8
const KILL_FLASH_SECONDS: float = 0.45
const KILL_FLASH_ALPHA: float = 0.60
const KILL_FADE_SECONDS: float = 1.1
## Sali dell'hash per la posizione delle scintille.
const SALT_SPARK_X: int = 71
const SALT_SPARK_PHASE: int = 72

## Dati della vita da disegnare (solo lettura).
var life: LifeSystem = null
## Terreno: serve all'altezza delle caselle e alla divisione in chunk (solo letto).
var terrain: TerrainSystem = null
## Orologio: serve solo all'età mostrata (bambini e anziani).
var clock: WorldClock = null
## Camera: se c'è, si disegnano solo le persone dentro lo schermo.
var camera: Camera2D = null
## Registro degli eventi del mondo: serve solo a leggere i poteri divini nuovi
## (`divine_heal`, `divine_harm`, `divine_kill`) e accenderne l'effetto. Nessuno
## chiama il disegno dall'interfaccia: l'effetto parte anche per comandi
## arrivati da altrove.
var events: EventLog = null
## Persona scelta (evidenziata); -1 = nessuna.
var selected_id: int = -1
## Vero se si limitano le persone a quelle dentro lo schermo (i test lo spengono).
var cull_to_screen: bool = true

## Quante persone sono state disegnate nell'ultimo fotogramma.
var drawn_last_frame: int = 0
## Quanti effetti di poteri sono stati disegnati nell'ultimo fotogramma.
var drawn_effects_last_frame: int = 0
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
## Effetti accesi, uno per persona colpita: tipo, tempo trascorso, punto ai
## piedi, misura e colori della figurina al momento del potere.
var _effects: Dictionary = {}
## Ultimo evento del registro già letto.
var _last_event_id: int = -1
## Strato che disegna gli effetti sopra le figurine.
var _fx_layer: FxLayer = null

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
		draw_colored_polygon(PeopleRenderer.body_points(at, scale), color)

	func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
		draw_colored_polygon(PeopleRenderer.ellipse_points(center, radii, SHADOW_SEGMENTS),
				color)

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

## Strato degli effetti dei poteri divini: un solo nodo, disegnato sopra tutte le
## figurine. Un lampo di un secondo e mezzo che passa sopra una figura più vicina
## non dà fastidio; in cambio l'effetto si vede sempre, anche per una persona
## ormai morta, che non sta più in nessun gruppo di chunk.
class FxLayer:
	extends Node2D
	## Effetti da disegnare in questo fotogramma.
	var entries: Array[Dictionary] = []

	func clear() -> void:
		entries.clear()

	func is_empty() -> bool:
		return entries.is_empty()

	func _draw() -> void:
		for entry: Dictionary in entries:
			var at: Vector2 = entry["point"]
			var scale: float = float(entry["scale"])
			var progress: float = float(entry["progress"])
			match int(entry["kind"]):
				PeopleRenderer.EFFECT_HEAL:
					_draw_heal(at, scale, progress, int(entry["id"]))
				PeopleRenderer.EFFECT_HARM:
					_draw_harm(at, scale, progress)
				PeopleRenderer.EFFECT_KILL:
					_draw_kill(at, scale, progress, entry["body"] as Color,
							entry["skin"] as Color)

	## Guarisci: alone verde-dorato che pulsa, anello dorato che si allarga e
	## scintille che salgono attorno alla figurina.
	func _draw_heal(at: Vector2, scale: float, progress: float, id: int) -> void:
		var fade: float = 1.0 - progress
		var pulse: float = 0.5 + 0.5 * sin(progress * TAU * PeopleRenderer.HEAL_PULSES)
		var centre: Vector2 = at + Vector2(0.0, PeopleRenderer.HEAL_RING_CENTRE_Y * scale)
		var radii: Vector2 = PeopleRenderer.HEAL_RING_RADII * scale \
				* (1.0 + PeopleRenderer.HEAL_GROWTH * progress)
		var shape: PackedVector2Array = PeopleRenderer.ellipse_points(centre, radii,
				PeopleRenderer.HEAL_SEGMENTS)
		draw_colored_polygon(shape, _alpha(PeopleRenderer.HEAL_COLOR,
				PeopleRenderer.HEAL_HALO_ALPHA * fade * (0.5 + pulse)))
		draw_polyline(_closed(shape), _alpha(PeopleRenderer.HEAL_GOLD,
				fade * (0.4 + 0.6 * pulse)), PeopleRenderer.HEAL_RING_WIDTH * scale)
		for index: int in range(PeopleRenderer.HEAL_SPARKS):
			# Ogni scintilla parte in un momento suo e sale sempre più su.
			var shift: float = float(index) / float(PeopleRenderer.HEAL_SPARKS)
			var climb: float = fmod(progress * 1.6 + shift, 1.0)
			var x: float = (TerrainPalette.hash01(id, index, SALT_SPARK_X) - 0.5) \
					* PeopleRenderer.HEAL_SPARK_SPREAD * scale
			var base: Vector2 = at + Vector2(x,
					-PeopleRenderer.HEAL_SPARK_RISE * climb * scale)
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(-PeopleRenderer.HEAL_SPARK_HALF * scale, 0.0),
				base + Vector2(PeopleRenderer.HEAL_SPARK_HALF * scale, 0.0),
				base + Vector2(0.0, -PeopleRenderer.HEAL_SPARK_HEIGHT * scale),
			]), _alpha(PeopleRenderer.HEAL_GOLD, PeopleRenderer.HEAL_SPARK_ALPHA * fade))

	## Ferisci: lampo rosso sopra la figurina che si spegne in mezzo secondo.
	func _draw_harm(at: Vector2, scale: float, progress: float) -> void:
		var elapsed: float = progress * PeopleRenderer.EFFECT_SECONDS
		var flash: float = 1.0 - clampf(elapsed / PeopleRenderer.HARM_FLASH_SECONDS, 0.0, 1.0)
		if flash <= 0.0:
			return
		var centre: Vector2 = at + Vector2(0.0, PeopleRenderer.HARM_CENTRE_Y * scale)
		var radii: Vector2 = PeopleRenderer.HARM_RADII * scale * (1.0 + 0.5 * (1.0 - flash))
		var shape: PackedVector2Array = PeopleRenderer.ellipse_points(centre, radii,
				PeopleRenderer.HARM_SEGMENTS)
		draw_colored_polygon(shape, _alpha(PeopleRenderer.HARM_COLOR,
				PeopleRenderer.HARM_FLASH_ALPHA * flash))
		draw_polyline(_closed(shape), _alpha(PeopleRenderer.HARM_COLOR, flash),
				PeopleRenderer.HEAL_RING_WIDTH * scale)

	## Elimina: lampo bianco-grigio e figurina che sfuma via.
	func _draw_kill(at: Vector2, scale: float, progress: float, body: Color,
			skin: Color) -> void:
		var elapsed: float = progress * PeopleRenderer.EFFECT_SECONDS
		var flash: float = 1.0 - clampf(elapsed / PeopleRenderer.KILL_FLASH_SECONDS, 0.0, 1.0)
		if flash > 0.0:
			var centre: Vector2 = at + Vector2(0.0, PeopleRenderer.KILL_CENTRE_Y * scale)
			var radii: Vector2 = PeopleRenderer.KILL_RADII * scale * (1.0 + 0.6 * (1.0 - flash))
			draw_colored_polygon(PeopleRenderer.ellipse_points(centre, radii,
					PeopleRenderer.HEAL_SEGMENTS),
					_alpha(PeopleRenderer.KILL_COLOR, PeopleRenderer.KILL_FLASH_ALPHA * flash))
		var fade: float = 1.0 - clampf(elapsed / PeopleRenderer.KILL_FADE_SECONDS, 0.0, 1.0)
		if fade > 0.0:
			_draw_figure(at, scale, body, skin, fade)

	## La figurina come la disegna il gruppo delle persone, ma trasparente: serve
	## a farla sfumare via quando muore.
	func _draw_figure(at: Vector2, scale: float, body: Color, skin: Color,
			alpha: float) -> void:
		draw_colored_polygon(PeopleRenderer.ellipse_points(at + SHADOW_CENTER * scale,
				SHADOW_RADII * scale, SHADOW_SEGMENTS),
				_alpha(SHADOW_COLOR, SHADOW_COLOR.a * alpha))
		draw_colored_polygon(PeopleRenderer.body_points(at, scale), _alpha(body, alpha))
		draw_circle(at + Vector2(0.0, HEAD_CENTER_Y * scale), HEAD_RADIUS * scale,
				_alpha(skin, alpha))

	## Lo stesso colore con un'altra trasparenza.
	static func _alpha(color: Color, alpha: float) -> Color:
		return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))

	## Gli stessi vertici con il primo in fondo: una linea chiusa.
	static func _closed(points: PackedVector2Array) -> PackedVector2Array:
		if points.is_empty():
			return points
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		return closed

## Vertici del corpo a trapezio di una figurina: spalle un po' più strette dei
## fianchi, come nell'esempio di stile. Serve alle persone e agli effetti.
static func body_points(at: Vector2, scale: float) -> PackedVector2Array:
	var half: float = BODY_HALF * scale
	var shoulder: float = BODY_SHOULDER_HALF * scale
	var top: float = at.y - BODY_HEIGHT * scale
	return PackedVector2Array([
		Vector2(at.x - shoulder, top),
		Vector2(at.x + shoulder, top),
		Vector2(at.x + half, at.y),
		Vector2(at.x - half, at.y),
	])

## Vertici di un'ellisse (poligono chiuso) attorno a `center`: la usano l'ombra
## a terra, gli anelli degli effetti e i lampi dei poteri.
static func ellipse_points(center: Vector2, radii: Vector2, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var total: int = maxi(segments, 3)
	for step: int in range(total):
		var angle: float = TAU * float(step) / float(total)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points

## Misura della figurina secondo l'età: bambini più piccoli, anziani un po' più
## bassi.
static func figure_scale(age: int) -> float:
	if age < CHILD_AGE:
		return CHILD_SCALE
	if age >= ELDER_AGE:
		return ELDER_SCALE
	return 1.0

## Colore della pelle secondo l'età: gli anziani un po' più chiari.
static func figure_skin(age: int) -> Color:
	if age >= ELDER_AGE:
		return SKIN.lerp(SKIN_LIGHT, ELDER_LIGHTNESS)
	return SKIN

## Effetto che accende un evento del registro; `EFFECT_NONE` se l'evento non è un
## potere divino.
static func effect_of(event_type: String) -> int:
	match event_type:
		EVENT_HEAL:
			return EFFECT_HEAL
		EVENT_HARM:
			return EFFECT_HARM
		EVENT_KILL:
			return EFFECT_KILL
	return EFFECT_NONE

func _ready() -> void:
	_build_layers()

func _process(delta: float) -> void:
	update_people(delta)

## Costruisce un gruppo (nodo) per ogni chunk, con lo `z_index` delle persone, e
## lo strato degli effetti dei poteri sopra tutti.
func _build_layers() -> void:
	for layer: PersonLayer in _layers:
		layer.free()
	_layers.clear()
	if _fx_layer != null:
		_fx_layer.free()
		_fx_layer = null
	if terrain == null or terrain.map == null:
		return
	var per_side: int = terrain.map.chunks_per_side()
	for chunk: int in range(terrain.map.chunk_count()):
		var layer: PersonLayer = PersonLayer.new()
		layer.z_index = DepthOrder.z_for(chunk, per_side, DepthOrder.PEOPLE)
		layer.owner_renderer = self
		add_child(layer)
		_layers.append(layer)
	_fx_layer = FxLayer.new()
	_fx_layer.z_index = DepthOrder.z_for(terrain.map.chunk_count() - 1, per_side,
			DepthOrder.PEOPLE) + 1
	add_child(_fx_layer)

## Aggancia i dati da disegnare (il terreno serve anche all'altezza e ai chunk).
## Con `event_log` il disegno legge i poteri divini nuovi dal registro e ne
## mostra l'effetto; senza registro, nessun effetto.
func setup(life_system: LifeSystem, terrain_system: TerrainSystem,
		world_clock: WorldClock, event_log: EventLog = null) -> void:
	life = life_system
	terrain = terrain_system
	clock = world_clock
	events = event_log
	_last_event_id = -1 if event_log == null else event_log.last_id()
	_effects.clear()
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
## chunk in cui è finita, il punto ai piedi, i colori, la misura, la scelta e lo
## scarto del dondolio (che comprende il tremolio di chi è appena stato ferito).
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
				"bob": layer.bobs[index],
				"depth": layer.depths[index],
			})
	return result

## Rilegge le posizioni e riempie i gruppi. `delta` è il tempo reale trascorso,
## usato solo per l'interpolazione morbida, per il dondolio e per gli effetti dei
## poteri (che così si vedono anche col mondo in pausa).
func update_people(delta: float) -> void:
	update_usec_last_frame = 0
	drawn_last_frame = 0
	drawn_effects_last_frame = 0
	if life == null or terrain == null or terrain.map == null:
		for layer: PersonLayer in _layers:
			layer.clear()
		_clear_effects_layer()
		return
	var started: int = Time.get_ticks_usec()
	var map: TerrainMap = terrain.map
	var population: LifePopulation = life.population
	_ensure_capacity(population.count())
	# Prima gli effetti: un potere andato a segno in questo tick deve accendersi
	# subito, e il tremolio della figura colpita si disegna già in questo giro.
	_read_events()
	_advance_effects(delta)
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
		var scale: float = figure_scale(age)
		var skin: Color = figure_skin(age)
		var action_id: int = clampi(int(population.action[id]), 0, ACTION_COLORS.size() - 1)
		var bob: Vector2 = Vector2.ZERO
		if walking:
			bob = Vector2(sin(phase * 0.5) * WALK_SWAY, -absf(sin(phase)) * WALK_BOB) * scale
		# Chi è stato appena ferito trema per un attimo.
		bob += Vector2(_shake_of(id) * scale, 0.0)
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
	_fill_effects_layer()
	update_usec_last_frame = Time.get_ticks_usec() - started

# --- effetti dei poteri ------------------------------------------------------

## Legge gli eventi `divine_*` nuovi dal registro del mondo e accende il loro
## effetto. Non è l'interfaccia a chiamare il disegno: qualsiasi comando divino,
## da dove arrivi, si vede sulla figurina.
func _read_events() -> void:
	if events == null:
		return
	var last: int = events.last_id()
	if _last_event_id < 0 or last == _last_event_id:
		_last_event_id = last
		return
	var fresh: Array[Dictionary] = events.since_id(_last_event_id)
	_last_event_id = last
	for event: Dictionary in fresh:
		var kind: int = effect_of(str(event.get("type", "")))
		if kind == EFFECT_NONE:
			continue
		_start_effect(int(event.get("subject", -1)), kind)

## Accende l'effetto `kind` sulla persona `id`. Se la persona è già morta (è il
## caso di «Elimina») la figurina resta ferma dove era: la si vede sfumare via.
func _start_effect(id: int, kind: int) -> void:
	if id < 0 or life == null or not life.population.exists(id):
		return
	var figure: Dictionary = _figure_of(id)
	if figure.is_empty():
		return
	figure["kind"] = kind
	figure["elapsed"] = 0.0
	_effects[id] = figure

## Punto ai piedi, misura e colori della figurina `id`, come si vede adesso
## (posizione mostrata, non quella della casella).
func _figure_of(id: int) -> Dictionary:
	if terrain == null or terrain.map == null or life == null:
		return {}
	var population: LifePopulation = life.population
	var shown_x: float = float(population.pos_x[id])
	var shown_y: float = float(population.pos_y[id])
	if id < _shown_x.size():
		shown_x = _shown_x[id]
		shown_y = _shown_y[id]
	var age: int = population.age_years(id, 0 if clock == null else clock.tick)
	var action_id: int = clampi(int(population.action[id]), 0, ACTION_COLORS.size() - 1)
	return {
		"point": _screen_point(terrain.map, shown_x, shown_y),
		"scale": figure_scale(age),
		"skin": figure_skin(age),
		"body": ACTION_COLORS[action_id],
	}

## Fa passare il tempo degli effetti: chi ha finito si spegne, chi è ancora vivo
## segue la propria figurina (un morto resta dove era).
func _advance_effects(delta: float) -> void:
	if _effects.is_empty():
		return
	var finished: PackedInt32Array = PackedInt32Array()
	for id: int in _effects.keys():
		var effect: Dictionary = _effects[id]
		var elapsed: float = float(effect["elapsed"]) + maxf(delta, 0.0)
		if elapsed >= EFFECT_SECONDS:
			finished.append(id)
			continue
		effect["elapsed"] = elapsed
		if id < _shown_x.size() and life != null and life.population.is_alive(id):
			effect["point"] = _screen_point(terrain.map, _shown_x[id], _shown_y[id])
	for id: int in finished:
		_effects.erase(id)

## Scarto orizzontale del tremolio della persona `id` (0 se non trema).
func _shake_of(id: int) -> float:
	if not _effects.has(id):
		return 0.0
	var effect: Dictionary = _effects[id]
	if int(effect["kind"]) != EFFECT_HARM:
		return 0.0
	var elapsed: float = float(effect["elapsed"])
	if elapsed >= SHAKE_SECONDS:
		return 0.0
	return sin(elapsed * SHAKE_SPEED) * SHAKE_WIDTH * (1.0 - elapsed / SHAKE_SECONDS)

## Passa allo strato degli effetti quello che c'è da disegnare questo fotogramma.
func _fill_effects_layer() -> void:
	if _fx_layer == null:
		return
	_fx_layer.clear()
	for id: int in _effects.keys():
		var effect: Dictionary = _effects[id]
		_fx_layer.entries.append({
			"id": id,
			"kind": int(effect["kind"]),
			"progress": clampf(float(effect["elapsed"]) / EFFECT_SECONDS, 0.0, 1.0),
			"point": effect["point"],
			"scale": float(effect["scale"]),
			"body": effect["body"],
			"skin": effect["skin"],
		})
	drawn_effects_last_frame = _fx_layer.entries.size()
	_fx_layer.queue_redraw()

func _clear_effects_layer() -> void:
	if _fx_layer == null:
		return
	_fx_layer.clear()
	_fx_layer.queue_redraw()

## Effetti accesi in questo momento, uno per persona colpita: tipo, tempo
## trascorso (0-1), punto ai piedi e misura. Serve ai test e a chi vuole leggere
## cosa si sta vedendo senza guardare.
func effect_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: int in _effects.keys():
		var effect: Dictionary = _effects[id]
		result.append({
			"id": id,
			"kind": int(effect["kind"]),
			"progress": clampf(float(effect["elapsed"]) / EFFECT_SECONDS, 0.0, 1.0),
			"point": effect["point"],
			"scale": float(effect["scale"]),
		})
	return result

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
