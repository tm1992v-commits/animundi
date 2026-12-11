# SPDX-License-Identifier: AGPL-3.0-or-later
class_name MainScene
extends Node2D
## Scena principale: crea da codice il mondo che gira (`SimulationRunner`), chi
## lo disegna (terreno, villaggio, persone, luce del giorno) e chi lo guarda
## (camera, pannelli), e li collega. Non contiene regole: quelle stanno in `sim/`.
##
## All'avvio la camera parte **sulla piazza del villaggio**, con uno zoom in cui
## le persone si vedono (circa 2.5 su 1280×720, adattato alla finestra); il
## pulsante «Isola intera» la riporta alla vista d'insieme.
##
## Con `--screenshot=FILE.png` (dopo `--`) aspetta qualche fotogrammi, salva
## l'immagine della finestra e chiude: è la modalità foto del direttore. Con
## `--size=LxA` (per esempio `--size=480x320`) imposta la misura della finestra
## prima della foto, con `--hour=H` e `--season=S` sceglie l'ora e la stagione di
## partenza, con `--zoom=Z` lo zoom (sempre e solo in modalità foto). In modalità
## foto il mondo resta in pausa, così due foto dello stesso mondo sono identiche.
##
## Con `--days=N` il mondo avanza di N giorni prima che si disegni qualcosa (la
## foto mostra un villaggio già vissuto), con `--select=nearest` si apre la
## scheda della persona viva più vicina alla piazza, con `--panel=chronicle` o
## `--panel=book` il pannello della cronaca o del Libro degli interventi e con
## `--lang=it` o `--lang=en` la lingua di quella foto. `--scroll=belief` porta
## la scheda sulla sezione «credenze» (che sugli schermi bassi sta sotto la
## piega): serve alle foto, non al gioco.
##
## Con `--miracles=gift:N` (o `--miracles=punishment:N`) il mondo riceve, prima
## di `--days`, N miracoli uno al giorno su persone vive in ordine di id: N
## guarigioni (`life_heal`) oppure N ferite da 0,3 (`life_harm`, che non uccide).
## Serve alle foto dei luoghi: dopo qualche giorno di ricordi il luogo sacro o
## maledetto può nascere. Solo in modalità foto, come `--days`.
##
## Con `--motion=FILE.png` (dopo `--`) il mondo gira a 1x e si salva una striscia
## di sei fotogrammi consecutivi di una persona che cammina, a un sesto di secondo
## l'uno dall'altro: serve a far vedere che il passo è fluido. La finestra deve
## essere vera (in `--headless` non si disegna); con `--size=480x320` si vede la
## stessa striscia su uno schermo da telefono.
##
## Tocco e clic: prima si cerca una persona dove si vede (la figura disegnata, che
## camminando sta fra due caselle) e si apre la sua scheda, altrimenti si apre il
## pannello della casella. Trascinare la mappa interrompe l'inseguimento di una
## persona, che la camera segue con una scivolata morbida.

const SKY_COLOR: Color = Color("#182242")   # 24, 34, 66 come l'esempio
## Fotogrammi di attesa prima di salvare la foto: la scena deve essere finita.
const SCREENSHOT_FRAMES: int = 30
const ARG_SCREENSHOT: String = "--screenshot="
const ARG_SIZE: String = "--size="
const ARG_HOUR: String = "--hour="
const ARG_SEASON: String = "--season="
const ARG_DAYS: String = "--days="
const ARG_MIRACLES: String = "--miracles="
const ARG_SELECT: String = "--select="
const ARG_PANEL: String = "--panel="
const ARG_LANG: String = "--lang="
const ARG_ZOOM: String = "--zoom="
## Solo in modalità foto: `--scroll=belief` porta la scheda della persona sulla
## sezione «credenze», che a 480×320 sta sotto la piega.
const ARG_SCROLL: String = "--scroll="
const SCROLL_BELIEF: String = "belief"
## Fotogrammi di attesa prima di scorrere la scheda: prima la disposizione deve
## essere calcolata.
const SCROLL_FRAMES: int = 5
const SELECT_NEAREST: String = "nearest"
const PANEL_CHRONICLE: String = "chronicle"
const PANEL_BOOK: String = "book"
const MIRACLE_GIFT: String = "gift"
const MIRACLE_PUNISHMENT: String = "punishment"
## Quantità tolta da `life_harm` in modalità foto: non uccide (salute 1,0 → 0,1
## con tre ferite).
const PHOTO_HARM_AMOUNT: float = 0.3
## Tetto ai miracoli chiesti con `--miracles`: oltre, la foto metterebbe troppo
## a venire (un miracolo al giorno).
const MAX_PHOTO_MIRACLES: int = 120
## Quante caselle attorno alla piazza si guardano per `--select=nearest`.
const SELECT_RADIUS: int = 64
## Quanta tolleranza ha il dito attorno a una figura, in **pixel di schermo**
## (la figurina è alta una quindicina di unità del mondo: a zoom 2,5 sono una
## quarantina di pixel). Si converte in unità del mondo con lo zoom in uso.
const TAP_TOLERANCE_PX: float = 14.0
## Tetto ai giorni chiesti con `--days`: oltre, la foto metterebbe troppo a
## venire (un anno di mondo sono più di cinquantamila tick).
const MAX_PHOTO_DAYS: int = 365
const HOURS_PER_DAY: int = 24
const NO_VALUE: int = -1
## Fra larghezza e altezza in `--size=480x320`.
const SIZE_SEPARATOR: String = "x"
## Fra tipo e numero in `--miracles=gift:3`.
const MIRACLE_SEPARATOR: String = ":"
## Separatore decimale che si accetta in `--zoom` (la virgola, all'italiana).
const DECIMAL_COMMA: String = ","
const DECIMAL_POINT: String = "."

