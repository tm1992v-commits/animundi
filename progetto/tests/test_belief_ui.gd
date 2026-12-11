# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test dell'interfaccia delle credenze (compito 5d): frasi nuove in italiano e
## inglese, scheda con fede, paura e ricordi, umore del villaggio con le sue
## soglie, Libro con «visto da / lo ricordano», Cronaca con miracoli dimenticati
## e luoghi sacri, riga del luogo nel pannello della casella.
##
## Nessuno di questi test apre una finestra: i pannelli si costruiscono da
## codice, come fanno già i test dell'interfaccia.

const WORLD_SEED: int = 12345
## Quante celle di distanza fanno dire «lontano dalla piazza».
const FAR_AWAY: int = 500
## Giorni fra un dono e l'altro quando si cerca di far nascere un luogo.
const PLACE_DAYS: int = 1
## Quanti doni, nello stesso posto, per far nascere un luogo sacro.
const PLACE_GIFTS: int = 6

## Un mondo pronto, con il villaggio già fondato.
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Fa un dono alla persona `id` e lascia passare `days` giorni di mondo.
func _gift(runner: SimulationRunner, id: int, days: int) -> void:
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.run(days * WorldClock.TICKS_PER_DAY)

# --- frasi nuove -------------------------------------------------------------

func test_the_new_phrases_exist_in_both_languages() -> void:
	var keys: PackedStringArray = PackedStringArray([
		"card_belief", "card_faith", "card_fear", "card_no_memory",
		"memory_seen_gift", "memory_heard_gift", "memory_seen_punishment",
		"memory_heard_punishment",
		"book_seen_by", "book_forgotten",
		"chron_forgotten_heal", "chron_forgotten_harm",
		"chron_place_born_sacred_near", "chron_place_born_sacred_far",
		"chron_place_born_cursed_near", "chron_place_born_cursed_far",
		"chron_place_faded_sacred", "chron_place_faded_cursed",
		"hud_mood_love", "hud_mood_fear", "hud_mood_both", "hud_mood_none",
		"hud_mood_short_love", "hud_mood_short_fear", "hud_mood_short_both",
		"hud_mood_short_none",
		"hud_cell_place_sacred", "hud_cell_place_cursed",
	])
	var seen: Dictionary = {}
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		for key: String in keys:
			var translated: String = UIText.text(key)
			assert_ne(translated, key, "la frase %s è tradotta in %s" % [key, locale])
			assert_false(translated.strip_edges().is_empty(),
					"la frase %s non è vuota in %s" % [key, locale])
			seen[locale + "/" + key] = translated
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var first: String = str(seen["it/book_seen_by"])
	var second: String = str(seen["en/book_seen_by"])
	assert_ne(first, second, "italiano e inglese dicono cose diverse")

# --- scheda persona ----------------------------------------------------------

func test_the_card_shows_faith_fear_and_the_memories_from_the_strongest() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	_gift(runner, id, PLACE_DAYS)
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var snap: Dictionary = card.snapshot()
	assert_true(float(snap["faith"]) > 0.0, "chi ha visto un dono ha fede (%.3f)"
			% float(snap["faith"]))
	assert_true(float(snap["faith"]) >= 0.0 and float(snap["faith"]) <= 1.0,
			"la fede sta fra 0 e 1")
	assert_true(float(snap["fear"]) >= 0.0 and float(snap["fear"]) <= 1.0,
			"la paura sta fra 0 e 1")
	var memories: PackedStringArray = snap["memories"]
	var dots: PackedStringArray = snap["memory_dots"]
	var keys: PackedStringArray = snap["memory_keys"]
	assert_true(memories.size() >= 1, "la scheda mostra il ricordo del dono")
	assert_eq(dots.size(), memories.size(), "ogni ricordo ha il suo indicatore")
	assert_eq(keys.size(), memories.size(), "ogni ricordo ha la sua chiave")
	if memories.size() >= 1:
		assert_true(keys[0].begins_with("memory_seen_gift"),
				"il primo ricordo è un dono visto: %s" % keys[0])
		assert_eq(dots[0].length(), UIText.MEMORY_DOTS,
				"l'indicatore ha %d pallini" % UIText.MEMORY_DOTS)
		assert_true(dots[0].contains(UIText.MEMORY_DOT_FULL), "l'indicatore è pieno")
		assert_true(memories[0].contains(UIText.person_name(runner.life, id)),
				"il ricordo dice chi è stato toccato: «%s»" % memories[0])
		assert_true(memories[0].contains(str(UIText.year_in_sentence(
				runner.world.clock.tick))), "il ricordo dice l'anno")
	assert_eq(str(snap["no_memory"]), "", "con i ricordi la frase del vuoto non si vede")
	# Il ricordo più forte viene prima.
	if memories.size() >= 2:
		assert_true(dots[0].count(UIText.MEMORY_DOT_FULL)
				>= dots[1].count(UIText.MEMORY_DOT_FULL),
				"i ricordi sono ordinati dal più forte")
	card.free()
	runner.free()

