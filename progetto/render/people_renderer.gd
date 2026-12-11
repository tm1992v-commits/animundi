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
## dati della simulazione e le insegue `SmoothMotion`, che fra un tick e l'altro
## mette la figura a metà strada fra la casella da cui è partita e quella dove
## arriva (salite comprese): il passo non scatta più. Non si crea e non si
## modifica niente nella simulazione: quello che si legge è solo letto.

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
## (dall'esempio di stile: rosso, blu, giallo, viola, poi tinte nostre).
const ACTION_COLORS: Array[Color] = [
	Color("#8C93A8"),   # none: fermo, grigio-azzurro
	Color("#D1495B"),   # eat: rosso
	Color("#4070C8"),   # collect: blu
	Color("#E8B43C"),   # sleep: giallo
	Color("#7850A0"),   # socialize: viola
	Color("#6E8B4A"),   # idle: verde oliva
	Color("#9A5B2A"),   # chop: marrone legno
	Color("#4F7FA8"),   # build: azzurro da cantiere
]

## Attrezzo in mano: niente, ascia, martello, cesto, ciocco sulle spalle. Un solo
## disegno per figura (nessun nodo per persona), scelto dall'azione.
const TOOL_NONE: int = 0
const TOOL_AXE: int = 1
const TOOL_HAMMER: int = 2
const TOOL_BASKET: int = 3
const TOOL_LOG: int = 4
## Attrezzo che si vede per ogni azione (`LifePopulation.ACTION_*`): la legna in
## spalla vince sull'ascia, perché è quello che si sta facendo adesso.
const ACTION_TOOLS: PackedInt32Array = [
	TOOL_NONE, TOOL_NONE, TOOL_BASKET, TOOL_NONE, TOOL_NONE, TOOL_NONE, TOOL_AXE, TOOL_HAMMER,
]

## Colori degli attrezzi: manico di legno, testa di ferro, vimini del cesto.
const TOOL_WOOD_COLOR: Color = Color("#7A5230")
const TOOL_IRON_COLOR: Color = Color("#4A4E58")
const TOOL_BASKET_COLOR: Color = Color("#C9A45C")
const LOG_COLOR: Color = Color("#8A5A2E")
const LOG_BARK_COLOR: Color = Color("#6B4422")
## «zzz» di chi dorme fuori casa: colore chiaro, si legge anche di notte.
const SLEEP_COLOR: Color = Color("#E8ECF7")
## Velocità (radianti al secondo reale) del colpo d'ascia e di martello.
const TOOL_SWING_SPEED: float = 7.0

## Dondolio del passo: ampiezza in pixel, velocità in radianti al secondo.
const WALK_BOB: float = 0.9
const WALK_SWAY: float = 0.45
const WALK_SPEED: float = 9.0
## Sali dell'hash per la fase di ogni persona.
const SALT_WALK_PHASE: int = 41
const SALT_TOOL_PHASE: int = 42

## Quanti tick al secondo vale il mondo quando non c'è un `SimulationRunner` da
## leggere (prove di disegno): 1x, un tick ogni secondo reale.
const DEFAULT_TICKS_PER_SECOND: int = 1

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

## Effetti dei poteri divini. Le misure sono in **pixel dello schermo**, non in
## unità del mondo: l'effetto deve essere grande uguale a qualunque zoom (a
## 480×320 la figurina è alta 13 pixel, sul monitor 30, e chi guarda deve capire
## subito che è successo qualcosa). Il disegno divide per lo zoom corrente.
## Durata in secondi di tempo reale: si vede anche col mondo in pausa.
const EFFECT_SECONDS: float = 2.0
const EFFECT_HEAL: int = 0
const EFFECT_HARM: int = 1
const EFFECT_KILL: int = 2
const EFFECT_NONE: int = -1
## Nomi degli eventi del registro che accendono un effetto.
const EVENT_HEAL: String = "divine_heal"
const EVENT_HARM: String = "divine_harm"
const EVENT_KILL: String = "divine_kill"
## Diametro minimo (pixel di schermo) dell'alone di un effetto: sotto i 40 pixel
## non si legge, quindi l'alone non scende mai lì.
const EFFECT_MIN_DIAMETER_PX: float = 40.0
## Quanti lati hanno gli anelli e i lampi disegnati (poligoni, nessuna immagine).
const HEAL_SEGMENTS: int = 12
const HARM_SEGMENTS: int = 10