## Prova visiva del movimento fluido: `--motion=FILE.png` (dopo `--`) salva una
## striscia di fotogrammi consecutivi di **una** persona che cammina, a un sesto di
## secondo l'uno dall'altro (a 1x un passo dura un secondo, quindi si vedono sei
## posizioni intermedie dello stesso passo). La finestra deve essere vera: in
## `--headless` non si disegna.
const ARG_MOTION: String = "--motion="
const MOTION_FRAMES: int = 6
const MOTION_STEP_SECONDS: float = 1.0 / 6.0
## Colonne della striscia (le righe vengono di conseguenza: sei fotogrammi in due
## righe da tre, che a 1280×720 fanno sei riquadri da 426×360).
const MOTION_COLUMNS: int = 3
@warning_ignore("integer_division")
const MOTION_ROWS: int = MOTION_FRAMES / MOTION_COLUMNS
## Zoom della prova: la figurina è alta un quindicina di unità del mondo, quindi
## qui si vede alta un settantina di pixel e il passo si legge bene.
const MOTION_ZOOM: float = 5.0
## Fotogrammi di assestamento prima del primo scatto (la scena deve essere finita).
const MOTION_SETTLE_FRAMES: int = 20
## Passi di cammino che la persona scelta deve avere ancora davanti: un secondo di
## cammino non deve finire a metà striscia. Se nessuno li ha, si fa girare un po'
## il mondo e si riprova.
const MOTION_MIN_STEPS: int = 8
const MOTION_SEARCH_TICKS: int = 40
const MOTION_SEARCH_TRIES: int = 12

var runner: SimulationRunner = null
var renderer: TerrainRenderer = null
var village: VillageRenderer = null
var people: PeopleRenderer = null
var day_night: DayNight = null
var camera: CameraController = null
var hud: HUD = null

var _screenshot_path: String = ""
var _screenshot_frames: int = 0
var _start_hour: int = NO_VALUE
var _start_season: int = NO_VALUE
## Giorni da far passare prima di disegnare (0 = nessuno).
var _days: int = 0
## Miracoli da far accadere prima dei giorni: tipo (`gift`/`punishment`) e
## quantità (stringa vuota = nessuno).
var _miracle_mode: String = ""
var _miracle_count: int = 0
## Cosa selezionare all'avvio (`nearest` o niente).
var _select_mode: String = ""
## Pannello da aprire all'avvio (`chronicle`, `book` o niente).
var _panel_mode: String = ""
## Lingua chiesta con `--lang` (vuota = quella delle impostazioni).
var _lang: String = ""
## Zoom chiesto con `--zoom` (0 = quello d'apertura).
var _zoom: float = 0.0
## Vero se la foto deve mostrare la sezione «credenze» della scheda.
var _scroll_belief: bool = false
## Misura di finestra chiesta con `--size`; (0, 0) = quella del progetto.
var _window_size: Vector2i = Vector2i.ZERO
## Vero se ha senso l'anteprima della casella sotto il mouse: su uno schermo a
## dita il puntatore non esiste e l'anteprima sporcherebbe solo la mappa.
var _mouse_preview: bool = false
## Persona che la camera sta seguendo (-1 = nessuna).
var _follow_id: int = NO_VALUE
## Prova del movimento: file da salvare, fotogrammi già presi e loro punti.
var _motion_path: String = ""
var _motion_frames: Array[Image] = []
var _motion_points: Array[Vector2] = []
## Tempo reale accumulato dall'ultimo scatto e fotogrammi di assestamento.
var _motion_clock: float = 0.0
var _motion_settle: int = 0
## Persona fotografata (-1 = nessuna).
var _motion_walker: int = NO_VALUE

