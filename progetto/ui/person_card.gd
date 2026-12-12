# SPDX-License-Identifier: AGPL-3.0-or-later
class_name PersonCard
extends UIPanel
## Scheda di una persona: nome, età, sesso, salute e bisogni come barre, cosa
## sta facendo, i primi poteri divini (Guarisci, Ferisci, Fai rubare, Elimina),
## cosa pensa di te (fede, paura e ricordi), il suo carattere (i tratti), i suoi
## rapporti con gli altri (chi sono i suoi amici e i suoi nemici e cosa pensano
## di lui), casa, famiglia (con un pulsante per ogni parente che apre la sua
## scheda) e biografia in parole. Anche per i morti la scheda resta leggibile:
## la storia non si cancella, i poteri invece si spengono.
##
## I pezzi (etichette, barre, pulsanti) si costruiscono **una volta sola**,
## quando cambia la persona, la lingua o la misura dell'interfaccia; a ogni
## aggiornamento si cambiano soltanto i valori dentro i pezzi che ci sono già
## (`_update_values`). Così la scheda può aggiornarsi a ogni evento e ogni mezzo
## secondo senza distruggere i pulsanti: un clic non cade mai nel vuoto perché
## il pulsante che ha ricevuto la pressione è stato buttato via prima del
## rilascio (era il difetto segnalato da Carmelo: «i poteri non fanno niente»).
##
## I poteri stanno subito sotto le barre, prima di casa, famiglia e biografia:
## sono la ragione per cui la scheda si apre, quindi devono restare visibili
## senza scorrere anche quando la biografia è lunga.
##
## Legge soltanto la simulazione: `LifeSystem` (person_info), l'`EventLog` del
## mondo, i blocchi «credenze», «persona» e «social» (in sola lettura, tramite
## `UIText`); scrive nel mondo solo i comandi dei poteri, con
## `world.commands.push(...)`, cioè dalla porta che il progetto prevede per
## l'interfaccia.

signal closed
signal follow_requested(person: int)
signal person_chosen(person: int)
## Un potere è stato usato e il suo comando è in coda: chi ascolta (la `HUD`)
## può far avanzare il mondo di un tick se è fermo, così l'effetto si vede
## subito anche in pausa.
signal power_used(kind: String)

## Poteri, come li chiama il resto dell'interfaccia.
const POWER_HEAL: String = "heal"
const POWER_HARM: String = "harm"
const POWER_KILL: String = "kill"
## Il furto chiesto dal dio (`LifeSystem.COMMAND_STEAL`): non tocca la persona
## aperta, ma chi le sta accanto con del cibo. Ha la sua regola in più (spento
## quando non c'è nessuno da derubare) e sta nella stessa fila degli altri.
const POWER_STEAL: String = "steal"
## Quante caselle di distanza (anche in diagonale) bastano perché il furto si
## possa chiedere: è la stessa distanza che accetta la simulazione.
const STEAL_DISTANCE: int = 1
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
## Le quattro barre, nello stesso ordine delle chiavi e dei colori.
const BAR_KEYS: PackedStringArray = [
	"card_health", "card_hunger", "card_energy", "card_social",
]
const BAR_COLORS: Array[Color] = [HEALTH_COLOR, HUNGER_COLOR, ENERGY_COLOR, SOCIAL_COLOR]
## Fede e paura verso il giocatore: colori diversi da quelli dei bisogni (oro
## caldo e rosso fragola), così si capisce a colpo d'occhio che sono un'altra
## cosa.
const FAITH_COLOR: Color = Color(1.0, 0.92, 0.55)
const FEAR_COLOR: Color = Color(0.92, 0.35, 0.55)
const BELIEF_BAR_KEYS: PackedStringArray = ["card_faith", "card_fear"]
const BELIEF_BAR_COLORS: Array[Color] = [FAITH_COLOR, FEAR_COLOR]
## Colonna dei pallini della forza, alla destra di ogni ricordo.
const DOTS_COLUMN: float = 62.0
## Simbolo e colori del pallino di un rapporto: verde per un'amicizia, grigio
## per una conoscenza, rosso per chi non lo sopporta.
const RELATION_DOT: String = "●"
const RELATION_GOOD_COLOR: Color = Color(0.40, 0.85, 0.45)
const RELATION_NEUTRAL_COLOR: Color = Color(0.68, 0.72, 0.78)
const RELATION_BAD_COLOR: Color = Color(0.92, 0.38, 0.38)
## Colonna del pallino, alla sinistra di ogni riga dei rapporti.
const DOT_COLUMN: float = 16.0
## Valore di `_structure_person` quando non c'è nessuna struttura costruita.
const NOT_BUILT: int = -2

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