## Guarisci: colonna di luce dorata dall'alto, anello verde-dorato spesso che si
## allarga e scintille che salgono.
const HEAL_COLOR: Color = Color("#8FE06A")
const HEAL_GOLD: Color = Color("#FFE070")
const HEAL_HALO_RADIUS_PX: float = 21.0
const HEAL_HALO_GROWTH_PX: float = 9.0
const HEAL_HALO_ALPHA: float = 0.34
const HEAL_RING_RADIUS_PX: float = 22.0
const HEAL_RING_GROWTH_PX: float = 13.0
const HEAL_RING_WIDTH_PX: float = 3.2
const HEAL_PULSES: float = 2.5
const HEAL_BEAM_HALF_PX: float = 8.0
const HEAL_BEAM_CORE_HALF_PX: float = 3.0
const HEAL_BEAM_ALPHA: float = 0.20
const HEAL_BEAM_CORE_ALPHA: float = 0.34
const HEAL_SPARKS: int = 8
const HEAL_SPARK_RISE_PX: float = 36.0
const HEAL_SPARK_SPREAD_PX: float = 26.0
const HEAL_SPARK_HALF_PX: float = 2.4
const HEAL_SPARK_HEIGHT_PX: float = 4.4
const HEAL_SPARK_ALPHA: float = 0.95

## Ferisci: lampo rosso pieno (quasi opaco il primo mezzo secondo), schegge a
## raggiera e figurina che trema più ampio.
const HARM_COLOR: Color = Color("#E23A3A")
const HARM_CORE_COLOR: Color = Color("#FF6B4A")
const HARM_FLASH_RADIUS_PX: float = 21.0
const HARM_FLASH_FULL_SECONDS: float = 0.5
const HARM_FLASH_SECONDS: float = 1.0
const HARM_FLASH_ALPHA: float = 0.92
const HARM_SHARDS: int = 4
const HARM_SHARD_INNER_PX: float = 12.0
const HARM_SHARD_OUTER_PX: float = 28.0
const HARM_SHARD_HALF_PX: float = 2.2
const SHAKE_SECONDS: float = 1.0
const SHAKE_SPEED: float = 44.0
const SHAKE_PIXELS: float = 3.5

