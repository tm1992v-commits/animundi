# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test dell'interfaccia del compito 4c (parte 2): due lingue e traduzioni,
## scheda persona con famiglia, biografia e poteri, cronaca e Libro degli
## interventi, scelta della persona prima della casella, camera che parte sulla
## piazza, argomenti della modalità foto e ricostruzione graduale delle stagioni.
##
## Nessuno di questi test apre una finestra: i pannelli si costruiscono da
## codice e si misurano senza scena, come fanno già i test del tocco.

const WORLD_SEED: int = 12345
const STRINGS_PATH: String = "res://i18n/strings.csv"
## Cartelle i cui testi devono stare tutti nel CSV.
const SOURCE_DIRS: PackedStringArray = ["res://ui", "res://render"]
## File delle impostazioni usato dal test (non quello vero del gioco).
const TEST_SETTINGS_PATH: String = "user://test_settings.cfg"
## Misure di finestra che il gioco deve gestire (le stesse delle prove).
const SCREEN_SIZES: Array[Vector2] = [
	Vector2(480.0, 320.0),
	Vector2(800.0, 480.0),
	Vector2(1280.0, 720.0),
	Vector2(1920.0, 1080.0),
]
## Quante chiavi della biografia ci si aspetta di trovare con gli eventi finti.
const BIOGRAPHY_PREFIXES: PackedStringArray = [
	"bio_born", "bio_couple", "bio_house", "bio_heal", "bio_harm", "bio_kill", "bio_died",
]
## Le quattro caselle attorno a una persona.
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

## Un mondo pronto, con il villaggio già fondato.
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Il CSV delle traduzioni come dizionario chiave -> {it, en}.
func _translations() -> Dictionary:
	var rows: Dictionary = {}
	var file: FileAccess = FileAccess.open(STRINGS_PATH, FileAccess.READ)
	if file == null:
		return rows
	file.get_csv_line()
	while not file.eof_reached():
		var line: PackedStringArray = file.get_csv_line()
		if line.size() < 3 or line[0].strip_edges().is_empty():
			continue
		rows[line[0]] = {"it": line[1], "en": line[2]}
	return rows

func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()

## Le chiavi scritte a mano nelle `tr("...")` e nelle `translate("...")` dei
## file dell'interfaccia e del disegno.
func _used_keys() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var regex: RegEx = RegEx.new()
	regex.compile("(?:tr|translate)\\(\"([^\"]+)\"\\)")
	for folder: String in SOURCE_DIRS:
		for file_name: String in DirAccess.get_files_at(folder):
			if not file_name.ends_with(".gd"):
				continue
			for found_match: RegExMatch in regex.search_all(_read_text(folder + "/" + file_name)):
				var key: String = found_match.get_string(1)
				if not found.has(key):
					found.append(key)
	return found

## Quanti segnaposto `%` ci sono in un testo tradotto.
func _marks(text: String) -> int:
	return text.count("%")

# --- traduzioni --------------------------------------------------------------

func test_every_phrase_exists_in_italian_and_in_english() -> void:
	var translations: Dictionary = _translations()
	assert_true(translations.size() > 50, "il CSV delle traduzioni ha tutte le frasi")
	for key: String in UIText.ALL_KEYS:
		assert_true(translations.has(key), "manca la chiave %s nel CSV" % key)
		if not translations.has(key):
			continue
		var row: Dictionary = translations[key]
		var italian: String = str(row["it"])
		var english: String = str(row["en"])
		assert_false(italian.strip_edges().is_empty(), "frase italiana vuota per " + key)
		assert_false(english.strip_edges().is_empty(), "frase inglese vuota per " + key)
		assert_eq(_marks(italian), _marks(english),
				"italiano e inglese di %s hanno gli stessi segnaposto" % key)

func test_the_manifest_of_the_keys_matches_the_csv() -> void:
	var translations: Dictionary = _translations()
	for key: String in translations.keys():
		assert_true(UIText.ALL_KEYS.has(key), "la chiave %s del CSV non è nel manifesto" % key)
	for key: String in UIText.ALL_KEYS:
		assert_true(translations.has(key), "la chiave %s del manifesto non è nel CSV" % key)
	var seen: Dictionary = {}
	for key: String in UIText.ALL_KEYS:
		assert_false(seen.has(key), "la chiave %s è ripetuta nel manifesto" % key)
		seen[key] = true

