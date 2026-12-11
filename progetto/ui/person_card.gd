# SPDX-License-Identifier: AGPL-3.0-or-later
class_name PersonCard
extends UIPanel
## Scheda di una persona: nome, età, sesso, salute e bisogni come barre, cosa
## sta facendo, casa, famiglia (con un pulsante per ogni parente che apre la sua
## scheda), biografia in parole e i primi poteri divini (Guarisci, Ferisci,
## Elimina). Anche per i morti la scheda resta leggibile: la storia non si
## cancella, i poteri invece si spengono.
##
## Legge soltanto `LifeSystem` (person_info) e l'`EventLog` del mondo; scrive nel
## mondo solo i comandi dei poteri, con `world.commands.push(...)`, cioè dalla
## porta che il progetto prevede per l'interfaccia.

signal closed
signal follow_requested(person: int)
signal person_chosen(person: int)

## Poteri, come li chiama il resto dell'interfaccia.
const POWER_HEAL: String = "heal"
const POWER_HARM: String = "harm"
const POWER_KILL: String = "kill"
## Quanta salute toglie «Ferisci» (0-1): una ferita grave ma non sempre mortale.
const HARM_AMOUNT: float = 0.35
## Larghezza delle colonne di nomi e percentuali nelle barre.
const NAME_COLUMN: float = 96.0
const PERCENT_COLUMN: float = 46.0
## Colore delle barre dei bisogni e della salute.
const HEALTH_COLOR: Color = Color(0.36, 0.75, 0.44)
const HUNGER_COLOR: Color = Color(0.90, 0.62, 0.25)
const ENERGY_COLOR: Color = Color(0.40, 0.68, 0.95)
const SOCIAL_COLOR: Color = Color(0.72, 0.52, 0.92)

## Dati del mondo e orologio (solo letti; i comandi passano dalla coda).
var world: World = null
var life: LifeSystem = null
## Persona mostrata; -1 = scheda chiusa.
var person_id: int = -1
## Vero se la camera sta seguendo questa persona.
var following: bool = false

var _title: Label = null
var _close_button: Button = null
var _scroll: ScrollContainer = null
var _body: VBoxContainer = null
## Vero mentre si aspetta la conferma di «Elimina».
var _pending_kill: bool = false
## Ultimo stato mostrato: serve ai test e a non rifare il contenuto per niente.
var _last: Dictionary = {}
var _last_signature: String = ""

func _ready() -> void:
	build()

## Costruisce la struttura fissa (intestazione e area che scorre). Si chiama da
## sola entrando in scena, oppure a mano dai test.
func build() -> void:
	if _title != null:
		return
	var root: VBoxContainer = make_box(false)
	add_child(root)
	var header: HBoxContainer = make_box(true)
	_title = make_label("", Role.TITLE, TITLE_COLOR)
	_close_button = make_square_button(CLOSE_GLYPH)
	_close_button.pressed.connect(_on_close_pressed)
	make_header(_title, _close_button, header)
	root.add_child(header)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)
	_body = make_box(false)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)

## Aggancia il mondo da leggere (e la coda dei comandi da riempire).
func setup(simulation_world: World, life_system: LifeSystem) -> void:
	world = simulation_world
	life = life_system

## Apre la scheda di una persona (`id` -1 la chiude).
func set_person(id: int) -> void:
	person_id = id
	_pending_kill = false
	_last_signature = ""
	refresh()

## Vero se la scheda è aperta.
func is_open() -> bool:
	return person_id >= 0

## Segnala che la camera sta (o non sta) seguendo questa persona.
func set_following(value: bool) -> void:
	if following == value:
		return
	following = value
	refresh()