func test_the_card_says_when_a_person_never_saw_anything() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var before: Dictionary = card.snapshot()
	assert_eq(Array(before["memories"]).size(), 0,
			"prima di ogni intervento non ha ricordi")
	assert_eq(str(before["no_memory"]), str(tr("card_no_memory")),
			"la scheda dice che non ha mai visto un intervento")
	assert_true(is_equal_approx(float(before["faith"]), 0.0), "e non ha fede")
	assert_true(is_equal_approx(float(before["fear"]), 0.0), "e non ha paura")
	# Dopo un dono la stessa scheda (senza ricostruire niente) lo racconta.
	_gift(runner, id, PLACE_DAYS)
	card.refresh(true)
	var after: Dictionary = card.snapshot()
	assert_true(Array(after["memories"]).size() >= 1, "ora il ricordo c'è")
	assert_eq(str(after["no_memory"]), "", "la frase del vuoto sparisce")
	card.free()
	runner.free()

func test_the_card_updates_the_belief_values_without_rebuilding() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var before: int = card._memory_rows.size()
	_gift(runner, id, PLACE_DAYS)
	card.refresh(true)
	assert_true(Array(card.snapshot()["memories"]).size() >= 1,
			"i valori sono arrivati nella stessa scheda")
	assert_eq(card._memory_rows.size(), before,
			"le righe dei ricordi sono sempre le stesse (niente ricostruzione)")
	assert_eq(card._memory_rows.size(), UIText.MEMORY_LIMIT,
			"la scheda prepara tutte le righe dei ricordi")
	card.free()
	runner.free()

func test_the_card_can_scroll_to_the_belief_section() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	card.scroll_to_belief()
	assert_eq(card._scroll.scroll_vertical, maxi(int(card._belief_section.position.y), 0),
			"la scheda si porta sulla sezione delle credenze (serve alle foto)")
	card.free()
	runner.free()

# --- umore del villaggio -----------------------------------------------------

func test_the_mood_follows_the_thresholds() -> void:
	assert_eq(UIText.mood_key({"faith": 0.0, "fear": 0.0, "believers": 0}), "hud_mood_none",
			"senza credenti e senza fede il villaggio non ti conosce")
	assert_eq(UIText.mood_key({"faith": 0.02, "fear": 0.01, "believers": 0}), "hud_mood_none",
			"sotto la soglia minima resta «non ti conosce»")
	assert_eq(UIText.mood_key({"faith": 0.72, "fear": 0.10, "believers": 5}), "hud_mood_love",
			"tanta fede e poca paura: ti ama")
	assert_eq(UIText.mood_key({"faith": 0.10, "fear": 0.50, "believers": 5}), "hud_mood_fear",
			"poca fede e tanta paura: ti teme")
	assert_eq(UIText.mood_key({"faith": 0.40, "fear": 0.45, "believers": 5}), "hud_mood_both",
			"fede e paura alte: ti venera e ti teme")
	assert_eq(UIText.mood_key({"faith": 0.20, "fear": 0.30, "believers": 2}), "hud_mood_fear",
			"a parità vince la sensazione più forte")
	assert_eq(UIText.mood_text({"faith": 0.72, "fear": 0.10, "believers": 5}),
			tr("hud_mood_love") % [72, 10], "la frase dice le due percentuali")
	assert_eq(UIText.mood_text({"faith": 0.72, "fear": 0.10, "believers": 5}, true),
			tr("hud_mood_short_love"), "in compatta resta la parola breve")
	assert_eq(UIText.mood_text({"faith": 0.0, "fear": 0.0, "believers": 0}),
			tr("hud_mood_none"), "senza sapere niente la frase è quella del vuoto")