func test_every_key_used_with_tr_is_in_the_csv() -> void:
	var translations: Dictionary = _translations()
	var used: PackedStringArray = _used_keys()
	assert_true(used.size() > 20, "l'interfaccia usa davvero le traduzioni (%d chiavi)"
			% used.size())
	for key: String in used:
		assert_true(translations.has(key), "la chiave usata %s non è nel CSV" % key)

func test_the_language_comes_from_the_system_and_is_remembered() -> void:
	assert_eq(LocaleSettings.language_for("it_IT"), LocaleSettings.ITALIAN, "sistema italiano")
	assert_eq(LocaleSettings.language_for("IT_it"), LocaleSettings.ITALIAN, "maiuscole")
	assert_eq(LocaleSettings.language_for("en_US"), LocaleSettings.ENGLISH, "sistema inglese")
	assert_eq(LocaleSettings.language_for("fr_FR"), LocaleSettings.ENGLISH,
			"una lingua che non conosciamo diventa inglese")
	assert_eq(LocaleSettings.language_for(""), LocaleSettings.ENGLISH, "lingua vuota")
	assert_eq(LocaleSettings.load_choice(TEST_SETTINGS_PATH), "", "senza file non c'è scelta")
	assert_true(LocaleSettings.save_choice(LocaleSettings.ENGLISH, TEST_SETTINGS_PATH),
			"la scelta si salva")
	assert_eq(LocaleSettings.load_choice(TEST_SETTINGS_PATH), LocaleSettings.ENGLISH,
			"la scelta si rilegge")
	assert_true(LocaleSettings.save_choice(LocaleSettings.ITALIAN, TEST_SETTINGS_PATH),
			"si può cambiare idea")
	assert_eq(LocaleSettings.load_choice(TEST_SETTINGS_PATH), LocaleSettings.ITALIAN,
			"vale l'ultima scelta")
	assert_false(LocaleSettings.save_choice("de", TEST_SETTINGS_PATH),
			"una lingua che non c'è non si salva")
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	# La lingua cambia davvero le parole del gioco.
	var previous: String = TranslationServer.get_locale()
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	hud.apply_view_size(Vector2(1280.0, 720.0))
	hud.set_language(LocaleSettings.ENGLISH)
	assert_true(TranslationServer.get_locale().begins_with(LocaleSettings.ENGLISH),
			"la lingua in uso è l'inglese")
	assert_true(hud.top_bar_text().contains(tr("season_spring")), "la barra è in inglese")
	hud.set_language(LocaleSettings.ITALIAN)
	assert_true(TranslationServer.get_locale().begins_with(LocaleSettings.ITALIAN),
			"la lingua in uso è l'italiano")
	assert_true(hud.top_bar_text().contains(tr("season_spring")), "la barra è in italiano")
	LocaleSettings.apply(previous)
	hud.free()
	runner.free()

# --- biografia, cronaca, Libro ----------------------------------------------

## Un mondo con, per la persona 0, un evento di ogni tipo che la biografia
## racconta. Gli eventi si aggiungono al registro vero: la scheda li legge da lì.
func _world_with_every_event(runner: SimulationRunner) -> int:
	var id: int = runner.life.alive_ids()[0]
	var info: Dictionary = runner.life.person_info(id)
	var partner: int = int(info.get("partner", -1))
	var year: int = WorldClock.TICKS_PER_YEAR
	var events: EventLog = runner.world.events
	events.add(year, "couple", id, {"partner": partner, "house": 0, "building": false})
	events.add(year + WorldClock.TICKS_PER_SEASON, "house_built", id,
			{"x": 1, "y": 1, "house": 0, "partner": partner})
	events.add(2 * year, "divine_heal", id,
			{"command_id": 1, "health_before": 0.4, "health_after": 1.0})
	events.add(2 * year + 1, "divine_harm", id,
			{"command_id": 2, "amount": 0.3, "health_before": 1.0, "health_after": 0.7})
	events.add(3 * year, "divine_kill", id, {"command_id": 3, "health_before": 0.7})
	events.add(3 * year, "death", id,
			{"cause": "divine", "age_years": 63, "age_days": 0, "partner": -1, "x": 0, "y": 0})
	return id

