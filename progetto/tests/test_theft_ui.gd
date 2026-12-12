# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test dell'interfaccia del furto (compito S2b): il pulsante «Fai rubare» nella
## scheda di una persona (acceso quando c'è qualcuno lì accanto con del cibo,
## spento con la riga che lo spiega, spento per i morti), il comando che parte
## dal tocco e il cibo che passa di mano dopo un tick, la voce della Cronaca in
## italiano e in inglese (con un testimone e con quattro, ladro uomo e donna),
## il «perché» del rapporto («dopo averlo visto rubare N volte») e la voce del
## Libro degli interventi.
##
## Nessuno di questi test apre una finestra: i pannelli si costruiscono da
## codice, come fanno già i test dell'interfaccia. Il clic VERO del mouse a
## 480×320 (e il fatto che i quattro poteri stiano dentro la scheda senza
## scorrere) sta in `tests/check_power_click.gd`, che ha un ciclo di fotogrammi.

const WORLD_SEED: int = 12345
## Lato della mappa (`data/terrain.json`): serve a tenere ladro e vittima dentro
## la mappa ma lontani dal villaggio, così i testimoni sono solo quelli voluti.
const MAP_SIZE: int = 128
## Quanto lontano dal villaggio si mettono ladro e vittima, e dove si mandano gli
## altri perché non vedano il furto.
const FAR_OFFSET: Vector2i = Vector2i(50, 50)
const AWAY_OFFSET: Vector2i = Vector2i(-50, -50)
## Un tick qualunque del primo giorno, per gli eventi finti della Cronaca.
const TICK: int = 40
## Quanto cibo porta la vittima nelle prove.
const FOOD: int = 5
## Le chiavi nuove di questo compito, che devono esistere in tutte e due le
## lingue.
const NEW_KEYS: PackedStringArray = [
	"power_steal", "power_steal_none",
	"chron_theft", "chron_theft_one_m", "chron_theft_one_f",
	"chron_theft_many_m", "chron_theft_many_f",
	"chron_relation_why_theft", "chron_relation_why_theft_one",
	"book_steal_head", "book_steal_amount", "toast_steal",
]

## Un mondo pronto, con il villaggio già fondato.
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Mette una persona su una casella, ferma: senza obiettivo non si muove e non
## fa niente, così le prove hanno posizioni esatte.
func _place(life: LifeSystem, id: int, cell: Vector2i) -> void:
	life.population.pos_x[id] = cell.x
	life.population.pos_y[id] = cell.y
	life.population.target_x[id] = -1
	life.population.target_y[id] = -1

## Un angolo lontano dal villaggio, dentro la mappa.
func _far_spot(life: LifeSystem, offset: Vector2i) -> Vector2i:
	var corner: Vector2i = life.village.plaza + offset
	return Vector2i(clampi(corner.x, 0, MAP_SIZE - 1), clampi(corner.y, 0, MAP_SIZE - 1))

## Manda tutti i vivi tranne quelli indicati in un angolo lontano: il furto di
## prova ha così i soli vicini che la prova ci mette.
func _send_away(life: LifeSystem, keep: PackedInt32Array) -> void:
	var spot: Vector2i = _far_spot(life, AWAY_OFFSET)
	for person: int in life.alive_ids():
		if keep.has(person):
			continue
		_place(life, person, spot)

## Una scheda aperta sulla persona indicata, pronta da leggere.
func _card(runner: SimulationRunner, id: int) -> PersonCard:
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	return card

## La prima persona viva del sesso chiesto (`LifePopulation.SEX_*`), -1 se non
## c'è.
func _person_of_sex(runner: SimulationRunner, sex: int) -> int:
	for person: int in runner.life.alive_ids():
		if int(runner.life.person_info(person).get("sex", -1)) == sex:
			return person
	return -1