## Elimina: lampo bianco forte, anello grigio che si allarga e figurina che sale
## e sfuma come un'anima.
const KILL_COLOR: Color = Color("#F2F2F7")
const KILL_RING_COLOR: Color = Color("#B9BCC8")
const KILL_FLASH_RADIUS_PX: float = 25.0
const KILL_FLASH_SECONDS: float = 0.45
const KILL_FLASH_ALPHA: float = 0.95
const KILL_RING_RADIUS_PX: float = 16.0
const KILL_RING_GROWTH_PX: float = 26.0
const KILL_RING_WIDTH_PX: float = 3.0
const KILL_RISE_PX: float = 34.0
const KILL_FADE_SECONDS: float = 1.5
## Altezza della figurina in unità del mondo (corpo più testa): serve al fascio
## di luce, che è «due volte la figurina» e quindi segue la sua misura.
const FIGURE_HEIGHT: float = BODY_HEIGHT + HEAD_RADIUS * 2.0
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
## Motore del mondo: serve solo alla sua velocità pubblica (`speed`), per sapere
## quanto dura un tick nel disegno. Non si tocca niente: si legge e basta.
var runner: SimulationRunner = null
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
## Passo fluido di ogni persona: partenza, arrivo, avanzamento e verso.
var _motion: SmoothMotion = SmoothMotion.new()
## Posizione mostrata (in caselle, anche frazionaria) di ogni persona: è la
## casella dei piedi della figura disegnata, che sta fra due caselle mentre
## cammina. Serve all'ordine di profondità, al chunk e alla camera che segue.
var _shown_x: PackedFloat32Array = PackedFloat32Array()
var _shown_y: PackedFloat32Array = PackedFloat32Array()
## Casella da cui è cominciato il passo e casella dove finisce: la posizione
## mostrata è quella fra le due, così l'ordine di profondità ragiona in caselle
## come sempre (l'altezza serve solo al punto da disegnare).
var _from_cell: PackedVector2Array = PackedVector2Array()
var _goal_cell: PackedVector2Array = PackedVector2Array()
## Punto del mondo (altezza compresa) dove ogni persona è diretta. Quando cambia,
## la figura riparte dalla posizione disegnata in quel momento.
var _goal: PackedVector2Array = PackedVector2Array()
## Fase del dondolio di ogni persona (radianti).
var _walk_phase: PackedFloat32Array = PackedFloat32Array()
## Fase del colpo d'ascia o di martello di ogni persona (radianti).
var _tool_phase: PackedFloat32Array = PackedFloat32Array()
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
	## Attrezzo in mano (`PeopleRenderer.TOOL_*`), colpo in corso (-1..1), verso
	## della figura (`SmoothMotion.FACING_*`) e se sta dormendo fuori casa.
	var tools: PackedByteArray = PackedByteArray()
	var swings: PackedFloat32Array = PackedFloat32Array()
	var facings: PackedInt32Array = PackedInt32Array()
	var sleepy: PackedByteArray = PackedByteArray()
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
		tools.clear()
		swings.clear()
		facings.clear()
		sleepy.clear()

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
		var tool: int = tools[a]
		tools[a] = tools[b]
		tools[b] = tool
		var swing: float = swings[a]
		swings[a] = swings[b]
		swings[b] = swing
		var facing: int = facings[a]
		facings[a] = facings[b]
		facings[b] = facing
		var asleep: int = sleepy[a]
		sleepy[a] = sleepy[b]
		sleepy[b] = asleep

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
			_draw_tool(at, scale, int(tools[index]), swings[index], int(facings[index]))
			if sleepy[index] != 0:
				_draw_sleep(at, scale)
			if selected[index] != 0:
				_draw_selection(at, scale)
		if owner_renderer != null:
			owner_renderer.note_draw_time(Time.get_ticks_usec() - started)

	## L'attrezzo in mano: ascia che si alza e scende, martello, cesto al fianco,
	## ciocco sulle spalle. Tutto a poligoni e linee, niente immagini.
	func _draw_tool(at: Vector2, scale: float, tool: int, swing: float, facing: int) -> void:
		match tool:
			PeopleRenderer.TOOL_AXE:
				_draw_axe(at, scale, swing)
			PeopleRenderer.TOOL_HAMMER:
				_draw_hammer(at, scale, swing)
			PeopleRenderer.TOOL_BASKET:
				_draw_basket(at, scale, facing)
			PeopleRenderer.TOOL_LOG:
				_draw_log(at, scale)
			_:
				pass

	## Ascia: il manico gira attorno alla mano, la lama è in cima. Il colpo va da
	## alzata (swing -1) a colpita (swing 1).
	func _draw_axe(at: Vector2, scale: float, swing: float) -> void:
		var hand: Vector2 = at + Vector2(3.0, -6.5) * scale
		var angle: float = -2.2 + 1.5 * (swing * 0.5 + 0.5)
		var direction: Vector2 = Vector2(cos(angle), sin(angle))
		var tip: Vector2 = hand + direction * 7.5 * scale
		draw_line(hand, tip, PeopleRenderer.TOOL_WOOD_COLOR, 1.4 * scale)
		var side: Vector2 = Vector2(-direction.y, direction.x)
		draw_colored_polygon(PackedVector2Array([
			tip + side * 1.8 * scale,
			tip - side * 1.8 * scale,
			tip - side * 1.2 * scale + direction * 2.6 * scale,
			tip + side * 1.2 * scale + direction * 2.6 * scale,
		]), PeopleRenderer.TOOL_IRON_COLOR)

	## Martello: manico corto e testa quadrata, con lo stesso movimento dell'ascia.
	func _draw_hammer(at: Vector2, scale: float, swing: float) -> void:
		var hand: Vector2 = at + Vector2(3.0, -6.0) * scale
		var angle: float = -2.0 + 1.2 * (swing * 0.5 + 0.5)
		var direction: Vector2 = Vector2(cos(angle), sin(angle))
		var tip: Vector2 = hand + direction * 5.0 * scale
		draw_line(hand, tip, PeopleRenderer.TOOL_WOOD_COLOR, 1.3 * scale)
		var side: Vector2 = Vector2(-direction.y, direction.x)
		draw_colored_polygon(PackedVector2Array([
			tip + side * 2.0 * scale,
			tip - side * 2.0 * scale,
			tip - side * 2.0 * scale + direction * 2.2 * scale,
			tip + side * 2.0 * scale + direction * 2.2 * scale,
		]), PeopleRenderer.TOOL_IRON_COLOR)

	## Cesto di vimini al fianco, dal lato in cui si guarda.
	func _draw_basket(at: Vector2, scale: float, facing: int) -> void:
		var side: float = -1.0 if facing == SmoothMotion.FACING_WEST \
				or facing == SmoothMotion.FACING_NORTH else 1.0
		var center: Vector2 = at + Vector2(4.2 * side, -4.5) * scale
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(-2.0, -1.8) * scale,
			center + Vector2(2.0, -1.8) * scale,
			center + Vector2(1.5, 1.6) * scale,
			center + Vector2(-1.5, 1.6) * scale,
		]), PeopleRenderer.TOOL_BASKET_COLOR)

	## Ciocco sulle spalle: due trapezi di legno appoggiati sopra la testa.
	func _draw_log(at: Vector2, scale: float) -> void:
		var left: Vector2 = at + Vector2(-5.5, -11.5) * scale
		var right: Vector2 = at + Vector2(5.0, -14.5) * scale
		var thickness: Vector2 = Vector2(-0.6, -2.2) * scale
		draw_colored_polygon(PackedVector2Array([
			left, right, right + thickness, left + thickness,
		]), PeopleRenderer.LOG_COLOR)
		draw_colored_polygon(PackedVector2Array([
			left, left + thickness, left + thickness + Vector2(1.2, 0.4) * scale,
			left + Vector2(1.2, 0.4) * scale,
		]), PeopleRenderer.LOG_BARK_COLOR)

	## «zzz» di chi dorme fuori casa (per strada o al cantiere): tre Z sempre più
	## piccole che salgono sopra la testa.
	func _draw_sleep(at: Vector2, scale: float) -> void:
		for step: int in range(3):
			var size: float = (3.4 - 0.6 * float(step)) * scale
			var origin: Vector2 = at + Vector2(
					(3.0 + 1.6 * float(step)) * scale,
					(-16.0 - 3.2 * float(step)) * scale)
			draw_polyline(PackedVector2Array([
				origin,
				origin + Vector2(size, 0.0),
				origin + Vector2(0.0, size),
				origin + Vector2(size, size),
			]), PeopleRenderer.SLEEP_COLOR, maxf(0.6, 0.7 * scale))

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
## figurine. Un lampo di due secondi che passa sopra una figura più vicina non dà
## fastidio; in cambio l'effetto si vede sempre, anche per una persona ormai
## morta, che non sta più in nessun gruppo di chunk.
##
## Le misure sono in pixel di schermo: ogni misura viene divisa per lo zoom della
## camera (`px` = unità del mondo per pixel di schermo), così l'effetto è grande
## uguale a qualunque zoom e resta leggibile anche a 480×320.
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
			var px: float = float(entry["px"])
			match int(entry["kind"]):
				PeopleRenderer.EFFECT_HEAL:
					_draw_heal(at, scale, progress, px, int(entry["id"]))
				PeopleRenderer.EFFECT_HARM:
					_draw_harm(at, scale, progress, px)
				PeopleRenderer.EFFECT_KILL:
					_draw_kill(at, scale, progress, px, entry["body"] as Color,
							entry["skin"] as Color)

	## Guarisci: colonna di luce dorata dall'alto, alone e anello verde-dorato che
	## si allarga, scintille che salgono.
	func _draw_heal(at: Vector2, scale: float, progress: float, px: float, id: int) -> void:
		var fade: float = 1.0 - progress
		var pulse: float = 0.5 + 0.5 * sin(progress * TAU * PeopleRenderer.HEAL_PULSES)
		var figure: float = PeopleRenderer.FIGURE_HEIGHT * scale
		# Colonna di luce: alta due volte la figurina, dalla testa in su.
		var top: Vector2 = at + Vector2(0.0, -figure * 2.0)
		var beam: float = PeopleRenderer.HEAL_BEAM_ALPHA * fade * (0.7 + 0.3 * pulse)
		_quad(at.x, at.y, PeopleRenderer.HEAL_BEAM_HALF_PX * px, top.y,
				PeopleRenderer.HEAL_GOLD, beam)
		_quad(at.x, at.y, PeopleRenderer.HEAL_BEAM_CORE_HALF_PX * px, top.y,
				PeopleRenderer.HEAL_COLOR, PeopleRenderer.HEAL_BEAM_CORE_ALPHA * fade)
		# Alone attorno alla figurina.
		var centre: Vector2 = at + Vector2(0.0, -figure * 0.5)
		var halo: Vector2 = Vector2(PeopleRenderer.HEAL_HALO_RADIUS_PX
				+ PeopleRenderer.HEAL_HALO_GROWTH_PX * progress,
				(PeopleRenderer.HEAL_HALO_RADIUS_PX
				+ PeopleRenderer.HEAL_HALO_GROWTH_PX * progress) * 0.55) * px
		draw_colored_polygon(PeopleRenderer.ellipse_points(centre, halo,
				PeopleRenderer.HEAL_SEGMENTS), _alpha(PeopleRenderer.HEAL_COLOR,
				PeopleRenderer.HEAL_HALO_ALPHA * fade * (0.6 + 0.4 * pulse)))
		# Anello spesso che si allarga.
		var ring: float = (PeopleRenderer.HEAL_RING_RADIUS_PX
				+ PeopleRenderer.HEAL_RING_GROWTH_PX * progress) * px
		var shape: PackedVector2Array = PeopleRenderer.ellipse_points(centre,
				Vector2(ring, ring * 0.5), PeopleRenderer.HEAL_SEGMENTS)
		draw_polyline(_closed(shape), _alpha(PeopleRenderer.HEAL_GOLD,
				fade * (0.55 + 0.45 * pulse)), PeopleRenderer.HEAL_RING_WIDTH_PX * px)
		# Scintille: ognuna parte in un momento suo e sale.
		for index: int in range(PeopleRenderer.HEAL_SPARKS):
			var shift: float = float(index) / float(PeopleRenderer.HEAL_SPARKS)
			var climb: float = fmod(progress * 1.8 + shift, 1.0)
			var x: float = (TerrainPalette.hash01(id, index, SALT_SPARK_X) - 0.5) \
					* PeopleRenderer.HEAL_SPARK_SPREAD_PX * px
			var base: Vector2 = at + Vector2(x, -PeopleRenderer.HEAL_SPARK_RISE_PX
					* climb * px - figure * 0.4)
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(-PeopleRenderer.HEAL_SPARK_HALF_PX * px, 0.0),
				base + Vector2(PeopleRenderer.HEAL_SPARK_HALF_PX * px, 0.0),
				base + Vector2(0.0, -PeopleRenderer.HEAL_SPARK_HEIGHT_PX * px),
			]), _alpha(PeopleRenderer.HEAL_GOLD, PeopleRenderer.HEAL_SPARK_ALPHA * fade))

	## Ferisci: lampo rosso pieno che si spegne e schegge che escono a raggiera.
	func _draw_harm(at: Vector2, scale: float, progress: float, px: float) -> void:
		var elapsed: float = progress * PeopleRenderer.EFFECT_SECONDS
		var figure: float = PeopleRenderer.FIGURE_HEIGHT * scale
		var centre: Vector2 = at + Vector2(0.0, -figure * 0.5)
		var flash: float = 1.0
		if elapsed > PeopleRenderer.HARM_FLASH_FULL_SECONDS:
			flash = 1.0 - clampf((elapsed - PeopleRenderer.HARM_FLASH_FULL_SECONDS)
					/ (PeopleRenderer.HARM_FLASH_SECONDS - PeopleRenderer.HARM_FLASH_FULL_SECONDS),
					0.0, 1.0)
		if flash > 0.0:
			var radii: Vector2 = Vector2(PeopleRenderer.HARM_FLASH_RADIUS_PX,
					PeopleRenderer.HARM_FLASH_RADIUS_PX * 1.25) * px
			draw_colored_polygon(PeopleRenderer.ellipse_points(centre, radii,
					PeopleRenderer.HARM_SEGMENTS), _alpha(PeopleRenderer.HARM_COLOR,
					PeopleRenderer.HARM_FLASH_ALPHA * flash))
			var core: Vector2 = radii * 0.45
			draw_colored_polygon(PeopleRenderer.ellipse_points(centre, core,
					PeopleRenderer.HARM_SEGMENTS), _alpha(PeopleRenderer.HARM_CORE_COLOR,
					PeopleRenderer.HARM_FLASH_ALPHA * flash))
		# Schegge a raggiera: escono e si spengono.
		var shard_fade: float = 1.0 - clampf(elapsed / PeopleRenderer.HARM_FLASH_SECONDS,
				0.0, 1.0)
		if shard_fade > 0.0:
			for index: int in range(PeopleRenderer.HARM_SHARDS):
				var angle: float = TAU * float(index) / float(PeopleRenderer.HARM_SHARDS) \
						+ TAU * 0.125
				var direction: Vector2 = Vector2(cos(angle), sin(angle) * 0.6)
				var side: Vector2 = Vector2(-direction.y, direction.x)
				var inner: Vector2 = centre + direction \
						* PeopleRenderer.HARM_SHARD_INNER_PX * px
				var outer: Vector2 = centre + direction * (PeopleRenderer.HARM_SHARD_INNER_PX
						+ (PeopleRenderer.HARM_SHARD_OUTER_PX
						- PeopleRenderer.HARM_SHARD_INNER_PX) * clampf(elapsed * 3.0, 0.0, 1.0)
						) * px
				draw_colored_polygon(PackedVector2Array([
					inner + side * PeopleRenderer.HARM_SHARD_HALF_PX * px,
					inner - side * PeopleRenderer.HARM_SHARD_HALF_PX * px,
					outer,
				]), _alpha(PeopleRenderer.HARM_COLOR, shard_fade))

	## Elimina: lampo bianco forte, anello grigio che si allarga e figurina che
	## sale e sfuma come un'anima.
	func _draw_kill(at: Vector2, scale: float, progress: float, px: float,
			body: Color, skin: Color) -> void:
		var elapsed: float = progress * PeopleRenderer.EFFECT_SECONDS
		var figure: float = PeopleRenderer.FIGURE_HEIGHT * scale
		var centre: Vector2 = at + Vector2(0.0, -figure * 0.5)
		var flash: float = 1.0 - clampf(elapsed / PeopleRenderer.KILL_FLASH_SECONDS, 0.0, 1.0)
		if flash > 0.0:
			var radii: Vector2 = Vector2(PeopleRenderer.KILL_FLASH_RADIUS_PX,
					PeopleRenderer.KILL_FLASH_RADIUS_PX) * px
			draw_colored_polygon(PeopleRenderer.ellipse_points(centre, radii,
					PeopleRenderer.HEAL_SEGMENTS),
					_alpha(PeopleRenderer.KILL_COLOR, PeopleRenderer.KILL_FLASH_ALPHA * flash))
		var ring_fade: float = 1.0 - progress
		if ring_fade > 0.0:
			var ring: float = (PeopleRenderer.KILL_RING_RADIUS_PX
					+ PeopleRenderer.KILL_RING_GROWTH_PX * progress) * px
			draw_polyline(_closed(PeopleRenderer.ellipse_points(at + Vector2(0.0, -figure * 0.35),
					Vector2(ring, ring * 0.42), PeopleRenderer.HEAL_SEGMENTS)),
					_alpha(PeopleRenderer.KILL_RING_COLOR, ring_fade),
					PeopleRenderer.KILL_RING_WIDTH_PX * px)
		var fade: float = 1.0 - clampf(elapsed / PeopleRenderer.KILL_FADE_SECONDS, 0.0, 1.0)
		if fade > 0.0:
			var risen: Vector2 = at - Vector2(0.0,
					PeopleRenderer.KILL_RISE_PX * px * clampf(progress * 1.4, 0.0, 1.0))
			_draw_figure(risen, scale, body, skin, fade)

	## La figurina come la disegna il gruppo delle persone, ma trasparente: serve
	## a farla sfumare via (e salire) quando muore.
	func _draw_figure(at: Vector2, scale: float, body: Color, skin: Color,
			alpha: float) -> void:
		draw_colored_polygon(PeopleRenderer.ellipse_points(at + SHADOW_CENTER * scale,
				SHADOW_RADII * scale, SHADOW_SEGMENTS),
				_alpha(SHADOW_COLOR, SHADOW_COLOR.a * alpha))
		draw_colored_polygon(PeopleRenderer.body_points(at, scale), _alpha(body, alpha))
		draw_circle(at + Vector2(0.0, HEAD_CENTER_Y * scale), HEAD_RADIUS * scale,
				_alpha(skin, alpha))

	## Un rettangolo verticale (la colonna di luce) dai piedi alla cima `top`.
	func _quad(x: float, bottom: float, half_width: float, top: float, color: Color,
			alpha: float) -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - half_width, top),
			Vector2(x + half_width, top),
			Vector2(x + half_width, bottom),
			Vector2(x - half_width, bottom),
		]), _alpha(color, alpha))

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

