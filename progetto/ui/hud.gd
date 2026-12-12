# SPDX-License-Identifier: AGPL-3.0-or-later
class_name HUD
extends CanvasLayer
## Pannelli dell'osservatore, costruiti da codice (nessun file di tema) e grandi
## a misura dello schermo: da 480×320 con le dita fino al monitor del PC.
##
## Due disposizioni, scelte dalla larghezza della finestra (`UiScale.is_compact`):
## - normale (800 px e oltre): in alto a sinistra data, popolazione, scorta di
##   cibo, velocità scelta, velocità davvero ottenuta e FPS con i cinque pulsanti
##   della velocità; sotto, i pulsanti «Cronaca», «Libro degli interventi» e
##   «Isola intera»; in alto a destra il seme, la lingua e «Nuovo mondo»; in
##   basso a destra l'anteprima della casella sotto il mouse;
## - compatta (sotto 800 px): una sola barra in alto con data, popolazione,
##   cibo, un pulsante Pausa/Play, un pulsante che cicla 1x→10x→100x→1000x e
##   «☰» che apre il menu (seme, FPS, cronaca, libro, isola intera, lingua,
##   «Nuovo mondo»).
## In tutte e due, la casella scelta (tocco o clic) apre in basso a destra un
## pannello con coordinate, bioma e altezza, e un «×» per chiuderlo. La scheda
## di una persona e i pannelli di cronaca e Libro si aprono sopra tutto il resto;
## in modalità compatta prendono tutto lo schermo, con il «×» grande.
##
## Quando un potere divino va a segno, in basso al centro compare per qualche
## secondo una riga che dice cosa è successo («Hai ferito Mara Lunga: salute
## 100 % → 65 %»). La riga legge gli eventi `divine_*` nuovi dal registro del
## mondo, quindi si vede anche per comandi arrivati da fuori dall'interfaccia;
## non prende i clic (`MOUSE_FILTER_IGNORE`), così non copre mai un pulsante.
##
## La scala dell'interfaccia viene dal lato corto della finestra (`UiScale`) e si
## ricalcola quando la finestra cambia misura. Nessun pannello esce dallo
## schermo. Ogni testo passa da `tr()` (italiano e inglese, `i18n/strings.csv`).
##
## Legge il mondo e manda comandi solo al `SimulationRunner` (velocità e nuovo
## seme): non tocca mai lo stato della simulazione.

## Il giocatore ha chiesto di rivedere tutta l'isola.
signal island_requested
## Il giocatore ha chiesto di seguire (o di smettere di seguire) una persona.
signal follow_requested(person: int)
## Si è aperta la scheda di una persona (per evidenziarla sulla mappa).
signal person_opened(person: int)
## La scheda della persona si è chiusa.
signal person_closed
## Il giocatore ha toccato la voce di un luogo nella Cronaca: la camera vada
## sulla casella (x, y).
signal place_chosen(x: int, y: int)