## Una persona viva che non sia fra quelle indicate, -1 se non c'è.
func _other_person(runner: SimulationRunner, avoid: PackedInt32Array) -> int:
	for person: int in runner.life.alive_ids():
		if not avoid.has(person):
			return person
	return -1

## Il primo evento del registro con quel tipo, {} se non c'è.
func _first_event(runner: SimulationRunner, type: String) -> Dictionary:
	for event: Dictionary in runner.world.events.since_tick(0):
		if str(event.get("type", "")) == type:
			return event
	return {}

## Un evento `theft_witnessed` come lo scrive il blocco «social».
func _witnessed_event(thief: int, victim: int, report: int, witnesses: Array) -> Dictionary:
	return {
		"id": 0,
		"tick": TICK,
		"type": SocialSystem.EVENT_THEFT_WITNESSED,
		"subject": thief,
		"data": {
			"report": report,
			"victim": victim,
			"witnesses": witnesses,
		},
	}

# --- frasi nuove -------------------------------------------------------------

func test_the_new_phrases_exist_in_both_languages() -> void:
	var previous: String = TranslationServer.get_locale()
	var seen: Dictionary = {}
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		for key: String in NEW_KEYS:
			var translated: String = UIText.text(key)
			assert_ne(translated, key, "la frase %s è tradotta in %s" % [key, locale])
			assert_false(translated.strip_edges().is_empty(),
					"la frase %s non è vuota in %s" % [key, locale])
			seen[locale + "/" + key] = translated
	LocaleSettings.apply(previous)
	assert_ne(str(seen["it/power_steal"]), str(seen["en/power_steal"]),
			"italiano e inglese dicono cose diverse")
	assert_eq(str(seen["it/power_steal"]), "Fai rubare", "in italiano il potere si chiama «Fai rubare»")
	assert_eq(str(seen["en/power_steal"]), "Make steal", "in inglese «Make steal»")

# --- il pulsante e il comando ------------------------------------------------

func test_the_steal_button_is_on_and_sends_the_right_command() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		runner.free()
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var spot: Vector2i = _far_spot(life, FAR_OFFSET)
	_place(life, thief, spot)
	# Una casella di distanza anche in diagonale, come accetta la simulazione.
	_place(life, victim, spot + Vector2i(1, 1))
	_send_away(life, PackedInt32Array([thief, victim]))
	life.population.carried_food[thief] = 0
	life.population.carried_food[victim] = FOOD
	var card: PersonCard = _card(runner, thief)
	assert_eq(card.steal_victim(), victim, "la vittima scelta è quella lì accanto col cibo")
	assert_eq(int(card.snapshot()["steal_victim"]), victim, "e la scheda lo dice")
	assert_false(card._steal_button.disabled, "il pulsante «Fai rubare» è acceso")
	assert_false(card._steal_note.visible, "senza la riga di spiegazione")
	assert_eq(card._steal_button.text, tr("power_steal"), "il pulsante ha il testo tradotto")
	# Il tocco (qui la pressione del pulsante) manda il comando giusto.
	card._steal_button.pressed.emit()
	var pending: Array = Array(runner.world.commands.to_dict()["pending"])
	assert_eq(pending.size(), 1, "il tocco manda un comando solo")
	if pending.is_empty():
		card.free()
		runner.free()
		return
	var command: Dictionary = pending[0]
	assert_eq(str(command["type"]), LifeSystem.COMMAND_STEAL, "è il comando del furto")
	assert_eq(int(command["args"]["thief"]), thief, "il ladro è la persona aperta")
	assert_eq(int(command["args"]["victim"]), victim, "la vittima è quella scelta")
	# Un tick e il cibo è passato di mano.
	runner.world.step()
	var theft: Dictionary = _first_event(runner, LifeSystem.EVENT_THEFT)
	assert_false(theft.is_empty(), "il registro riceve l'evento `theft`")
	if not theft.is_empty():
		assert_eq(int(theft["subject"]), thief, "il soggetto è il ladro")
		assert_eq(int(theft["data"]["victim"]), victim, "l'evento dice la vittima")
		assert_eq(int(theft["data"]["amount"]), FOOD, "il ladro prende tutto il cibo")
		assert_eq(int(life.population.carried_food[victim]), 0, "la vittima resta senza cibo")
		assert_eq(int(life.population.carried_food[thief]), FOOD, "e il cibo è dal ladro")
	# Il furto è anche nella Cronaca, raccontato dal blocco «social».
	var chronicle: Array[Dictionary] = UIText.chronicle_entries(runner.world, life,
			UIText.CHRONICLE_LIMIT)
	var told: bool = false
	for entry: Dictionary in chronicle:
		if str(entry.get("key", "")) == "chron_theft":
			told = true
	assert_true(told, "la Cronaca racconta il furto")
	card.free()
	runner.free()

