# SPDX-License-Identifier: AGPL-3.0-or-later
class_name HUD
extends CanvasLayer
## Pannelli dell'osservatore, costruiti da codice (nessun file di tema):
## in alto a sinistra data, velocità scelta, velocità davvero ottenuta e FPS,
## con i pulsanti della velocità; in alto a destra il seme e «Nuovo mondo»;
## in basso a destra la casella sotto il mouse.
##
## Legge il mondo e manda comandi solo al `SimulationRunner` (velocità e nuovo
## seme): non tocca mai lo stato della simulazione.

const MARGIN: float = 12.0
const FONT_SIZE: int = 17
const PANEL_COLOR: Color = Color(0.05, 0.08, 0.14, 0.82)
const TEXT_COLOR: Color = Color(0.94, 0.96, 1.0)
const ACTIVE_COLOR: Color = Color(1.0, 0.85, 0.45)
const CORNER_RADIUS: int = 6
const CONTENT_MARGIN: float = 8.0
const BUTTON_MIN_SIZE: Vector2 = Vector2(66.0, 30.0)
const SEPARATION: int = 6
## Testi dei pulsanti della velocità, nell'ordine di SimulationRunner.SPEEDS.
const SPEED_LABELS: PackedStringArray = ["Pausa", "1x", "10x", "100x", "1000x"]
## Tasti che scelgono la velocità, nello stesso ordine (0 = Spazio).
const SPEED_KEYS: PackedInt32Array = [KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4]
## Limite (escluso) del seme casuale chiesto dal pulsante «Nuovo mondo».
const RANDOM_SEED_LIMIT: int = 1000000

## Chi fa girare il mondo; senza, i pannelli restano vuoti.
var runner: SimulationRunner = null

var _info_label: Label
var _seed_label: Label
var _hover_label: Label
var _info_panel: PanelContainer
var _world_panel: PanelContainer
var _hover_panel: PanelContainer
var _speed_buttons: Array[Button] = []
## Velocità da riprendere quando si toglie la pausa.
var _speed_before_pause: int = 1
var _hovered_text: String = ""
var _shown_speed: int = -1

func _ready() -> void:
	layer = 1
	_info_panel = _make_panel()
	var info_box: VBoxContainer = _make_box()
	_info_label = _make_label()
	info_box.add_child(_info_label)
	info_box.add_child(_make_speed_buttons())
	_info_panel.add_child(info_box)
	add_child(_info_panel)
	_world_panel = _make_panel()
	var world_box: VBoxContainer = _make_box()
	_seed_label = _make_label()
	world_box.add_child(_seed_label)
	var new_world_button: Button = _make_button("Nuovo mondo")
	new_world_button.pressed.connect(_on_new_world_pressed)
	world_box.add_child(new_world_button)
	_world_panel.add_child(world_box)
	add_child(_world_panel)
	_hover_panel = _make_panel()
	_hover_label = _make_label()
	_hover_label.text = ""
	_hover_panel.add_child(_hover_label)
	add_child(_hover_panel)
	set_hovered_cell(Vector2i(-1, -1), -1, 0)
	_layout()

## Aggancia il runner: da qui in poi i pannelli mostrano il mondo.
func setup(simulation_runner: SimulationRunner) -> void:
	runner = simulation_runner
	_shown_speed = -1
	_refresh()

func _process(_delta: float) -> void:
	_refresh()
	_layout()

## Riempie i testi con lo stato attuale del mondo.
func _refresh() -> void:
	if runner == null or runner.world == null:
		return
	var clock: WorldClock = runner.world.clock
	var minute: int = clock.minute_of_day()
	var speed_text: String = _speed_text(runner.speed)
	var real_text: String = "%.1fx" % runner.real_speed
	if runner.speed <= 0:
		real_text = "fermo"
	_info_label.text = "Anno %d · %s · giorno %d · %02d:%02d\nVelocità %s · reale %s · %d FPS" % [
		clock.year() + 1,
		clock.season_name(),
		clock.day_of_season() + 1,
		clock.hour(),
		minute % WorldClock.MINUTES_PER_HOUR,
		speed_text,
		real_text,
		Engine.get_frames_per_second(),
	]
	_seed_label.text = "Seme %d" % runner.world_seed
	_hover_label.text = _hovered_text
	if runner.speed != _shown_speed:
		_shown_speed = runner.speed
		_highlight_speed()

## Testo della casella sotto il mouse, come lo scrive il pannello.
func set_hovered_cell(cell: Vector2i, biome_id: int, height: int) -> void:
	if cell.x < 0 or cell.y < 0 or biome_id < 0:
		_hovered_text = "Fuori mappa"
		return
	_hovered_text = "Casella (%d, %d) · %s · altezza %d" % [
		cell.x, cell.y, TerrainMap.biome_name(biome_id).capitalize(), height]

## Cambia velocità dall'esterno (per esempio dai tasti).
func select_speed(value: int) -> void:
	if runner == null or not SimulationRunner.is_valid_speed(value):
		return
	if value == 0 and runner.speed != 0:
		_speed_before_pause = runner.speed
	runner.set_speed(value)

func _unhandled_input(event: InputEvent) -> void:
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

func _on_speed_button_pressed(value: int) -> void:
	select_speed(value)

func _on_new_world_pressed() -> void:
	if runner == null:
		return
	# Qui il caso va bene: è l'interfaccia, non la simulazione.
	runner.new_world(randi() % RANDOM_SEED_LIMIT)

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

func _layout() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	for panel: PanelContainer in [_info_panel, _world_panel, _hover_panel]:
		panel.reset_size()
	_info_panel.position = Vector2(MARGIN, MARGIN)
	_world_panel.position = Vector2(view.x - MARGIN - _world_panel.size.x, MARGIN)
	_hover_panel.position = Vector2(view.x - MARGIN - _hover_panel.size.x,
			view.y - MARGIN - _hover_panel.size.y)

func _make_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	return panel

func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(CONTENT_MARGIN)
	return style

func _make_box() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", SEPARATION)
	return box

func _make_label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label

func _make_speed_buttons() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", SEPARATION)
	for index: int in range(SimulationRunner.SPEEDS.size()):
		var button: Button = _make_button(SPEED_LABELS[index])
		var value: int = SimulationRunner.SPEEDS[index]
		button.pressed.connect(_on_speed_button_pressed.bind(value))
		row.add_child(button)
		_speed_buttons.append(button)
	return row

func _make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = BUTTON_MIN_SIZE
	button.add_theme_color_override("font_color", TEXT_COLOR)
	return button