func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	_read_arguments()
	_apply_window_size()
	_apply_language()
	_mouse_preview = not DisplayServer.is_touchscreen_available() and _motion_path.is_empty()
	runner = SimulationRunner.new()
	add_child(runner)
	_cast_miracles()
	_advance_days()
	_apply_photo_time()
	renderer = TerrainRenderer.new()
	renderer.clock = runner.world.clock
	renderer.nature = runner.nature
	add_child(renderer)
	renderer.setup(runner.terrain)
	day_night = DayNight.new()
	day_night.clock = runner.world.clock
	day_night.color = DayNight.color_for_minute(runner.world.clock.minute_of_day())
	add_child(day_night)
	# La camera prima dell'interfaccia: gli eventi non gestiti arrivano ai nodi
	# in ordine inverso, così i pannelli possono fermare i tocchi prima che
	# spostino la mappa.
	camera = CameraController.new()
	add_child(camera)
	camera.tapped.connect(_on_tapped)
	camera.view_moved.connect(_on_view_moved)
	_start_camera()
	renderer.camera = camera
	people = PeopleRenderer.new()
	people.life = runner.life
	people.terrain = runner.terrain
	people.clock = runner.world.clock
	people.camera = camera
	people.runner = runner
	add_child(people)
	people.setup(runner.life, runner.terrain, runner.world.clock,
			runner.world.events)
	village = VillageRenderer.new()
	village.clock = runner.world.clock
	add_child(village)
	village.setup(runner.life, runner.terrain, runner.belief)
	hud = HUD.new()
	add_child(hud)
	hud.setup(runner)
	hud.island_requested.connect(_on_island_requested)
	hud.follow_requested.connect(_on_follow_requested)
	hud.person_opened.connect(_on_person_opened)
	hud.person_closed.connect(_on_person_closed)
	hud.place_chosen.connect(_on_place_chosen)
	runner.world_replaced.connect(_on_world_replaced)
	_apply_select()
	_apply_photo_panel()
	_start_motion_photo()

func _process(delta: float) -> void:
	_follow_tick(delta)
	if _mouse_preview:
		_update_hovered_cell()
	if not _motion_path.is_empty():
		_motion_tick(delta)
		return
	if _screenshot_path.is_empty():
		return
	_screenshot_frames += 1
	if _scroll_belief and _screenshot_frames >= SCROLL_FRAMES:
		_show_belief_in_card()
	if _screenshot_frames >= SCREENSHOT_FRAMES:
		_save_screenshot()

## Porta la scheda aperta sulla sezione «credenze» (solo modalità foto).
func _show_belief_in_card() -> void:
	if hud == null or hud.card == null or not hud.card.is_open():
		return
	hud.card.scroll_to_belief()

## Anteprima della casella sotto il mouse, letta (mai scritta) dalla mappa.
func _update_hovered_cell() -> void:
	if hud == null or runner == null or runner.terrain == null or runner.terrain.map == null:
		return
	var cell: Vector2i = _cell_at_screen(get_viewport().get_mouse_position())
	if cell.x < 0:
		hud.set_hovered_cell(Vector2i(-1, -1), -1, 0)
		return
	var map: TerrainMap = runner.terrain.map
	hud.set_hovered_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))

## Casella sotto un punto dello schermo (tocco o mouse); (-1, -1) se è fuori
## dalla mappa. Solo lettura.
func _cell_at_screen(screen_point: Vector2) -> Vector2i:
	if runner == null or runner.terrain == null or runner.terrain.map == null:
		return Vector2i(-1, -1)
	var local: Vector2 = _local_point(screen_point)
	var map: TerrainMap = runner.terrain.map
	var cell: Vector2i = Iso.screen_to_tile(local, Callable(self, "_height_at"),
			runner.terrain.max_height())
	if not map.in_bounds(cell.x, cell.y):
		return Vector2i(-1, -1)
	return cell

## Punto del mondo (le coordinate in cui si disegna) sotto un punto dello
## schermo: è lì che si cercano le figure. Solo lettura.
func _local_point(screen_point: Vector2) -> Vector2:
	if renderer == null:
		return screen_point
	return renderer.to_local(get_viewport().get_canvas_transform().affine_inverse()
			* screen_point)

## Altezza della casella, usata dalla proiezione inversa (solo lettura).
func _height_at(x: int, y: int) -> int:
	if runner == null or runner.terrain == null or runner.terrain.map == null:
		return NO_VALUE
	return runner.terrain.map.get_height(x, y)