## Rifa la scheda; con `force` anche se non è cambiato niente.
func refresh(force: bool = false) -> void:
	build()
	if life == null or person_id < 0:
		_title.text = ""
		clear(_body)
		_last = {}
		_last_signature = ""
		return
	var info: Dictionary = life.person_info(person_id)
	if info.is_empty():
		_title.text = ""
		clear(_body)
		_last = {}
		_last_signature = ""
		return
	var signature: String = _signature_of(info)
	if not force and signature == _last_signature:
		return
	_last_signature = signature
	_title.text = str(info.get("full_name", ""))
	clear(_body)
	var female: bool = int(info.get("sex", LifePopulation.SEX_MALE)) == LifePopulation.SEX_FEMALE
	var alive: bool = bool(info.get("alive", false))
	var entries: Array[Dictionary] = UIText.biography(world, life, person_id)
	_last = {
		"person": person_id,
		"name": str(info.get("full_name", "")),
		"age": int(info.get("age_years", 0)),
		"sex": int(info.get("sex", 0)),
		"alive": alive,
		"health": float(info.get("health", 0.0)),
		"hunger": float(info.get("hunger", 0.0)),
		"energy": float(info.get("energy", 0.0)),
		"social": float(info.get("social", 0.0)),
		"action": UIText.action_name(int(info.get("action_id", 0))),
		"house": int(info.get("house", -1)),
		"family": {
			"parents": Array(info.get("parents", [])),
			"partner": int(info.get("partner", -1)),
			"children": Array(info.get("children", [])),
			"siblings": Array(info.get("siblings", [])),
		},
		"biography": _texts(entries),
		"biography_keys": _keys(entries),
		"powers": alive,
		"pending_kill": _pending_kill,
		"following": following,
		"title": _title.text,
	}
	_add_status(info, female, alive)
	_add_bars(info)
	_add_house(info)
	_add_family(info)
	_add_biography(entries)
	if alive:
		_add_powers(info)

## Fotografia di quello che la scheda mostra: serve ai test e a chi vuole
## leggere senza guardare.
func snapshot() -> Dictionary:
	return _last.duplicate(true)

## Vero se la conferma di «Elimina» è a schermo.
func is_waiting_for_kill_confirmation() -> bool:
	return _pending_kill

# --- poteri ------------------------------------------------------------------

## Manda il comando del potere `kind` («heal», «harm», «kill»). «Elimina» non
## parte mai da qui: prima serve `request_kill` + `confirm_kill`.
func use_power(kind: String) -> bool:
	if kind == POWER_KILL or world == null or life == null or person_id < 0:
		return false
	var info: Dictionary = life.person_info(person_id)
	if not bool(info.get("alive", false)):
		return false
	if kind == POWER_HEAL:
		world.commands.push(LifeSystem.COMMAND_HEAL, {"id": person_id}, world.clock.tick)
		return true
	if kind == POWER_HARM:
		world.commands.push(LifeSystem.COMMAND_HARM,
				{"id": person_id, "amount": HARM_AMOUNT}, world.clock.tick)
		return true
	return false

## Chiede conferma per «Elimina» (la domanda compare nella scheda).
func request_kill() -> bool:
	if life == null or person_id < 0:
		return false
	if not bool(life.person_info(person_id).get("alive", false)):
		return false
	_pending_kill = true
	refresh(true)
	return true

## Conferma «Elimina»: manda il comando.
func confirm_kill() -> bool:
	if not _pending_kill or world == null or person_id < 0:
		return false
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": person_id}, world.clock.tick)
	_pending_kill = false
	refresh(true)
	return true

## Rinuncia a «Elimina».
func cancel_kill() -> void:
	if not _pending_kill:
		return
	_pending_kill = false
	refresh(true)

# --- contenuto ---------------------------------------------------------------

func _add_status(info: Dictionary, female: bool, alive: bool) -> void:
	var state_key: String = UIText.gendered("card_alive" if alive else "card_dead", female)
	var state: String = tr(state_key)
	var status: String = "%s · %s · %s" % [
		tr("card_age") % int(info.get("age_years", 0)),
		UIText.sex_name(int(info.get("sex", 0))),
		state,
	]
	_body.add_child(make_label(status))
	if bool(info.get("pregnant", false)):
		_body.add_child(make_label(tr("card_pregnant")
				% int(info.get("pregnancy_days_left", 0)), Role.SMALL, DIM_COLOR))

