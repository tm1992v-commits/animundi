# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test dell'interfaccia del sistema sociale (compito S1c): i tratti di carattere
## e i rapporti nella scheda di una persona, le frasi nuove in italiano e in
## inglese, la Cronaca che racconta solo le migliori amicizie e i nemici (con il
## «perché» corto preso dalle cause) e il rapporto non ricambiato con la sua
## nota.
##
## Nessuno di questi test apre una finestra: i pannelli si costruiscono da
## codice, come fanno già i test dell'interfaccia.

const WORLD_SEED: int = 12345
## Giorni di mondo che bastano perché il passo sociale (uno ogni 30 giorni)
## faccia nascere conoscenze, amicizie e qualche antipatia.
const DAYS: int = 120
## Un anno di mondo: è il tempo che serve perché le antipatie diventino rivali e
## le amicizie si vedano davvero nel villaggio.
const YEAR_DAYS: int = 365
## Un tick qualunque del primo giorno, per gli eventi finti della Cronaca.
const TICK: int = 40
## Le etichette che la Cronaca racconta e quelle che lascia fuori.
const CHRONICLE_LABELS: PackedStringArray = ["best_friend", "enemy"]
const SILENT_LABELS: PackedStringArray = [
	"acquaintance", "friend", "good_friend", "dislike", "rival", "family",
]

## Un mondo pronto, con il villaggio già fondato.
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Un mondo vissuto: dopo qualche mese ci sono rapporti che non siano di
## famiglia.
func _lived_runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = _runner(seed_value)
	runner.world.run(DAYS * WorldClock.TICKS_PER_DAY)
	return runner

## La prima persona con almeno un rapporto da mostrare nella scheda.
func _person_with_relations(runner: SimulationRunner) -> int:
	for person: int in runner.life.alive_ids():
		if not UIText.relation_rows(runner.world, runner.life, person).is_empty():
			return person
	return -1

## La prima persona del sesso chiesto (`LifePopulation.SEX_*`), -1 se non c'è.
func _person_of_sex(runner: SimulationRunner, sex: int) -> int:
	for person: int in runner.life.alive_ids():
		if int(runner.life.person_info(person).get("sex", -1)) == sex:
			return person
	return -1

## Le voci della Cronaca che parlano di un rapporto.
func _relation_voices(world: World, life: LifeSystem) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry: Dictionary in UIText.chronicle_entries(world, life, UIText.CHRONICLE_LIMIT):
		if str(entry.get("key", "")).begins_with("chron_relation_"):
			found.append(entry)
	return found

## Un evento `relation_changed` come lo scrive il blocco «social».
func _relation_event(subject: int, other: int, label: String, cause: Array) -> Dictionary:
	return {
		"tick": TICK,
		"type": SocialSystem.EVENT_RELATION_CHANGED,
		"subject": subject,
		"data": {
			"other": other,
			"label": label,
			"reputation": 45,
			"cause": cause,
		},
	}

# --- frasi nuove -------------------------------------------------------------

func test_the_new_phrases_exist_in_both_languages() -> void:
	var keys: PackedStringArray = PackedStringArray([
		"card_traits", "card_no_traits", "card_relations", "card_no_relations",
		"card_relation_one_sided",
		"relation_acquaintance_m", "relation_acquaintance_f",
		"relation_friend_m", "relation_friend_f",
		"relation_good_friend_m", "relation_good_friend_f",
		"relation_best_friend_m", "relation_best_friend_f",
		"relation_dislike_m", "relation_dislike_f",
		"relation_rival_m", "relation_rival_f",
		"relation_enemy_m", "relation_enemy_f",
		"chron_relation_best_friend", "chron_relation_enemy_m", "chron_relation_enemy_f",
		"chron_relation_why_family", "chron_relation_why_after",
		"chron_relation_why_similar", "chron_relation_why_different",
	])
	var previous: String = TranslationServer.get_locale()
	var seen: Dictionary = {}
	for locale: String in LocaleSettings.LANGUAGES:
		LocaleSettings.apply(locale)
		for key: String in keys:
			var translated: String = UIText.text(key)
			assert_ne(translated, key, "la frase %s è tradotta in %s" % [key, locale])
			assert_false(translated.strip_edges().is_empty(),
					"la frase %s non è vuota in %s" % [key, locale])
			seen[locale + "/" + key] = translated
	LocaleSettings.apply(previous)
	assert_ne(str(seen["it/card_traits"]), str(seen["en/card_traits"]),
			"italiano e inglese dicono cose diverse")

