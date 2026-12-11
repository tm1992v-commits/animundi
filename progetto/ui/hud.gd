# SPDX-License-Identifier: AGPL-3.0-or-later
class_name HUD
extends CanvasLayer
## Pannelli dell'osservatore, costruiti da codice (nessun file di tema) e grandi
## a misura dello schermo: da 480×320 con le dita fino al monitor del PC.
##
## Due disposizioni, scelte dalla larghezza della finestra (`UiScale.is_compact`):
## - normale (800 px e oltre): in alto a sinistra data, velocità scelta, velocità
##   davvero ottenuta e FPS con i cinque pulsanti della velocità; in alto a destra
##   il seme e «Nuovo mondo»; in basso a destra l'anteprima della casella sotto il
##   mouse;
## - compatta (sotto 800 px): una sola barra in alto con data corta, un pulsante
##   Pausa/Play, un pulsante che cicla 1x→10x→100x→1000x e «☰» che apre il menu
##   (seme, FPS, «Nuovo mondo»).
## In tutte e due, la casella scelta (tocco o clic) apre in basso a destra un
## pannello con coordinate, bioma e altezza, e un «×» per chiuderlo.
##
## La scala dell'interfaccia viene dal lato corto della finestra (`UiScale`) e si
## ricalcola quando la finestra cambia misura. Nessun pannello esce dallo schermo.
##
## Legge il mondo e manda comandi solo al `SimulationRunner` (velocità e nuovo
## seme): non tocca mai lo stato della simulazione.

const MARGIN: float = 12.0
const FONT_SIZE: float = 17.0
const CONTENT_MARGIN: float = 8.0
const SEPARATION: float = 6.0
const CORNER_RADIUS: int = 6
## Misure minime di un pulsante: l'altezza è quella che rende un pulsante
## toccabile col dito (40 px, moltiplicati per la scala dell'interfaccia).
const BUTTON_MIN_WIDTH: float = 66.0
const BUTTON_MIN_HEIGHT: float = 40.0
const PANEL_COLOR: Color = Color(0.05, 0.08, 0.14, 0.82)
const TEXT_COLOR: Color = Color(0.94, 0.96, 1.0)
const ACTIVE_COLOR: Color = Color(1.0, 0.85, 0.45)
## Testi dei pulsanti della velocità, nell'ordine di SimulationRunner.SPEEDS.
const SPEED_LABELS: PackedStringArray = ["Pausa", "1x", "10x", "100x", "1000x"]
## Tasti che scelgono la velocità, nello stesso ordine (0 = Spazio).
const SPEED_KEYS: PackedInt32Array = [KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4]
## Velocità che si toccano in fila col pulsante unico della barra compatta.
const SPEED_CYCLE: PackedInt32Array = [1, 10, 100, 1000]
## Simboli dei pulsanti (semplici caratteri di testo, nessuna immagine).
const PAUSE_GLYPH: String = "⏸"
const PLAY_GLYPH: String = "▶"
const MENU_GLYPH: String = "☰"
const CLOSE_GLYPH: String = "×"
const NEW_WORLD_LABEL: String = "Nuovo mondo"
## Quante lettere della stagione si vedono nella data corta («Pri», «Est»…).
const SHORT_SEASON_LETTERS: int = 3
## Limite (escluso) del seme casuale chiesto dal pulsante «Nuovo mondo».
const RANDOM_SEED_LIMIT: int = 1000000
## Testo dell'anteprima quando il mouse è fuori dalla mappa.
const OUTSIDE_TEXT: String = "Fuori mappa"

## Chi fa girare il mondo; senza, i pannelli restano vuoti.
var runner: SimulationRunner = null
## Scala dell'interfaccia in uso (da `UiScale`).
var ui_scale: float = UiScale.MIN_SCALE
## Vero quando vale la barra unica (finestra stretta).
var compact: bool = false

## Scala con cui sono già stati rifatti font, margini e pulsanti.
var _applied_scale: float = -1.0
## Velocità da riprendere quando si toglie la pausa.
var _speed_before_pause: int = SimulationRunner.START_SPEED
var _shown_speed: int = -2
var _menu_open: bool = false
var _cell_visible: bool = false
var _hovered_text: String = ""