func _add_bars(info: Dictionary) -> void:
	_add_bar("card_health", float(info.get("health", 0.0)), HEALTH_COLOR)
	_add_bar("card_hunger", float(info.get("hunger", 0.0)), HUNGER_COLOR)
	_add_bar("card_energy", float(info.get("energy", 0.0)), ENERGY_COLOR)
	_add_bar("card_social", float(info.get("social", 0.0)), SOCIAL_COLOR)
	_body.add_child(make_label(tr("card_action") % UIText.action_name(
			int(info.get("action_id", 0)))))

func _add_bar(name_key: String, value: float, color: Color) -> void:
	var percent: int = UIText.percent(value)
	var row: HBoxContainer = make_box(true)
	var name_label: Label = make_label(tr(name_key), Role.BODY)
	name_label.custom_minimum_size = Vector2(NAME_COLUMN * ui_scale, 0.0)
	row.add_child(name_label)
	var bar: ProgressBar = make_bar(color)
	bar.value = float(percent)
	row.add_child(bar)
	var percent_label: Label = make_label("%d%%" % percent, Role.SMALL, DIM_COLOR)
	percent_label.custom_minimum_size = Vector2(PERCENT_COLUMN * ui_scale, 0.0)
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent_label)
	_body.add_child(row)

func _add_house(info: Dictionary) -> void:
	var house: int = int(info.get("house", -1))
	var text: String = tr("card_no_house")
	if house >= 0:
		text = tr("card_house") % (house + 1)
	_body.add_child(make_label(text))

## Famiglia: un pulsante per ogni parente vivo o morto, che apre la sua scheda.
func _add_family(info: Dictionary) -> void:
	var groups: Array[Dictionary] = [
		{"key": "card_parents", "ids": _parents_of(info)},
		{"key": "card_partner", "ids": _partner_of(info)},
		{"key": "card_children", "ids": Array(info.get("children", []))},
		{"key": "card_siblings", "ids": Array(info.get("siblings", []))},
	]
	var section: VBoxContainer = make_box(false)
	section.add_child(make_label(tr("card_family"), Role.SMALL, DIM_COLOR))
	var any: bool = false
	for group: Dictionary in groups:
		var ids: Array = group["ids"]
		var buttons: HFlowContainer = _flow()
		for entry: Variant in ids:
			var relative: int = int(entry)
			if relative < 0 or relative == person_id:
				continue
			var name: String = UIText.person_name(life, relative)
			if name.is_empty():
				continue
			var button: Button = make_button(name)
			button.pressed.connect(_on_family_pressed.bind(relative))
			buttons.add_child(button)
		if buttons.get_child_count() == 0:
			buttons.free()
			continue
		any = true
		section.add_child(make_label(tr(str(group["key"])), Role.SMALL, DIM_COLOR))
		section.add_child(buttons)
	if any:
		_body.add_child(section)

func _add_biography(entries: Array[Dictionary]) -> void:
	_body.add_child(make_label(tr("card_biography"), Role.SMALL, DIM_COLOR))
	if entries.is_empty():
		_body.add_child(make_label(tr("card_no_biography"), Role.SMALL, DIM_COLOR))
		return
	var rich: RichTextLabel = make_rich_text()
	rich.fit_content = true
	rich.scroll_active = false
	rich.custom_minimum_size = Vector2(0.0, 0.0)
	rich.text = _bbcode(entries)
	rich.meta_clicked.connect(_on_meta_clicked)
	_body.add_child(rich)