# --- carattere ---------------------------------------------------------------

func test_the_card_shows_the_traits_with_their_translated_names() -> void:
	var runner: SimulationRunner = _lived_runner(WORLD_SEED)
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var id: int = int(runner.life.alive_ids()[0])
	var traits: PackedStringArray = runner.persona.traits_of(id)
	assert_true(traits.size() > 0, "dopo %d giorni i fondatori hanno i tratti" % DAYS)
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var snap: Dictionary = card.snapshot()
	var labels: PackedStringArray = snap["traits"]
	assert_eq(labels.size(), traits.size(), "la scheda mostra tutti i tratti")
	var expected: PackedStringArray = PackedStringArray()
	var female: bool = int(runner.life.person_info(id).get("sex", LifePopulation.SEX_MALE)) \
			== LifePopulation.SEX_FEMALE
	for trait_id: String in traits:
		var key: String = runner.persona.trait_name(trait_id)
		var translated: String = UIText.trait_label(key, female)
		assert_ne(translated, key, "il tratto %s ha un nome tradotto" % trait_id)
		assert_false(translated.strip_edges().is_empty(), "il nome di %s non è vuoto" % trait_id)
		expected.append(translated)
	assert_eq(labels, expected, "i tratti sono quelli del blocco «persona», tradotti")
	assert_eq(card._traits_label.text, " · ".join(expected),
			"le etichette sono separate dal punto mediano: «%s»" % card._traits_label.text)
	assert_eq(str(snap["no_traits"]), "", "con i tratti la frase del vuoto non si vede")
	assert_false(card._no_traits_label.visible, "e la riga del vuoto resta nascosta")
	LocaleSettings.apply(previous)
	card.free()
	runner.free()

func test_a_person_without_traits_says_so() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var id: int = int(runner.life.alive_ids()[0])
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var snap: Dictionary = card.snapshot()
	assert_eq(Array(snap["traits"]).size(), 0, "prima del primo tick nessuno ha i tratti")
	assert_eq(str(snap["no_traits"]), str(tr("card_no_traits")),
			"la scheda dice che non ha tratti")
	assert_true(card._no_traits_label.visible, "e la riga del vuoto si vede")
	assert_false(card._traits_label.visible, "senza tratti l'etichetta resta nascosta")
	LocaleSettings.apply(previous)
	card.free()
	runner.free()

# --- rapporti ----------------------------------------------------------------