## Pezzi della scheda: esistono finché valgono persona, lingua e misura con cui
## sono stati costruiti (vedi `_needs_structure`).
var _status_label: Label = null
var _pregnant_label: Label = null
var _bar_rows: Array[Dictionary] = []
var _action_label: Label = null
var _powers_section: VBoxContainer = null
## Riga dei tre poteri e riga di «Segui»: si nascondono mentre si aspetta la
## conferma di «Elimina», cosi la domanda e i suoi pulsanti restano dove si
## vedono (senza dover scorrere) e non si possono lanciare altri poteri.
var _powers_row: HBoxContainer = null
## «Fai rubare» e la riga piccola che spiega perché è spento.
var _steal_button: Button = null
var _steal_note: Label = null
## Chi sarebbe derubato adesso da «Fai rubare» (-1 se nessuno): lo calcola
## `refresh` una volta sola, poi lo leggono l'impronta, la fotografia e il
## pulsante.
var _steal_target: int = -1
var _follow_row: HBoxContainer = null
var _follow_button: Button = null
var _kill_question: Label = null
var _kill_row: HBoxContainer = null
## Sezione «credenze»: due barre (fede e paura) e fino a `UIText.MEMORY_LIMIT`
## righe di ricordi con i pallini della forza. Le righe ci sono sempre (nascoste
## quando non servono), così un aggiornamento non ricostruisce niente.
var _belief_section: VBoxContainer = null
var _belief_rows: Array[Dictionary] = []
## Una riga per ricordo: testo a sinistra (va a capo) e pallini a destra.
var _memory_rows: Array[Dictionary] = []
var _no_memory_label: Label = null
## Sezione «carattere», sotto le credenze: i tratti di carattere tradotti in una
## riga che va a capo sugli schermi piccoli, più la frase del vuoto.
var _traits_section: VBoxContainer = null
var _traits_label: Label = null
var _no_traits_label: Label = null
## Sezione «rapporti»: fino a `UIText.RELATION_LIMIT` righe, ognuna col pallino
## del sentimento e un pulsante grande da dito che apre la scheda dell'altro. Le
## righe ci sono sempre (nascoste quando non servono), così un aggiornamento non
## ricostruisce niente.
var _relations_section: VBoxContainer = null
var _relation_rows: Array[Dictionary] = []
## Chi mostra adesso ogni riga dei rapporti: serve al tocco (riga -> persona).
var _relation_ids: PackedInt32Array = PackedInt32Array()
var _no_relation_label: Label = null
var _house_label: Label = null
var _family_section: VBoxContainer = null
var _bio_title: Label = null
var _bio_text: RichTextLabel = null
var _bio_empty: Label = null
## Persona, lingua e misura con cui è costruita la struttura in uso.
var _structure_person: int = NOT_BUILT
var _structure_locale: String = ""
var _structure_scale: float = -1.0
## Impronta della famiglia mostrata: i pulsanti dei parenti si rifanno solo
## quando la famiglia cambia davvero.
var _family_signature: String = ""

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

## Porta sotto gli occhi la sezione «credenze». Serve alla modalità foto, che
## deve poter mostrare anche quello che sta sotto la piega della scheda (a
## 480×320 la sezione sta sotto i poteri e non ci sta tutta).
func scroll_to_belief() -> void:
	if _scroll == null or _belief_section == null:
		return
	_scroll.scroll_vertical = maxi(int(_belief_section.position.y), 0)