const MARGIN: float = 12.0
const FONT_SIZE: float = 17.0
const CONTENT_MARGIN: float = 8.0
const SEPARATION: float = 6.0
const CORNER_RADIUS: int = 6
## Misure minime di un pulsante: l'altezza è quella che rende un pulsante
## toccabile col dito (40 px, moltiplicati per la scala dell'interfaccia).
const BUTTON_MIN_WIDTH: float = 66.0
const BUTTON_MIN_HEIGHT: float = 40.0
## Misura della scheda e degli altri pannelli grandi (e misura minima in altezza)
## sulle finestre larghe.
const DIALOG_WIDTH: float = 380.0
const DIALOG_MIN_HEIGHT: float = 280.0
## Ogni quanto si rifà il contenuto dei pannelli aperti, se il mondo è cambiato
## (in secondi): le barre della scheda non hanno bisogno di ogni fotogramma.
const DIALOG_REFRESH_SECONDS: float = 0.5
## Quanto resta a schermo la riga che racconta un potere (in secondi di tempo
## reale, così si legge anche col mondo in pausa).
const TOAST_SECONDS: float = 3.0
const PANEL_COLOR: Color = Color(0.05, 0.08, 0.14, 0.82)
const TEXT_COLOR: Color = Color(0.94, 0.96, 1.0)
const ACTIVE_COLOR: Color = Color(1.0, 0.85, 0.45)
## Simboli dei pulsanti (semplici caratteri di testo, nessuna immagine).
const PAUSE_GLYPH: String = "⏸"
const PLAY_GLYPH: String = "▶"
const MENU_GLYPH: String = "☰"
const CLOSE_GLYPH: String = UIPanel.CLOSE_GLYPH
## Quante lettere della stagione si vedono nella data corta («Pri», «Est»…).
const SHORT_SEASON_LETTERS: int = 3
## Limite (escluso) del seme casuale chiesto dal pulsante «Nuovo mondo».
const RANDOM_SEED_LIMIT: int = 1000000
## Tasti che scelgono la velocità, nello stesso ordine (0 = Spazio).
const SPEED_KEYS: PackedInt32Array = [KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4]
## Velocità che si toccano in fila col pulsante unico della barra compatta.
const SPEED_CYCLE: PackedInt32Array = [1, 10, 100, 1000]

## Chi fa girare il mondo; senza, i pannelli restano vuoti.
var runner: SimulationRunner = null
## Scala dell'interfaccia in uso (da `UiScale`).
var ui_scale: float = UiScale.MIN_SCALE
## Vero quando vale la barra unica (finestra stretta).
var compact: bool = false
## Scheda della persona e pannello di cronaca/Libro.
var card: PersonCard = null
var chronicle: ChroniclePanel = null
## Persona che la camera sta seguendo (-1 = nessuna), per il testo «Segui».
var following_person: int = -1

## Scala con cui sono già stati rifatti font, margini e pulsanti.
var _applied_scale: float = -1.0
## Ultima misura di schermo ricevuta da `apply_view_size` (serve alla riga dei
## poteri anche fuori dall'albero, come nei test).
var _view_size: Vector2 = Vector2.ZERO
## Velocità da riprendere quando si toglie la pausa.
var _speed_before_pause: int = SimulationRunner.START_SPEED
var _shown_speed: int = -2
var _menu_open: bool = false
var _cell_visible: bool = false
var _hovered_text: String = ""
var _last_event_count: int = -1
## Ultimo evento del registro già letto (per la riga dei poteri).
var _last_event_id: int = 0
var _dialog_timer: float = 0.0
## Secondi che restano alla riga del potere in fondo allo schermo (0 = nascosta).
var _toast_time_left: float = 0.0
## Testo intero della riga (prima di andare a capo) e larghezza con cui è stato
## spezzato: se lo schermo cambia misura, si rispezza.
var _toast_full_text: String = ""
var _toast_room: float = -1.0

var _info_panel: PanelContainer
var _info_label: Label
var _stats_label: Label
## Riga dell'umore del villaggio (fede e paura): nella barra normale sta sotto
## le statistiche, in quella compatta è la terza riga della data.
var _mood_label: Label
var _speed_buttons: Array[Button] = []
var _world_panel: PanelContainer
var _seed_label: Label
var _hover_panel: PanelContainer
var _hover_label: Label
var _tools_panel: PanelContainer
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
## Riga in basso al centro che racconta l'ultimo potere (non prende i clic).
var _toast_panel: PanelContainer
var _toast_label: Label
## Tutti i pannelli, i testi e i pulsanti: servono a scalare e a disporre.
var _panels: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _buttons: Array[Button] = []
var _square_buttons: Array[Button] = []
var _boxes: Array[BoxContainer] = []
## Pulsanti con un testo tradotto che cambia con la lingua.
var _buttons_by_key: Array[Dictionary] = []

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
	_build_dialogs()
	_build_toast()
	set_hovered_cell(Vector2i(-1, -1), -1, 0)