## Tocco o clic sulla mappa: prima la persona (dove si vede), poi la casella;
## fuori dalla terra si chiude il pannello della casella.
func _on_tapped(screen_point: Vector2) -> void:
	if hud == null or runner == null or runner.life == null:
		return
	var cell: Vector2i = _cell_at_screen(screen_point)
	var person: int = TapTarget.pick_at_point(people, runner.life,
			_local_point(screen_point), TAP_TOLERANCE_PX * _world_per_pixel(), cell)
	if person >= 0:
		hud.show_person(person)
		return
	if cell.x < 0:
		hud.hide_cell()
		return
	var map: TerrainMap = runner.terrain.map
	hud.show_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))

## Quante unità del mondo vale un pixel di schermo con lo zoom in uso: serve a
## dare al dito la stessa tolleranza a qualunque zoom.
func _world_per_pixel() -> float:
	if people != null:
		return people.world_per_pixel()
	return 1.0

## La Cronaca ha chiesto di vedere un luogo: la camera ci va sopra (e i pannelli
## si chiudono, così la mappa si vede).
func _on_place_chosen(x: int, y: int) -> void:
	if camera == null or runner == null or runner.terrain == null or runner.terrain.map == null:
		return
	var map: TerrainMap = runner.terrain.map
	if not map.in_bounds(x, y):
		return
	_stop_following()
	if hud != null:
		hud.close_panels()
		hud.hide_cell()
	camera.position = Iso.cell_center_to_screen(x, y, float(map.get_height(x, y)))

## Mondo nuovo: si rifanno le mesh, la luce e l'inquadratura; la casella scelta,
## la persona scelta e l'inseguimento non esistono più.
func _on_world_replaced() -> void:
	if renderer == null or camera == null:
		return
	_stop_following()
	renderer.clock = runner.world.clock
	renderer.nature = runner.nature
	renderer.camera = camera
	renderer.setup(runner.terrain)
	day_night.clock = runner.world.clock
	if people != null:
		people.camera = camera
		people.runner = runner
		people.setup(runner.life, runner.terrain, runner.world.clock,
				runner.world.events)
	if village != null:
		village.clock = runner.world.clock
		village.setup(runner.life, runner.terrain, runner.belief)
	if hud != null:
		hud.close_panels()
		hud.hide_cell()
		hud.setup(runner)
	_start_camera()
	_apply_select()

## Inquadra tutta la terraferma con un margine, a qualunque misura di finestra.
func _fit_camera() -> void:
	if camera == null or runner == null or runner.terrain == null or runner.terrain.map == null:
		return
	var rect: Rect2 = CameraController.island_rect(runner.terrain.map, runner.terrain.max_height())
	camera.fit_to_rect(rect, _framed_view_size())

## Mette la camera sulla piazza del villaggio, con lo zoom d'apertura (o quello
## chiesto con `--zoom`); se il villaggio non c'è, inquadra tutta l'isola.
func _start_camera() -> void:
	if camera == null or runner == null or runner.life == null:
		return
	var info: Dictionary = runner.life.village_info()
	if int(info.get("plaza_x", -1)) < 0 or int(info.get("plaza_y", -1)) < 0:
		_fit_camera()
		return
	camera.position = village_center(runner.life, runner.terrain)
	var level: float = CameraController.village_zoom(_framed_view_size())
	if _zoom > 0.0:
		level = clampf(_zoom, CameraController.MIN_ZOOM, CameraController.MAX_ZOOM)
	camera.zoom = Vector2(level, level)

## Punto del mondo su cui puntare all'avvio: il centro della piazza del
## villaggio. (0, 0) se non c'è né piazza né mappa.
static func village_center(life: LifeSystem, terrain: TerrainSystem) -> Vector2:
	if life == null or terrain == null or terrain.map == null:
		return Vector2.ZERO
	var info: Dictionary = life.village_info()
	var x: int = int(info.get("plaza_x", -1))
	var y: int = int(info.get("plaza_y", -1))
	if x < 0 or y < 0:
		return Vector2.ZERO
	return Iso.cell_center_to_screen(x, y, float(terrain.map.get_height(x, y)))

## Pixel di schermo da inquadrare: la misura chiesta con `--size` se c'è,
## altrimenti quella vera della finestra.
func _framed_view_size() -> Vector2:
	if _window_size.x > 0 and _window_size.y > 0:
		return Vector2(_window_size)
	return get_viewport_rect().size