## Diametro in **pixel di schermo** dell'alone di un effetto: non dipende dallo
## zoom, e non scende mai sotto `EFFECT_MIN_DIAMETER_PX` (sotto i 40 pixel non si
## legge, soprattutto a 480×320 dove la figurina è alta 13 pixel).
static func effect_diameter_px(kind: int) -> float:
	var radius: float = 0.0
	match kind:
		EFFECT_HEAL:
			radius = maxf(HEAL_HALO_RADIUS_PX, HEAL_RING_RADIUS_PX)
		EFFECT_HARM:
			radius = HARM_FLASH_RADIUS_PX
		EFFECT_KILL:
			radius = maxf(KILL_FLASH_RADIUS_PX, KILL_RING_RADIUS_PX)
		_:
			return 0.0
	return maxf(radius * 2.0, EFFECT_MIN_DIAMETER_PX)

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
	_from_cell = PackedVector2Array()
	_goal_cell = PackedVector2Array()
	_walk_phase = PackedFloat32Array()
	_tool_phase = PackedFloat32Array()
	# Mondo nuovo o salvataggio appena caricato: nessuna figura deve scivolare
	# dalla casella che aveva nel mondo di prima.
	_goal = PackedVector2Array()
	_motion.reset()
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
	if not _motion.has(id):
		return Vector2(-1.0, -1.0)
	return _motion.position_of(id)