func test_the_card_lists_the_relations_by_absolute_opinion() -> void:
	var runner: SimulationRunner = _lived_runner(WORLD_SEED)
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var social: SocialSystem = runner.social
	var id: int = _person_with_relations(runner)
	assert_true(id >= 0, "dopo %d giorni qualcuno ha rapporti oltre la famiglia" % DAYS)
	if id < 0:
		LocaleSettings.apply(previous)
		runner.free()
		return
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var snap: Dictionary = card.snapshot()
	var rows: Array = snap["relations"]
	assert_true(rows.size() >= 1, "la scheda mostra i rapporti di %d" % id)
	assert_true(rows.size() <= UIText.RELATION_LIMIT,
			"al massimo %d righe" % UIText.RELATION_LIMIT)
	assert_eq(card._relation_rows.size(), UIText.RELATION_LIMIT,
			"la scheda prepara tutte le righe dei rapporti")
	assert_eq(str(snap["no_relations"]), "", "con i rapporti la frase del vuoto non si vede")
	var family: Array[int] = []
	for relation: Dictionary in social.relations_of(id):
		if bool(relation.get("family", false)):
			family.append(int(relation.get("other", -1)))
	var previous_opinion: int = 1000
	for row: Dictionary in rows:
		var other: int = int(row.get("person", -1))
		assert_ne(other, id, "nessuno è in rapporto con sé stesso")
		assert_false(family.has(other), "la famiglia non entra nei rapporti (ha la sua sezione)")
		var label_id: String = social.label(id, other)
		assert_eq(str(row.get("label", "")), label_id,
				"l'etichetta è quella del blocco «social» per %d" % other)
		var female: bool = int(runner.life.person_info(other).get("sex",
				LifePopulation.SEX_MALE)) == LifePopulation.SEX_FEMALE
		assert_eq(str(row.get("label_text", "")),
				tr(UIText.gendered(UIText.RELATION_PREFIX + label_id, female)),
				"l'etichetta è tradotta con il sesso di chi la riceve")
		assert_eq(int(row.get("opinion", 0)), social.opinion(id, other),
				"l'opinione è quella del blocco «social»")
		var absolute: int = absi(int(row.get("opinion", 0)))
		assert_true(absolute <= previous_opinion, "le righe sono in ordine di |opinione|")
		previous_opinion = absolute
		assert_true(str(row.get("text", "")).begins_with(str(row.get("name", ""))),
				"la riga comincia con il nome: «%s»" % row.get("text", ""))
	# Quello che si vede davvero: il pulsante ha la riga e il pallino è colorato.
	for index: int in range(rows.size()):
		var entry: Dictionary = card._relation_rows[index]
		assert_true((entry["row"] as HBoxContainer).visible, "la riga %d si vede" % index)
		assert_eq((entry["button"] as Button).text, str(rows[index].get("text", "")),
				"il pulsante della riga %d ha il testo giusto" % index)
		var dot: Label = entry["dot"] as Label
		assert_eq(dot.text, PersonCard.RELATION_DOT, "c'è il pallino")
		var color: Color = dot.get_theme_color("font_color")
		var tone: String = str(rows[index].get("tone", ""))
		if tone == UIText.TONE_GOOD:
			assert_eq(color, PersonCard.RELATION_GOOD_COLOR, "un amico ha il pallino verde")
		elif tone == UIText.TONE_BAD:
			assert_eq(color, PersonCard.RELATION_BAD_COLOR, "un nemico ha il pallino rosso")
		else:
			assert_eq(color, PersonCard.RELATION_NEUTRAL_COLOR,
					"un conoscente ha il pallino grigio")
	LocaleSettings.apply(previous)
	card.free()
	runner.free()

func test_a_one_sided_relation_carries_its_note() -> void:
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	assert_eq(UIText.relation_text({"name": "Anna", "label_text": "Amica",
			"one_sided": true}), "Anna — Amica " + tr("card_relation_one_sided"),
			"un rapporto non ricambiato porta la nota")
	assert_eq(UIText.relation_text({"name": "Anna", "label_text": "Amica",
			"one_sided": false}), "Anna — Amica",
			"un rapporto ricambiato non porta niente")
	assert_false(UIText.relation_one_sided(SocialSystem.LABEL_FRIEND, SocialSystem.LABEL_GOOD_FRIEND),
			"amico e buon amico: ricambiato")
	assert_true(UIText.relation_one_sided(SocialSystem.LABEL_FRIEND, SocialSystem.LABEL_ACQUAINTANCE),
			"amico da una parte, conoscente dall'altra: non ricambiato")
	assert_true(UIText.relation_one_sided(SocialSystem.LABEL_ACQUAINTANCE, SocialSystem.LABEL_UNKNOWN),
			"l'altro non lo conosce: non ricambiato")
	var runner: SimulationRunner = _lived_runner(WORLD_SEED)
	var found: bool = false
	var missing: bool = false
	for person: int in runner.life.alive_ids():
		for row: Dictionary in UIText.relation_rows(runner.world, runner.life, person):
			var note: String = tr("card_relation_one_sided")
			if bool(row.get("one_sided", false)):
				found = true
				if not str(row.get("text", "")).ends_with(note):
					missing = true
			elif str(row.get("text", "")).ends_with(note):
				missing = true
	assert_true(found, "dopo %d giorni c'è almeno un rapporto non ricambiato" % DAYS)
	assert_false(missing, "la nota c'è solo dove il rapporto non è ricambiato")
	LocaleSettings.apply(previous)
	runner.free()