## Misura di finestra chiesta con `--size=LxA`: si applica prima di costruire la
## scena, così camera e pannelli nascono già giusti.
func _apply_window_size() -> void:
	if _window_size.x <= 0 or _window_size.y <= 0:
		return
	get_window().size = _window_size

## Lingua d'avvio: quella chiesta con `--lang`, altrimenti la scelta del
## giocatore e in mancanza la lingua del sistema (`LocaleSettings`).
func _apply_language() -> void:
	if not _lang.is_empty():
		LocaleSettings.apply(_lang)
		return
	LocaleSettings.apply(LocaleSettings.start_language())

func _save_screenshot() -> void:
	if _screenshot_path.is_empty():
		return
	var texture: ViewportTexture = get_viewport().get_texture()
	var image: Image = null if texture == null else texture.get_image()
	if image == null:
		push_error("Screenshot: la finestra non ha dato un'immagine (in --headless non si disegna)")
	else:
		var saved: int = image.save_png(_screenshot_path)
		if saved != OK:
			push_error("Screenshot: salvataggio fallito in %s (errore %d)"
					% [_screenshot_path, saved])
	get_tree().quit()

## Legge gli argomenti dopo `--`: modalità foto, misura, ora, stagione, giorni,
## cosa selezionare, pannello, lingua e zoom.
func _read_arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ARG_SCREENSHOT):
			_screenshot_path = argument.trim_prefix(ARG_SCREENSHOT)
		elif argument.begins_with(ARG_SIZE):
			_window_size = _size_from(argument.trim_prefix(ARG_SIZE))
		elif argument.begins_with(ARG_HOUR):
			_start_hour = clampi(int(argument.trim_prefix(ARG_HOUR)), 0, HOURS_PER_DAY - 1)
		elif argument.begins_with(ARG_SEASON):
			_start_season = _season_from(argument.trim_prefix(ARG_SEASON))
		elif argument.begins_with(ARG_DAYS):
			var text: String = argument.trim_prefix(ARG_DAYS).strip_edges()
			if text.is_valid_int():
				_days = clampi(int(text), 0, MAX_PHOTO_DAYS)
		elif argument.begins_with(ARG_MIRACLES):
			_read_miracles(argument.trim_prefix(ARG_MIRACLES))
		elif argument.begins_with(ARG_SELECT):
			_select_mode = argument.trim_prefix(ARG_SELECT).strip_edges().to_lower()
		elif argument.begins_with(ARG_PANEL):
			_panel_mode = panel_from(argument.trim_prefix(ARG_PANEL))
		elif argument.begins_with(ARG_LANG):
			_lang = language_from(argument.trim_prefix(ARG_LANG))
		elif argument.begins_with(ARG_ZOOM):
			_zoom = zoom_from(argument.trim_prefix(ARG_ZOOM))
		elif argument.begins_with(ARG_MOTION):
			_motion_path = argument.trim_prefix(ARG_MOTION)
		elif argument.begins_with(ARG_SCROLL):
			_scroll_belief = argument.trim_prefix(ARG_SCROLL).strip_edges().to_lower() \
					== SCROLL_BELIEF

## Legge `--miracles=tipo:numero` e riempie `_miracle_mode`/`_miracle_count`.
func _read_miracles(text: String) -> void:
	var parts: PackedStringArray = text.strip_edges().to_lower().split(MIRACLE_SEPARATOR)
	if parts.size() != 2:
		return
	var mode: String = miracles_from(parts[0])
	if mode.is_empty():
		return
	var count_text: String = parts[1].strip_edges()
	if not count_text.is_valid_int():
		return
	_miracle_mode = mode
	_miracle_count = clampi(int(count_text), 0, MAX_PHOTO_MIRACLES)

## Tipo di miracolo chiesto con `--miracles`: «gift», «punishment» o vuoto.
static func miracles_from(text: String) -> String:
	var lower: String = text.strip_edges().to_lower()
	if lower == MIRACLE_GIFT or lower == MIRACLE_PUNISHMENT:
		return lower
	return ""

## Fa accadere i miracoli chiesti con `--miracles`, uno al giorno su una persona
## viva in ordine di id (poi si ricomincia), prima dei giorni di `--days`.
func _cast_miracles() -> void:
	if _miracle_mode.is_empty() or _miracle_count <= 0 or runner == null \
			or runner.life == null or runner.world == null:
		return
	var command_type: String = LifeSystem.COMMAND_HEAL if _miracle_mode == MIRACLE_GIFT \
			else LifeSystem.COMMAND_HARM
	for index: int in range(_miracle_count):
		var alive: PackedInt32Array = runner.life.alive_ids()
		if alive.is_empty():
			return
		var person: int = int(alive[index % alive.size()])
		var args: Dictionary = {"id": person}
		if command_type == LifeSystem.COMMAND_HARM:
			args["amount"] = PHOTO_HARM_AMOUNT
		runner.world.commands.push(command_type, args, runner.world.clock.tick)
		runner.world.run(WorldClock.TICKS_PER_DAY)