func test_the_biography_tells_every_kind_of_event_in_both_languages() -> void:
	var translations: Dictionary = _translations()
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = _world_with_every_event(runner)
	var seen: PackedStringArray = PackedStringArray()
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		var entries: Array[Dictionary] = UIText.biography(runner.world, runner.life, id)
		assert_true(entries.size() >= BIOGRAPHY_PREFIXES.size(),
				"la biografia ha una voce per ogni evento (%d)" % entries.size())
		for entry: Dictionary in entries:
			var key: String = str(entry["key"])
			var text: String = str(entry["text"])
			assert_true(translations.has(key), "la frase %s esiste in %s" % [key, locale])
			assert_false(text.strip_edges().is_empty(), "la voce %s ha un testo" % key)
			assert_ne(text, key, "la voce %s è tradotta, non una chiave" % key)
			if not seen.has(key):
				seen.append(key)
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	for prefix: String in BIOGRAPHY_PREFIXES:
		var found: bool = false
		for key: String in seen:
			if key.begins_with(prefix):
				found = true
				break
		assert_true(found, "la biografia racconta anche «%s»" % prefix)
	# Anche i morti la tengono: la storia non si cancella (qui gli eventi si
	# aggiungono al registro, la persona resta viva).
	assert_true(bool(runner.life.person_info(id).get("alive", false)),
			"la persona è ancora viva: il test aggiunge solo gli eventi")
	runner.free()

