# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «social»: la tabella dei tratti di Neighborly (reputation,
## romance, compatibility, romantic_compatibility), i modificatori che arrivano
## davvero all'opinione, i rapporti di famiglia dei fondatori e quelli creati
## dalle nascite e dalle coppie, il cambiamento lento che alza e abbassa la
## reputazione, le cause scritte negli eventi, il tetto dei rapporti per
## persona, il salvataggio a metà (anche di un mondo senza questo blocco), il
## determinismo e tre semi di prova che devono avere amici, rivali e almeno un
## rapporto non reciproco.

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Semi delle prove lunghe (tre anni di simulazione ciascuna).
const SEEDS: PackedInt32Array = [12345, 777, 42]
## Anni di simulazione delle prove lunghe.
const YEARS: int = 3
const NO_RULES_PATH: String = "/tmp/animundi_test_social_family.json"
const TRAITS_PATH: String = "/tmp/animundi_test_social_traits.json"
const POSITIVE_PATH: String = "/tmp/animundi_test_social_positive.json"
const NEGATIVE_PATH: String = "/tmp/animundi_test_social_negative.json"
const CROWDED_PATH: String = "/tmp/animundi_test_social_crowded.json"
## Rapporti per persona della prova del tetto.
const CROWDED_LIMIT: int = 3

## Mondo completo come nel gioco: terreno, natura, vita, persona e social.
func _world_with_social(seed_value: int,
		params_path: String = SocialSystem.DEFAULT_PARAMS_PATH) -> World:
	var world: World = World.new(seed_value)
	world.clock.tick = START_HOUR * WorldClock.TICKS_PER_HOUR
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	var nature: NatureSystem = NatureSystem.new()
	world.add_system(nature)
	nature.generate(world)
	var life: LifeSystem = LifeSystem.new()
	world.add_system(life)
	life.generate(world)
	world.add_system(PersonaSystem.new())
	world.add_system(SocialSystem.new(params_path))
	return world

## I blocchi da dare a `World.from_dict` per riaprire un salvataggio.
func _fresh_systems() -> Array[SimSystem]:
	return [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			PersonaSystem.new(), SocialSystem.new()]

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

func _persona_of(world: World) -> PersonaSystem:
	return world.get_system(PersonaSystem.SYSTEM_NAME) as PersonaSystem

func _social_of(world: World) -> SocialSystem:
	return world.get_system(SocialSystem.SYSTEM_NAME) as SocialSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## Giorni interi di simulazione da far girare perché il passo sociale scatti
## `days` volte (il mondo comincia alle 08:00 del primo giorno).
func _run_days(world: World, days: int) -> void:
	world.run(WorldClock.TICKS_PER_DAY * days)

## Parametri predefiniti con le modifiche indicate.
func _params(changes: Dictionary) -> Dictionary:
	var params: Dictionary = SocialSystem.DEFAULT_PARAMS.duplicate(true)
	for key: Variant in changes:
		params[str(key)] = changes[key]
	return params