func test_the_lowest_id_wins_among_the_neighbours() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var alive: PackedInt32Array = life.alive_ids()
	if alive.size() < 3:
		assert_true(false, "il villaggio ha almeno tre persone")
		runner.free()
		return
	var thief: int = int(alive[0])
	var first: int = int(alive[1])
	var second: int = int(alive[2])
	var spot: Vector2i = _far_spot(life, FAR_OFFSET)
	_place(life, thief, spot)
	# Due vicini con del cibo, uno per lato: vince l'id più basso.
	_place(life, first, spot + Vector2i(-1, 0))
	_place(life, second, spot + Vector2i(0, 1))
	_send_away(life, PackedInt32Array([thief, first, second]))
	life.population.carried_food[first] = FOOD
	life.population.carried_food[second] = FOOD
	var card: PersonCard = _card(runner, thief)
	var expected: int = mini(first, second)
	assert_eq(card.steal_victim(), expected, "fra i due vicini vince l'id più basso")
	# Chi porta cibo a due caselle non conta, e chi non ne porta nemmeno.
	_place(life, first, spot + Vector2i(2, 0))
	life.population.carried_food[second] = 0
	card.refresh(true)
	assert_eq(card.steal_victim(), -1, "a due caselle di distanza, o senza cibo, non si deruba")
	card.free()
	runner.free()

func test_with_nobody_around_the_button_is_off_and_says_why() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		runner.free()
		return
	var thief: int = int(alive[0])
	var neighbour: int = int(alive[1])
	var spot: Vector2i = _far_spot(life, FAR_OFFSET)
	_place(life, thief, spot)
	# Un vicino c'è, ma non porta cibo; tutti gli altri sono lontanissimi.
	_place(life, neighbour, spot + Vector2i(1, 0))
	_send_away(life, PackedInt32Array([thief, neighbour]))
	for person: int in life.alive_ids():
		life.population.carried_food[person] = 0
	var card: PersonCard = _card(runner, thief)
	assert_eq(card.steal_victim(), -1, "nessuno lì accanto porta cibo")
	assert_true(card._steal_button.disabled, "il pulsante «Fai rubare» è spento")
	assert_true(card._steal_note.visible, "e si vede la riga che spiega perché")
	assert_eq(card._steal_note.text, tr("power_steal_none"), "la riga dice «Nessuno vicino con del cibo»")
	assert_eq(int(card.snapshot()["steal_victim"]), -1, "la fotografia dice che non c'è vittima")
	assert_false(card.use_power(PersonCard.POWER_STEAL), "il potere spento non manda niente")
	assert_eq(runner.world.commands.size(), 0, "la coda dei comandi resta vuota")
	# Appena il vicino prende del cibo, la scheda accende il pulsante da sola.
	life.population.carried_food[neighbour] = FOOD
	card.refresh()
	assert_false(card._steal_button.disabled, "col cibo accanto il pulsante si accende")
	assert_false(card._steal_note.visible, "e la riga di spiegazione sparisce")
	# Il pulsante è sempre lo stesso nodo: nessuna ricostruzione sotto il dito.
	var button: Button = card._steal_button
	card.refresh(true)
	card.refresh(true)
	assert_eq(card._steal_button, button, "gli aggiornamenti non rifanno il pulsante")
	card.free()
	runner.free()