var _info_panel: PanelContainer
var _info_label: Label
var _speed_buttons: Array[Button] = []
var _world_panel: PanelContainer
var _seed_label: Label
var _hover_panel: PanelContainer
var _hover_label: Label
var _compact_bar: PanelContainer
var _compact_label: Label
var _pause_button: Button
var _speed_cycle_button: Button
var _menu_button: Button
var _menu_panel: PanelContainer
var _menu_seed_label: Label
var _menu_fps_label: Label
var _cell_panel: PanelContainer
var _cell_label: Label
var _cell_close_button: Button
## Tutti i pannelli, i testi e i pulsanti: servono a scalare e a disporre.
var _panels: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _buttons: Array[Button] = []
var _square_buttons: Array[Button] = []
var _boxes: Array[BoxContainer] = []

func _ready() -> void:
	layer = 1
	build()
	apply_view_size(_viewport_size())
	get_viewport().size_changed.connect(_on_view_size_changed)

## Costruisce tutti i pannelli. Lo chiama `_ready`; i test lo chiamano da soli
## per misurare la disposizione senza aprire una finestra.
func build() -> void:
	if _info_panel != null:
		return
	_build_normal_panels()
	_build_compact_bar()
	_build_menu_panel()
	_build_cell_panel()
	set_hovered_cell(Vector2i(-1, -1), -1, 0)

## Aggancia il runner: da qui in poi i pannelli mostrano il mondo.
func setup(simulation_runner: SimulationRunner) -> void:
	runner = simulation_runner
	_shown_speed = -2
	_refresh()

func _process(_delta: float) -> void:
	apply_view_size(_viewport_size())

## Ricalcola scala e disposizione per una finestra di `view_size` pixel. Si
## chiama al cambio di misura, a ogni fotogramma e dai test.
func apply_view_size(view_size: Vector2) -> void:
	compact = UiScale.is_compact(view_size.x)
	_refresh()
	var wanted: float = UiScale.for_window(view_size)
	if not is_equal_approx(wanted, _applied_scale):
		_applied_scale = wanted
		ui_scale = wanted
		_apply_scale()
	_show_mode_panels()
	_layout_panels(view_size)

## Vero se il punto (pixel di schermo) cade sopra un pannello dell'interfaccia
## che si vede davvero (un pannello nascosto, o un'interfaccia spenta, non ferma
## i tocchi).
func over_interface(point: Vector2) -> bool:
	for panel: PanelContainer in _panels:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return true
	return false

## Testo della casella sotto il mouse, come lo scrive il pannello.
func set_hovered_cell(cell: Vector2i, biome_id: int, height: int) -> void:
	if cell.x < 0 or cell.y < 0 or biome_id < 0:
		_hovered_text = OUTSIDE_TEXT
		return
	_hovered_text = "Casella (%d, %d) · %s · altezza %d" % [
		cell.x, cell.y, TerrainMap.biome_name(biome_id).capitalize(), height]

## Mostra il pannello della casella scelta; fuori dalla mappa lo chiude.
func show_cell(cell: Vector2i, biome_id: int, height: int) -> void:
	if cell.x < 0 or cell.y < 0 or biome_id < 0:
		hide_cell()
		return
	_cell_label.text = "Casella (%d, %d)\n%s · altezza %d" % [
		cell.x, cell.y, TerrainMap.biome_name(biome_id).capitalize(), height]
	_cell_visible = true
	_show_mode_panels()

## Chiude il pannello della casella scelta (pulsante «×»).
func hide_cell() -> void:
	_cell_visible = false
	_show_mode_panels()

## Vero se vale la barra unica (finestra stretta).
func is_compact() -> bool:
	return compact

## Vero se il pannello della casella scelta è aperto.
func is_cell_open() -> bool:
	return _cell_visible

## Vero se il menu della barra compatta è aperto.
func is_menu_open() -> bool:
	return _menu_open