## Fa avanzare il mondo di `_days` giorni prima che si disegni qualcosa: nella
## foto il villaggio è già vissuto (case nuove, gente nata e morta) e i
## fotogrammi non pagano niente di questo lavoro.
func _advance_days() -> void:
	if _days <= 0 or runner == null or runner.world == null:
		return
	var ticks: int = _days * WorldClock.TICKS_PER_DAY
	for _tick: int in range(ticks):
		runner.world.step()

## Apre la scheda della persona chiesta con `--select` (per ora solo la più
## vicina alla piazza) e la evidenzia sulla mappa.
func _apply_select() -> void:
	if _select_mode != SELECT_NEAREST or people == null or runner == null or runner.life == null:
		return
	var info: Dictionary = runner.life.village_info()
	var id: int = runner.life.nearest_person(int(info.get("plaza_x", -1)),
			int(info.get("plaza_y", -1)), SELECT_RADIUS)
	people.select(id)
	if hud != null and id >= 0:
		hud.show_person(id)

## Apre il pannello chiesto con `--panel` (modalità foto).
func _apply_photo_panel() -> void:
	if hud == null or _panel_mode.is_empty():
		return
	if _panel_mode == PANEL_CHRONICLE:
		hud.show_chronicle()
	elif _panel_mode == PANEL_BOOK:
		hud.show_book()

## La camera segue la persona scelta, sulla posizione che si vede davvero e con
## una scivolata morbida (la figura si muove già fluida: la camera non deve
## scattare né quando la si prende in consegna né quando la figura salta).
func _follow_tick(delta: float) -> void:
	if _follow_id < 0 or camera == null or people == null or runner == null:
		return
	if not bool(runner.life.person_info(_follow_id).get("alive", false)):
		_stop_following()
		return
	if people.shown_cell(_follow_id).x < 0.0:
		return
	var view: Vector2 = get_viewport_rect().size / camera.zoom.x
	camera.follow_point(people.shown_screen_position(_follow_id), delta, view.x * 0.5)

## Il giocatore ha chiesto di seguire una persona: se è già quella, smette.
func _on_follow_requested(person: int) -> void:
	if person < 0 or runner == null or runner.life == null:
		return
	if _follow_id == person:
		_stop_following()
		return
	_follow_id = person
	if hud != null:
		hud.set_following(person)
	if people != null:
		people.select(person)

func _stop_following() -> void:
	if _follow_id < 0:
		return
	_follow_id = NO_VALUE
	if hud != null:
		hud.set_following(NO_VALUE)

## Trascinare la mappa interrompe l'inseguimento.
func _on_view_moved() -> void:
	_stop_following()

## Il pulsante «Isola intera»: si smette di seguire e si guarda tutto.
func _on_island_requested() -> void:
	_stop_following()
	_fit_camera()

## La scheda di una persona si è aperta: la si evidenzia sulla mappa.
func _on_person_opened(person: int) -> void:
	if people != null:
		people.select(person)

func _on_person_closed() -> void:
	if people != null:
		people.select(-1)

## Nome del pannello chiesto con `--panel`: «chronicle», «book» o vuoto.
static func panel_from(text: String) -> String:
	var lower: String = text.strip_edges().to_lower()
	if lower == PANEL_CHRONICLE or lower == PANEL_BOOK:
		return lower
	return ""

## Lingua chiesta con `--lang`: «it», «en» o vuoto.
static func language_from(text: String) -> String:
	var lower: String = text.strip_edges().to_lower()
	if LocaleSettings.LANGUAGES.has(lower):
		return lower
	return ""

## Zoom chiesto con `--zoom`: un numero positivo (virgola o punto decimale),
## altrimenti 0 che vuol dire «nessuna richiesta».
static func zoom_from(text: String) -> float:
	var clean: String = text.strip_edges().replace(DECIMAL_COMMA, DECIMAL_POINT)
	if not clean.is_valid_float():
		return 0.0
	var value: float = float(clean)
	if value <= 0.0:
		return 0.0
	return value