## Aggancia il runner: da qui in poi i pannelli mostrano il mondo.
func setup(simulation_runner: SimulationRunner) -> void:
	runner = simulation_runner
	_shown_speed = -2
	_last_event_id = 0 if runner.world == null else runner.world.events.last_id()
	_last_event_count = -1
	if card != null:
		card.setup(runner.world, runner.life)
	if chronicle != null:
		chronicle.setup(runner.world, runner.life)
	_refresh()

func _process(delta: float) -> void:
	apply_view_size(_viewport_size())
	_refresh_dialogs(delta)
	_advance_toast(delta)

## Ricalcola scala e disposizione per una finestra di `view_size` pixel. Si
## chiama al cambio di misura, a ogni fotogramma e dai test.
func apply_view_size(view_size: Vector2) -> void:
	build()
	_view_size = view_size
	compact = UiScale.is_compact(view_size.x)
	_refresh()
	var wanted: float = UiScale.for_window(view_size)
	if not is_equal_approx(wanted, _applied_scale):
		_applied_scale = wanted
		ui_scale = wanted
		_apply_scale()
	_apply_dialog_scale(card)
	_apply_dialog_scale(chronicle)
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
		_hovered_text = tr("hud_outside")
		return
	_hovered_text = tr("hud_hover") % [cell.x, cell.y, UIText.biome_name(biome_id), height]

## Mostra il pannello della casella scelta; fuori dalla mappa lo chiude.
func show_cell(cell: Vector2i, biome_id: int, height: int) -> void:
	if cell.x < 0 or cell.y < 0 or biome_id < 0:
		hide_cell()
		return
	var text: String = tr("hud_cell") % [cell.x, cell.y] + "\n" \
			+ tr("hud_cell_detail") % [UIText.biome_name(biome_id), height]
	var place_line: String = UIText.place_line(_belief(), _place_at(cell.x, cell.y))
	if not place_line.is_empty():
		text += "\n" + place_line
	_cell_label.text = text
	_cell_visible = true
	_show_mode_panels()

## Testo del pannello della casella scelta (per i test).
func cell_text() -> String:
	return _cell_label.text if _cell_label != null else ""

## Riga dell'umore del villaggio come si vede adesso (per i test).
func mood_text() -> String:
	if runner == null or runner.belief == null:
		return ""
	var mood: Dictionary = runner.belief.village_mood()
	return UIText.mood_text(mood, compact)

## Il blocco «credenze» del mondo (null se non c'è ancora).
func _belief() -> BeliefSystem:
	return null if runner == null else runner.belief

## Il luogo vivo che copre quella casella ({} se non è un luogo).
func _place_at(x: int, y: int) -> Dictionary:
	var belief: BeliefSystem = _belief()
	return {} if belief == null else belief.place_at(x, y)

## Chiude il pannello della casella scelta (pulsante «×»).
func hide_cell() -> void:
	_cell_visible = false
	_show_mode_panels()

## Apre la scheda di una persona (viva o morta).
func show_person(person: int) -> void:
	if card == null or runner == null or person < 0:
		return
	card.set_following(person == following_person)
	card.set_person(person)
	chronicle.visible = false
	_cell_visible = false
	_menu_open = false
	_show_mode_panels()
	person_opened.emit(person)

## Chiude la scheda della persona.
func hide_person() -> void:
	var was_open: bool = is_person_open()
	if card != null:
		card.set_person(-1)
	_show_mode_panels()
	if was_open:
		person_closed.emit()

## Vero se una scheda persona è aperta.
func is_person_open() -> bool:
	return card != null and card.is_open()

## Id della persona di cui è aperta la scheda; -1 se nessuna.
func open_person_id() -> int:
	return card.person_id if card != null else -1

## Apre la cronaca.
func show_chronicle() -> void:
	if chronicle == null:
		return
	hide_person()
	chronicle.visible = true
	chronicle.show_chronicle()
	_cell_visible = false
	_menu_open = false
	_show_mode_panels()

## Apre il Libro degli interventi.
func show_book() -> void:
	if chronicle == null:
		return
	hide_person()
	chronicle.visible = true
	chronicle.show_book()
	_cell_visible = false
	_menu_open = false
	_show_mode_panels()