func test_touching_a_relation_opens_that_person() -> void:
	var runner: SimulationRunner = _lived_runner(WORLD_SEED)
	var id: int = _person_with_relations(runner)
	assert_true(id >= 0, "c'è una persona con rapporti da mostrare")
	if id < 0:
		runner.free()
		return
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var chosen: Array[int] = [-1]
	card.person_chosen.connect(func(who: int) -> void:
		chosen[0] = who)
	var rows: Array = card.snapshot()["relations"]
	var first: int = int(rows[0].get("person", -1))
	card._on_relation_pressed(0)
	assert_eq(chosen[0], first, "toccando la riga si apre la scheda di quella persona")
	chosen[0] = -1
	card._on_relation_pressed(UIText.RELATION_LIMIT - 1)
	if rows.size() >= UIText.RELATION_LIMIT:
		assert_eq(chosen[0], int(rows[UIText.RELATION_LIMIT - 1].get("person", -1)),
				"anche l'ultima riga apre la sua persona")
	else:
		assert_eq(chosen[0], -1, "una riga vuota non apre nessuno")
	chosen[0] = -1
	card._on_relation_pressed(UIText.RELATION_LIMIT + 3)
	assert_eq(chosen[0], -1, "una riga che non esiste non apre nessuno")
	card.free()
	runner.free()

func test_the_dot_colours_tell_friends_from_enemies() -> void:
	var card: PersonCard = PersonCard.new()
	card.build()
	var expected: Dictionary = {
		SocialSystem.LABEL_FRIEND: PersonCard.RELATION_GOOD_COLOR,
		SocialSystem.LABEL_GOOD_FRIEND: PersonCard.RELATION_GOOD_COLOR,
		SocialSystem.LABEL_BEST_FRIEND: PersonCard.RELATION_GOOD_COLOR,
		SocialSystem.LABEL_DISLIKE: PersonCard.RELATION_BAD_COLOR,
		SocialSystem.LABEL_RIVAL: PersonCard.RELATION_BAD_COLOR,
		SocialSystem.LABEL_ENEMY: PersonCard.RELATION_BAD_COLOR,
		SocialSystem.LABEL_ACQUAINTANCE: PersonCard.RELATION_NEUTRAL_COLOR,
	}
	for label_id: Variant in expected:
		assert_eq(card.relation_color(UIText.relation_tone(str(label_id))),
				expected[label_id], "il pallino di «%s» ha il colore giusto" % label_id)
	card.free()

func test_a_lived_village_has_friends_or_rivals_to_show() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	runner.world.run(YEAR_DAYS * WorldClock.TICKS_PER_DAY)
	var good: int = 0
	var bad: int = 0
	for person: int in runner.life.alive_ids():
		for row: Dictionary in UIText.relation_rows(runner.world, runner.life, person):
			if str(row.get("tone", "")) == UIText.TONE_GOOD:
				good += 1
			elif str(row.get("tone", "")) == UIText.TONE_BAD:
				bad += 1
	assert_true(good > 0, "dopo un anno c'è almeno un'amicizia da mostrare (%d righe)" % good)
	assert_true(bad > 0, "e almeno un'antipatia (%d righe)" % bad)
	runner.free()

func test_the_card_updates_the_relations_without_rebuilding() -> void:
	var runner: SimulationRunner = _lived_runner(WORLD_SEED)
	var id: int = _person_with_relations(runner)
	assert_true(id >= 0, "c'è una persona con rapporti da mostrare")
	if id < 0:
		runner.free()
		return
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	card.set_person(id)
	var rows_before: int = card._relation_rows.size()
	var first_row: HBoxContainer = card._relation_rows[0]["row"] as HBoxContainer
	card.refresh(true)
	assert_eq(card._relation_rows.size(), rows_before,
			"le righe dei rapporti sono sempre le stesse (niente ricostruzione)")
	assert_eq(card._relation_rows[0]["row"] as HBoxContainer, first_row,
			"la riga è lo stesso nodo di prima")
	card.free()
	runner.free()

# --- cronaca -----------------------------------------------------------------