## Misura di finestra da un testo «LxA» (per esempio «480x320»); (0, 0) se non si
## capisce.
func _size_from(text: String) -> Vector2i:
	var parts: PackedStringArray = text.strip_edges().to_lower().split(SIZE_SEPARATOR)
	if parts.size() != 2:
		return Vector2i.ZERO
	var width: int = int(parts[0]) if parts[0].strip_edges().is_valid_int() else 0
	var height: int = int(parts[1]) if parts[1].strip_edges().is_valid_int() else 0
	if width <= 0 or height <= 0:
		return Vector2i.ZERO
	return Vector2i(width, height)

## Stagione da un numero (0-3) o dal nome italiano; NO_VALUE se non si capisce.
func _season_from(text: String) -> int:
	var lower: String = text.strip_edges().to_lower()
	if lower.is_valid_int():
		return clampi(int(lower), 0, WorldClock.SEASONS_PER_YEAR - 1)
	for index: int in range(WorldClock.SEASON_NAMES.size()):
		if WorldClock.SEASON_NAMES[index].to_lower() == lower:
			return index
	return NO_VALUE

## Sposta l'orologio all'ora e stagione richieste e ferma il mondo: solo in
## modalità foto, così la foto mostra subito il momento giusto e sempre lo
## stesso stato (la velocità è sempre «Pausa»). L'anno e il giorno restano quelli
## raggiunti con `--days`.
func _apply_photo_time() -> void:
	if _screenshot_path.is_empty():
		return
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var clock: WorldClock = runner.world.clock
	var season: int = _start_season if _start_season != NO_VALUE else clock.season()
	var hour: int = _start_hour if _start_hour != NO_VALUE else clock.hour()
	# il giorno raggiunto con `--days` resta (prima si tornava al giorno 1 della stagione)
	var day: int = clock.day_of_season()
	clock.tick = clock.year() * WorldClock.TICKS_PER_YEAR + season * WorldClock.TICKS_PER_SEASON \
			+ day * WorldClock.TICKS_PER_DAY + hour * WorldClock.TICKS_PER_HOUR

# --- prova del movimento fluido ----------------------------------------------

## Prepara la striscia del movimento: il mondo gira a 1x (un passo al secondo) e
## fra qualche fotogramma si comincia a scattare.
func _start_motion_photo() -> void:
	if _motion_path.is_empty():
		return
	runner.set_speed(1)
	_motion_settle = MOTION_SETTLE_FRAMES

## Un fotogramma della prova: si aspetta l'assestamento, si sceglie la persona da
## fotografare e poi si scatta uno ogni `MOTION_STEP_SECONDS` secondi reali.
func _motion_tick(delta: float) -> void:
	if _motion_settle > 0:
		_motion_settle -= 1
		if _motion_settle == 0 and not _begin_motion_photo():
			get_tree().quit(1)
		return
	if _motion_walker < 0 or _motion_frames.size() >= MOTION_FRAMES:
		_finish_motion_photo()
		return
	_motion_clock += maxf(delta, 0.0)
	if not _motion_frames.is_empty() and _motion_clock < MOTION_STEP_SECONDS:
		return
	# Il primo scatto è subito; i successivi ogni sesto di secondo esatto.
	_motion_clock = 0.0 if _motion_frames.is_empty() \
			else _motion_clock - MOTION_STEP_SECONDS
	_capture_motion_frame()

## Sceglie chi cammina (con un secondo di cammino davanti) e mette la camera su di
## lui allo zoom della prova. Falso se non c'è nessuno da fotografare.
func _begin_motion_photo() -> bool:
	if people == null or runner == null or runner.life == null or camera == null:
		return false
	_motion_walker = _motion_walker_id()
	if _motion_walker < 0:
		push_error("Movimento: nessuno sta camminando, niente da fotografare")
		return false
	if hud != null:
		hud.close_panels()
		hud.hide_cell()
	people.select(_motion_walker)
	camera.zoom = Vector2(MOTION_ZOOM, MOTION_ZOOM)
	camera.position = people.shown_screen_position(_motion_walker)
	print("movimento: persona %d, zoom %.1f, %d fotogrammi ogni %.3f s"
			% [_motion_walker, MOTION_ZOOM, MOTION_FRAMES, MOTION_STEP_SECONDS])
	return true

## Prima persona che sta camminando e ha ancora abbastanza strada davanti, la più
## vicina alla piazza (così si vede sul terreno del villaggio). Se nessuno sta
## camminando si fa girare un po' il mondo e si riprova.
func _motion_walker_id() -> int:
	for _attempt: int in range(MOTION_SEARCH_TRIES):
		var population: LifePopulation = runner.life.population
		var info: Dictionary = runner.life.village_info()
		var plaza_x: int = int(info.get("plaza_x", 0))
		var plaza_y: int = int(info.get("plaza_y", 0))
		var best: int = NO_VALUE
		var best_distance: int = 1 << 30
		for id: int in runner.life.alive_ids():
			if int(population.target_x[id]) < 0 or int(population.indoors[id]) != 0:
				continue
			var left: int = population.path[id].size() - int(population.path_step[id])
			if left < MOTION_MIN_STEPS:
				continue
			var distance: int = absi(int(population.pos_x[id]) - plaza_x) \
					+ absi(int(population.pos_y[id]) - plaza_y)
			if distance < best_distance:
				best_distance = distance
				best = id
		if best >= 0:
			return best
		runner.world.run(MOTION_SEARCH_TICKS)
	return NO_VALUE