## Vero se è aperto il pannello di cronaca o quello del Libro.
func is_chronicle_open() -> bool:
	return chronicle != null and chronicle.visible

## Nome del pannello aperto: «person», «chronicle», «book» o vuoto.
func open_panel_name() -> String:
	if is_person_open():
		return "person"
	if is_chronicle_open():
		return "book" if chronicle.is_book() else "chronicle"
	return ""

## Chiude scheda e pannelli.
func close_panels() -> void:
	hide_person()
	if chronicle != null:
		chronicle.visible = false
	_show_mode_panels()

## Segna quale persona la camera sta seguendo (per il testo del pulsante).
func set_following(person: int) -> void:
	following_person = person
	if card != null and card.is_open():
		card.set_following(card.person_id == person)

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

## Cambia lingua e la ricorda (`user://settings.cfg`).
func set_language(code: String) -> void:
	LocaleSettings.choose(code)
	retranslate()

## Rifa tutti i testi fissi nella lingua in uso.
func retranslate() -> void:
	for entry: Dictionary in _buttons_by_key:
		var button: Button = entry["button"] as Button
		button.text = tr(str(entry["key"]))
	_apply_speed_labels()
	_refresh()
	if card != null:
		card.refresh(true)
	if chronicle != null:
		chronicle.refresh(true)

## Il testo della barra in alto (data, popolazione e scorta): serve ai test e a
## chi vuole leggere lo stato senza guardare.
func top_bar_text() -> String:
	if compact:
		return _compact_label.text
	return _info_label.text + "\n" + _stats_label.text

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
	_stats_label = _make_label()
	_mood_label = _make_label()
	info_box.add_child(_info_label)
	info_box.add_child(_stats_label)
	info_box.add_child(_mood_label)
	info_box.add_child(_make_speed_buttons())
	_info_panel.add_child(info_box)
	add_child(_info_panel)
	_world_panel = _make_panel()
	var world_box: VBoxContainer = _make_box(false)
	_seed_label = _make_label()
	world_box.add_child(_seed_label)
	world_box.add_child(_make_language_row())
	var new_world_button: Button = _make_keyed_button("hud_new_world")
	new_world_button.pressed.connect(_on_new_world_pressed)
	world_box.add_child(new_world_button)
	_world_panel.add_child(world_box)
	add_child(_world_panel)
	_tools_panel = _make_panel()
	var tools_box: HBoxContainer = _make_box(true)
	tools_box.add_child(_make_action_button("hud_chronicle", _on_chronicle_pressed))
	tools_box.add_child(_make_action_button("hud_book", _on_book_pressed))
	tools_box.add_child(_make_action_button("hud_island", _on_island_pressed))
	_tools_panel.add_child(tools_box)
	add_child(_tools_panel)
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
	_compact_label.clip_text = true
	row.add_child(_compact_label)
	_pause_button = _make_square_button(PAUSE_GLYPH)
	_pause_button.pressed.connect(_on_pause_pressed)
	row.add_child(_pause_button)
	_speed_cycle_button = _make_button("1x")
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
	box.add_child(_menu_seed_label)
	box.add_child(_menu_fps_label)
	var actions: HFlowContainer = _make_flow()
	actions.add_child(_make_action_button("hud_chronicle", _on_chronicle_pressed))
	actions.add_child(_make_action_button("hud_book", _on_book_pressed))
	actions.add_child(_make_action_button("hud_island", _on_island_pressed))
	box.add_child(actions)
	box.add_child(_make_language_row())
	var new_world_button: Button = _make_keyed_button("hud_new_world")
	new_world_button.pressed.connect(_on_new_world_pressed)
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

## Scheda persona e pannello di cronaca/Libro: partono chiusi.
func _build_dialogs() -> void:
	card = PersonCard.new()
	card.name = "PersonCard"
	card.setup(null, null)
	card.closed.connect(_on_person_closed)
	card.follow_requested.connect(_on_follow_requested)
	card.person_chosen.connect(show_person)
	card.power_used.connect(_on_power_used)
	add_child(card)
	_panels.append(card)
	chronicle = ChroniclePanel.new()
	chronicle.name = "ChroniclePanel"
	chronicle.closed.connect(close_panels)
	chronicle.person_chosen.connect(show_person)
	chronicle.place_chosen.connect(_on_place_chosen)
	add_child(chronicle)
	_panels.append(chronicle)
	card.visible = false
	chronicle.visible = false