## Cambia velocità dall'esterno (per esempio dai tasti).
func select_speed(value: int) -> void:
	if runner == null or not SimulationRunner.is_valid_speed(value):
		return
	if value == 0 and runner.speed != 0:
		_speed_before_pause = runner.speed
	runner.set_speed(value)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_block_touch((event as InputEventScreenTouch).position)
		return
	if event is InputEventScreenDrag:
		_block_touch((event as InputEventScreenDrag).position)
		return
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	for index: int in range(SPEED_KEYS.size()):
		if key.keycode != SPEED_KEYS[index]:
			continue
		var wanted: int = SimulationRunner.SPEEDS[index]
		if wanted == 0 and runner != null and runner.speed != 0:
			select_speed(0)
		elif wanted == 0:
			select_speed(_speed_before_pause)
		else:
			select_speed(wanted)
		get_viewport().set_input_as_handled()
		return

## Un dito che tocca l'interfaccia non deve arrivare alla camera: i pulsanti lo
## ricevono come mouse emulato da Godot, la mappa sotto non deve muoversi.
func _block_touch(point: Vector2) -> void:
	if over_interface(point):
		get_viewport().set_input_as_handled()

# --- costruzione dei pannelli ------------------------------------------------

func _build_normal_panels() -> void:
	_info_panel = _make_panel()
	var info_box: VBoxContainer = _make_box(false)
	_info_label = _make_label()
	info_box.add_child(_info_label)
	info_box.add_child(_make_speed_buttons())
	_info_panel.add_child(info_box)
	add_child(_info_panel)
	_world_panel = _make_panel()
	var world_box: VBoxContainer = _make_box(false)
	_seed_label = _make_label()
	world_box.add_child(_seed_label)
	var new_world_button: Button = _make_button(NEW_WORLD_LABEL)
	new_world_button.pressed.connect(_on_new_world_pressed)
	world_box.add_child(new_world_button)
	_world_panel.add_child(world_box)
	add_child(_world_panel)
	_hover_panel = _make_panel()
	_hover_label = _make_label()
	_hover_label.text = ""
	_hover_panel.add_child(_hover_label)
	add_child(_hover_panel)

func _build_compact_bar() -> void:
	_compact_bar = _make_panel()
	var row: HBoxContainer = _make_box(true)
	_compact_label = _make_label()
	_compact_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_compact_label)
	_pause_button = _make_square_button(PAUSE_GLYPH)
	_pause_button.pressed.connect(_on_pause_pressed)
	row.add_child(_pause_button)
	_speed_cycle_button = _make_button(SPEED_LABELS[1])
	_speed_cycle_button.pressed.connect(_on_speed_cycle_pressed)
	row.add_child(_speed_cycle_button)
	_menu_button = _make_square_button(MENU_GLYPH)
	_menu_button.pressed.connect(_on_menu_pressed)
	row.add_child(_menu_button)
	_compact_bar.add_child(row)
	add_child(_compact_bar)

func _build_menu_panel() -> void:
	_menu_panel = _make_panel()
	var box: VBoxContainer = _make_box(false)
	_menu_seed_label = _make_label()
	_menu_fps_label = _make_label()
	var new_world_button: Button = _make_button(NEW_WORLD_LABEL)
	new_world_button.pressed.connect(_on_new_world_pressed)
	box.add_child(_menu_seed_label)
	box.add_child(_menu_fps_label)
	box.add_child(new_world_button)
	_menu_panel.add_child(box)
	add_child(_menu_panel)

func _build_cell_panel() -> void:
	_cell_panel = _make_panel()
	var row: HBoxContainer = _make_box(true)
	_cell_label = _make_label()
	_cell_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_cell_label)
	_cell_close_button = _make_square_button(CLOSE_GLYPH)
	_cell_close_button.pressed.connect(_on_close_cell_pressed)
	row.add_child(_cell_close_button)
	_cell_panel.add_child(row)
	add_child(_cell_panel)