## Scatta un fotogramma della finestra e ricorda dove sta la persona: alla fine
## serve a ritagliare tutti i riquadri attorno allo stesso punto.
func _capture_motion_frame() -> void:
	var viewport: Viewport = get_viewport()
	var texture: ViewportTexture = null if viewport == null else viewport.get_texture()
	var image: Image = null if texture == null else texture.get_image()
	if image == null:
		push_error("Movimento: la finestra non ha dato un'immagine (in --headless non si disegna)")
		get_tree().quit(1)
		return
	_motion_frames.append(image)
	var canvas: Transform2D = viewport.get_canvas_transform()
	_motion_points.append(canvas * people.shown_screen_position(_motion_walker))
	print("movimento: fotogramma %d preso al tempo %.3f s" % [_motion_frames.size(),
			float(_motion_frames.size() - 1) * MOTION_STEP_SECONDS])

## Mette i fotogrammi in fila (ritagliati attorno alla camminata, così la figura
## si vede muovere) e salva l'immagine.
func _finish_motion_photo() -> void:
	if not _motion_path.is_empty():
		var strip: Image = _motion_strip()
		if strip == null:
			get_tree().quit(1)
			return
		var saved: int = strip.save_png(_motion_path)
		if saved != OK:
			push_error("Movimento: salvataggio fallito in %s (errore %d)"
					% [_motion_path, saved])
			get_tree().quit(1)
			return
		print("Movimento: %s (%dx%d)" % [_motion_path, strip.get_width(),
				strip.get_height()])
	_motion_path = ""
	get_tree().quit(0)

## La striscia vera e propria: ogni fotogramma ritagliato attorno alla camminata,
## in `MOTION_COLUMNS` colonne. Null se i fotogrammi non ci sono.
func _motion_strip() -> Image:
	if _motion_frames.is_empty() or _motion_frames.size() < MOTION_FRAMES:
		push_error("Movimento: fotogrammi presi %d su %d" % [_motion_frames.size(),
				MOTION_FRAMES])
		return null
	var size: Vector2i = _motion_frames[0].get_size()
	var crop: Vector2i = Vector2i(size.x / MOTION_COLUMNS, size.y / MOTION_ROWS)
	var frame: Rect2i = _motion_crop_rect(crop, size)
	var strip: Image = Image.create(crop.x * MOTION_COLUMNS, crop.y * MOTION_ROWS, false,
			_motion_frames[0].get_format())
	for index: int in range(MOTION_FRAMES):
		var part: Image = _motion_frames[index].get_region(frame)
		if part == null:
			continue
		var column: int = index % MOTION_COLUMNS
		@warning_ignore("integer_division")
		var row: int = index / MOTION_COLUMNS
		strip.blit_rect(part, Rect2i(Vector2i.ZERO, crop),
				Vector2i(column * crop.x, row * crop.y))
	# La finestra intera, come dice il nome del file (i riquadri sono arrotondati
	# alla casella intera, quindi la striscia può essere di qualche pixel più
	# stretta).
	if strip.get_size() != size:
		strip.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	return strip

## Il riquadro da ritagliare in ogni fotogramma: sempre lo stesso, centrato su
## dove è passata la persona, così nella striscia la si vede spostarsi.
func _motion_crop_rect(crop: Vector2i, size: Vector2i) -> Rect2i:
	var lowest: Vector2 = Vector2(INF, INF)
	var highest: Vector2 = Vector2(-INF, -INF)
	for point: Vector2 in _motion_points:
		lowest = Vector2(minf(lowest.x, point.x), minf(lowest.y, point.y))
		highest = Vector2(maxf(highest.x, point.x), maxf(highest.y, point.y))
	var centre: Vector2 = (lowest + highest) * 0.5
	var left: int = clampi(int(centre.x) - crop.x / 2, 0, maxi(size.x - crop.x, 0))
	var top: int = clampi(int(centre.y) - crop.y / 2, 0, maxi(size.y - crop.y, 0))
	return Rect2i(Vector2i(left, top), crop)