## Riga in fondo allo schermo con l'ultimo potere andato a segno. È l'ultimo
## figlio della HUD, quindi si disegna sopra ogni pannello, ma non prende i clic:
## un pulsante sotto di lei resta premibile.
func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "Toast"
	_toast_panel.add_theme_stylebox_override("panel", _panel_style(ui_scale))
	_toast_panel.clip_contents = true
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = _make_label()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)
	add_child(_toast_panel)
	_toast_panel.visible = false

func _make_speed_buttons() -> HBoxContainer:
	var row: HBoxContainer = _make_box(true)
	for index: int in range(SimulationRunner.SPEEDS.size()):
		var button: Button = _make_button(_speed_text(SimulationRunner.SPEEDS[index]))
		var value: int = SimulationRunner.SPEEDS[index]
		button.pressed.connect(_on_speed_button_pressed.bind(value))
		row.add_child(button)
		_speed_buttons.append(button)
	return row

## Riga con la lingua scelta: due pulsanti, quello in uso acceso.
func _make_language_row() -> HBoxContainer:
	var row: HBoxContainer = _make_box(true)
	row.add_child(_make_action_button("language_italian",
			_on_language_pressed.bind(LocaleSettings.ITALIAN)))
	row.add_child(_make_action_button("language_english",
			_on_language_pressed.bind(LocaleSettings.ENGLISH)))
	return row

## Pulsante con il testo tradotto della chiave, ricordato per la traduzione.
func _make_keyed_button(key: String) -> Button:
	var button: Button = _make_button(tr(key))
	_buttons_by_key.append({"button": button, "key": key})
	return button

func _make_action_button(key: String, action: Callable) -> Button:
	var button: Button = _make_keyed_button(key)
	button.pressed.connect(action)
	return button

# --- stato mostrato ----------------------------------------------------------

## Riempie i testi con lo stato attuale del mondo.
func _refresh() -> void:
	if runner == null or runner.world == null:
		return
	var clock: WorldClock = runner.world.clock
	var minute: int = clock.minute_of_day()
	var info: Dictionary = runner.life.village_info() if runner.life != null else {}
	var stats: String = tr("hud_stats") % [int(info.get("population", 0)),
			int(info.get("stock", 0)), int(info.get("wood_stock", 0))]
	_hover_label.text = _hovered_text
	var mood_short: String = "" if runner.belief == null \
			else UIText.mood_text(runner.belief.village_mood(), true)
	if compact:
		_compact_label.text = tr("hud_compact_date") % [
			clock.year() + 1,
			UIText.season_name(clock.season()).substr(0, SHORT_SEASON_LETTERS),
			clock.day_of_season() + 1,
			clock.hour(),
			minute % WorldClock.MINUTES_PER_HOUR,
		] + "\n" + stats
		if not mood_short.is_empty():
			_compact_label.text += "\n" + mood_short
		_pause_button.text = PLAY_GLYPH if runner.speed == 0 else PAUSE_GLYPH
		_speed_cycle_button.text = _speed_text(_resume_speed())
		_menu_seed_label.text = tr("hud_seed") % runner.world_seed
		_menu_fps_label.text = tr("hud_fps") % Engine.get_frames_per_second()
	else:
		var real_text: String = "%.1fx" % runner.real_speed
		if runner.speed <= 0:
			real_text = tr("speed_stopped")
		_info_label.text = tr("hud_title_date") % [
			clock.year() + 1,
			UIText.season_name(clock.season()),
			clock.day_of_season() + 1,
			clock.hour(),
			minute % WorldClock.MINUTES_PER_HOUR,
		]
		_stats_label.text = stats + " · " + tr("hud_speed_line") % [
			_speed_text(runner.speed), real_text, Engine.get_frames_per_second()]
		_mood_label.text = "" if runner.belief == null \
				else UIText.mood_text(runner.belief.village_mood(), false)
		_seed_label.text = tr("hud_seed") % runner.world_seed
	if runner.speed != _shown_speed:
		_shown_speed = runner.speed
		_highlight_speed()

