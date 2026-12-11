# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del compito 5e: i poteri si devono vedere. Copre
## - la scheda che si aggiorna senza distruggere i pulsanti (la causa del «clic
##   che non arriva»: i pulsanti stavano sotto il bordo dell'area che scorre),
## - l'effetto sulla figurina letto dagli eventi `divine_*` del registro,
## - la riga che racconta il potere, in italiano e in inglese,
## - il tick unico che fa andare a segno un potere col mondo in pausa.
##
## Il clic VERO del mouse (movimento, pressione, rilascio dentro una finestra)
## non si può fare qui: i test di `run_tests.gd` girano tutti dentro un solo
## fotogrammi, e i pannelli hanno bisogno di qualche fotogramma per disporre i
## pulsanti. Quello sta in `tests/check_power_click.gd`, che si lancia da solo:
## `nice $GODOT --path . -s res://tests/check_power_click.gd`.

const WORLD_SEED: int = 12345
## Misure di finestra su cui la HUD deve disporre la riga dei poteri.
const SCREEN_SIZES: Array[Vector2] = [
	Vector2(480.0, 320.0),
	Vector2(1280.0, 720.0),
]

func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Il primo evento `divine_*` del registro ({} se non ce n'è).
func _last_divine_event(runner: SimulationRunner) -> Dictionary:
	var events: Array[Dictionary] = runner.world.events.since_id(0)
	for index: int in range(events.size() - 1, -1, -1):
		if UIText.BOOK_TYPES.has(str(events[index].get("type", ""))):
			return events[index]
	return {}

# --- la scheda non si rifà sotto il dito -------------------------------------

## Vero se `button` è ancora dentro l'albero della scheda.
func _still_shown(card: PersonCard, button: Button) -> bool:
	var node: Node = button
	while node != null:
		if node == card:
			return true
		node = node.get_parent()
	return false

## Il pulsante dei poteri con quel testo (cercato per testo: è quello che vede
## il giocatore).
func _power_button(card: PersonCard, key: String) -> Button:
	for child: Node in card._powers_section.get_children():
		if not (child is HBoxContainer):
			continue
		for sub: Node in child.get_children():
			var button: Button = sub as Button
			if button != null and button.text == tr(key):
				return button
	return null

func test_the_power_buttons_survive_every_refresh() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	var id: int = runner.life.alive_ids()[0]
	card.set_person(id)
	var harm: Button = _power_button(card, "power_harm")
	var heal: Button = _power_button(card, "power_heal")
	assert_true(harm != null and heal != null, "la scheda mostra Guarisci e Ferisci")
	if harm == null or heal == null:
		card.free()
		runner.free()
		return
	# Il mondo va avanti e la scheda si aggiorna: i pulsanti devono restare gli
	# stessi oggetti, altrimenti il rilascio del mouse cade nel vuoto.
	runner.world.step()
	card.refresh(true)
	card.set_following(true)
	card.refresh(true)
	card.request_kill()
	card.cancel_kill()
	for _step: int in range(4):
		runner.world.step()
		card.refresh(true)
	assert_true(_still_shown(card, harm), "dopo gli aggiornamenti «Ferisci» è ancora lì")
	assert_eq(_power_button(card, "power_harm"), harm, "ed è proprio lo stesso pulsante")
	assert_eq(_power_button(card, "power_heal"), heal, "come «Guarisci»")
	# E funziona ancora: premerlo manda il comando.
	var before: float = float(runner.life.person_info(id)["health"])
	harm.pressed.emit()
	assert_eq(runner.world.commands.size(), 1, "il clic su Ferisci manda un comando")
	runner.world.step()
	assert_true(float(runner.life.person_info(id)["health"]) < before,
			"e la salute scende davvero")
	card.free()
	runner.free()

func test_the_powers_come_before_the_long_biography() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(runner.life.alive_ids()[0])
	var powers_at: int = card._powers_section.get_index()
	var biography_at: int = card._bio_title.get_index()
	assert_true(powers_at >= 0, "i poteri sono nella scheda")
	assert_true(powers_at < biography_at,
			"i poteri stanno prima della biografia (%d < %d)" % [powers_at, biography_at])
	assert_true(card._powers_section.get_index() < card._family_section.get_index(),
			"e prima della famiglia")
	# La struttura si rifà solo quando serve: cambiare i valori non la tocca.
	var buttons: int = card._powers_section.get_child_count()
	card.refresh(true)
	card.refresh(true)
	assert_eq(card._powers_section.get_child_count(), buttons,
			"aggiornare la scheda non aggiunge né toglie pezzi ai poteri")
	card.free()
	runner.free()

func test_change_of_language_rebuilds_the_card_with_the_new_words() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var previous: String = TranslationServer.get_locale()
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(runner.life.alive_ids()[0])
	LocaleSettings.apply(LocaleSettings.ENGLISH)
	card.refresh()
	var harm: Button = _power_button(card, "power_harm")
	assert_true(harm != null, "in inglese la scheda ha il pulsante «Ferisci» tradotto")
	assert_eq(harm.text, tr("power_harm"), "il testo è quello della lingua nuova")
	LocaleSettings.apply(previous)
	card.refresh()
	card.free()
	runner.free()

# --- il potere col mondo fermo ------------------------------------------------

func test_a_power_in_pause_advances_the_world_by_one_tick() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var tick: int = runner.world.clock.tick
	assert_true(runner.step_once_if_stopped(), "col mondo fermo si fa un tick")
	assert_eq(runner.world.clock.tick, tick + 1, "esattamente uno")
	assert_true(runner.step_once_if_stopped(), "e un altro potere ne fa un altro")
	assert_eq(runner.world.clock.tick, tick + 2, "sempre uno per volta")
	runner.set_speed(10)
	assert_false(runner.step_once_if_stopped(), "col mondo in corsa non si aggiunge niente")
	assert_eq(runner.world.clock.tick, tick + 2, "nessun tick in più")
	runner.free()

func test_a_power_in_pause_takes_effect_at_once_from_the_card() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	hud.apply_view_size(Vector2(1280.0, 720.0))
	var id: int = runner.life.alive_ids()[0]
	hud.show_person(id)
	var health: float = float(runner.life.person_info(id)["health"])
	assert_true(hud.card.use_power(PersonCard.POWER_HARM), "Ferisci manda il comando")
	assert_true(float(runner.life.person_info(id)["health"]) < health,
			"col mondo in pausa la ferita si vede subito")
	hud.free()
	runner.free()

# --- l'effetto sulla figurina -------------------------------------------------

func test_a_heal_lights_up_the_person_who_receives_it() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	people.update_people(0.0)
	assert_eq(people.effect_snapshot().size(), 0, "senza poteri non c'è nessun effetto")
	var id: int = runner.life.alive_ids()[0]
	runner.life.population.health[id] = 0.4
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	people.update_people(0.016)
	var effects: Array[Dictionary] = people.effect_snapshot()
	assert_eq(effects.size(), 1, "la guarigione accende un effetto")
	if effects.is_empty():
		people.free()
		runner.free()
		return
	assert_eq(int(effects[0]["kind"]), PeopleRenderer.EFFECT_HEAL, "l'effetto è di Guarisci")
	assert_eq(int(effects[0]["id"]), id, "è sulla persona guarita")
	assert_true(Vector2(effects[0]["point"]).is_equal_approx(
			people.shown_screen_position(id)), "parte dai piedi della figurina")
	assert_eq(people.drawn_effects_last_frame, 1, "l'effetto finisce nello strato disegnato")
	# Dura due secondi di tempo reale, poi si spegne.
	assert_true(is_equal_approx(PeopleRenderer.EFFECT_SECONDS, 2.0),
			"l'effetto dura due secondi (%.1f)" % PeopleRenderer.EFFECT_SECONDS)
	people.update_people(PeopleRenderer.EFFECT_SECONDS * 0.75)
	assert_eq(people.effect_snapshot().size(), 1, "dopo un secondo e mezzo c'è ancora")
	assert_true(float(people.effect_snapshot()[0]["progress"]) > 0.7,
			"ed è a più di due terzi di strada")
	people.update_people(PeopleRenderer.EFFECT_SECONDS)
	assert_eq(people.effect_snapshot().size(), 0, "passati i due secondi è finito")
	assert_eq(people.drawn_effects_last_frame, 0, "e non si disegna più")
	people.free()
	runner.free()

func test_a_wound_flashes_red_and_the_person_keeps_being_drawn() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	people.update_people(0.0)
	var id: int = runner.life.alive_ids()[0]
	# La persona ferita deve stare ferma: così il tremolio è l'unico scarto.
	runner.life.population.target_x[id] = -1
	runner.life.population.target_y[id] = -1
	runner.world.commands.push(LifeSystem.COMMAND_HARM,
			{"id": id, "amount": 0.35}, runner.world.clock.tick)
	runner.world.step()
	people.update_people(0.05)
	var effects: Array[Dictionary] = people.effect_snapshot()
	assert_eq(effects.size(), 1, "la ferita accende un effetto")
	if effects.is_empty():
		people.free()
		runner.free()
		return
	assert_eq(int(effects[0]["kind"]), PeopleRenderer.EFFECT_HARM, "l'effetto è di Ferisci")
	assert_true(people.drawn_last_frame == runner.life.alive_count(),
			"la persona ferita si continua a disegnare")
	# Il tremolio: la figurina colpita si scosta dal suo posto per un attimo.
	var shake: float = 0.0
	for entry: Dictionary in people.entries_snapshot():
		shake = maxf(shake, absf((entry["bob"] as Vector2).x))
	assert_true(shake > 0.0, "la figurina ferita trema (scarto %.2f)" % shake)
	people.update_people(PeopleRenderer.SHAKE_SECONDS)
	var later: float = 0.0
	for entry: Dictionary in people.entries_snapshot():
		later = maxf(later, absf((entry["bob"] as Vector2).x))
	assert_true(later < 0.05, "passato l'attimo, il tremolio finisce (%.2f)" % later)
	people.free()
	runner.free()

func test_a_kill_keeps_the_figure_where_it_was_and_then_it_disappears() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	people.update_people(0.0)
	var id: int = runner.life.alive_ids()[0]
	var where: Vector2 = people.shown_screen_position(id)
	var alive_before: int = runner.life.alive_count()
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	people.update_people(0.016)
	var effects: Array[Dictionary] = people.effect_snapshot()
	assert_eq(effects.size(), 1, "l'eliminazione accende un effetto")
	if effects.is_empty():
		people.free()
		runner.free()
		return
	assert_eq(int(effects[0]["kind"]), PeopleRenderer.EFFECT_KILL, "l'effetto è di Elimina")
	assert_true(Vector2(effects[0]["point"]).is_equal_approx(where),
			"la figurina sfuma dove stava")
	assert_false(runner.life.population.is_alive(id), "la persona è morta")
	assert_eq(people.drawn_last_frame, alive_before - 1, "i vivi disegnati sono quelli che restano")
	people.update_people(PeopleRenderer.EFFECT_SECONDS)
	assert_eq(people.effect_snapshot().size(), 0, "dopo un secondo e mezzo è sparita")
	people.free()
	runner.free()

func test_effects_come_from_the_log_so_they_work_from_anywhere() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	# Un miracolo avvenuto prima che il disegno si agganci non si rivede.
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	people.update_people(0.016)
	assert_eq(people.effect_snapshot().size(), 0, "un potere vecchio non si rivede")
	# Un comando messo in coda da chiunque (qui nessuna interfaccia) si vede.
	runner.world.commands.push(LifeSystem.COMMAND_HARM,
			{"id": id, "amount": 0.2}, runner.world.clock.tick)
	runner.world.step()
	people.update_people(0.016)
	assert_eq(people.effect_snapshot().size(), 1, "un comando arrivato da fuori si vede lo stesso")
	# Senza registro agganciato non si accende niente e non si rompe niente.
	var blind: PeopleRenderer = PeopleRenderer.new()
	blind.setup(runner.life, runner.terrain, runner.world.clock)
	blind.update_people(0.016)
	assert_eq(blind.effect_snapshot().size(), 0, "senza registro nessun effetto")
	blind.free()
	people.free()
	runner.free()

func test_the_effects_do_not_change_the_world() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	people.update_people(0.0)
	var id: int = runner.life.alive_ids()[0]
	runner.world.commands.push(LifeSystem.COMMAND_HARM,
			{"id": id, "amount": 0.3}, runner.world.clock.tick)
	runner.world.step()
	var before: int = runner.world.state_hash()
	for _step: int in range(30):
		people.update_people(0.1)
	assert_eq(runner.world.state_hash(), before, "disegnare gli effetti non cambia il mondo")
	assert_eq(people.effect_snapshot().size(), 0, "e alla fine gli effetti sono spenti")
	people.free()
	runner.free()

## L'effetto si misura in pixel di SCHERMO: deve restare grande uguale a
## qualunque zoom, e mai sotto i 40 pixel di diametro (a 480×320 la figurina è
## alta 13 pixel: un alone più piccolo di così non si vede).
func test_the_effects_are_big_enough_on_screen_at_any_zoom() -> void:
	for kind: int in [PeopleRenderer.EFFECT_HEAL, PeopleRenderer.EFFECT_HARM,
			PeopleRenderer.EFFECT_KILL]:
		var diameter: float = PeopleRenderer.effect_diameter_px(kind)
		assert_true(diameter >= PeopleRenderer.EFFECT_MIN_DIAMETER_PX,
				"l'alone dell'effetto %d è di %.1f pixel di schermo (minimo %d)" % [kind,
						diameter, int(PeopleRenderer.EFFECT_MIN_DIAMETER_PX)])
	assert_true(PeopleRenderer.effect_diameter_px(PeopleRenderer.EFFECT_NONE) == 0.0,
			"nessun effetto, nessuna misura")
	# Lo zoom non entra nella misura: la conversione in unità del mondo è
	# `world_per_pixel()`, che è esattamente l'inverso dello zoom della camera.
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	assert_true(is_equal_approx(people.world_per_pixel(), 1.0),
			"senza camera un pixel di schermo vale un'unità del mondo")
	var camera: Camera2D = Camera2D.new()
	camera.zoom = Vector2(1.1111, 1.1111)
	people.camera = camera
	assert_true(is_equal_approx(people.world_per_pixel(), 1.0 / 1.1111),
			"con lo zoom dello schermo piccolo (480×320) la conversione segue lo zoom")
	camera.zoom = Vector2(2.5, 2.5)
	assert_true(is_equal_approx(people.world_per_pixel(), 0.4),
			"e con lo zoom del monitor (1280×720) pure")
	# La misura è in pixel di schermo e non cambia con lo zoom; quello che cambia
	# è quanto vale in unità del mondo (più grande quando la figurina è piccola).
	var screen_size: float = PeopleRenderer.effect_diameter_px(PeopleRenderer.EFFECT_HEAL)
	assert_true(is_equal_approx(screen_size, 44.0),
			"l'alone di Guarisci copre 44 pixel dello schermo (%.1f)" % screen_size)
	assert_true(is_equal_approx(screen_size * people.world_per_pixel(), 17.6),
			"a 1280×720 sono 17,6 unità del mondo per 44 pixel di schermo (%.2f)"
					% (screen_size * people.world_per_pixel()))
	camera.zoom = Vector2(1.0 / 1.1111, 1.0 / 1.1111)
	assert_true(is_equal_approx(screen_size * people.world_per_pixel(), 44.0 * 1.1111),
			"a 480×320 (zoom 1,11) gli stessi 44 pixel valgono più mondo: 48,9 (%.2f)"
					% (screen_size * people.world_per_pixel()))
	camera.free()
	people.free()
	runner.free()

# --- la riga che racconta il potere ------------------------------------------

func test_the_toast_says_what_happened_in_both_languages() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var name: String = UIText.person_name(runner.life, id)
	runner.life.population.health[id] = 0.4
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	var heal: Dictionary = _last_divine_event(runner)
	var previous: String = TranslationServer.get_locale()
	var italian: String = ""
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		var text: String = UIText.power_toast(heal, runner.life)
		assert_true(text.contains(name), "la riga dice di chi si tratta (%s)" % locale)
		assert_true(text.contains("40"), "la riga dice la salute di prima (%s)" % locale)
		assert_true(text.contains("100"), "e quella di dopo (%s)" % locale)
		assert_eq(text, tr("toast_heal") % [name, 40, 100],
				"la riga è la frase tradotta di Guarisci (%s)" % locale)
		if locale == LocaleSettings.ITALIAN:
			italian = text
	assert_true(italian.begins_with("Hai guarito"), "in italiano comincia con «Hai guarito»")
	LocaleSettings.apply(LocaleSettings.ENGLISH)
	var english: String = UIText.power_toast(heal, runner.life)
	assert_ne(english, italian, "in inglese la frase cambia")
	# Ferisci e Elimina.
	runner.world.commands.push(LifeSystem.COMMAND_HARM,
			{"id": id, "amount": 0.35}, runner.world.clock.tick)
	runner.world.step()
	var harm: Dictionary = _last_divine_event(runner)
	assert_eq(UIText.power_toast(harm, runner.life), tr("toast_harm") % [name, 100, 65],
			"Ferisci racconta la salute da 100 a 65")
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	var kill: Dictionary = _last_divine_event(runner)
	assert_eq(UIText.power_toast(kill, runner.life), tr("toast_kill") % name,
			"Elimina dice chi ha eliminato")
	# Un evento che non è un potere non produce nessuna riga.
	assert_eq(UIText.power_toast({"type": "birth", "subject": id, "data": {}}, runner.life), "",
			"gli altri eventi non fanno comparire la riga")
	LocaleSettings.apply(previous)
	runner.free()

func test_a_heal_that_changes_nothing_says_the_person_was_already_well() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	runner.life.population.health[id] = 1.0
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	var event: Dictionary = _last_divine_event(runner)
	var previous: String = TranslationServer.get_locale()
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		var text: String = UIText.power_toast(event, runner.life)
		assert_eq(text, tr("toast_heal_unneeded") % UIText.person_name(runner.life, id),
				"chi stava già bene lo sente dire (%s)" % locale)
		assert_false(text.contains("%"), "la frase non si porta dietro segnaposto (%s)" % locale)
	LocaleSettings.apply(previous)
	runner.free()

func test_the_hud_toast_shows_up_and_goes_away_after_three_seconds() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	hud.apply_view_size(Vector2(480.0, 320.0))
	var id: int = runner.life.alive_ids()[0]
	hud.show_person(id)
	assert_false(hud.is_toast_visible(), "all'inizio la riga non c'è")
	assert_eq(hud.toast_text(), "", "e non ha testo")
	assert_true(hud.card.use_power(PersonCard.POWER_HARM), "Ferisci manda il comando")
	hud._refresh_dialogs(0.016)
	assert_true(hud.is_toast_visible(), "la riga compare")
	assert_eq(hud.toast_text(), tr("toast_harm") % [UIText.person_name(runner.life, id), 100, 65],
			"e dice cosa è successo")
	# Non copre i pulsanti: non prende i clic.
	assert_eq(hud._toast_panel.mouse_filter, Control.MOUSE_FILTER_IGNORE,
			"la riga lascia passare i clic")
	hud._advance_toast(HUD.TOAST_SECONDS - 0.1)
	assert_true(hud.is_toast_visible(), "prima dei tre secondi è ancora lì")
	hud._advance_toast(0.2)
	assert_false(hud.is_toast_visible(), "dopo tre secondi sparisce")
	hud.free()
	runner.free()

func test_the_toast_stays_inside_every_screen() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	for view_size: Vector2 in SCREEN_SIZES:
		hud.apply_view_size(view_size)
		hud.show_toast(tr("toast_heal_unneeded") % UIText.person_name(runner.life,
				runner.life.alive_ids()[0]))
		var rect: Rect2 = hud._toast_panel.get_global_rect()
		assert_true(rect.position.x >= 0.0 and rect.position.y >= 0.0,
				"la riga non esce dallo schermo %s" % str(view_size))
		assert_true(rect.end.x <= view_size.x + 0.5 and rect.end.y <= view_size.y + 0.5,
				"la riga sta dentro %s (fine %s)" % [str(view_size), str(rect.end)])
		assert_true(rect.size.x <= view_size.x, "non è più larga dello schermo %s" % str(view_size))
	hud.free()
	runner.free()