## Secondi reali che dura un tick di mondo, cioè un passo: `1 / speed`. Zero col
## mondo in pausa, così le figure si fermano dove sono e ripartono da lì. Senza
## runner (prove di disegno) vale 1x.
func seconds_per_tick() -> float:
	if runner == null:
		return 1.0 / float(DEFAULT_TICKS_PER_SECOND)
	if runner.speed <= 0:
		return 0.0
	return 1.0 / float(runner.speed)

## Id della persona disegnata più vicina a `world_point` (coordinate del mondo,
## quelle in cui si disegna), entro `tolerance` unità; -1 se non c'è nessuno. La
## distanza si misura sulla figura come si vede (dai piedi alla testa), quindi chi
## sta attraversando due caselle si prende dove si vede, non dove arriverà.
func person_near(world_point: Vector2, tolerance: float) -> int:
	if life == null or terrain == null:
		return -1
	var best: int = -1
	var best_distance: float = maxf(tolerance, 0.0)
	var tick: int = 0 if clock == null else clock.tick
	for id: int in life.alive_ids():
		# Chi è dentro casa, arrivato alla porta, non si vede: non si prende.
		if int(life.population.indoors[id]) != 0 and not _motion.is_moving(id):
			continue
		var feet: Vector2 = _drawn_point(id)
		var scale: float = figure_scale(life.population.age_years(id, tick))
		var head: Vector2 = feet + Vector2(0.0, (HEAD_CENTER_Y - HEAD_RADIUS) * scale)
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(world_point, feet, head)
		var distance: float = world_point.distance_to(nearest)
		if distance <= best_distance:
			best_distance = distance
			best = id
	return best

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
				"tool": int(layer.tools[index]),
				"swing": layer.swings[index],
				"facing": int(layer.facings[index]),
				"sleepy": layer.sleepy[index] != 0,
			})
	return result