## Segnala che la camera sta (o non sta) seguendo questa persona.
func set_following(value: bool) -> void:
	if following == value:
		return
	following = value
	refresh()

## Aggiorna la scheda: rimette i valori nei pezzi esistenti, senza rifarli; con
## `force` anche se non è cambiato niente.
func refresh(force: bool = false) -> void:
	build()
	if life == null or person_id < 0:
		_reset_empty()
		return
	var info: Dictionary = life.person_info(person_id)
	if info.is_empty():
		_reset_empty()
		return
	if _needs_structure():
		_build_structure()
	_steal_target = steal_victim()
	var belief: BeliefSystem = UIText.belief_of(world)
	var faith: float = 0.0 if belief == null else belief.faith_of(person_id)
	var fear: float = 0.0 if belief == null else belief.fear_of(person_id)
	var memories: Array[Dictionary] = UIText.memory_entries(world, life, person_id, belief)
	var traits: PackedStringArray = UIText.trait_labels(world, person_id)
	var relations: Array[Dictionary] = UIText.relation_rows(world, life, person_id)
	var signature: String = _signature_of(info, faith, fear, memories, traits, relations)
	if not force and signature == _last_signature:
		return
	_last_signature = signature
	_title.text = str(info.get("full_name", ""))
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
		"faith": faith,
		"fear": fear,
		"memories": _memory_texts(memories),
		"memory_dots": _memory_dots(memories),
		"memory_keys": _keys(memories),
		"no_memory": str(tr("card_no_memory")) if memories.is_empty() else "",
		"traits": traits,
		"no_traits": str(tr("card_no_traits")) if traits.is_empty() else "",
		"relations": relations.duplicate(true),
		"relation_keys": _keys(relations),
		"relation_texts": _texts(relations),
		"no_relations": str(tr("card_no_relations")) if relations.is_empty() else "",
		"powers": alive,
		"steal_victim": _steal_target,
		"pending_kill": _pending_kill,
		"following": following,
		"title": _title.text,
	}
	_update_values(info, female, alive, entries, faith, fear, memories)
	_update_traits(traits)
	_update_relations(relations)

## Fotografia di quello che la scheda mostra: serve ai test e a chi vuole
## leggere senza guardare.
func snapshot() -> Dictionary:
	return _last.duplicate(true)

## Vero se la conferma di «Elimina» è a schermo.
func is_waiting_for_kill_confirmation() -> bool:
	return _pending_kill

# --- poteri ------------------------------------------------------------------

## Manda il comando del potere `kind` («heal», «harm», «steal»). «Elimina» non
## parte mai da qui: prima serve `request_kill` + `confirm_kill`. Il furto
## sceglie la vittima con `steal_victim` (la più vicina con del cibo, a parità
## di distanza l'id più basso) e non parte se non c'è nessuno da derubare.
func use_power(kind: String) -> bool:
	if kind == POWER_KILL or world == null or life == null or person_id < 0:
		return false
	var info: Dictionary = life.person_info(person_id)
	if not bool(info.get("alive", false)):
		return false
	if kind == POWER_HEAL:
		world.commands.push(LifeSystem.COMMAND_HEAL, {"id": person_id}, world.clock.tick)
		power_used.emit(POWER_HEAL)
		return true
	if kind == POWER_HARM:
		world.commands.push(LifeSystem.COMMAND_HARM,
				{"id": person_id, "amount": HARM_AMOUNT}, world.clock.tick)
		power_used.emit(POWER_HARM)
		return true
	if kind == POWER_STEAL:
		var victim: int = steal_victim()
		if victim < 0:
			return false
		world.commands.push(LifeSystem.COMMAND_STEAL,
				{"thief": person_id, "victim": victim}, world.clock.tick)
		power_used.emit(POWER_STEAL)
		return true
	return false