func _add_powers(info: Dictionary) -> void:
	_body.add_child(make_label(tr("card_powers"), Role.SMALL, DIM_COLOR))
	var row: HBoxContainer = make_box(true)
	row.add_child(_action_button("power_heal", _on_power_pressed.bind(POWER_HEAL)))
	row.add_child(_action_button("power_harm", _on_power_pressed.bind(POWER_HARM)))
	row.add_child(_action_button("power_kill", _on_kill_pressed))
	_body.add_child(row)
	var follow_row: HBoxContainer = make_box(true)
	var follow_key: String = "card_follow_stop" if following else "card_follow"
	follow_row.add_child(_action_button(follow_key, _on_follow_pressed))
	_body.add_child(follow_row)
	if not _pending_kill:
		return
	_body.add_child(make_label(tr("power_kill_question") % str(info.get("full_name", ""))))
	var confirm_row: HBoxContainer = make_box(true)
	confirm_row.add_child(_action_button("power_kill_yes", _on_kill_confirmed))
	confirm_row.add_child(_action_button("power_cancel", _on_kill_cancelled))
	_body.add_child(confirm_row)

## Pulsante con il testo tradotto della chiave `key`, collegato all'azione.
func _action_button(key: String, action: Callable) -> Button:
	var button: Button = make_button(tr(key))
	button.pressed.connect(action)
	return button

func _flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", roundi(SEPARATION * ui_scale))
	flow.add_theme_constant_override("v_separation", roundi(SEPARATION * ui_scale))
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return flow

## Testo con i nomi toccabili: ogni voce rimanda alla persona che la riguarda.
func _bbcode(entries: Array[Dictionary]) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		var text: String = _escape(str(entry.get("text", "")))
		var person: int = int(entry.get("person", -1))
		if person >= 0:
			lines.append("[url=%d]%s[/url]" % [person, text])
		else:
			lines.append(text)
	return "\n".join(lines)

## Nei testi non devono finire parentesi quadre: le leggerebbe il BBCode.
func _escape(text: String) -> String:
	return text.replace("[", "(").replace("]", ")")

func _parents_of(info: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for key: String in ["mother", "father"]:
		var id: int = int(info.get(key, -1))
		if id >= 0:
			found.append(id)
	return found

func _partner_of(info: Dictionary) -> Array[int]:
	var found: Array[int] = []
	var partner: int = int(info.get("partner", -1))
	if partner >= 0:
		found.append(partner)
	return found

## Testi e chiavi delle voci, per la fotografia dei test.
func _texts(entries: Array[Dictionary]) -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		texts.append(str(entry.get("text", "")))
	return texts

func _keys(entries: Array[Dictionary]) -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		keys.append(str(entry.get("key", "")))
	return keys

## Impronta di quello che la scheda mostra: se non cambia, non si rifà niente.
func _signature_of(info: Dictionary) -> String:
	var events: int = 0 if world == null else world.events.count()
	return "%d|%s|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s" % [
		person_id,
		TranslationServer.get_locale(),
		events,
		int(info.get("age_years", 0)),
		UIText.percent(float(info.get("health", 0.0))),
		UIText.percent(float(info.get("hunger", 0.0))),
		UIText.percent(float(info.get("energy", 0.0))),
		UIText.percent(float(info.get("social", 0.0))),
		int(info.get("action_id", 0)),
		"1" if bool(info.get("alive", false)) else "0",
		"1" if following else "0",
		"1" if _pending_kill else "0",
	]

# --- comandi dei pulsanti ----------------------------------------------------

func _on_close_pressed() -> void:
	closed.emit()

func _on_family_pressed(relative: int) -> void:
	person_chosen.emit(relative)

func _on_meta_clicked(meta: Variant) -> void:
	var text: String = str(meta)
	if not text.is_valid_int():
		return
	person_chosen.emit(int(text))

func _on_power_pressed(kind: String) -> void:
	use_power(kind)

func _on_kill_pressed() -> void:
	request_kill()

func _on_kill_confirmed() -> void:
	confirm_kill()

func _on_kill_cancelled() -> void:
	cancel_kill()

func _on_follow_pressed() -> void:
	follow_requested.emit(person_id)