func test_the_steal_button_is_off_for_a_dead_person() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		runner.free()
		return
	var dead: int = int(alive[0])
	var neighbour: int = int(alive[1])
	var spot: Vector2i = _far_spot(life, FAR_OFFSET)
	_place(life, dead, spot)
	_place(life, neighbour, spot + Vector2i(1, 0))
	_send_away(life, PackedInt32Array([dead, neighbour]))
	life.population.carried_food[neighbour] = FOOD
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": dead}, runner.world.clock.tick)
	runner.world.step()
	assert_false(bool(life.person_info(dead).get("alive", true)), "la persona è morta")
	var card: PersonCard = _card(runner, dead)
	assert_eq(card.steal_victim(), -1, "un morto non ruba")
	assert_true(card._steal_button.disabled, "il pulsante è spento")
	assert_false(bool(card.snapshot()["powers"]), "e i poteri non si offrono a un morto")
	assert_false(card._steal_note.visible, "senza la riga di spiegazione (i poteri sono nascosti)")
	assert_false(card.use_power(PersonCard.POWER_STEAL), "e non manda nessun comando")
	assert_eq(runner.world.commands.size(), 0, "la coda dei comandi resta vuota")
	card.free()
	runner.free()

# --- la Cronaca --------------------------------------------------------------

func test_the_chronicle_tells_the_theft_in_both_languages() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var previous: String = TranslationServer.get_locale()
	var female: int = _person_of_sex(runner, LifePopulation.SEX_FEMALE)
	var male: int = _person_of_sex(runner, LifePopulation.SEX_MALE)
	assert_true(female >= 0 and male >= 0, "il villaggio ha uomini e donne")
	if female < 0 or male < 0:
		LocaleSettings.apply(previous)
		runner.free()
		return
	var victim: int = _other_person(runner, PackedInt32Array([female, male]))
	assert_true(victim >= 0, "c'è una terza persona da derubare")
	if victim < 0:
		LocaleSettings.apply(previous)
		runner.free()
		return
	var victim_name: String = UIText.person_name(runner.life, victim)
	## La data si legge nella lingua in uso: cambia con `LocaleSettings.apply`.
	var date: String = ""
	var thieves: PackedInt32Array = PackedInt32Array([female, male])
	# Quattro testimoni: i primi quattro vivi (il numero è quello che conta, i
	# nomi non si leggono).
	var four_witnesses: Array = []
	for person: int in runner.life.alive_ids():
		if four_witnesses.size() >= 4:
			break
		four_witnesses.append(person)
	assert_eq(four_witnesses.size(), 4, "ci sono almeno quattro persone da mettere come testimoni")
	for thief: int in thieves:
		var thief_female: bool = thief == female
		var thief_name: String = UIText.person_name(runner.life, thief)
		var report: int = runner.world.events.add(TICK, LifeSystem.EVENT_THEFT, thief, {
			"command_id": 1,
			"victim": victim,
			"amount": 5,
			"x": 10,
			"y": 10,
		})
		# Un testimone solo.
		var one_witness: Dictionary = _witnessed_event(thief, victim, report, [victim])
		LocaleSettings.apply(LocaleSettings.ITALIAN)
		date = UIText.date_text(TICK)
		var one: Dictionary = UIText.event_entry(one_witness, runner.life, {}, runner.world)
		assert_eq(str(one["key"]), "chron_theft", "il furto ha la sua voce di Cronaca")
		var one_note: String = tr(UIText.gendered("chron_theft_one", thief_female))
		assert_eq(str(one["text"]), "%s; %s" % [tr("chron_theft") % [thief_name, 5, victim_name, date],
				one_note], "con un testimone la voce dice «%s»" % one_note)
		assert_true(str(one["text"]).contains("ha rubato 5 di cibo a " + victim_name),
				"a parole: «%s»" % one["text"])
		assert_true(str(one["text"]).contains("una persona"),
				"con un testimone: «%s»" % one["text"])
		assert_eq(int(one["person"]), thief, "la voce porta alla scheda del ladro")
		LocaleSettings.apply(LocaleSettings.ENGLISH)
		date = UIText.date_text(TICK)
		var one_en: Dictionary = UIText.event_entry(one_witness, runner.life, {}, runner.world)
		assert_eq(str(one_en["text"]), "%s; %s" % [tr("chron_theft") % [thief_name, 5,
				victim_name, date], tr(UIText.gendered("chron_theft_one", thief_female))],
				"in inglese la voce dice le stesse cose")
		assert_true(str(one_en["text"]).contains("stole 5 food from"),
				"in inglese: «%s»" % one_en["text"])
		assert_true(str(one_en["text"]).contains("one person saw it"),
				"in inglese il testimone: «%s»" % one_en["text"])
		# Quattro testimoni.
		var four: Dictionary = _witnessed_event(thief, victim, report, four_witnesses)
		LocaleSettings.apply(LocaleSettings.ITALIAN)
		date = UIText.date_text(TICK)
		var many: Dictionary = UIText.event_entry(four, runner.life, {}, runner.world)
		var many_note: String = tr(UIText.gendered("chron_theft_many", thief_female)) % 4
		assert_eq(str(many["text"]), "%s; %s" % [tr("chron_theft") % [thief_name, 5,
				victim_name, date], many_note], "con quattro testimoni: «%s»" % many_note)
		assert_true(str(many["text"]).contains("in 4"),
				"il numero dei testimoni si legge: «%s»" % many["text"])
		LocaleSettings.apply(LocaleSettings.ENGLISH)
		var many_en: Dictionary = UIText.event_entry(four, runner.life, {}, runner.world)
		assert_true(str(many_en["text"]).contains("4 people saw it"),
				"in inglese: «%s»" % many_en["text"])
		assert_ne(str(one["text"]), str(many["text"]), "uno e quattro testimoni si leggono diversi")
	LocaleSettings.apply(previous)
	runner.free()