## Velocità con cui ripartirebbe il mondo premendo ▶ (o ciclando la velocità).
func _resume_speed() -> int:
	return _speed_before_pause if runner != null and runner.speed == 0 else runner.speed

func _speed_text(value: int) -> String:
	if value == 0:
		return tr("speed_paused")
	return "%dx" % value

## Scrive le velocità sui pulsanti (e cambia parola quando cambia la lingua).
func _apply_speed_labels() -> void:
	for index: int in range(_speed_buttons.size()):
		_speed_buttons[index].text = _speed_text(SimulationRunner.SPEEDS[index])
	if _speed_cycle_button != null and runner != null:
		_speed_cycle_button.text = _speed_text(_resume_speed())

func _highlight_speed() -> void:
	for index: int in range(_speed_buttons.size()):
		var button: Button = _speed_buttons[index]
		var active: bool = SimulationRunner.SPEEDS[index] == _shown_speed
		button.add_theme_color_override("font_color", ACTIVE_COLOR if active else TEXT_COLOR)

## Rifa il contenuto dei pannelli aperti quando il mondo è cambiato.
func _refresh_dialogs(delta: float) -> void:
	if runner == null or runner.world == null:
		return
	_show_power_toast()
	var count: int = runner.world.events.count()
	var changed: bool = count != _last_event_count
	_last_event_count = count
	_dialog_timer += delta
	if not changed and _dialog_timer < DIALOG_REFRESH_SECONDS:
		return
	_dialog_timer = 0.0
	if card != null and card.is_open():
		card.refresh()
	if chronicle != null and chronicle.visible:
		chronicle.refresh()

# --- riga dei poteri ---------------------------------------------------------

## Mostra la riga in basso al centro con il testo dato, per `TOAST_SECONDS`.
func show_toast(text: String) -> void:
	if _toast_panel == null or text.strip_edges().is_empty():
		return
	_toast_full_text = text
	_toast_room = -1.0
	_toast_time_left = TOAST_SECONDS
	_toast_panel.visible = true
	_place_toast(_screen_size(), MARGIN * ui_scale)

## Misura dello schermo: quella dell'ultima disposizione, o quella vera se non
## c'è ancora stata (la HUD appena costruita).
func _screen_size() -> Vector2:
	if _view_size.x > 0.0 and _view_size.y > 0.0:
		return _view_size
	return _viewport_size()

## Testo della riga a schermo (vuoto se non c'è).
func toast_text() -> String:
	return "" if _toast_panel == null or not _toast_panel.visible else _toast_label.text

## Vero se la riga dei poteri si vede.
func is_toast_visible() -> bool:
	return _toast_panel != null and _toast_panel.visible

## Larghezza in pixel del testo della riga con il carattere in uso.
func _text_width(text: String) -> float:
	var font: Font = _toast_label.get_theme_font("font")
	if font == null:
		return 0.0
	var size: int = _toast_label.get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Spezza il testo in righe che stanno in `max_width` pixel: la riga dei poteri
## va a capo da sola invece di uscire dallo schermo. Il taglio lo facciamo qui
## (e non con `autowrap`) perché così la misura della riga è esatta e non
## dipende dall'ordine in cui Godot ricalcola le misure minime.
func _wrap_text(text: String, max_width: float) -> String:
	if max_width <= 0.0 or _text_width(text) <= max_width:
		return text
	var lines: PackedStringArray = PackedStringArray()
	var current: String = ""
	for word: String in text.split(" ", false):
		var attempt: String = word if current.is_empty() else current + " " + word
		if current.is_empty() or _text_width(attempt) <= max_width:
			current = attempt
			continue
		lines.append(current)
		current = word
	if not current.is_empty():
		lines.append(current)
	return "\n".join(lines)