## Rilegge le posizioni e riempie i gruppi. `delta` è il tempo reale trascorso:
## fa avanzare il passo fluido, il dondolio e gli effetti dei poteri (che così si
## vedono anche col mondo in pausa). Niente viene scritto nella simulazione.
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
	for layer: PersonLayer in _layers:
		layer.clear()
	var ids: PackedInt32Array = life.alive_ids()
	# 1. I poteri nuovi si accendono dove la figura si vede adesso.
	_read_events()
	# 2. Chi ha cambiato casella riparte dalla posizione disegnata in quel momento.
	_follow_goals(ids, map, population)
	# 3. Il tempo reale fa avanzare i passi (in pausa non avanza niente).
	var seconds_per_tick: float = seconds_per_tick()
	_motion.advance(delta, seconds_per_tick)
	# 4. Tempo degli effetti e punto su cui si disegnano (adesso aggiornato, così
	#    l'alone resta attaccato ai piedi anche mentre la figura cammina).
	_advance_effects(delta)
	var tick: int = 0 if clock == null else clock.tick
	var visible: Rect2 = _visible_rect()
	var cull: bool = cull_to_screen and visible.size.x > 0.0
	var grown: Rect2 = visible.grow(VISIBLE_MARGIN) if cull else visible
	var bobbing: bool = seconds_per_tick > 0.0
	for id: int in ids:
		var point: Vector2 = _motion.position_of(id)
		var shown: Vector2 = _from_cell[id].lerp(_goal_cell[id], _motion.progress_of(id))
		_shown_x[id] = shown.x
		_shown_y[id] = shown.y
		# Chi è dentro casa non si disegna per strada: sparisce arrivata alla
		# porta (e ricompare sulla porta quando esce). Il dato lo decide la
		# simulazione, qui si legge soltanto.
		if int(population.indoors[id]) != 0 and not _motion.is_moving(id):
			continue
		if cull and not grown.has_point(point):
			continue
		var chunk: int = map.chunk_of(clampi(roundi(_shown_x[id]), 0, map.size - 1),
				clampi(roundi(_shown_y[id]), 0, map.size - 1))
		if chunk < 0 or chunk >= _layers.size():
			continue
		var layer: PersonLayer = _layers[chunk]
		var age: int = population.age_years(id, tick)
		var scale: float = figure_scale(age)
		var skin: Color = figure_skin(age)
		var action_id: int = clampi(int(population.action[id]), 0, ACTION_COLORS.size() - 1)
		# Dondolio solo mentre la figura cammina davvero: con il mondo in pausa
		# resta ferma (e una foto è identica alla successiva).
		var walking: bool = bobbing and _motion.is_moving(id)
		var phase: float = _walk_phase[id]
		if walking and delta > 0.0:
			phase = fmod(phase + delta * WALK_SPEED, TAU)
			_walk_phase[id] = phase
		var bob: Vector2 = Vector2.ZERO
		if walking:
			bob = Vector2(sin(phase * 0.5) * WALK_SWAY, -absf(sin(phase)) * WALK_BOB) * scale
		# Chi è stato appena ferito trema per un attimo (scarto in pixel di
		# schermo: si vede anche quando la figurina è piccola).
		bob += Vector2(_shake_of(id) * world_per_pixel(), 0.0)
		layer.positions.append(point)
		layer.bodies.append(ACTION_COLORS[action_id])
		layer.skins.append(skin)
		layer.sizes.append(scale)
		layer.bobs.append(bob)
		layer.selected.append(1 if id == selected_id else 0)
		layer.depths.append(DepthOrder.depth_key(shown.x, shown.y))
		var tool: int = TOOL_NONE
		if action_id < ACTION_TOOLS.size():
			tool = int(ACTION_TOOLS[action_id])
		if action_id == LifePopulation.ACTION_CHOP and int(population.carried_wood[id]) > 0:
			tool = TOOL_LOG
		var swing: float = 0.0
		if tool == TOOL_AXE or tool == TOOL_HAMMER:
			# Il colpo va solo mentre il mondo gira: in pausa la foto resta ferma.
			if delta > 0.0 and not walking and bobbing:
				_tool_phase[id] = fmod(_tool_phase[id] + delta * TOOL_SWING_SPEED, TAU)
			swing = sin(_tool_phase[id])
		layer.tools.append(tool)
		layer.swings.append(swing)
		layer.facings.append(_motion.facing_of(id))
		layer.sleepy.append(1 if action_id == LifePopulation.ACTION_SLEEP else 0)
		drawn_last_frame += 1
	for layer: PersonLayer in _layers:
		layer.sort_by_depth()
		layer.queue_redraw()
	_fill_effects_layer()
	update_usec_last_frame = Time.get_ticks_usec() - started