func test_the_chronicle_tells_best_friends_and_enemies() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var first: int = int(runner.life.alive_ids()[0])
	var second: int = int(runner.life.alive_ids()[1])
	var female: int = _person_of_sex(runner, LifePopulation.SEX_FEMALE)
	var male: int = _person_of_sex(runner, LifePopulation.SEX_MALE)
	var first_name: String = UIText.person_name(runner.life, first)
	var second_name: String = UIText.person_name(runner.life, second)
	var date: String = UIText.date_text(TICK)
	var previous: String = TranslationServer.get_locale()

	LocaleSettings.apply(LocaleSettings.ITALIAN)
	var friends: Dictionary = UIText.event_entry(_relation_event(first, second,
			SocialSystem.LABEL_BEST_FRIEND, ["friendly +20", "compatibility +4", "passi 14"]),
			runner.life, {}, runner.world)
	assert_eq(str(friends["key"]), "chron_relation_best_friend",
			"una migliore amicizia ha la sua voce")
	var friends_text: String = str(friends["text"])
	assert_true(friends_text.contains(tr("chron_relation_best_friend")
			% [first_name, second_name, date]),
			"la voce dice chi sono e quando: «%s»" % friends_text)
	assert_true(friends_text.contains("migliori amici"),
			"a parole: «sono diventati migliori amici» («%s»)" % friends_text)
	assert_true(friends_text.contains(tr("chron_relation_why_after") % 14),
			"il perché dice dopo quanti incontri: «%s»" % friends_text)
	assert_true(friends_text.contains(tr("chron_relation_why_similar")),
			"e che i caratteri sono simili: «%s»" % friends_text)
	assert_eq(int(friends["person"]), first, "la voce porta a chi lo pensa")

	assert_true(female >= 0 and male >= 0, "il villaggio ha uomini e donne")
	if female >= 0 and male >= 0:
		var enemy: Dictionary = UIText.event_entry(_relation_event(male, female,
				SocialSystem.LABEL_ENEMY, ["callous -10", "compatibility -3", "passi 3"]),
				runner.life, {}, runner.world)
		assert_eq(str(enemy["key"]), "chron_relation_enemy_f",
				"verso una donna l'etichetta è femminile")
		var enemy_text: String = str(enemy["text"])
		assert_true(enemy_text.contains(tr("chron_relation_enemy_f")
				% [UIText.person_name(runner.life, male),
						UIText.person_name(runner.life, female), date]),
				"la voce dice chi lo pensa e di chi: «%s»" % enemy_text)
		assert_true(enemy_text.contains("una nemica"),
				"a parole: «considera … una nemica» («%s»)" % enemy_text)
		assert_true(enemy_text.contains(tr("chron_relation_why_different")),
				"il perché dice che i caratteri sono diversi: «%s»" % enemy_text)
		var rival: Dictionary = UIText.event_entry(_relation_event(female, male,
				SocialSystem.LABEL_ENEMY, ["callous -10", "compatibility -3", "passi 2"]),
				runner.life, {}, runner.world)
		assert_eq(str(rival["key"]), "chron_relation_enemy_m",
				"verso un uomo l'etichetta è maschile")
		assert_true(str(rival["text"]).contains("un nemico"),
				"a parole: «considera … un nemico» («%s»)" % rival["text"])

	LocaleSettings.apply(LocaleSettings.ENGLISH)
	var english_date: String = UIText.date_text(TICK)
	var english: Dictionary = UIText.event_entry(_relation_event(first, second,
			SocialSystem.LABEL_BEST_FRIEND, ["compatibility +4", "passi 14"]),
			runner.life, {}, runner.world)
	var english_text: String = str(english["text"])
	assert_true(english_text.contains(tr("chron_relation_best_friend")
			% [first_name, second_name, english_date]),
			"la stessa voce in inglese: «%s»" % english_text)
	assert_true(english_text.contains("became best friends"),
			"a parole in inglese: «became best friends» («%s»)" % english_text)
	var english_enemy: Dictionary = UIText.event_entry(_relation_event(first, second,
			SocialSystem.LABEL_ENEMY, ["compatibility -3", "passi 2"]),
			runner.life, {}, runner.world)
	assert_true(str(english_enemy["text"]).contains("considers"),
			"in inglese: «considers … an enemy» («%s»)" % english_enemy["text"])
	LocaleSettings.apply(previous)
	runner.free()

func test_only_best_friends_and_enemies_enter_the_chronicle() -> void:
	for label: String in CHRONICLE_LABELS:
		assert_true(UIText.is_chronicle_event({
			"type": SocialSystem.EVENT_RELATION_CHANGED,
			"subject": 0,
			"data": {"other": 1, "label": label},
		}), "«%s» entra nella Cronaca" % label)
	for label: String in SILENT_LABELS:
		assert_false(UIText.is_chronicle_event({
			"type": SocialSystem.EVENT_RELATION_CHANGED,
			"subject": 0,
			"data": {"other": 1, "label": label},
		}), "«%s» non entra nella Cronaca: sono troppi" % label)
	assert_false(UIText.is_chronicle_event({"type": SocialSystem.EVENT_RELATION_CHANGED}),
			"un cambio di rapporto senza etichetta non si racconta")
	assert_true(UIText.is_chronicle_event({"type": "birth", "data": {}}),
			"le nascite restano nella Cronaca")
	assert_false(UIText.is_chronicle_event({}), "un evento vuoto non si racconta")