func _make_speed_buttons() -> HBoxContainer:
	var row: HBoxContainer = _make_box(true)
	for index: int in range(SimulationRunner.SPEEDS.size()):
		var button: Button = _make_button(SPEED_LABELS[index])
		var value: int = SimulationRunner.SPEEDS[index]
		button.pressed.connect(_on_speed_button_pressed.bind(value))
		row.add_child(button)
		_speed_buttons.append(button)
	return row

# --- stato mostrato ----------------------------------------------------------

## Riempie i testi con lo stato attuale del mondo.
func _refresh() -> void:
	if runner == null or runner.world == null:
		return
	var clock: WorldClock = runner.world.clock
	var minute: int = clock.minute_of_day()
	_hover_label.text = _hovered_text
	if compact:
		_compact_label.text = "%s · %s · g%d · %02d:%02d" % [
			"A%d" % (clock.year() + 1),
			clock.season_name().substr(0, SHORT_SEASON_LETTERS),
			clock.day_of_season() + 1,
			clock.hour(),
			minute % WorldClock.MINUTES_PER_HOUR,
		]
		_pause_button.text = PLAY_GLYPH if runner.speed == 0 else PAUSE_GLYPH
		_speed_cycle_button.text = _speed_text(_resume_speed())
		_menu_seed_label.text = "Seme %d" % runner.world_seed
		_menu_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	else:
		var real_text: String = "%.1fx" % runner.real_speed
		if runner.speed <= 0:
			real_text = "fermo"
		_info_label.text = "Anno %d · %s · giorno %d · %02d:%02d\nVelocità %s · reale %s · %d FPS" % [
			clock.year() + 1,
			clock.season_name(),
			clock.day_of_season() + 1,
			clock.hour(),
			minute % WorldClock.MINUTES_PER_HOUR,
			_speed_text(runner.speed),
			real_text,
			Engine.get_frames_per_second(),
		]
		_seed_label.text = "Seme %d" % runner.world_seed
	if runner.speed != _shown_speed:
		_shown_speed = runner.speed
		_highlight_speed()

## Velocità con cui ripartirebbe il mondo premendo ▶ (o ciclando la velocità).
func _resume_speed() -> int:
	return _speed_before_pause if runner != null and runner.speed == 0 else runner.speed

func _speed_text(value: int) -> String:
	var index: int = SimulationRunner.SPEEDS.find(value)
	if index < 0:
		return "%dx" % value
	return SPEED_LABELS[index]

func _highlight_speed() -> void:
	for index: int in range(_speed_buttons.size()):
		var button: Button = _speed_buttons[index]
		var active: bool = SimulationRunner.SPEEDS[index] == _shown_speed
		button.add_theme_color_override("font_color", ACTIVE_COLOR if active else TEXT_COLOR)

# --- comandi -----------------------------------------------------------------

func _on_speed_button_pressed(value: int) -> void:
	select_speed(value)

func _on_pause_pressed() -> void:
	if runner == null:
		return
	if runner.speed == 0:
		select_speed(_speed_before_pause)
	else:
		select_speed(0)

func _on_speed_cycle_pressed() -> void:
	if runner == null:
		return
	var slot: int = SPEED_CYCLE.find(_resume_speed())
	var next: int = SPEED_CYCLE[0]
	if slot >= 0 and slot + 1 < SPEED_CYCLE.size():
		next = SPEED_CYCLE[slot + 1]
	select_speed(next)

func _on_menu_pressed() -> void:
	_menu_open = not _menu_open
	_show_mode_panels()

func _on_close_cell_pressed() -> void:
	hide_cell()

func _on_new_world_pressed() -> void:
	if runner == null:
		return
	# Qui il caso va bene: è l'interfaccia, non la simulazione.
	runner.new_world(randi() % RANDOM_SEED_LIMIT)

# --- misure e disposizione ---------------------------------------------------

func _on_view_size_changed() -> void:
	apply_view_size(_viewport_size())

func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size

