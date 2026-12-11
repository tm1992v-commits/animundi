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
## Tocco e clic: prima si cerca una persona vicino al punto (e si apre la sua
## scheda), altrimenti si apre il pannello della casella. Trascinare la mappa
## interrompe l'inseguimento di una persona.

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

func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	_read_arguments()
	_apply_window_size()
	_apply_language()
	_mouse_preview = not DisplayServer.is_touchscreen_available()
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

func _process(_delta: float) -> void:
	_follow_tick()
	if _mouse_preview:
		_update_hovered_cell()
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
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_point
	var local: Vector2 = renderer.to_local(world)
	var map: TerrainMap = runner.terrain.map
	var cell: Vector2i = Iso.screen_to_tile(local, Callable(self, "_height_at"),
			runner.terrain.max_height())
	if not map.in_bounds(cell.x, cell.y):
		return Vector2i(-1, -1)
	return cell

## Altezza della casella, usata dalla proiezione inversa (solo lettura).
func _height_at(x: int, y: int) -> int:
	if runner == null or runner.terrain == null or runner.terrain.map == null:
		return NO_VALUE
	return runner.terrain.map.get_height(x, y)

## Tocco o clic sulla mappa: prima la persona (se c'è), poi la casella; fuori
## dalla terra si chiude il pannello della casella.
func _on_tapped(screen_point: Vector2) -> void:
	if hud == null:
		return
	var cell: Vector2i = _cell_at_screen(screen_point)
	if cell.x < 0:
		hud.hide_cell()
		return
	var person: int = TapTarget.pick(runner.life, cell)
	if person >= 0:
		hud.show_person(person)
		return
	var map: TerrainMap = runner.terrain.map
	hud.show_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))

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

## La camera segue la persona scelta, sulla posizione che si vede davvero.
func _follow_tick() -> void:
	if _follow_id < 0 or camera == null or people == null or runner == null:
		return
	if not bool(runner.life.person_info(_follow_id).get("alive", false)):
		_stop_following()
		return
	if people.shown_cell(_follow_id).x < 0.0:
		return
	camera.position = people.shown_screen_position(_follow_id)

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
## stesso stato (la velocità è sempre «Pausa»). L'anno in corso resta quello
## raggiunto con `--days`.
func _apply_photo_time() -> void:
	if _screenshot_path.is_empty():
		return
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var clock: WorldClock = runner.world.clock
	var season: int = _start_season if _start_season != NO_VALUE else clock.season()
	var hour: int = _start_hour if _start_hour != NO_VALUE else clock.hour()
	clock.tick = clock.year() * WorldClock.TICKS_PER_YEAR + season * WorldClock.TICKS_PER_SEASON \
			+ hour * WorldClock.TICKS_PER_HOUR