func test_the_chronicle_is_newest_first_and_the_book_tells_the_interventions() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var panel: ChroniclePanel = ChroniclePanel.new()
	panel.build()
	panel.setup(runner.world, runner.life)
	var id: int = runner.life.alive_ids()[0]
	runner.world.commands.push(LifeSystem.COMMAND_HEAL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	panel.show_chronicle()
	var rows: Array[Dictionary] = panel.rows()
	assert_true(rows.size() >= 2, "la cronaca ha la fondazione e l'intervento (%d)"
			% rows.size())
	for index: int in range(1, rows.size()):
		assert_true(int(rows[index - 1]["tick"]) >= int(rows[index]["tick"]),
				"le voci più recenti stanno in alto")
	assert_eq(str(rows[0]["key"]), "chron_divine_heal", "l'ultima voce è la guarigione")
	assert_eq(int(rows[0]["person"]), id, "la voce porta alla persona giusta")
	assert_true(panel.shown_text().contains("[url=%d]" % id), "il nome è toccabile")
	assert_eq(panel.footer_text(), "", "la cronaca non ha la nota del Libro")
	panel.show_book()
	var book: Array[Dictionary] = panel.rows()
	assert_eq(book.size(), 1, "il Libro ha un intervento")
	assert_eq(str(book[0]["key"]), "divine_heal", "l'intervento è la guarigione")
	assert_true(panel.plain_rows()[0].contains("%"), "la conseguenza dice la salute prima e dopo")
	assert_true(panel.footer_text().contains(tr("book_coming_soon")),
			"la sezione «Conseguenze successive» dice che è in arrivo")
	assert_false(panel.shown_text().strip_edges().is_empty(), "il Libro ha del testo")
	# Il comando eliminato finisce nel Libro con la morte come conseguenza.
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	panel.refresh(true)
	assert_eq(str(panel.rows()[0]["key"]), "divine_kill", "l'ultimo intervento è l'eliminazione")
	assert_true(panel.plain_rows()[0].contains(tr("book_death_consequence").substr(0, 10)),
			"la conseguenza è la morte")
	panel.free()
	runner.free()

# --- scheda persona e poteri -------------------------------------------------

func test_the_card_shows_the_family_the_bars_and_the_biography() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = _world_with_every_event(runner)
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var snap: Dictionary = card.snapshot()
	assert_eq(int(snap["person"]), id, "la scheda è di quella persona")
	assert_eq(str(snap["name"]), str(runner.life.person_info(id)["full_name"]), "il nome")
	assert_true(int(snap["age"]) >= 16, "l'età")
	assert_true(float(snap["health"]) >= 0.0 and float(snap["health"]) <= 1.0, "la salute")
	assert_false(str(snap["action"]).is_empty(), "cosa sta facendo")
	assert_true(int(snap["house"]) >= 0, "la casa")
	var family: Dictionary = snap["family"]
	assert_true(Array(family["children"]).size() > 0, "la famiglia ha i figli")
	assert_true(int(family["partner"]) >= 0, "la famiglia ha il partner")
	var texts: PackedStringArray = snap["biography"]
	assert_true(texts.size() >= BIOGRAPHY_PREFIXES.size(), "la biografia è nella scheda")
	assert_true(bool(snap["powers"]), "a una persona viva si possono usare i poteri")
	card.free()
	runner.free()

func test_the_card_of_a_dead_person_still_tells_the_story() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	assert_true(bool(card.snapshot()["alive"]), "prima è viva")
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	card.refresh(true)
	var snap: Dictionary = card.snapshot()
	assert_false(bool(snap["alive"]), "ora è morta")
	assert_false(bool(snap["powers"]), "a una persona morta i poteri non si offrono")
	assert_false(bool(runner.life.person_info(id)["alive"]), "il mondo è d'accordo")
	var keys: PackedStringArray = snap["biography_keys"]
	var told: bool = false
	for key: String in keys:
		if key.begins_with("bio_kill") or key.begins_with("bio_died"):
			told = true
			break
	assert_true(told, "la biografia racconta la morte")
	assert_false(card.use_power(PersonCard.POWER_HEAL), "un morto non si guarisce")
	assert_eq(runner.world.commands.size(), 0, "e non parte nessun comando")
	card.free()
	runner.free()

func test_the_powers_push_the_right_commands() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	assert_true(card.use_power(PersonCard.POWER_HEAL), "Guarisci manda il comando")
	var pending: Array[Dictionary] = runner.world.commands.take_all()
	assert_eq(pending.size(), 1, "un comando solo")
	assert_eq(str(pending[0]["type"]), LifeSystem.COMMAND_HEAL, "il comando è life_heal")
	assert_eq(int(pending[0]["args"]["id"]), id, "il comando parla di quella persona")
	assert_true(card.use_power(PersonCard.POWER_HARM), "Ferisci manda il comando")
	pending = runner.world.commands.take_all()
	assert_eq(pending.size(), 1, "un comando solo")
	assert_eq(str(pending[0]["type"]), LifeSystem.COMMAND_HARM, "il comando è life_harm")
	assert_true(float(pending[0]["args"]["amount"]) > 0.0, "Ferisci toglie salute")
	assert_false(card.use_power(PersonCard.POWER_KILL), "Elimina da solo non parte")
	assert_eq(runner.world.commands.size(), 0, "senza conferma non parte niente")
	assert_true(card.request_kill(), "Elimina chiede conferma")
	assert_true(card.is_waiting_for_kill_confirmation(), "la conferma è a schermo")
	assert_eq(runner.world.commands.size(), 0, "la richiesta non è ancora un comando")
	assert_true(card.confirm_kill(), "la conferma manda il comando")
	pending = runner.world.commands.take_all()
	assert_eq(pending.size(), 1, "un comando solo")
	assert_eq(str(pending[0]["type"]), LifeSystem.COMMAND_KILL, "il comando è life_kill")
	assert_eq(int(pending[0]["args"]["id"]), id, "il comando parla di quella persona")
	# E il comando arriva davvero al mondo: la salute torna piena.
	runner.life.population.health[id] = 0.2
	card.refresh(true)
	card.use_power(PersonCard.POWER_HEAL)
	runner.world.step()
	assert_true(float(runner.life.person_info(id)["health"]) > 0.9,
			"dopo Guarisci la salute è piena")
	card.free()
	runner.free()

# --- tocco e camera ----------------------------------------------------------

func test_the_touch_prefers_the_person_to_the_cell() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var found: Dictionary = _person_with_a_free_neighbour(runner.life)
	assert_false(found.is_empty(), "il villaggio ha una persona con una casella libera accanto")
	if found.is_empty():
		runner.free()
		return
	var id: int = int(found["id"])
	var cell: Vector2i = found["cell"]
	assert_eq(TapTarget.pick(runner.life, cell), id, "sulla persona si apre la persona")
	assert_eq(TapTarget.pick(runner.life, found["beside"]), id,
			"anche a una casella di distanza si prende la persona")
	var empty: Vector2i = Vector2i(-1, -1)
	for y: int in range(runner.terrain.map.size):
		for x: int in range(runner.terrain.map.size):
			if runner.life.nearest_person(x, y, TapTarget.PERSON_RADIUS) < 0:
				empty = Vector2i(x, y)
				break
		if empty.x >= 0:
			break
	assert_true(empty.x >= 0, "il mondo ha una casella senza gente attorno")
	assert_eq(TapTarget.pick(runner.life, empty), -1, "senza gente vale la casella")
	assert_eq(TapTarget.pick(runner.life, Vector2i(-1, -1)), -1, "fuori mappa nessuno")
	assert_eq(TapTarget.pick(null, cell), -1, "senza mondo nessuno")
	runner.free()

## Una persona viva con accanto una casella libera, e quella casella: serve a
## provare che il tocco prende la persona anche quando cade di fianco.
func _person_with_a_free_neighbour(life: LifeSystem) -> Dictionary:
	for candidate: int in life.alive_ids():
		var info: Dictionary = life.person_info(candidate)
		var here: Vector2i = Vector2i(int(info["x"]), int(info["y"]))
		for step: Vector2i in NEIGHBOURS:
			var beside: Vector2i = here + step
			if life.nearest_person(beside.x, beside.y, TapTarget.PERSON_RADIUS) == candidate:
				return {"id": candidate, "cell": here, "beside": beside}
	return {}

func test_the_camera_opens_on_the_village_with_the_people_in_view() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var info: Dictionary = runner.life.village_info()
	var plaza: Vector2i = Vector2i(int(info["plaza_x"]), int(info["plaza_y"]))
	var expected: Vector2 = Iso.cell_center_to_screen(plaza.x, plaza.y,
			float(runner.terrain.map.get_height(plaza.x, plaza.y)))
	assert_true(MainScene.village_center(runner.life, runner.terrain).is_equal_approx(expected),
			"la camera parte sulla piazza del villaggio")
	assert_true(is_equal_approx(CameraController.village_zoom(Vector2(1280.0, 720.0)),
			CameraController.FOCUS_ZOOM), "a 1280×720 lo zoom d'apertura è 2.5")
	var small: float = CameraController.village_zoom(Vector2(480.0, 320.0))
	assert_true(small < CameraController.FOCUS_ZOOM, "su uno schermo piccolo lo zoom è minore")
	assert_true(small > CameraController.MIN_ZOOM, "ma sempre dentro i limiti")
	var big: float = CameraController.village_zoom(Vector2(3840.0, 2160.0))
	assert_true(big <= CameraController.MAX_ZOOM, "sugli schermi enormi non si passa il massimo")
	# «Isola intera» è una vista più larga di quella d'apertura.
	var camera: CameraController = CameraController.new()
	camera.fit_to_rect(CameraController.island_rect(runner.terrain.map,
			runner.terrain.max_height()), Vector2(1280.0, 720.0))
	assert_true(camera.zoom.x < CameraController.village_zoom(Vector2(1280.0, 720.0)),
			"«Isola intera» inquadra più mondo della piazza")
	camera.free()
	runner.free()

func test_the_photo_arguments_are_understood() -> void:
	assert_true(is_equal_approx(MainScene.zoom_from("2.5"), 2.5), "lo zoom 2.5")
	assert_true(is_equal_approx(MainScene.zoom_from(" 0,8 "), 0.8), "la virgola decimale")
	assert_eq(MainScene.zoom_from("abc"), 0.0, "senza numero nessuno zoom")
	assert_eq(MainScene.zoom_from("-1"), 0.0, "lo zoom negativo non vale")
	assert_eq(MainScene.panel_from("Book"), MainScene.PANEL_BOOK, "il pannello del Libro")
	assert_eq(MainScene.panel_from("chronicle"), MainScene.PANEL_CHRONICLE, "il pannello della cronaca")
	assert_eq(MainScene.panel_from("altro"), "", "un pannello che non c'è non si apre")
	assert_eq(MainScene.language_from("EN"), LocaleSettings.ENGLISH, "la lingua inglese")
	assert_eq(MainScene.language_from("it"), LocaleSettings.ITALIAN, "la lingua italiana")
	assert_eq(MainScene.language_from("de"), "", "una lingua che non c'è non si sceglie")

# --- pannelli e misure -------------------------------------------------------

func test_the_card_and_the_chronicle_stay_on_screen_at_every_size() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = runner.life.alive_ids()[0]
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	for screen: Vector2 in SCREEN_SIZES:
		var label: String = "%dx%d" % [int(screen.x), int(screen.y)]
		var screen_rect: Rect2 = Rect2(Vector2.ZERO, screen)
		hud.apply_view_size(screen)
		hud.show_person(id)
		hud.apply_view_size(screen)
		var rect: Rect2 = hud.card.get_rect()
		if hud.is_compact():
			assert_eq(rect.position, Vector2.ZERO, "a tutto schermo la scheda parte dall'angolo "
					+ label)
			assert_eq(rect.size, screen, "a tutto schermo la scheda prende tutto lo schermo "
					+ label)
			assert_true(hud.card.square_size() >= 56.0 * hud.ui_scale - 0.01,
					"il «×» è grande in modalità compatta a " + label)
		else:
			assert_true(screen_rect.encloses(rect), "la scheda sta dentro lo schermo a %s: %s"
					% [label, rect])
		assert_true(hud.card.square_size() >= 40.0 * hud.ui_scale - 0.01,
				"il «×» si tocca col dito a " + label)
		assert_eq(hud.open_panel_name(), "person", "la scheda è aperta a " + label)
		hud.show_chronicle()
		hud.apply_view_size(screen)
		assert_true(screen_rect.encloses(hud.chronicle.get_rect()),
				"la cronaca sta dentro lo schermo a " + label)
		assert_eq(hud.open_panel_name(), "chronicle", "la cronaca è aperta a " + label)
		hud.show_book()
		assert_eq(hud.open_panel_name(), "book", "il Libro è aperto a " + label)
		hud.close_panels()
		assert_eq(hud.open_panel_name(), "", "i pannelli si chiudono a " + label)
	hud.free()
	runner.free()

func test_the_top_bar_shows_the_date_the_people_and_the_food() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var info: Dictionary = runner.life.village_info()
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	hud.apply_view_size(Vector2(1280.0, 720.0))
	var text: String = hud.top_bar_text()
	assert_true(text.contains(tr("season_spring")), "la data con la stagione")
	assert_true(text.contains(str(int(info["population"]))), "la popolazione viva")
	assert_true(text.contains(str(int(info["stock"]))), "la scorta di cibo")
	hud.apply_view_size(Vector2(480.0, 320.0))
	assert_true(hud.is_compact(), "a 480×320 vale la barra compatta")
	var compact_text: String = hud.top_bar_text()
	assert_true(compact_text.contains(str(int(info["population"]))),
			"anche la barra compatta mostra la popolazione")
	assert_true(compact_text.contains(str(int(info["stock"]))),
			"anche la barra compatta mostra il cibo")
	hud.free()
	runner.free()

# --- stagioni senza scatti ---------------------------------------------------

func test_the_season_change_swaps_the_meshes_and_leaves_the_world_alone() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.clock = runner.world.clock
	renderer.nature = runner.nature
	renderer.setup(runner.terrain)
	renderer._process(0.0)
	var chunks: int = runner.terrain.map.chunk_count()
	var limit: int = ceili(float(chunks) / float(TerrainRenderer.MAX_SWAPS_PER_FRAME))
	# La scena vera non deve aspettare: la preparazione è già finita quando il
	# mondo comincia a girare (qui la si forza, nei fotogrammi veri si distribuisce).
	renderer.prepare_all_now()
	runner.world.clock.tick = WorldClock.TICKS_PER_SEASON
	var before: int = runner.world.state_hash()
	var frames: int = 0
	var swapped: int = 0
	while frames < 100 and swapped < chunks:
		renderer._process(0.0)
		assert_true(renderer.swapped_chunks_last_frame <= TerrainRenderer.MAX_SWAPS_PER_FRAME,
				"al massimo %d chunk per fotogramma, non %d"
						% [TerrainRenderer.MAX_SWAPS_PER_FRAME,
								renderer.swapped_chunks_last_frame])
		assert_eq(renderer.rebuilt_chunks_last_frame, 0,
				"al cambio di stagione non si ricostruisce niente")
		swapped += renderer.swapped_chunks_last_frame
		frames += 1
	assert_eq(swapped, chunks, "alla fine tutti i chunk mostrano la stagione nuova")
	assert_true(frames <= limit, "la stagione si cambia in %d fotogrammi, non in %d"
			% [limit, frames])
	assert_eq(renderer.season, TerrainPalette.SEASON_SUMMER, "la stagione è cambiata")
	assert_eq(runner.world.state_hash(), before, "il disegno non cambia il mondo")
	renderer.free()
	runner.free()