## Scala font, margini e pulsanti secondo `ui_scale`.
func _apply_scale() -> void:
	var font_size: int = maxi(1, roundi(FONT_SIZE * ui_scale))
	for label: Label in _labels:
		label.add_theme_font_size_override("font_size", font_size)
	for button: Button in _buttons:
		button.add_theme_font_size_override("font_size", font_size)
		var width: float = BUTTON_MIN_WIDTH
		if _square_buttons.has(button):
			width = BUTTON_MIN_HEIGHT
		button.custom_minimum_size = Vector2(width * ui_scale, BUTTON_MIN_HEIGHT * ui_scale)
	for panel: PanelContainer in _panels:
		panel.add_theme_stylebox_override("panel", _panel_style(ui_scale))
	for box: BoxContainer in _boxes:
		box.add_theme_constant_override("separation", roundi(SEPARATION * ui_scale))

## Chi si vede: barra normale o compatta, menu, anteprima e casella scelta.
func _show_mode_panels() -> void:
	_info_panel.visible = not compact
	_world_panel.visible = not compact
	_compact_bar.visible = compact
	_menu_panel.visible = compact and _menu_open
	_cell_panel.visible = _cell_visible
	_hover_panel.visible = not compact and not _cell_visible and not _hovered_text.is_empty()

## Mette i pannelli ai loro angoli, senza mai farli uscire dallo schermo.
func _layout_panels(view_size: Vector2) -> void:
	var margin: float = MARGIN * ui_scale
	var room: Vector2 = Vector2(maxf(view_size.x - margin * 2.0, BUTTON_MIN_HEIGHT * ui_scale),
			maxf(view_size.y - margin * 2.0, BUTTON_MIN_HEIGHT * ui_scale))
	for panel: PanelContainer in _panels:
		panel.reset_size()
		panel.size = Vector2(minf(panel.size.x, room.x), minf(panel.size.y, room.y))
	_place(_info_panel, false, false, view_size, margin)
	_place(_world_panel, true, false, view_size, margin)
	_place(_hover_panel, true, true, view_size, margin)
	_place(_cell_panel, true, true, view_size, margin)
	_place(_compact_bar, false, false, view_size, margin)
	_move_inside(_menu_panel, Vector2(view_size.x - margin - _menu_panel.size.x,
			_compact_bar.position.y + _compact_bar.size.y + margin), view_size, margin)

func _place(panel: PanelContainer, right: bool, bottom: bool, view_size: Vector2,
		margin: float) -> void:
	var x: float = view_size.x - margin - panel.size.x if right else margin
	var y: float = view_size.y - margin - panel.size.y if bottom else margin
	_move_inside(panel, Vector2(x, y), view_size, margin)

func _move_inside(panel: PanelContainer, wanted: Vector2, view_size: Vector2,
		margin: float) -> void:
	panel.position = Vector2(
		clampf(wanted.x, margin, maxf(margin, view_size.x - margin - panel.size.x)),
		clampf(wanted.y, margin, maxf(margin, view_size.y - margin - panel.size.y)))

# --- pezzi di interfaccia ----------------------------------------------------

func _make_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(ui_scale))
	# Lo schermo più piccolo del testo lo taglia invece di lasciarlo uscire.
	panel.clip_contents = true
	_panels.append(panel)
	return panel

func _panel_style(scale: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(CONTENT_MARGIN * scale)
	return style

func _make_box(horizontal: bool) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(SEPARATION * ui_scale))
	_boxes.append(box)
	return box

func _make_label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", roundi(FONT_SIZE * ui_scale))
	label.add_theme_color_override("font_color", TEXT_COLOR)
	_labels.append(label)
	return label

func _make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(BUTTON_MIN_WIDTH * ui_scale, BUTTON_MIN_HEIGHT * ui_scale)
	button.add_theme_font_size_override("font_size", roundi(FONT_SIZE * ui_scale))
	button.add_theme_color_override("font_color", TEXT_COLOR)
	_buttons.append(button)
	return button

## Pulsante quadrato (alto e largo uguali): «☰», «×», «▶»/«⏸».
func _make_square_button(text: String) -> Button:
	var button: Button = _make_button(text)
	_square_buttons.append(button)
	button.custom_minimum_size = Vector2(BUTTON_MIN_HEIGHT * ui_scale, BUTTON_MIN_HEIGHT * ui_scale)
	return button