## Chi sarebbe derubato adesso da «Fai rubare»: fra le persone vive a
## `STEAL_DISTANCE` caselle (anche in diagonale) che portano cibo, quella con
## l'id più basso; -1 se non c'è nessuno o se la persona aperta non è viva (un
## morto non ruba).
func steal_victim() -> int:
	if life == null or person_id < 0:
		return -1
	var info: Dictionary = life.person_info(person_id)
	if info.is_empty() or not bool(info.get("alive", false)):
		return -1
	var x: int = int(info.get("x", 0))
	var y: int = int(info.get("y", 0))
	var best: int = -1
	for other: int in life.alive_ids():
		if other == person_id:
			continue
		var neighbour: Dictionary = life.person_info(other)
		if neighbour.is_empty():
			continue
		if absi(int(neighbour.get("x", 0)) - x) > STEAL_DISTANCE \
				or absi(int(neighbour.get("y", 0)) - y) > STEAL_DISTANCE:
			continue
		if int(neighbour.get("carried_food", 0)) <= 0:
			continue
		if best < 0 or other < best:
			best = other
	return best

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
	power_used.emit(POWER_KILL)
	refresh(true)
	return true

## Rinuncia a «Elimina».
func cancel_kill() -> void:
	if not _pending_kill:
		return
	_pending_kill = false
	refresh(true)

# --- struttura ---------------------------------------------------------------

## Vero se i pezzi a schermo non vanno più bene: è cambiata la persona, la
## lingua o la misura dell'interfaccia.
func _needs_structure() -> bool:
	return _structure_person != person_id \
			or _structure_locale != TranslationServer.get_locale() \
			or not is_equal_approx(_structure_scale, ui_scale)

## Svuota la scheda (nessuna persona da mostrare).
func _reset_empty() -> void:
	_title.text = ""
	clear(_body)
	_structure_person = NOT_BUILT
	_structure_locale = ""
	_structure_scale = -1.0
	_family_signature = ""
	_bar_rows.clear()
	_belief_rows.clear()
	_memory_rows.clear()
	_belief_section = null
	_no_memory_label = null
	_steal_button = null
	_steal_note = null
	_steal_target = -1
	_relation_rows.clear()
	_relation_ids = PackedInt32Array()
	_relations_section = null
	_no_relation_label = null
	_traits_section = null
	_traits_label = null
	_no_traits_label = null
	_last = {}
	_last_signature = ""

## Costruisce tutti i pezzi, nell'ordine in cui si leggono.
func _build_structure() -> void:
	clear(_body)
	_structure_person = person_id
	_structure_locale = TranslationServer.get_locale()
	_structure_scale = ui_scale
	_family_signature = ""
	# Struttura nuova: i valori vanno rimessi anche se l'impronta non cambia.
	_last_signature = ""
	_status_label = make_label("")
	_body.add_child(_status_label)
	_pregnant_label = make_label("", Role.SMALL, DIM_COLOR)
	_pregnant_label.visible = false
	_body.add_child(_pregnant_label)
	_build_bars()
	_action_label = make_label("")
	_body.add_child(_action_label)
	_build_powers()
	_build_belief()
	_build_traits()
	_build_relations()
	_house_label = make_label("")
	_body.add_child(_house_label)
	_family_section = make_box(false)
	_body.add_child(_family_section)
	_bio_title = make_label(tr("card_biography"), Role.SMALL, DIM_COLOR)
	_body.add_child(_bio_title)
	_bio_text = make_rich_text()
	_bio_text.fit_content = true
	_bio_text.scroll_active = false
	_bio_text.custom_minimum_size = Vector2(0.0, 0.0)
	_bio_text.meta_clicked.connect(_on_meta_clicked)
	_body.add_child(_bio_text)
	_bio_empty = make_label(tr("card_no_biography"), Role.SMALL, DIM_COLOR)
	_bio_empty.visible = false
	_body.add_child(_bio_empty)