## Fa scorrere il tempo della riga e la nasconde quando è finito.
func _advance_toast(delta: float) -> void:
	if _toast_time_left <= 0.0:
		return
	_toast_time_left -= maxf(delta, 0.0)
	if _toast_time_left > 0.0:
		return
	_toast_time_left = 0.0
	if _toast_panel != null:
		_toast_panel.visible = false

## Legge gli eventi `divine_*` nuovi del registro e ne racconta l'ultimo: così
## la riga si vede anche per comandi arrivati da fuori dall'interfaccia.
func _show_power_toast() -> void:
	var last: int = runner.world.events.last_id()
	if last == _last_event_id:
		return
	var events: Array[Dictionary] = runner.world.events.since_id(_last_event_id)
	_last_event_id = last
	for event: Dictionary in events:
		var text: String = UIText.power_toast(event, runner.life)
		if not text.is_empty():
			show_toast(text)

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

func _on_chronicle_pressed() -> void:
	show_chronicle()

func _on_book_pressed() -> void:
	show_book()

func _on_island_pressed() -> void:
	island_requested.emit()

func _on_language_pressed(code: String) -> void:
	set_language(code)

func _on_person_closed() -> void:
	hide_person()

## La Cronaca ha chiesto la camera su un luogo: si passa la richiesta a chi
## possiede la camera (la scena principale).
func _on_place_chosen(x: int, y: int) -> void:
	place_chosen.emit(x, y)

## Un potere è stato usato: col mondo fermo si fa **un solo** tick, come se il
## tempo fosse andato avanti di dieci minuti, così l'effetto si vede subito
## anche in pausa (il comando, altrimenti, aspetterebbe la ripresa).
func _on_power_used(_kind: String) -> void:
	if runner != null:
		runner.step_once_if_stopped()

func _on_follow_requested(person: int) -> void:
	follow_requested.emit(person)

func _on_new_world_pressed() -> void:
	if runner == null:
		return
	# Qui il caso va bene: è l'interfaccia, non la simulazione.
	runner.new_world(randi() % RANDOM_SEED_LIMIT)

# --- misure e disposizione ---------------------------------------------------

func _on_view_size_changed() -> void:
	apply_view_size(_viewport_size())

func _viewport_size() -> Vector2:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return Vector2.ZERO
	return viewport.get_visible_rect().size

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
	if _toast_panel != null:
		_toast_panel.add_theme_stylebox_override("panel", _panel_style(ui_scale))

## Passa la scala al pannello grande e, se è cambiata, lo fa ridisegnare.
func _apply_dialog_scale(dialog: UIPanel) -> void:
	if dialog == null:
		return
	if is_equal_approx(dialog.ui_scale, ui_scale) and dialog.compact == compact:
		return
	dialog.ui_scale = ui_scale
	dialog.compact = compact
	dialog.apply_scale()

## Chi si vede: barra normale o compatta, menu, anteprima, casella scelta e
## pannelli grandi.
func _show_mode_panels() -> void:
	var dialog: bool = is_person_open() or is_chronicle_open()
	_info_panel.visible = not compact
	_world_panel.visible = not compact
	_tools_panel.visible = not compact
	_compact_bar.visible = compact
	_menu_panel.visible = compact and _menu_open and not dialog
	_cell_panel.visible = _cell_visible and not dialog
	_hover_panel.visible = not compact and not _cell_visible and not dialog \
			and not _hovered_text.is_empty()
	if card != null:
		card.visible = is_person_open()
	if chronicle != null:
		chronicle.visible = is_chronicle_open()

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
	_move_inside(_tools_panel, Vector2(_info_panel.position.x,
			_info_panel.position.y + _info_panel.size.y + margin), view_size, margin)
	_move_inside(_menu_panel, Vector2(view_size.x - margin - _menu_panel.size.x,
			_compact_bar.position.y + _compact_bar.size.y + margin), view_size, margin)
	_place_dialog(card, view_size, margin)
	_place_dialog(chronicle, view_size, margin)
	_place_toast(view_size, margin)