func test_the_hud_shows_the_mood_in_both_layouts() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	_gift(runner, id, PLACE_DAYS)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	var mood: Dictionary = runner.belief.village_mood()
	hud.apply_view_size(Vector2(1280.0, 720.0))
	assert_false(hud.is_compact(), "a 1280×720 vale la barra normale")
	assert_eq(hud.mood_text(), UIText.mood_text(mood, false),
			"la barra normale scrive l'umore per esteso")
	hud.apply_view_size(Vector2(480.0, 320.0))
	assert_true(hud.is_compact(), "a 480×320 vale la barra compatta")
	assert_eq(hud.mood_text(), UIText.mood_text(mood, true),
			"la barra compatta scrive la parola breve")
	assert_true(hud.top_bar_text().contains(hud.mood_text()),
			"la riga dell'umore sta nella barra in alto")
	hud.free()
	runner.free()

# --- Libro degli interventi --------------------------------------------------

func test_the_book_says_who_saw_and_who_remembers() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	_gift(runner, id, 1)
	var panel: ChroniclePanel = ChroniclePanel.new()
	panel.build()
	panel.setup(runner.world, runner.life)
	panel.show_book()
	var rows: Array[Dictionary] = panel.rows()
	assert_eq(rows.size(), 1, "il Libro ha il dono")
	if rows.is_empty():
		panel.free()
		runner.free()
		return
	var row: Dictionary = rows[0]
	var witnesses: int = int(row["witnesses"])
	var remembering: int = int(row["remembering"])
	assert_true(witnesses >= 1, "almeno il guarito ha visto il dono (%d)" % witnesses)
	assert_true(remembering >= 1, "e lo ricorda oggi (%d)" % remembering)
	assert_false(bool(row["forgotten"]), "il dono non è dimenticato")
	assert_true(panel.plain_rows()[0].contains(tr("book_seen_by") % [witnesses, remembering]),
			"la voce dice «visto da / lo ricordano»: «%s»" % panel.plain_rows()[0])
	# La frase del dimenticato, con l'anno.
	var forgotten: Dictionary = panel.rows()[0].duplicate(true)
	forgotten["forgotten"] = true
	forgotten["forgotten_tick"] = WorldClock.TICKS_PER_YEAR * 2
	assert_eq(UIText.miracle_line(forgotten), tr("book_forgotten") % 3,
			"un miracolo dimenticato dice in che anno è successo")
	assert_eq(UIText.miracle_line({}), "", "senza dati non si inventa niente")
	panel.free()
	runner.free()

# --- Cronaca -----------------------------------------------------------------

func test_the_chronicle_tells_forgotten_miracles_and_places() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var id: int = life.alive_ids()[0]
	var info: Dictionary = life.village_info()
	var plaza_x: int = int(info["plaza_x"])
	var plaza_y: int = int(info["plaza_y"])
	var tick: int = WorldClock.TICKS_PER_YEAR
	var events: EventLog = runner.world.events
	var divine: int = events.add(tick, "divine_heal", id,
			{"command_id": 1, "health_before": 0.4, "health_after": 1.0})
	var forgotten: Dictionary = UIText.event_entry({
		"tick": tick + 10, "type": "miracle_forgotten", "subject": divine,
		"data": {"witnesses": 4, "days": 3},
	}, life, {}, runner.world)
	assert_eq(str(forgotten["key"]), "chron_forgotten_heal",
			"il miracolo dimenticato racconta una guarigione")
	assert_true(str(forgotten["text"]).contains(UIText.person_name(life, id)),
			"e dice di chi era: «%s»" % forgotten["text"])
	var near: Dictionary = UIText.event_entry({
		"tick": tick + 20, "type": "place_born", "subject": 1,
		"data": {"kind": "sacred", "x": plaza_x + 1, "y": plaza_y},
	}, life, {}, runner.world)
	assert_eq(str(near["key"]), "chron_place_born_sacred_near", "un luogo vicino alla piazza")
	assert_eq(int(near["x"]), plaza_x + 1, "la voce porta la casella del luogo")
	assert_eq(int(near["y"]), plaza_y, "la voce porta la casella del luogo")
	assert_eq(int(near["person"]), -1, "un luogo non è una persona")
	var far: Dictionary = UIText.event_entry({
		"tick": tick + 30, "type": "place_born", "subject": 2,
		"data": {"kind": "cursed", "x": plaza_x + FAR_AWAY, "y": plaza_y + FAR_AWAY},
	}, life, {}, runner.world)
	assert_eq(str(far["key"]), "chron_place_born_cursed_far",
			"un luogo lontano dice le coordinate")
	var faded: Dictionary = UIText.event_entry({
		"tick": tick + 40, "type": "place_faded", "subject": 2,
		"data": {"kind": "cursed", "x": plaza_x + FAR_AWAY, "y": plaza_y + FAR_AWAY,
				"days": 9},
	}, life, {}, runner.world)
	assert_eq(str(faded["key"]), "chron_place_faded_cursed", "il luogo maledetto svanisce")
	assert_false(UIText.CHRONICLE_TYPES.has("miracle_witnessed"),
			"il testimone non è un doppione del potere nella cronaca")
	assert_true(UIText.CHRONICLE_TYPES.has("place_born"), "la cronaca racconta i luoghi")
	assert_true(UIText.CHRONICLE_TYPES.has("miracle_forgotten"), "e i miracoli dimenticati")
	runner.free()