## Le quattro barre (salute, fame, energia, compagnia) con la percentuale.
func _build_bars() -> void:
	_bar_rows.clear()
	for index: int in range(BAR_KEYS.size()):
		var row: HBoxContainer = make_box(true)
		var name_label: Label = make_label(tr(BAR_KEYS[index]), Role.BODY)
		name_label.custom_minimum_size = Vector2(NAME_COLUMN * ui_scale, 0.0)
		row.add_child(name_label)
		var bar: ProgressBar = make_bar(BAR_COLORS[index])
		row.add_child(bar)
		var percent_label: Label = make_label("0%", Role.SMALL, DIM_COLOR)
		percent_label.custom_minimum_size = Vector2(PERCENT_COLUMN * ui_scale, 0.0)
		percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(percent_label)
		_body.add_child(row)
		_bar_rows.append({"bar": bar, "percent": percent_label})

## Poteri e «Segui»: i pulsanti si collegano una volta sola e restano questi
## finché la scheda non cambia persona (o lingua, o misura).
func _build_powers() -> void:
	_powers_section = make_box(false)
	_powers_section.add_child(make_label(tr("card_powers"), Role.SMALL, DIM_COLOR))
	_powers_row = make_box(true)
	_powers_row.add_child(_action_button("power_heal", _on_power_pressed.bind(POWER_HEAL)))
	_powers_row.add_child(_action_button("power_harm", _on_power_pressed.bind(POWER_HARM)))
	_steal_button = _action_button("power_steal", _on_power_pressed.bind(POWER_STEAL))
	_powers_row.add_child(_steal_button)
	_powers_row.add_child(_action_button("power_kill", _on_kill_pressed))
	_powers_section.add_child(_powers_row)
	_steal_note = make_label(tr("power_steal_none"), Role.SMALL, DIM_COLOR)
	_steal_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_steal_note.visible = false
	_powers_section.add_child(_steal_note)
	_follow_row = make_box(true)
	_follow_button = _action_button("card_follow", _on_follow_pressed)
	_follow_row.add_child(_follow_button)
	_powers_section.add_child(_follow_row)
	_kill_question = make_label("")
	_kill_question.visible = false
	_powers_section.add_child(_kill_question)
	_kill_row = make_box(true)
	_kill_row.add_child(_action_button("power_kill_yes", _on_kill_confirmed))
	_kill_row.add_child(_action_button("power_cancel", _on_kill_cancelled))
	_kill_row.visible = false
	_powers_section.add_child(_kill_row)
	_body.add_child(_powers_section)

## Sezione «credenze», subito sotto i poteri: fede e paura come barre, poi i
## ricordi dal più forte con i pallini della forza. Le righe dei ricordi sono
## sempre `UIText.MEMORY_LIMIT` (nascoste se non servono): un aggiornamento
## cambia solo i testi, non i pezzi.
func _build_belief() -> void:
	_belief_section = make_box(false)
	_belief_section.add_child(make_label(tr("card_belief"), Role.SMALL, DIM_COLOR))
	_belief_rows.clear()
	for index: int in range(BELIEF_BAR_KEYS.size()):
		var row: HBoxContainer = make_box(true)
		var name_label: Label = make_label(tr(BELIEF_BAR_KEYS[index]), Role.BODY)
		name_label.custom_minimum_size = Vector2(NAME_COLUMN * ui_scale, 0.0)
		row.add_child(name_label)
		var bar: ProgressBar = make_bar(BELIEF_BAR_COLORS[index])
		row.add_child(bar)
		var percent_label: Label = make_label("0%", Role.SMALL, DIM_COLOR)
		percent_label.custom_minimum_size = Vector2(PERCENT_COLUMN * ui_scale, 0.0)
		percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(percent_label)
		_belief_section.add_child(row)
		_belief_rows.append({"bar": bar, "percent": percent_label})
	_memory_rows.clear()
	for _index: int in range(UIText.MEMORY_LIMIT):
		var row: HBoxContainer = make_box(true)
		var memory_label: Label = make_label("", Role.SMALL)
		memory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		memory_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(memory_label)
		var dots_label: Label = make_label("", Role.SMALL, DIM_COLOR)
		dots_label.custom_minimum_size = Vector2(DOTS_COLUMN * ui_scale, 0.0)
		dots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(dots_label)
		row.visible = false
		_belief_section.add_child(row)
		_memory_rows.append({"row": row, "text": memory_label, "dots": dots_label})
	_no_memory_label = make_label(tr("card_no_memory"), Role.SMALL, DIM_COLOR)
	_belief_section.add_child(_no_memory_label)
	_body.add_child(_belief_section)