func test_a_mutual_best_friendship_is_told_once() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var first: int = int(runner.life.alive_ids()[0])
	var second: int = int(runner.life.alive_ids()[1])
	var events: EventLog = runner.world.events
	runner.world.events.add(TICK, SocialSystem.EVENT_RELATION_CHANGED, first,
			{"other": second, "label": SocialSystem.LABEL_BEST_FRIEND, "reputation": 45,
					"cause": ["compatibility +4", "passi 14"]})
	var one: int = _relation_voices(runner.world, runner.life).size()
	assert_eq(one, 1, "una migliore amicizia è una voce")
	# La riga che il blocco «social» scrive per l'altro verso, nello stesso tick.
	runner.world.events.add(TICK, SocialSystem.EVENT_RELATION_CHANGED, second,
			{"other": first, "label": SocialSystem.LABEL_BEST_FRIEND, "reputation": 45,
					"cause": ["compatibility +4", "passi 14"]})
	assert_eq(_relation_voices(runner.world, runner.life).size(), 1,
			"la stessa amicizia non si racconta due volte")
	# Due nemici a senso unico sono due storie diverse: chi lo pensa cambia.
	runner.world.events.add(TICK + 1, SocialSystem.EVENT_RELATION_CHANGED, first,
			{"other": second, "label": SocialSystem.LABEL_ENEMY, "reputation": -45,
					"cause": ["compatibility -4", "passi 9"]})
	assert_eq(_relation_voices(runner.world, runner.life).size(), 2,
			"un nemico entra nella Cronaca")
	runner.world.events.add(TICK + 1, SocialSystem.EVENT_RELATION_CHANGED, second,
			{"other": first, "label": SocialSystem.LABEL_ENEMY, "reputation": -45,
					"cause": ["compatibility -4", "passi 9"]})
	assert_eq(_relation_voices(runner.world, runner.life).size(), 3,
			"e ognuno è una voce per conto suo: si dice chi lo pensa")
	# Un'amicizia che si ripete più tardi è una storia nuova.
	runner.world.events.add(TICK + 2, SocialSystem.EVENT_RELATION_CHANGED, first,
			{"other": second, "label": SocialSystem.LABEL_BEST_FRIEND, "reputation": 50,
					"cause": ["compatibility +4", "passi 20"]})
	assert_eq(_relation_voices(runner.world, runner.life).size(), 4,
			"tornare migliori amici un altro giorno è una voce nuova")
	assert_true(events.last_id() > 0, "gli eventi finti sono nel registro")
	runner.free()

func test_a_relation_without_causes_tells_no_reason() -> void:
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	assert_eq(UIText.relation_why(["friendly +20", "compatibility +0", "passi 0"]), "",
			"senza incontri e con caratteri uguali non c'è un perché da dire")
	assert_eq(UIText.relation_why(["compatibility +4", "passi 14"]),
			"%s, %s" % [tr("chron_relation_why_after") % 14,
					tr("chron_relation_why_similar")],
			"il perché unisce gli incontri e i caratteri simili")
	assert_eq(UIText.relation_why(["compatibility -3", "passi 2"]),
			"%s, %s" % [tr("chron_relation_why_after") % 2,
					tr("chron_relation_why_different")],
			"e dice anche quando i caratteri sono diversi")
	assert_eq(UIText.relation_why([SocialSystem.LABEL_FAMILY, "compatibility +1"]),
			"%s, %s" % [tr("chron_relation_why_family"),
					tr("chron_relation_why_similar")],
			"la parentela si dice per prima")
	assert_eq(UIText.relation_why("niente"), "", "cause che non sono un elenco non dicono niente")
	LocaleSettings.apply(previous)

func test_traits_are_feminine_for_a_woman() -> void:
	var previous: String = TranslationServer.get_locale()
	LocaleSettings.apply(LocaleSettings.ITALIAN)
	assert_eq(UIText.trait_label("trait_adventurous", true), "Avventurosa", "donna: Avventurosa")
	assert_eq(UIText.trait_label("trait_adventurous", false), "Avventuroso", "uomo: Avventuroso")
	assert_eq(UIText.trait_label("trait_loyal", true), "Leale", "senza forma femminile resta uguale")
	LocaleSettings.apply(previous)