func test_the_chronicle_rows_of_places_lead_to_the_cell() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var info: Dictionary = runner.life.village_info()
	var x: int = int(info["plaza_x"])
	var y: int = int(info["plaza_y"])
	runner.world.events.add(WorldClock.TICKS_PER_YEAR, "place_born", 1,
			{"kind": "sacred", "x": x, "y": y})
	var panel: ChroniclePanel = ChroniclePanel.new()
	panel.build()
	panel.setup(runner.world, runner.life)
	var chosen: Array[int] = [0, 0]
	panel.place_chosen.connect(func(px: int, py: int) -> void:
		chosen[0] = px
		chosen[1] = py)
	panel.show_chronicle()
	assert_true(panel.shown_text().contains("[url=place:%d,%d]" % [x, y]),
			"la voce del luogo porta alla casella: «%s»" % panel.shown_text())
	panel._on_meta_clicked("place:%d,%d" % [x, y])
	assert_eq(chosen[0], x, "toccando la voce arriva la colonna del luogo")
	assert_eq(chosen[1], y, "toccando la voce arriva la riga del luogo")
	panel.free()
	runner.free()

# --- pannello della casella --------------------------------------------------

func test_the_cell_panel_tells_the_place() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	for _index: int in range(PLACE_GIFTS):
		_gift(runner, id, PLACE_DAYS)
	var places: Array[Dictionary] = runner.belief.places()
	assert_true(places.size() >= 1, "dopo %d doni nasce un luogo sacro" % PLACE_GIFTS)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	hud.apply_view_size(Vector2(1280.0, 720.0))
	var map: TerrainMap = runner.terrain.map
	var info: Dictionary = runner.life.village_info()
	var empty: Vector2i = Vector2i(int(info["plaza_x"]), int(info["plaza_y"]))
	hud.show_cell(empty, map.get_biome(empty.x, empty.y), map.get_height(empty.x, empty.y))
	if places.is_empty():
		hud.free()
		runner.free()
		return
	var place: Dictionary = places[0]
	var cell: Vector2i = Vector2i(int(place["x"]), int(place["y"]))
	hud.show_cell(cell, map.get_biome(cell.x, cell.y), map.get_height(cell.x, cell.y))
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var text: String = hud.cell_text()
	assert_true(UIText.place_miracle_count(runner.belief, place) > 0,
			"il luogo ricorda almeno un dono")
	assert_true(text.contains(tr("hud_cell") % [cell.x, cell.y]), "la casella si vede")
	assert_true(text.contains("Luogo sacro"),
			"la riga dice che è un luogo sacro: «%s»" % text)
	assert_true(text.contains(str(UIText.year_in_sentence(int(place["born_tick"])))),
			"la riga dice in che anno è nato: «%s»" % text)
	LocaleSettings.apply(previous)
	hud.free()
	runner.free()