## Sezione «carattere», sotto le credenze: i tratti di carattere come etichette
## tradotte («Compassionevole · Avventuroso · Calmo»), in una sola riga che va a
## capo sugli schermi piccoli. Quando i tratti non ci sono si legge la frase del
## vuoto, come per i ricordi.
func _build_traits() -> void:
	_traits_section = make_box(false)
	_traits_section.add_child(make_label(tr("card_traits"), Role.SMALL, DIM_COLOR))
	_traits_label = make_label("", Role.BODY)
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_traits_section.add_child(_traits_label)
	_no_traits_label = make_label(tr("card_no_traits"), Role.SMALL, DIM_COLOR)
	_no_traits_label.visible = false
	_traits_section.add_child(_no_traits_label)
	_body.add_child(_traits_section)

## Sezione «rapporti»: `UIText.RELATION_LIMIT` righe, ognuna con il pallino del
## sentimento e un pulsante alto abbastanza per il dito che apre la scheda
## dell'altro. Le righe sono sempre le stesse (nascoste quando non servono): un
## aggiornamento cambia solo i testi e chi apre il tocco.
func _build_relations() -> void:
	_relations_section = make_box(false)
	_relations_section.add_child(make_label(tr("card_relations"), Role.SMALL, DIM_COLOR))
	_relation_rows.clear()
	_relation_ids = PackedInt32Array()
	for _index: int in range(UIText.RELATION_LIMIT):
		var row: HBoxContainer = make_box(true)
		var dot: Label = make_label(RELATION_DOT, Role.BODY, RELATION_NEUTRAL_COLOR)
		dot.custom_minimum_size = Vector2(DOT_COLUMN * ui_scale, 0.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var button: Button = make_button("")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Il testo va a capo invece di essere tagliato: la nota «(non ricambiato)»
		# deve leggersi anche sugli schermi stretti.
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", font_size(Role.SMALL))
		button.pressed.connect(_on_relation_pressed.bind(_relation_rows.size()))
		row.add_child(button)
		row.visible = false
		_relations_section.add_child(row)
		_relation_ids.append(-1)
		_relation_rows.append({"row": row, "dot": dot, "button": button})
	_no_relation_label = make_label(tr("card_no_relations"), Role.SMALL, DIM_COLOR)
	_relations_section.add_child(_no_relation_label)
	_body.add_child(_relations_section)

# --- valori ------------------------------------------------------------------

## Mette i valori del mondo dentro i pezzi che ci sono già.
func _update_values(info: Dictionary, female: bool, alive: bool,
		entries: Array[Dictionary], faith: float, fear: float,
		memories: Array[Dictionary]) -> void:
	var state_key: String = UIText.gendered("card_alive" if alive else "card_dead", female)
	_status_label.text = "%s · %s · %s" % [
		tr("card_age") % int(info.get("age_years", 0)),
		UIText.sex_name(int(info.get("sex", 0))),
		tr(state_key),
	]
	_pregnant_label.visible = bool(info.get("pregnant", false))
	if _pregnant_label.visible:
		_pregnant_label.text = tr("card_pregnant") % int(info.get("pregnancy_days_left", 0))
	_update_bars(info)
	var what: String = UIText.action_name(int(info.get("action_id", 0)))
	var detail_key: String = str(info.get("action_key", ""))
	if not detail_key.is_empty():
		what = tr(detail_key)
		var detail_args: Array = info.get("action_args", [])
		if not detail_args.is_empty():
			what = what % detail_args
	_action_label.text = tr("card_action") % what
	_update_powers(info, alive)
	_update_belief(faith, fear, memories)
	_house_label.text = _house_text(info)
	_update_family(info)
	_bio_text.visible = not entries.is_empty()
	_bio_empty.visible = entries.is_empty()
	if not entries.is_empty():
		_bio_text.text = _bbcode(entries)

## Valori delle quattro barre, nell'ordine di `BAR_KEYS`.
func _update_bars(info: Dictionary) -> void:
	var values: PackedFloat32Array = PackedFloat32Array([
		float(info.get("health", 0.0)),
		float(info.get("hunger", 0.0)),
		float(info.get("energy", 0.0)),
		float(info.get("social", 0.0)),
	])
	for index: int in range(_bar_rows.size()):
		var percent: int = UIText.percent(values[index])
		var bar: ProgressBar = _bar_rows[index]["bar"] as ProgressBar
		var label: Label = _bar_rows[index]["percent"] as Label
		bar.value = float(percent)
		label.text = "%d%%" % percent

## Fede e paura (0-100 %) e i ricordi, dal più forte. Si aggiornano soltanto i
## valori: le righe dei ricordi sono sempre le stesse e si accendono o spengono.
func _update_belief(faith: float, fear: float, memories: Array[Dictionary]) -> void:
	var values: PackedFloat32Array = PackedFloat32Array([faith, fear])
	for index: int in range(_belief_rows.size()):
		var percent_value: int = UIText.percent(values[index])
		var bar: ProgressBar = _belief_rows[index]["bar"] as ProgressBar
		var label: Label = _belief_rows[index]["percent"] as Label
		bar.value = float(percent_value)
		label.text = "%d%%" % percent_value
	for index: int in range(_memory_rows.size()):
		var entry: Dictionary = _memory_rows[index]
		var row: HBoxContainer = entry["row"] as HBoxContainer
		row.visible = index < memories.size()
		if not row.visible:
			continue
		var memory: Dictionary = memories[index]
		(entry["text"] as Label).text = str(memory.get("text", ""))
		(entry["dots"] as Label).text = str(memory.get("dots", ""))
	_no_memory_label.visible = memories.is_empty()

## I tratti di carattere nell'unica riga della sezione: «Compassionevole ·
## Avventuroso · Calmo». Senza tratti si legge la frase del vuoto.
func _update_traits(traits: PackedStringArray) -> void:
	_traits_label.visible = not traits.is_empty()
	_no_traits_label.visible = traits.is_empty()
	_traits_label.text = " · ".join(traits)

## Le righe dei rapporti: pallino del colore del sentimento, nome ed etichetta
## dell'altro, nota se il rapporto non è ricambiato. Si aggiornano soltanto i
## valori: le righe restano quelle costruite una volta sola.
func _update_relations(relations: Array[Dictionary]) -> void:
	_relation_ids.resize(_relation_rows.size())
	for index: int in range(_relation_rows.size()):
		var entry: Dictionary = _relation_rows[index]
		var row: HBoxContainer = entry["row"] as HBoxContainer
		row.visible = index < relations.size()
		if not row.visible:
			_relation_ids[index] = -1
			continue
		var relation: Dictionary = relations[index]
		_relation_ids[index] = int(relation.get("person", -1))
		(entry["dot"] as Label).add_theme_color_override("font_color",
				relation_color(str(relation.get("tone", ""))))
		(entry["button"] as Button).text = str(relation.get("text", ""))
	_no_relation_label.visible = relations.is_empty()

## Colore del pallino di un rapporto, dal tono che dà `UIText.relation_tone`.
func relation_color(tone: String) -> Color:
	if tone == UIText.TONE_GOOD:
		return RELATION_GOOD_COLOR
	if tone == UIText.TONE_BAD:
		return RELATION_BAD_COLOR
	return RELATION_NEUTRAL_COLOR

## Poteri e «Segui»: spenti per i morti, la domanda di conferma solo mentre
## aspetta una risposta. «Fai rubare» si spegne quando non c'è nessuno lì
## accanto con del cibo, e in quel caso la riga piccola lo dice.
func _update_powers(info: Dictionary, alive: bool) -> void:
	_powers_section.visible = alive
	_follow_button.text = tr("card_follow_stop" if following else "card_follow")
	_powers_row.visible = not _pending_kill
	_follow_row.visible = not _pending_kill
	_kill_question.visible = _pending_kill
	_kill_row.visible = _pending_kill
	_steal_button.disabled = _steal_target < 0
	_steal_note.visible = alive and not _pending_kill and _steal_target < 0
	if _pending_kill:
		_kill_question.text = tr("power_kill_question") % str(info.get("full_name", ""))

func _house_text(info: Dictionary) -> String:
	var house: int = int(info.get("house", -1))
	if house < 0:
		return tr("card_no_house")
	var text: String = tr("card_house") % (house + 1)
	if bool(info.get("indoors", false)):
		text = "%s · %s" % [text, tr("card_at_home")]
	return text

## Famiglia: un pulsante per ogni parente vivo o morto, che apre la sua scheda.
## Si rifà solo quando cambia davvero chi c'è.
func _update_family(info: Dictionary) -> void:
	var groups: Array[Dictionary] = [
		{"key": "card_parents", "ids": _parents_of(info)},
		{"key": "card_partner", "ids": _partner_of(info)},
		{"key": "card_children", "ids": Array(info.get("children", []))},
		{"key": "card_siblings", "ids": Array(info.get("siblings", []))},
	]
	var signature: String = _family_key(info, groups)
	if signature == _family_signature:
		return
	_family_signature = signature
	clear(_family_section)
	_family_section.add_child(make_label(tr("card_family"), Role.SMALL, DIM_COLOR))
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
		_family_section.add_child(make_label(tr(str(group["key"])), Role.SMALL, DIM_COLOR))
		_family_section.add_child(buttons)
	_family_section.visible = any

## Impronta della famiglia mostrata: gli id di tutti i parenti, in ordine.
func _family_key(info: Dictionary, groups: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(int(info.get("partner", -1))))
	for group: Dictionary in groups:
		for entry: Variant in Array(group["ids"]):
			parts.append(str(int(entry)))
	return ",".join(parts)

# --- contenuto ---------------------------------------------------------------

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

## Testi e pallini dei ricordi, per la fotografia dei test.
func _memory_texts(memories: Array[Dictionary]) -> PackedStringArray:
	return _texts(memories)

func _memory_dots(memories: Array[Dictionary]) -> PackedStringArray:
	var dots: PackedStringArray = PackedStringArray()
	for memory: Dictionary in memories:
		dots.append(str(memory.get("dots", "")))
	return dots

## Impronta di quello che la scheda mostra: se non cambia, non si rimette
## nemmeno un valore. Dentro ci sono anche i tratti e i rapporti, così un'amicizia
## che nasce o un nemico che compare si vedono subito.
func _signature_of(info: Dictionary, faith: float, fear: float,
		memories: Array[Dictionary], traits: PackedStringArray,
		relations: Array[Dictionary]) -> String:
	var events: int = 0 if world == null else world.events.count()
	var memory_signature: String = ""
	for memory: Dictionary in memories:
		memory_signature += "%d:%.2f," % [int(memory.get("event_id", 0)),
				float(memory.get("strength", 0.0))]
	var relation_signature: String = ""
	for relation: Dictionary in relations:
		relation_signature += "%d:%d:%s:%d," % [int(relation.get("person", -1)),
				int(relation.get("opinion", 0)), str(relation.get("label", "")),
				1 if bool(relation.get("one_sided", false)) else 0]
	return "%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s|%s|%d|%d|%s|%s|%s|%d" % [
		person_id,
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
		"1" if bool(info.get("pregnant", false)) else "0",
		UIText.percent(faith),
		UIText.percent(fear),
		memory_signature,
		" · ".join(traits),
		relation_signature,
		_steal_target,
	]

# --- comandi dei pulsanti ----------------------------------------------------

func _on_close_pressed() -> void:
	closed.emit()

func _on_family_pressed(relative: int) -> void:
	person_chosen.emit(relative)

## Tocco su una riga dei rapporti: si apre la scheda di quella persona, con lo
## stesso segnale dei parenti e dei nomi toccabili (la `HUD` la apre).
func _on_relation_pressed(index: int) -> void:
	if index < 0 or index >= _relation_ids.size():
		return
	var other: int = int(_relation_ids[index])
	if other >= 0:
		person_chosen.emit(other)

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