func test_the_witnesses_sentence_follows_the_thief_sex() -> void:
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	assert_eq(tr(UIText.gendered("chron_theft_one", true)), "l'ha vista una persona",
			"per una ladra: «l'ha vista una persona»")
	assert_eq(tr(UIText.gendered("chron_theft_one", false)), "l'ha visto una persona",
			"per un ladro: «l'ha visto una persona»")
	assert_eq(tr(UIText.gendered("chron_theft_many", true)) % 4, "l'hanno vista in 4",
			"per una ladra: «l'hanno vista in 4»")
	assert_eq(tr(UIText.gendered("chron_theft_many", false)) % 4, "l'hanno visto in 4",
			"per un ladro: «l'hanno visto in 4»")
	LocaleSettings.apply(previous)

func test_a_theft_without_a_report_is_not_told() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var id: int = int(runner.life.alive_ids()[0])
	var orphan: Dictionary = _witnessed_event(id, id, 999999, [id])
	assert_eq(UIText.event_entry(orphan, runner.life, {}, runner.world), {},
			"senza l'evento di furto la voce non si inventa")
	assert_true(UIText.CHRONICLE_TYPES.has(SocialSystem.EVENT_THEFT_WITNESSED),
			"la Cronaca accoglie i furti visti")
	assert_false(UIText.CHRONICLE_TYPES.has(LifeSystem.EVENT_THEFT),
			"il comando del furto ha la sua voce nel Libro, non nella Cronaca")
	runner.free()

# --- il «perché» del rapporto ------------------------------------------------