func _write_json(path: String, data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true

## Carica un file JSON; null se manca o è rotto.
func _load_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data

## Confronto ricorsivo fra dati JSON (numeri come float) e predefiniti.
func _same_values(actual: Variant, expected: Variant) -> bool:
	if expected is Dictionary:
		if not (actual is Dictionary):
			return false
		var actual_dict: Dictionary = actual
		var expected_dict: Dictionary = expected
		if actual_dict.size() != expected_dict.size():
			return false
		for key: Variant in expected_dict:
			if not actual_dict.has(key):
				return false
			if not _same_values(actual_dict[key], expected_dict[key]):
				return false
		return true
	if expected is Array:
		if not (actual is Array):
			return false
		var actual_list: Array = actual
		var expected_list: Array = expected
		if actual_list.size() != expected_list.size():
			return false
		for index: int in range(expected_list.size()):
			if not _same_values(actual_list[index], expected_list[index]):
				return false
		return true
	if expected is int or expected is float:
		if not (actual is int or actual is float):
			return false
		return is_equal_approx(float(actual), float(expected))
	return actual == expected

## Gli id dei tratti di `persona.json`: servono a costruire regole di prova che
## valgono per chiunque.
func _persona_trait_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	var loaded: Variant = _load_json(PersonaSystem.DEFAULT_PARAMS_PATH)
	if not (loaded is Dictionary):
		return ids
	var traits: Variant = (loaded as Dictionary).get("traits", [])
	if not (traits is Array):
		return ids
	for entry: Variant in traits:
		if entry is Dictionary:
			ids.append(str((entry as Dictionary).get("id", "")))
	return ids

## Parametri con una compatibilità uguale per ogni tratto (così ogni persona ne
## ha una), cambiamento lento a ogni passo e un passo al giorno.
func _compatibility_params(compatibility: int) -> Dictionary:
	var rules: Array = []
	for trait_id: String in _persona_trait_ids():
		rules.append({"trait": trait_id, "compatibility": compatibility})
	return _params({
		"trait_rules": rules,
		"passive_chance": 1.0,
		"step_days": 1,
	})

func test_trait_rules_are_the_neighborly_table() -> void:
	var loaded: Variant = _load_json(SocialSystem.DEFAULT_PARAMS_PATH)
	assert_true(loaded is Dictionary, "data/social.json è un oggetto JSON")
	if not (loaded is Dictionary):
		return
	assert_true(_same_values(loaded, SocialSystem.DEFAULT_PARAMS),
			"i valori predefiniti nel codice devono restare uguali a data/social.json")
	# La tabella di Neighborly (`traits.json`): reputation, romance,
	# compatibility, romantic_compatibility.
	var expected: Dictionary = {
		"gullible": [5, 0, 3, 0],
		"flirtatious": [0, 30, 0, 4],
		"loyal": [0, 0, 3, 0],
		"traitorous": [-5, 0, -5, -3],
		"introverted": [-2, 0, 0, 0],
		"extroverted": [4, 0, 3, 0],
		"compassionate": [5, 0, 4, 0],
		"callous": [-10, 0, -3, 0],
		"adventurous": [0, 0, 2, 0],
		"cautious": [0, 0, -2, 0],
		"charismatic": [15, 0, 0, 0],
		"awkward": [-2, 0, 0, 0],
		"friendly": [20, 0, 0, 0],
	}
	var data: Dictionary = loaded
	var rows: Variant = data.get("trait_rules", [])
	assert_true(rows is Array, "data/social.json ha la tabella dei tratti")
	if not (rows is Array):
		return
	var list: Array = rows
	assert_eq(list.size(), expected.size(), "tredici regole, né più né meno")
	var seen: Dictionary = {}
	for entry: Variant in list:
		if not (entry is Dictionary):
			failures.append("regola che non è un oggetto")
			continue
		var rule: Dictionary = entry
		var trait_id: String = str(rule.get("trait", ""))
		assert_true(expected.has(trait_id), "tratto della tabella di Neighborly: " + trait_id)
		if not expected.has(trait_id):
			continue
		var values: Array = expected[trait_id]
		assert_eq(int(rule.get("reputation", 0)), int(values[0]), "reputation di " + trait_id)
		assert_eq(int(rule.get("romance", 0)), int(values[1]), "romance di " + trait_id)
		assert_eq(int(rule.get("compatibility", 0)), int(values[2]), "compatibility di " + trait_id)
		assert_eq(int(rule.get("romantic_compatibility", 0)), int(values[3]),
				"romantic_compatibility di " + trait_id)
		seen[trait_id] = true
	for trait_id: Variant in expected:
		assert_true(seen.has(str(trait_id)), "regola presente per " + str(trait_id))
	# L'attrazione da noi vale per tutti verso l'altro sesso, solo fra adulti in
	# età da coppia: i due numeri devono restare quelli di `data/life.json`.
	var attraction: Dictionary = SocialSystem.DEFAULT_PARAMS["attraction"]
	assert_eq(int(attraction["romance"]), 10, "l'attrazione dà romance +10")
	assert_eq(int(attraction["romantic_compatibility"]), 5, "e romantic_compatibility +5")
	var life_data: Variant = _load_json(LifeSystem.DEFAULT_PARAMS_PATH)
	assert_true(life_data is Dictionary, "data/life.json è leggibile")
	if life_data is Dictionary:
		var couples: Dictionary = (life_data as Dictionary).get("couples", {})
		assert_eq(int(SocialSystem.DEFAULT_PARAMS["adult_age_min"]),
				int(couples.get("min_age", -1)), "l'età da coppia minima è quella della vita")
		assert_eq(int(SocialSystem.DEFAULT_PARAMS["adult_age_max"]),
				int(couples.get("max_age", -1)), "e quella massima pure")

func test_trait_modifiers_reach_the_opinion() -> void:
	var params: Dictionary = _params({
		"trait_rules": [
			{"trait": "callous", "reputation": -10, "compatibility": -3},
			{"trait": "friendly", "reputation": 20},
		],
		"passive_chance": 0.0,
	})
	assert_true(_write_json(TRAITS_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_social(WORLD_SEED, TRAITS_PATH)
	world.step()
	DirAccess.remove_absolute(TRAITS_PATH)
	var social: SocialSystem = _social_of(world)
	var persona: PersonaSystem = _persona_of(world)
	var start: int = int(SocialSystem.DEFAULT_PARAMS["family_start"])
	var checked: int = 0
	var callous_seen: int = 0
	var friendly_seen: int = 0
	for person: int in _life_of(world).alive_ids():
		var traits: PackedStringArray = persona.traits_of(person)
		var expected: int = start
		if traits.has("callous"):
			expected -= 10
			callous_seen += 1
		if traits.has("friendly"):
			expected += 20
			friendly_seen += 1
		for row: Dictionary in social.relations_of(person):
			if not bool(row["family"]):
				continue
			var other: int = int(row["other"])
			assert_eq(social.opinion(person, other), expected,
					"modificatori dei tratti di %d verso %d" % [person, other])
			assert_eq(int(row["reputation"]), expected,
					"relations_of dice la stessa reputazione")
			checked += 1
			var cause: Array[String] = social.why(person, other)
			if traits.has("callous"):
				assert_true(cause.has("callous -10"), "la causa dice callous -10")
				assert_true(cause.has("compatibility -3"), "la causa dice la compatibilità")
			if traits.has("friendly"):
				assert_true(cause.has("friendly +20"), "la causa dice friendly +20")
	assert_true(checked > 0, "i fondatori hanno rapporti di famiglia da controllare")
	assert_true(callous_seen > 0, "fra i fondatori c'è almeno un insensibile")
	assert_true(friendly_seen > 0, "e almeno un amichevole")

func test_family_comes_from_founders_birth_and_couple() -> void:
	var params: Dictionary = _params({
		"trait_rules": [],
		"attraction": {"romance": 0, "romantic_compatibility": 0},
		"passive_chance": 0.0,
	})
	assert_true(_write_json(NO_RULES_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_social(WORLD_SEED, NO_RULES_PATH)
	world.step()
	var social: SocialSystem = _social_of(world)
	var life: LifeSystem = _life_of(world)
	var start: int = int(SocialSystem.DEFAULT_PARAMS["family_start"])
	var partner_romance: int = int(SocialSystem.DEFAULT_PARAMS["partner_romance"])
	var couples: int = 0
	var children: int = 0
	for person: int in life.alive_ids():
		var info: Dictionary = life.person_info(person)
		var partner: int = int(info["partner"])
		if partner > person:
			couples += 1
			assert_eq(social.opinion(person, partner), start, "i partner partono da family_start")
			assert_eq(social.opinion(partner, person), start, "nei due sensi")
			assert_eq(social.romance(person, partner), partner_romance,
					"fra partner c'è anche romance 30")
			assert_eq(social.label(person, partner), SocialSystem.LABEL_FAMILY,
					"e sono famiglia")
		for parent: int in [int(info["mother"]), int(info["father"])]:
			if parent < 0:
				continue
			children += 1
			assert_eq(social.opinion(person, parent), start,
					"figlio e genitore partono da family_start")
			assert_eq(social.opinion(parent, person), start, "nei due sensi")
			assert_eq(social.romance(person, parent), 0, "senza amore di partenza")
	assert_true(couples > 0, "i fondatori hanno coppie")
	assert_true(children > 0, "e figli")
	# Nascita e coppia arrivano dal registro: due persone che non si conoscono
	# ricevono il rapporto di famiglia.
	var pair: PackedInt32Array = _unrelated_pair(social, life)
	assert_true(pair.size() == 2, "c'è una coppia di persone che non si conosce")
	if pair.size() == 2:
		var first: int = int(pair[0])
		var second: int = int(pair[1])
		world.events.add(world.clock.tick, LifeSystem.EVENT_BIRTH, first,
				{"mother": second, "father": -1})
		world.step()
		assert_eq(social.opinion(first, second), start, "la nascita crea il rapporto col genitore")
		assert_eq(social.opinion(second, first), start, "nei due sensi")
		assert_eq(social.romance(first, second), 0, "senza amore")
	var others: PackedInt32Array = _unrelated_pair(social, life)
	if others.size() == 2:
		var man: int = int(others[0])
		var woman: int = int(others[1])
		world.events.add(world.clock.tick, LifeSystem.EVENT_COUPLE, man, {"partner": woman})
		world.step()
		assert_eq(social.opinion(man, woman), start, "la coppia crea il rapporto")
		assert_eq(social.romance(man, woman), partner_romance, "con l'amore di partenza")
		assert_eq(social.romance(woman, man), partner_romance, "nei due sensi")
	DirAccess.remove_absolute(NO_RULES_PATH)

## Due persone vive senza alcun rapporto fra loro (per provare gli eventi di
## nascita e di coppia su un rapporto che deve nascere da zero).
func _unrelated_pair(social: SocialSystem, life: LifeSystem) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var alive: PackedInt32Array = life.alive_ids()
	for first: int in alive:
		for second: int in alive:
			if second <= first:
				continue
			if social.opinion(first, second) != 0 or social.opinion(second, first) != 0:
				continue
			if social.label(first, second) != SocialSystem.LABEL_UNKNOWN:
				continue
			if social.is_family(first, second):
				continue
			result.append(first)
			result.append(second)
			return result
	return result

func test_passive_change_moves_the_reputation_both_ways() -> void:
	assert_true(_write_json(POSITIVE_PATH, _compatibility_params(4)), "scrivo i parametri")
	assert_true(_write_json(NEGATIVE_PATH, _compatibility_params(-3)), "e quelli negativi")
	var rising: World = _world_with_social(WORLD_SEED, POSITIVE_PATH)
	var falling: World = _world_with_social(WORLD_SEED, NEGATIVE_PATH)
	var steps: int = 4
	for world: World in [rising, falling]:
		_run_days(world, steps)
	DirAccess.remove_absolute(POSITIVE_PATH)
	DirAccess.remove_absolute(NEGATIVE_PATH)
	var start: int = int(SocialSystem.DEFAULT_PARAMS["family_start"])
	assert_true(_check_passive(rising, start, 4 * steps),
			"con compatibility +4 la reputazione sale di 4 a ogni passo")
	assert_true(_check_passive(falling, start, -3 * steps),
			"con compatibility -3 scende di 3 a ogni passo")

## Vero se ogni rapporto di famiglia di ogni vivo ha la reputazione attesa
## (`start` più `gain` per il numero di tratti della persona, per ogni passo).
func _check_passive(world: World, start: int, gain: int) -> bool:
	var social: SocialSystem = _social_of(world)
	var persona: PersonaSystem = _persona_of(world)
	var ok: bool = true
	var checked: int = 0
	for person: int in _life_of(world).alive_ids():
		var traits: PackedStringArray = persona.traits_of(person)
		var expected: int = start + gain * traits.size()
		for row: Dictionary in social.relations_of(person):
			if not bool(row["family"]):
				continue
			if int(row["passive"]) <= 0:
				continue
			checked += 1
			var opinion: int = int(row["reputation"])
			if opinion != clampi(expected, -100, 100):
				failures.append("reputazione %d invece di %d per %d verso %d"
						% [opinion, clampi(expected, -100, 100), person, int(row["other"])])
				ok = false
	assert_true(checked > 0, "ci sono rapporti passivi da controllare")
	return ok

func test_every_relation_changed_has_a_cause() -> void:
	var world: World = _world_with_social(WORLD_SEED)
	_run_days(world, WorldClock.DAYS_PER_YEAR)
	var social: SocialSystem = _social_of(world)
	var changes: Array[Dictionary] = _events_of_type(world, SocialSystem.EVENT_RELATION_CHANGED)
	assert_true(changes.size() > 0, "il registro ha eventi relation_changed")
	var labels: PackedStringArray = SocialSystem.LABELS
	for event: Dictionary in changes:
		var data: Dictionary = event["data"]
		assert_true(data.has("other"), "l'evento dice l'altro")
		assert_true(data.has("label"), "e l'etichetta")
		assert_true(data.has("reputation"), "e la reputazione")
		assert_true(data.has("cause"), "e le cause")
		var cause: Variant = data.get("cause", [])
		assert_true(cause is Array, "le cause sono un elenco")
		if not (cause is Array):
			continue
		var reasons: Array = cause
		assert_true(reasons.size() >= 2, "le cause non sono mai vuote")
		var has_compatibility: bool = false
		var steps: int = -1
		for reason: Variant in reasons:
			var text: String = str(reason)
			if text.begins_with("compatibility "):
				has_compatibility = true
			elif text.begins_with("passi "):
				steps = int(text.substr("passi ".length()))
		assert_true(has_compatibility, "fra le cause c'è la compatibilità totale")
		assert_true(steps >= 1, "l'evento nasce da un cambio di etichetta, non dalla nascita "
				+ "del rapporto: le cause contano almeno un passo passivo")
		var label: String = str(data["label"])
		assert_true(labels.has(label), "l'etichetta è una di quelle previste: " + label)
		var reputation: int = int(data["reputation"])
		assert_true(reputation >= SocialSystem.VALUE_MIN and reputation <= SocialSystem.VALUE_MAX,
				"la reputazione sta fra −100 e 100")
		var subject: int = int(event["subject"])
		assert_true(subject >= 0, "l'evento ha un soggetto vivo o esistente")
		assert_true(int(data["other"]) != subject, "e riguarda un'altra persona")

func test_nobody_goes_over_the_relation_ceiling() -> void:
	var params: Dictionary = _params({
		"max_relations": CROWDED_LIMIT,
		"passive_chance": 0.0,
		"step_days": 1,
	})
	assert_true(_write_json(CROWDED_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_social(WORLD_SEED, CROWDED_PATH)
	_run_days(world, 60)
	DirAccess.remove_absolute(CROWDED_PATH)
	var social: SocialSystem = _social_of(world)
	var highest: int = 0
	for person: int in _life_of(world).alive_ids():
		var count: int = social.relations_of(person).size()
		highest = maxi(highest, count)
		assert_true(count <= CROWDED_LIMIT,
				"la persona %d ha %d rapporti (tetto %d)" % [person, count, CROWDED_LIMIT])
	assert_eq(highest, CROWDED_LIMIT, "il tetto viene davvero raggiunto")
	# Anche con i dati veri il tetto resta quello.
	var normal: World = _world_with_social(WORLD_SEED)
	_run_days(normal, WorldClock.DAYS_PER_YEAR)
	var normal_social: SocialSystem = _social_of(normal)
	var limit: int = int(SocialSystem.DEFAULT_PARAMS["max_relations"])
	for person: int in _life_of(normal).alive_ids():
		assert_true(normal_social.relations_of(person).size() <= limit,
				"nessuno supera max_relations")

func test_save_and_resume_mid_way_keeps_the_hash() -> void:
	var saved_world: World = _world_with_social(WORLD_SEED)
	var twin: World = _world_with_social(WORLD_SEED)
	_run_days(saved_world, 40)
	_run_days(twin, 40)
	var saved: Dictionary = saved_world.to_dict()
	var resumed: World = World.from_dict(saved, _fresh_systems())
	assert_eq(resumed.state_hash(), saved_world.state_hash(),
			"il salvataggio torna identico, rapporti e luoghi compresi")
	var resumed_social: SocialSystem = resumed.get_system(SocialSystem.SYSTEM_NAME) as SocialSystem
	assert_eq(resumed_social.to_dict(), _social_of(saved_world).to_dict(),
			"rapporti, luoghi e conti sono nello stato salvato")
	_run_days(saved_world, 40)
	_run_days(resumed, 40)
	_run_days(twin, 40)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua esattamente come un mondo mai salvato")
	assert_eq(saved_world.state_hash(), twin.state_hash(),
			"e il mondo che non è stato ricaricato fa lo stesso")
	# Un salvataggio vecchio, senza il blocco social, si carica lo stesso e il
	# blocco riparte dai legami di famiglia dei vivi.
	var old: Dictionary = saved_world.to_dict()
	var systems: Array = old.get("systems", [])
	var kept: Array = []
	for entry: Variant in systems:
		var saved_system: Dictionary = entry
		if str(saved_system.get("name", "")) != SocialSystem.SYSTEM_NAME:
			kept.append(saved_system)
	old["systems"] = kept
	var without: World = World.from_dict(old, _fresh_systems())
	var without_social: SocialSystem = without.get_system(SocialSystem.SYSTEM_NAME) as SocialSystem
	assert_eq(without_social.stats()["relations"], 0, "senza il blocco non ci sono rapporti")
	_run_days(without, 2)
	assert_true(int(without_social.stats()["relations"]) > 0,
			"il blocco riparte dai legami di famiglia dei vivi")

func test_same_seed_same_social_world() -> void:
	var first: World = _world_with_social(WORLD_SEED)
	var second: World = _world_with_social(WORLD_SEED)
	_run_days(first, 60)
	_run_days(second, 60)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi comandi: stesso mondo")
	var first_social: SocialSystem = _social_of(first)
	var second_social: SocialSystem = _social_of(second)
	assert_eq(first_social.to_dict(), second_social.to_dict(), "stessi rapporti e stessi luoghi")
	assert_true(int(first_social.stats()["meetings"]) > 0, "il villaggio si è conosciuto")

func test_blood_relatives_are_not_attracted() -> void:
	var world: World = _world_with_social(WORLD_SEED)
	world.step()
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	# Un figlio dei fondatori portato a vent'anni: da bambino l'attrazione non
	# potrebbe scattare comunque, per via dell'età da coppia.
	var grown: int = -1
	var father: int = -1
	for person: int in life.alive_ids():
		var info: Dictionary = life.person_info(person)
		if int(info["mother"]) >= 0 and int(info["father"]) >= 0:
			grown = person
			father = int(info["father"])
			break
	assert_true(grown >= 0, "c'è un figlio dei fondatori")
	if grown < 0:
		return
	life.population.birth_tick[grown] = world.clock.tick - 20 * WorldClock.TICKS_PER_YEAR
	world.step()
	var age: int = int(life.person_info(grown)["age_years"])
	assert_true(age >= 16 and age <= 55, "il figlio è in età da coppia (%d anni)" % age)
	assert_true(social.is_family(grown, father), "padre e figlio sono famiglia")
	assert_false(_has_attraction(social.why(grown, father)),
			"niente attrazione fra padre e figlio")
	assert_false(_has_attraction(social.why(father, grown)),
			"niente attrazione in nessuno dei due sensi")
	# Fra partner l'attrazione resta: sono famiglia, ma non di sangue.
	var couples: int = 0
	for person: int in life.alive_ids():
		var partner: int = int(life.person_info(person)["partner"])
		if partner <= person or not social.is_family(person, partner):
			continue
		couples += 1
		assert_true(_has_attraction(social.why(person, partner)),
				"fra partner l'attrazione resta")
	assert_true(couples > 0, "i fondatori hanno coppie")

## Vero se fra le cause c'è l'attrazione.
func _has_attraction(cause: Array[String]) -> bool:
	for reason: String in cause:
		if reason.begins_with("attracted "):
			return true
	return false

func test_three_seeds_three_years_have_friends_rivals_and_lopsided_bonds() -> void:
	var report: PackedStringArray = PackedStringArray()
	var all_friends: bool = true
	var all_rivals: bool = true
	var lopsided: bool = false
	for seed_value: int in SEEDS:
		var world: World = _world_with_social(seed_value)
		_run_days(world, YEARS * WorldClock.DAYS_PER_YEAR)
		var social: SocialSystem = _social_of(world)
		var life: LifeSystem = _life_of(world)
		var friends: int = 0
		var rivals: int = 0
		for person: int in life.alive_ids():
			friends += social.friends_of(person).size()
			rivals += social.rivals_of(person).size()
		all_friends = all_friends and friends > 0
		all_rivals = all_rivals and rivals > 0
		lopsided = lopsided or _lopsided_pair(social, life)
		var labels: Dictionary = social.stats()["labels"]
		report.append("%d: amici %d, rivali %d, nemici %d, antipatie %d"
				% [seed_value, friends, rivals, int(labels[SocialSystem.LABEL_ENEMY]),
				int(labels[SocialSystem.LABEL_DISLIKE])])
		var limit: int = int(SocialSystem.DEFAULT_PARAMS["max_relations"])
		for person: int in life.alive_ids():
			assert_true(social.relations_of(person).size() <= limit,
					"nessuno supera il tetto dei rapporti (seme %d)" % seed_value)
	print("# social, tre semi e tre anni: %s" % "; ".join(report))
	assert_true(all_friends, "ogni seme ha chi considera qualcuno un amico")
	assert_true(all_rivals, "e chi considera qualcuno dall'antipatia in giù")
	assert_true(lopsided, "esiste almeno un rapporto non reciproco")

## Vero se c'è una coppia in cui uno vuole bene (≥ 10) e l'altro pensa male
## (< 0): è il rapporto non reciproco chiesto dalla prova.
func _lopsided_pair(social: SocialSystem, life: LifeSystem) -> bool:
	for person: int in life.alive_ids():
		for row: Dictionary in social.relations_of(person):
			var other: int = int(row["other"])
			if other <= person:
				continue
			var mine: int = int(row["reputation"])
			var theirs: int = social.opinion(other, person)
			if (mine >= 10 and theirs < 0) or (theirs >= 10 and mine < 0):
				return true
	return false
