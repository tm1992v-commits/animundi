# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node2D
## Scena principale: crea da codice il mondo che gira (`SimulationRunner`), chi
## lo disegna (terreno, luce del giorno) e chi lo guarda (camera, pannelli), e
## li collega. Non contiene regole: quelle stanno in `sim/`.
##
## Con `--screenshot=FILE.png` (dopo `--`) aspetta qualche fotogramma, salva
## l'immagine della finestra e chiude: è la modalità foto del direttore. Con
## `--hour=H` e `--season=S` sceglie l'ora e la stagione di partenza, sempre e
## solo in modalità foto.

const SKY_COLOR: Color = Color("#182242")   # 24, 34, 66 come l'esempio
## Fotogrammi di attesa prima di salvare la foto: la scena deve essere finita.
const SCREENSHOT_FRAMES: int = 30
const ARG_SCREENSHOT: String = "--screenshot="
const ARG_HOUR: String = "--hour="
const ARG_SEASON: String = "--season="
const HOURS_PER_DAY: int = 24
const NO_VALUE: int = -1

var runner: SimulationRunner = null
var renderer: TerrainRenderer = null
var day_night: DayNight = null
var camera: CameraController = null
var hud: HUD = null

var _screenshot_path: String = ""
var _screenshot_frames: int = 0
var _start_hour: int = NO_VALUE
var _start_season: int = NO_VALUE

func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	_read_arguments()
	runner = SimulationRunner.new()
	add_child(runner)
	_apply_photo_time()
	renderer = TerrainRenderer.new()
	renderer.clock = runner.world.clock
	add_child(renderer)
	renderer.setup(runner.terrain)
	day_night = DayNight.new()
	day_night.clock = runner.world.clock
	day_night.color = DayNight.color_for_minute(runner.world.clock.minute_of_day())
	add_child(day_night)
	camera = CameraController.new()
	add_child(camera)
	camera.fit_to_viewport(renderer.world_bounds())
	hud = HUD.new()
	add_child(hud)
	hud.setup(runner)
	runner.world_replaced.connect(_on_world_replaced)

func _process(_delta: float) -> void:
	_update_hovered_cell()
	if _screenshot_path.is_empty():
		return
	_screenshot_frames += 1
	if _screenshot_frames >= SCREENSHOT_FRAMES:
		_save_screenshot()

## Casella sotto il mouse, letta (mai scritta) dalla mappa del terreno.
func _update_hovered_cell() -> void:
	if hud == null or runner == null or runner.terrain == null or runner.terrain.map == null:
		return
	var map: TerrainMap = runner.terrain.map
	var point: Vector2 = renderer.to_local(get_global_mouse_position())
	var cell: Vector2i = Iso.screen_to_tile(point, Callable(self, "_height_at"),
			runner.terrain.max_height())
	if map.in_bounds(cell.x, cell.y):
		hud.set_hovered_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))
	else:
		hud.set_hovered_cell(Vector2i(-1, -1), -1, 0)

## Altezza della casella, usata dalla proiezione inversa (solo lettura).
func _height_at(x: int, y: int) -> int:
	if runner == null or runner.terrain == null or runner.terrain.map == null:
		return NO_VALUE
	return runner.terrain.map.get_height(x, y)

## Mondo nuovo: si rifanno le mesh, la luce e l'inquadratura.
func _on_world_replaced() -> void:
	if renderer == null or camera == null:
		return
	renderer.clock = runner.world.clock
	renderer.setup(runner.terrain)
	day_night.clock = runner.world.clock
	camera.fit_to_viewport(renderer.world_bounds())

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

## Legge gli argomenti dopo `--`: modalità foto, ora e stagione.
func _read_arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ARG_SCREENSHOT):
			_screenshot_path = argument.trim_prefix(ARG_SCREENSHOT)
		elif argument.begins_with(ARG_HOUR):
			_start_hour = clampi(int(argument.trim_prefix(ARG_HOUR)), 0, HOURS_PER_DAY - 1)
		elif argument.begins_with(ARG_SEASON):
			_start_season = _season_from(argument.trim_prefix(ARG_SEASON))

## Stagione da un numero (0-3) o dal nome italiano; NO_VALUE se non si capisce.
func _season_from(text: String) -> int:
	var lower: String = text.strip_edges().to_lower()
	if lower.is_valid_int():
		return clampi(int(lower), 0, WorldClock.SEASONS_PER_YEAR - 1)
	for index: int in range(WorldClock.SEASON_NAMES.size()):
		if WorldClock.SEASON_NAMES[index].to_lower() == lower:
			return index
	return NO_VALUE

## Sposta l'orologio all'ora e stagione richieste: solo in modalità foto e solo
## prima di disegnare, così la foto mostra subito il momento giusto.
func _apply_photo_time() -> void:
	if _screenshot_path.is_empty():
		return
	var clock: WorldClock = runner.world.clock
	var season: int = _start_season if _start_season != NO_VALUE else clock.season()
	var hour: int = _start_hour if _start_hour != NO_VALUE else clock.hour()
	clock.tick = season * WorldClock.TICKS_PER_SEASON + hour * WorldClock.TICKS_PER_HOUR