func test_the_why_says_how_many_thefts_were_seen() -> void:
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	assert_eq(UIText.relation_why(["theft_seen x1 -20"]), "dopo averlo visto rubare una volta",
			"un furto solo: «una volta»")
	assert_eq(UIText.relation_why(["theft_seen x3 -20"]), "dopo averlo visto rubare 3 volte",
			"tre furti: «3 volte»")
	assert_eq(UIText.relation_why(["theft_seen x3 -20", "passi 4", "compatibility -2"]),
			"dopo averlo visto rubare 3 volte, dopo 4 incontri, caratteri diversi",
			"il furto sta accanto agli altri motivi")
	assert_eq(UIText.relation_why(["family", "theft_seen x1 -20"]),
			"sono parenti, dopo averlo visto rubare una volta",
			"anche fra parenti il furto si racconta")
	LocaleSettings.apply(LocaleSettings.ENGLISH)
	assert_eq(UIText.relation_why(["theft_seen x1 -20"]), "after seeing them steal once",
			"in inglese: «once»")
	assert_eq(UIText.relation_why(["theft_seen x3 -20"]), "after seeing them steal 3 times",
			"in inglese: «3 times»")
	LocaleSettings.apply(previous)
	assert_eq(UIText.relation_why(["compatibility +3"]), tr("chron_relation_why_similar"),
			"senza furti il perché resta quello di prima")

# --- il Libro degli interventi -----------------------------------------------

func test_the_book_tells_the_theft() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var previous: String = TranslationServer.get_locale()
	assert_true(UIText.BOOK_TYPES.has(LifeSystem.EVENT_THEFT),
			"il furto chiesto dal dio finisce nel Libro degli interventi")
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		LocaleSettings.apply(previous)
		runner.free()
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var spot: Vector2i = _far_spot(life, FAR_OFFSET)
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	_send_away(life, PackedInt32Array([thief, victim]))
	life.population.carried_food[thief] = 0
	life.population.carried_food[victim] = FOOD
	var card: PersonCard = _card(runner, thief)
	card._steal_button.pressed.emit()
	runner.world.step()
	var theft: Dictionary = _first_event(runner, LifeSystem.EVENT_THEFT)
	assert_false(theft.is_empty(), "il furto è nel registro")
	if theft.is_empty():
		card.free()
		LocaleSettings.apply(previous)
		runner.free()
		return
	var thief_name: String = UIText.person_name(life, thief)
	var victim_name: String = UIText.person_name(life, victim)
	## La data si legge nella lingua in uso: cambia con `LocaleSettings.apply`.
	var date: String = ""
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		date = UIText.date_text(int(theft["tick"]))
		var entry: Dictionary = UIText.book_entry(theft, life, {})
		assert_eq(str(entry["key"]), LifeSystem.EVENT_THEFT, "la voce è quella del furto (%s)" % locale)
		assert_eq(str(entry["text"]),
				"%s\n%s" % [tr("book_steal_head") % [thief_name, victim_name, date],
						tr("book_steal_amount") % FOOD],
				"la voce dice chi ha fatto rubare a chi e quanto (%s)" % locale)
		assert_true(str(entry["text"]).contains(victim_name),
				"la voce nomina la vittima (%s)" % locale)
		assert_eq(int(entry["person"]), thief, "la voce porta alla scheda del ladro (%s)" % locale)
		assert_eq(UIText.power_toast(theft, life),
				tr("toast_steal") % [thief_name, victim_name, FOOD],
				"la riga in basso racconta il furto (%s)" % locale)
	# La voce compare davvero fra quelle del Libro.
	var found: bool = false
	for entry: Dictionary in UIText.book_entries(runner.world, life, UIText.BOOK_LIMIT):
		if str(entry.get("key", "")) == LifeSystem.EVENT_THEFT:
			found = true
	assert_true(found, "il Libro degli interventi ha la voce del furto")
	LocaleSettings.apply(previous)
	card.free()
	runner.free()
