# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node2D
## Scena principale: crea da codice il mondo che gira (`SimulationRunner`), chi
## lo disegna (terreno, luce del giorno) e chi lo guarda (camera, pannelli), e
## li collega. Non contiene regole: quelle stanno in `sim/`.
##
## Con `--screenshot=FILE.png` (dopo `--`) aspetta qualche fotogrammi, salva
## l'immagine della finestra e chiude: è la modalità foto del direttore. Con
## `--size=LxA` (per esempio `--size=480x320`) imposta la misura della finestra
## prima della foto, con `--hour=H` e `--season=S` sceglie l'ora e la stagione di
## partenza (sempre e solo in modalità foto). In modalità foto il mondo resta in
## pausa, così due foto dello stesso mondo sono identiche.
##
## Con `--days=N` il mondo avanza di N giorni prima che si disegni qualcosa (la
## foto mostra un villaggio già vissuto), con `--select=nearest` si evidenzia la
## persona viva più vicina alla piazza.
##
## Tocco e clic: la camera segnala il punto toccato e qui si traduce in casella
## (sola lettura della mappa) per il pannello dell'interfaccia.

const SKY_COLOR: Color = Color("#182242")   # 24, 34, 66 come l'esempio
## Fotogrammi di attesa prima di salvare la foto: la scena deve essere finita.
const SCREENSHOT_FRAMES: int = 30
const ARG_SCREENSHOT: String = "--screenshot="
const ARG_SIZE: String = "--size="
const ARG_HOUR: String = "--hour="
const ARG_SEASON: String = "--season="
const ARG_DAYS: String = "--days="
const ARG_SELECT: String = "--select="
const SELECT_NEAREST: String = "nearest"
## Quante caselle attorno alla piazza si guardano per `--select=nearest`.
const SELECT_RADIUS: int = 64
## Tetto ai giorni chiesti con `--days`: oltre, la foto metterebbe troppo a
## venire (un anno di mondo sono più di cinquantamila tick).
const MAX_PHOTO_DAYS: int = 365
const HOURS_PER_DAY: int = 24
const NO_VALUE: int = -1
## Fra larghezza e altezza in `--size=480x320`.
const SIZE_SEPARATOR: String = "x"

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
## Cosa selezionare all'avvio (`nearest` o niente).
var _select_mode: String = ""
## Misura di finestra chiesta con `--size`; (0, 0) = quella del progetto.
var _window_size: Vector2i = Vector2i.ZERO
## Vero se ha senso l'anteprima della casella sotto il mouse: su uno schermo a
## dita il puntatore non esiste e l'anteprima sporcherebbe solo la mappa.
var _mouse_preview: bool = false

func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	_read_arguments()
	_apply_window_size()
	_mouse_preview = not DisplayServer.is_touchscreen_available()
	runner = SimulationRunner.new()
	add_child(runner)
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
	_fit_camera()
	renderer.camera = camera
	people = PeopleRenderer.new()
	people.life = runner.life
	people.terrain = runner.terrain
	people.clock = runner.world.clock
	people.camera = camera
	add_child(people)
	people.setup(runner.life, runner.terrain, runner.world.clock)
	village = VillageRenderer.new()
	village.clock = runner.world.clock
	add_child(village)
	village.setup(runner.life, runner.terrain)
	hud = HUD.new()
	add_child(hud)
	hud.setup(runner)
	runner.world_replaced.connect(_on_world_replaced)
	_apply_select()

func _process(_delta: float) -> void:
	if _mouse_preview:
		_update_hovered_cell()
	if _screenshot_path.is_empty():
		return
	_screenshot_frames += 1
	if _screenshot_frames >= SCREENSHOT_FRAMES:
		_save_screenshot()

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

## Tocco o clic sulla mappa: apre il pannello della casella, o lo chiude se il
## dito è finito fuori dalla terra.
func _on_tapped(screen_point: Vector2) -> void:
	if hud == null:
		return
	var cell: Vector2i = _cell_at_screen(screen_point)
	if cell.x < 0:
		hud.hide_cell()
		return
	var map: TerrainMap = runner.terrain.map
	hud.show_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))

## Mondo nuovo: si rifanno le mesh, la luce e l'inquadratura; la casella scelta
## e la persona scelta non esistono più.
func _on_world_replaced() -> void:
	if renderer == null or camera == null:
		return
	renderer.clock = runner.world.clock
	renderer.nature = runner.nature
	renderer.camera = camera
	renderer.setup(runner.terrain)
	day_night.clock = runner.world.clock
	if people != null:
		people.camera = camera
		people.setup(runner.life, runner.terrain, runner.world.clock)
	if village != null:
		village.clock = runner.world.clock
		village.setup(runner.life, runner.terrain)
	if hud != null:
		hud.hide_cell()
	_fit_camera()
	_apply_select()

## Inquadra tutta la terraferma con un margine, a qualunque misura di finestra.
func _fit_camera() -> void:
	if camera == null or runner == null or runner.terrain == null or runner.terrain.map == null:
		return
	var rect: Rect2 = CameraController.island_rect(runner.terrain.map, runner.terrain.max_height())
	camera.fit_to_rect(rect, _framed_view_size())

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

## Legge gli argomenti dopo `--`: modalità foto, misura, ora, stagione, giorni e
## cosa selezionare.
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
		elif argument.begins_with(ARG_SELECT):
			_select_mode = argument.trim_prefix(ARG_SELECT).strip_edges().to_lower()

## Fa avanzare il mondo di `_days` giorni prima che si disegni qualcosa: nella
## foto il villaggio è già vissuto (case nuove, gente nata e morta) e i
## fotogrammi non pagano niente di questo lavoro.
func _advance_days() -> void:
	if _days <= 0 or runner == null or runner.world == null:
		return
	var ticks: int = _days * WorldClock.TICKS_PER_DAY
	for _tick: int in range(ticks):
		runner.world.step()

## Evidenzia la persona chiesta con `--select` (per ora solo la più vicina alla
## piazza): la scheda arriverà con il resto dell'interfaccia.
func _apply_select() -> void:
	if _select_mode != SELECT_NEAREST or people == null or runner == null or runner.life == null:
		return
	var info: Dictionary = runner.life.village_info()
	var id: int = runner.life.nearest_person(int(info.get("plaza_x", -1)),
			int(info.get("plaza_y", -1)), SELECT_RADIUS)
	people.select(id)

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