## La riga dei poteri sta in basso al centro, larga quanto il suo testo (mai più
## larga dello schermo) e sempre dentro i margini: così a 480×320 non esce.
## Il testo si spezza quando lo schermo è stretto, quindi la riga cresce verso
## l'alto e non esce mai dal bordo.
func _place_toast(view_size: Vector2, margin: float) -> void:
	if _toast_panel == null:
		return
	var padding: float = CONTENT_MARGIN * ui_scale * 2.0
	var room: float = maxf(view_size.x - margin * 2.0 - padding, BUTTON_MIN_HEIGHT * ui_scale)
	if not is_equal_approx(room, _toast_room):
		_toast_room = room
		_toast_label.text = _wrap_text(_toast_full_text, room)
	_toast_panel.reset_size()
	var wanted: Vector2 = _toast_panel.get_combined_minimum_size()
	var size: Vector2 = Vector2(minf(wanted.x, room + padding),
			minf(wanted.y, maxf(view_size.y - margin * 2.0, BUTTON_MIN_HEIGHT * ui_scale)))
	_toast_panel.size = size
	_toast_panel.position = Vector2(
		clampf((view_size.x - size.x) * 0.5, margin, maxf(margin, view_size.x - margin - size.x)),
		clampf(view_size.y - margin - size.y, margin, maxf(margin, view_size.y - margin - size.y)))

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

## Scheda e cronaca: a tutto schermo sulle finestre strette, altrimenti una
## colonna a destra alta quanto c'è (senza mai uscire dallo schermo).
##
## L'altezza è **tutta quella disponibile**, non quella minima del contenuto:
## dentro questi pannelli c'è un elenco che scorre, e con la sola altezza minima
## i pulsanti più in basso (i poteri della scheda) finivano sotto la piega, fuori
## dall'area visibile: il clic non arrivava mai e sembrava che il potere non
## funzionasse.
func _place_dialog(panel: PanelContainer, view_size: Vector2, margin: float) -> void:
	if panel == null:
		return
	if compact:
		panel.position = Vector2.ZERO
		panel.size = view_size
		return
	var smallest: float = BUTTON_MIN_HEIGHT * ui_scale
	var width: float = clampf(DIALOG_WIDTH * ui_scale, smallest,
			maxf(view_size.x - margin * 2.0, smallest))
	var room: float = maxf(view_size.y - margin * 2.0, smallest)
	var height: float = maxf(room, DIALOG_MIN_HEIGHT * ui_scale)
	# Se la colonna a destra coprirebbe i pannelli di sinistra (es. 800×480),
	# meglio tutto schermo che metà dei pulsanti nascosti.
	var left_edge: float = maxf(_info_panel.position.x + _info_panel.size.x,
			_tools_panel.position.x + _tools_panel.size.x) + margin
	if view_size.x - margin - width < left_edge:
		panel.position = Vector2.ZERO
		panel.size = view_size
		return
	panel.size = Vector2(width, height)
	panel.position = Vector2(maxf(margin, view_size.x - margin - width), margin)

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

func _make_flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", roundi(SEPARATION * ui_scale))
	flow.add_theme_constant_override("v_separation", roundi(SEPARATION * ui_scale))
	return flow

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
	UIPanel.press_guard_of(self, tap_distance).watch(button)
	_buttons.append(button)
	return button

## Quanto può muoversi il dito prima di contare come trascinamento: la stessa
## regola dei pannelli (`UIPanel.tap_distance_for`), così un dito che scorre non
## preme nemmeno i pulsanti della barra.
func tap_distance() -> float:
	return UIPanel.tap_distance_for(ui_scale)

## Pulsante quadrato (alto e largo uguali): «☰», «×», «▶»/«⏸».
func _make_square_button(text: String) -> Button:
	var button: Button = _make_button(text)
	_square_buttons.append(button)
	button.custom_minimum_size = Vector2(BUTTON_MIN_HEIGHT * ui_scale, BUTTON_MIN_HEIGHT * ui_scale)
	return button