## Fissa il bersaglio del passo fluido di ogni persona viva: cambia solo quando
## cambia la casella d'arrivo (o la sua altezza), così un tick che non sposta
## nessuno non costa niente.
func _follow_goals(ids: PackedInt32Array, map: TerrainMap,
		population: LifePopulation) -> void:
	for id: int in ids:
		var cell_x: int = clampi(int(population.pos_x[id]), 0, map.size - 1)
		var cell_y: int = clampi(int(population.pos_y[id]), 0, map.size - 1)
		var goal: Vector2 = Iso.cell_center_to_screen(cell_x, cell_y,
				float(map.get_height(cell_x, cell_y)))
		if id < _goal.size() and _goal[id].is_equal_approx(goal) and _motion.has(id):
			continue
		if id < _goal.size():
			_goal[id] = goal
			# Il passo nuovo comincia dalla casella che si vede adesso (che
			# camminando sta fra due caselle): niente salti all'indietro.
			_from_cell[id] = Vector2(_shown_x[id], _shown_y[id])
			_goal_cell[id] = Vector2(float(cell_x), float(cell_y))
		if _motion.has(id):
			_motion.set_target(id, goal)
		else:
			# Prima volta che si vede questa persona (nascita, mondo appena
			# caricato): si mette subito dove sta, senza scivolare.
			_motion.snap(id, goal)

## Punto del mondo dove si disegna la persona `id` (coordinate del mondo). Se il
## disegno non l'ha ancora vista, vale la casella della simulazione.
func _drawn_point(id: int) -> Vector2:
	if _motion.has(id):
		return _motion.position_of(id)
	if life == null or terrain == null or terrain.map == null or id < 0:
		return Vector2.ZERO
	var map: TerrainMap = terrain.map
	var cell_x: int = clampi(int(life.population.pos_x[id]), 0, map.size - 1)
	var cell_y: int = clampi(int(life.population.pos_y[id]), 0, map.size - 1)
	return Iso.cell_center_to_screen(cell_x, cell_y, float(map.get_height(cell_x, cell_y)))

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
	var age: int = population.age_years(id, 0 if clock == null else clock.tick)
	var action_id: int = clampi(int(population.action[id]), 0, ACTION_COLORS.size() - 1)
	return {
		"point": _drawn_point(id),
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
		if life != null and life.population.is_alive(id):
			effect["point"] = _drawn_point(id)
	for id: int in finished:
		_effects.erase(id)

## Scarto orizzontale del tremolio della persona `id`, in **pixel di schermo**
## (0 se non trema).
func _shake_of(id: int) -> float:
	if not _effects.has(id):
		return 0.0
	var effect: Dictionary = _effects[id]
	if int(effect["kind"]) != EFFECT_HARM:
		return 0.0
	var elapsed: float = float(effect["elapsed"])
	if elapsed >= SHAKE_SECONDS:
		return 0.0
	return sin(elapsed * SHAKE_SPEED) * SHAKE_PIXELS * (1.0 - elapsed / SHAKE_SECONDS)

## Quante unità del mondo vale un pixel dello schermo con lo zoom in uso: serve a
## disegnare gli effetti grandi uguali a qualunque zoom. Senza camera (nei test)
## vale 1.
func world_per_pixel() -> float:
	if camera == null:
		return 1.0
	var zoom: Vector2 = camera.zoom
	var level: float = maxf((absf(zoom.x) + absf(zoom.y)) * 0.5, 0.0001)
	return 1.0 / level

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
			"px": world_per_pixel(),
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

## Fa crescere le tabelle delle posizioni mostrate quando nasce una persona. Il
## punto d'arrivo parte da «non si sa»: al primo giro la figura si mette subito
## sulla sua casella, senza scivolarci da chissà dove.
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
		_from_cell.append(Vector2(start_x, start_y))
		_goal_cell.append(Vector2(start_x, start_y))
		_goal.append(Vector2(INF, INF))
		_walk_phase.append(TAU * TerrainPalette.hash01(id, 0, SALT_WALK_PHASE))
		_tool_phase.append(TAU * TerrainPalette.hash01(id, 1, SALT_TOOL_PHASE))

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
