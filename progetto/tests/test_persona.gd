# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «persona»: i fondatori ricevono da 1 a `trait_slots` tratti
## mai doppi e mai in conflitto, il peso di estrazione dei dati si vede
## (`energetic` esce circa il doppio di `lethargic`), le esclusioni lette dai
## tratti della vita non lasciano contraddizioni, anche i nati ricevono i
## tratti, il tutto è deterministico e si salva, un salvataggio senza il blocco
## si carica e il blocco non tocca gli array degli altri.

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Estrazioni contate per pesare `energetic` (frequenza 2) contro `lethargic` (1).
const DRAWS: int = 2000
## Villaggi diversi per le prove di esclusione: ognuno è un seme nuovo.
const EXCLUSION_SEEDS: int = 6
## Anni al massimo per aspettare una nascita.
const BIRTH_YEARS: int = 3
## Dati di prova scritti a mano (due tratti in conflitto e uno mai estratto).
const HANDWRITTEN_DATA_PATH: String = "/tmp/animundi_test_persona_data.json"

## Mondo completo come nel gioco, con il blocco «persona» dopo la vita.
func _world(seed_value: int) -> World:
	var world: World = _world_without_persona(seed_value)
	world.add_system(PersonaSystem.new())
	return world

## Mondo con terreno, natura e vita soltanto: serve a provare che il blocco
## «persona» non tocca gli altri e che i salvataggi vecchi si caricano.
func _world_without_persona(seed_value: int) -> World:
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
	return world

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

func _persona_of(world: World) -> PersonaSystem:
	return world.get_system(PersonaSystem.SYSTEM_NAME) as PersonaSystem

## I blocchi da dare a `World.from_dict` per riaprire un salvataggio.
func _fresh_systems() -> Array[SimSystem]:
	return [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(), PersonaSystem.new()]

## La tabella dei tratti come sta nei dati.
func _data() -> Dictionary:
	var loaded: Variant = _load_json(PersonaSystem.DEFAULT_PARAMS_PATH)
	if loaded is Dictionary:
		return loaded as Dictionary
	return {}

## Coppie di tratti in conflitto, in entrambe le direzioni (id -> elenco di id).
func _conflicts() -> Dictionary:
	var result: Dictionary = {}
	var traits: Array = _data().get("traits", [])
	for entry: Variant in traits:
		if not (entry is Dictionary):
			continue
		var row: Dictionary = entry
		var conflicts: PackedStringArray = PackedStringArray()
		var listed: Variant = row.get("conflicts_with", [])
		if listed is Array:
			for other: Variant in listed:
				conflicts.append(str(other))
		result[str(row.get("id", ""))] = conflicts
	return result

## Vero se i due tratti sono in conflitto secondo i dati.
func _in_conflict(conflicts: Dictionary, first: String, second: String) -> bool:
	var listed: PackedStringArray = conflicts.get(first, PackedStringArray())
	if listed.has(second):
		return true
	var other: PackedStringArray = conflicts.get(second, PackedStringArray())
	return other.has(first)

## Vero se l'elenco non ha doppioni.
func _has_no_duplicates(traits: PackedStringArray) -> bool:
	var seen: Dictionary = {}
	for trait_id: String in traits:
		if seen.has(trait_id):
			return false
		seen[trait_id] = true
	return true

## Vero se nessuna coppia dell'elenco è in conflitto.
func _has_no_conflicts(traits: PackedStringArray, conflicts: Dictionary) -> bool:
	for first: int in range(traits.size()):
		for second: int in range(first + 1, traits.size()):
			if _in_conflict(conflicts, traits[first], traits[second]):
				return false
	return true

## I tratti di una persona sono quelli che il blocco dichiara di avere.
func _traits_agree(persona: PersonaSystem, person: int) -> bool:
	var traits: PackedStringArray = persona.traits_of(person)
	for trait_id: String in traits:
		if not persona.has_trait(person, trait_id):
			return false
	if persona.has_trait(person, "tratto_che_non_esiste"):
		return false
	return true

## Dopo la fondazione e un tick tutti i fondatori hanno da 1 a `trait_slots`
## tratti, mai doppi e mai in conflitto fra loro.
func test_founders_get_one_to_trait_slots_traits() -> void:
	var world: World = _world(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var persona: PersonaSystem = _persona_of(world)
	var data: Dictionary = _data()
	var slots: int = int(data.get("trait_slots", 0))
	var conflicts: Dictionary = _conflicts()
	assert_eq(slots, 3, "i dati dicono tre posti tratto per persona")
	assert_eq(persona.all_traits().size(), 31, "la tabella dei tratti è quella di Neighborly")
	world.step()
	var ids: PackedInt32Array = life.alive_ids()
	assert_eq(ids.size(), 24, "il villaggio comincia con otto coppie e un figlio ciascuna")
	for person: int in ids:
		assert_true(persona.has_persona(person), "il fondatore %d ha i tratti" % person)
		var traits: PackedStringArray = persona.traits_of(person)
		assert_true(traits.size() >= 1,
				"il fondatore %d ha almeno un tratto, non %d" % [person, traits.size()])
		assert_true(traits.size() <= slots,
				"il fondatore %d non supera i %d posti" % [person, slots])
		assert_true(_has_no_duplicates(traits), "il fondatore %d non ha doppioni: %s"
				% [person, str(traits)])
		assert_true(_has_no_conflicts(traits, conflicts), "il fondatore %d non ha conflitti: %s"
				% [person, str(traits)])
		assert_true(_traits_agree(persona, person), "i tratti del fondatore %d si ritrovano con has_trait"
				% person)
		for trait_id: String in traits:
			assert_true(persona.all_traits().has(trait_id),
					"il tratto %s del fondatore %d viene dalla tabella" % [trait_id, person])

## Con 2.000 estrazioni sui pesi dei dati `energetic` (frequenza 2) esce circa il
## doppio di `lethargic` (frequenza 1), e ogni tratto della tabella può uscire.
func test_energetic_is_drawn_twice_as_often_as_lethargic() -> void:
	var persona: PersonaSystem = PersonaSystem.new()
	var ids: PackedStringArray = persona.all_traits()
	var energetic_index: int = ids.find("energetic")
	var lethargic_index: int = ids.find("lethargic")
	assert_true(energetic_index >= 0, "energetic è nei dati")
	assert_true(lethargic_index >= 0, "lethargic è nei dati")
	var allowed: PackedInt32Array = PackedInt32Array()
	for index: int in range(ids.size()):
		allowed.append(index)
	var stream: RandomNumberGenerator = RandomNumberGenerator.new()
	stream.seed = WORLD_SEED
	var counts: Dictionary = {}
	for _draw: int in range(DRAWS):
		var index: int = persona._pick_index(stream, allowed)
		counts[index] = int(counts.get(index, 0)) + 1
	var energetic: int = int(counts.get(energetic_index, 0))
	var lethargic: int = int(counts.get(lethargic_index, 0))
	# Sotto l'ipotesi di frequenze 2 e 1 la differenza `energetic - 2 * lethargic`
	# ha media zero e scarto quadratico sqrt(energetic + 4 * lethargic) circa:
	# tre scarti coprono il 99,7% dei casi, quindi la banda non è stretta a caso.
	var sigma: float = sqrt(float(energetic) + 4.0 * float(lethargic))
	assert_true(absi(energetic - 2 * lethargic) <= int(3.0 * sigma) + 1,
			"energetic %d contro lethargic %d: il primo deve uscire circa il doppio"
			% [energetic, lethargic])
	assert_true(energetic > 0 and lethargic > 0, "entrambi escono")
	for index: int in range(ids.size()):
		assert_true(int(counts.get(index, 0)) > 0,
				"in %d estrazioni ogni tratto esce almeno una volta (%s)" % [DRAWS, ids[index]])

## Le esclusioni lette dai tratti della vita: chi è molto socievole non è mai
## «introverso», chi è molto prudente mai «avventuroso», e i contrari valgono per
## chi sta all'altro estremo.
func test_exclusions_follow_the_life_traits() -> void:
	for seed_index: int in range(EXCLUSION_SEEDS):
		var seed_value: int = WORLD_SEED + seed_index
		var high: World = _world(seed_value)
		var high_life: LifeSystem = _life_of(high)
		for person: int in high_life.alive_ids():
			high_life.population.trait_sociable[person] = 1.0
			high_life.population.trait_cautious[person] = 1.0
		high.step()
		var high_persona: PersonaSystem = _persona_of(high)
		var dressed: bool = false
		for person: int in high_life.alive_ids():
			assert_false(high_persona.has_trait(person, "introverted"),
					"seme %d: chi è socievissimo non è introverso (persona %d)"
					% [seed_value, person])
			assert_false(high_persona.has_trait(person, "adventurous"),
					"seme %d: chi è prudentissimo non è avventuroso (persona %d)"
					% [seed_value, person])
			if not high_persona.traits_of(person).is_empty():
				dressed = true
		assert_true(dressed, "seme %d: gli altri tratti vengono dati lo stesso" % seed_value)
		var low: World = _world(seed_value)
		var low_life: LifeSystem = _life_of(low)
		for person: int in low_life.alive_ids():
			low_life.population.trait_sociable[person] = 0.0
			low_life.population.trait_cautious[person] = 0.0
		low.step()
		var low_persona: PersonaSystem = _persona_of(low)
		dressed = false
		for person: int in low_life.alive_ids():
			assert_false(low_persona.has_trait(person, "extroverted"),
					"seme %d: chi è per niente socievole non è estroverso (persona %d)"
					% [seed_value, person])
			assert_false(low_persona.has_trait(person, "cautious"),
					"seme %d: chi è per niente prudente non è prudente (persona %d)"
					% [seed_value, person])
			if not low_persona.traits_of(person).is_empty():
				dressed = true
		assert_true(dressed, "seme %d: anche dal lato basso restano gli altri tratti" % seed_value)

## Un nato riceve i tratti come i fondatori: si corre il mondo finché nasce
## qualcuno (al massimo tre anni) e si guarda il suo evento `birth`.
func test_a_child_is_born_with_traits() -> void:
	var world: World = _world(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var persona: PersonaSystem = _persona_of(world)
	var slots: int = int(_data().get("trait_slots", 0))
	var conflicts: Dictionary = _conflicts()
	var last_id: int = world.events.last_id()
	var born: int = -1
	for _day: int in range(BIRTH_YEARS * WorldClock.DAYS_PER_YEAR):
		world.run(WorldClock.TICKS_PER_DAY)
		for event: Dictionary in world.events.since_id(last_id):
			if str(event.get("type", "")) == LifeSystem.EVENT_BIRTH:
				born = int(event.get("subject", -1))
				break
		last_id = world.events.last_id()
		if born >= 0:
			break
	assert_true(born >= 0, "in %d anni nasce almeno un bambino" % BIRTH_YEARS)
	if born < 0:
		return
	assert_eq(life.person_info(born).get("id", -1), born, "il nato esiste nel blocco vita")
	assert_true(persona.has_persona(born), "il nato %d ha i tratti già nel tick della nascita" % born)
	var traits: PackedStringArray = persona.traits_of(born)
	assert_true(traits.size() >= 1 and traits.size() <= slots,
			"il nato %d ha da 1 a %d tratti, non %d" % [born, slots, traits.size()])
	assert_true(_has_no_duplicates(traits), "il nato %d non ha doppioni: %s" % [born, str(traits)])
	assert_true(_has_no_conflicts(traits, conflicts), "il nato %d non ha conflitti: %s"
			% [born, str(traits)])
	# Nemmeno i giorni dopo i tratti cambiano: si assegnano una volta sola.
	world.run(WorldClock.TICKS_PER_DAY * 2)
	assert_eq(persona.traits_of(born), traits, "i tratti del nato non cambiano col tempo")

## Stesso seme e stessi comandi danno gli stessi tratti; salvare e ricaricare
## lascia lo stesso `state_hash` e il mondo continua identico.
func test_same_seed_same_traits_and_save_resume() -> void:
	var saved_world: World = _world(WORLD_SEED)
	var twin: World = _world(WORLD_SEED)
	saved_world.run(WorldClock.TICKS_PER_DAY)
	twin.run(WorldClock.TICKS_PER_DAY)
	assert_eq(saved_world.state_hash(), twin.state_hash(), "stesso seme, stessi tratti")
	var saved_persona: PersonaSystem = _persona_of(saved_world)
	var twin_persona: PersonaSystem = _persona_of(twin)
	assert_eq(saved_persona.to_dict(), twin_persona.to_dict(), "posti e persone assegnate uguali")
	var saved: Dictionary = saved_world.to_dict()
	var resumed: World = World.from_dict(saved, _fresh_systems())
	assert_eq(resumed.state_hash(), saved_world.state_hash(), "il salvataggio torna identico")
	var resumed_persona: PersonaSystem = _persona_of(resumed)
	assert_eq(resumed_persona.to_dict(), saved_persona.to_dict(), "tratti compresi")
	var life: LifeSystem = _life_of(saved_world)
	for person: int in life.alive_ids():
		assert_eq(resumed_persona.traits_of(person), saved_persona.traits_of(person),
				"i tratti della persona %d tornano uguali" % person)
	saved_world.run(400)
	resumed.run(400)
	twin.run(400)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua come un mondo mai salvato")
	assert_eq(saved_world.state_hash(), twin.state_hash(),
			"e il mondo mai ricaricato fa lo stesso")

## Un salvataggio fatto prima che esistesse questo blocco si carica: i tratti
## mancano, non si rompe niente, e al primo tick li ricevono tutti i vivi.
func test_a_save_without_the_block_loads() -> void:
	var world: World = _world_without_persona(WORLD_SEED)
	world.run(WorldClock.TICKS_PER_DAY * 2)
	var saved: Dictionary = world.to_dict()
	var resumed: World = World.from_dict(saved, _fresh_systems())
	var resumed_life: LifeSystem = _life_of(resumed)
	var resumed_persona: PersonaSystem = _persona_of(resumed)
	assert_eq(resumed_life.to_dict(), _life_of(world).to_dict(),
			"il salvataggio vecchio si riapre con la vita intatta")
	assert_eq(resumed_persona.all_traits().size(), 31, "la tabella dei tratti si carica dai dati")
	var ids: PackedInt32Array = resumed_life.alive_ids()
	assert_true(ids.size() > 0, "il villaggio salvato ha gente viva")
	for person: int in ids:
		assert_false(resumed_persona.has_persona(person),
				"il salvataggio vecchio non porta tratti (persona %d)" % person)
		assert_true(resumed_persona.traits_of(person).is_empty(), "e nemmeno i tratti della persona %d"
				% person)
	resumed.step()
	for person: int in ids:
		assert_true(resumed_persona.has_persona(person),
				"dopo un tick la persona %d del salvataggio vecchio ha i tratti" % person)
		assert_true(resumed_persona.traits_of(person).size() >= 1,
				"con almeno un tratto (persona %d)" % person)

## Il blocco «persona» legge la vita e non la tocca: un mondo con e uno senza il
## blocco, stesso seme, hanno la stessa vita e gli stessi eventi.
func test_persona_does_not_touch_the_other_blocks() -> void:
	var plain: World = _world_without_persona(WORLD_SEED)
	var with_persona: World = _world(WORLD_SEED)
	plain.run(WorldClock.TICKS_PER_DAY)
	with_persona.run(WorldClock.TICKS_PER_DAY)
	assert_eq(_life_of(with_persona).to_dict(), _life_of(plain).to_dict(),
			"i tratti numerici e le tabelle della vita restano quelli")
	assert_eq(with_persona.events.to_dict(), plain.events.to_dict(),
			"il blocco non scrive eventi nel registro")
	var persona: PersonaSystem = _persona_of(with_persona)
	var conflicts: Dictionary = _conflicts()
	var dressed: int = 0
	for person: int in _life_of(with_persona).alive_ids():
		if persona.has_persona(person):
			dressed += 1
		assert_true(_has_no_conflicts(persona.traits_of(person), conflicts),
				"nessun conflitto nella persona %d" % person)
	assert_eq(dressed, _life_of(with_persona).alive_ids().size(),
			"con il blocco, tutti i vivi hanno i tratti")

## I morti tengono i tratti che hanno: uccidere una persona non li cancella, e
## nemmeno i giorni dopo.
func test_the_dead_keep_their_traits() -> void:
	var world: World = _world(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var persona: PersonaSystem = _persona_of(world)
	world.step()
	var victim: int = life.alive_ids()[0]
	var before: PackedStringArray = persona.traits_of(victim)
	assert_true(before.size() >= 1, "il fondatore %d ha i tratti prima di morire" % victim)
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": victim}, world.clock.tick)
	world.step()
	assert_false(bool(life.person_info(victim).get("alive", true)), "il comando uccide la persona %d"
			% victim)
	assert_eq(persona.traits_of(victim), before, "i tratti del morto restano")
	world.run(WorldClock.TICKS_PER_DAY)
	assert_eq(persona.traits_of(victim), before, "e restano anche il giorno dopo")

## La tabella dei dati è quella di Neighborly: trentuno tratti di carattere,
## frequenza 1 per tutti tranne `energetic` a 2, conflitti a due a due, nomi
## mostrati in italiano e in inglese.
func test_the_data_table_is_the_neighborly_one() -> void:
	var data: Dictionary = _data()
	assert_false(data.is_empty(), "data/persona.json si legge")
	var traits: Array = data.get("traits", [])
	assert_eq(traits.size(), 31, "trentuno tratti di carattere")
	var persona: PersonaSystem = PersonaSystem.new()
	assert_eq(persona.all_traits().size(), 31, "e il blocco li carica tutti")
	var names_it: Dictionary = {}
	var names_en: Dictionary = {}
	for entry: Variant in traits:
		var row: Dictionary = entry
		var id: String = str(row.get("id", ""))
		assert_true(persona.all_traits().has(id), "il tratto %s è nella tabella del blocco" % id)
		assert_eq(int(row.get("spawn_frequency", 0)), 2 if id == "energetic" else 1,
				"frequenza di %s" % id)
		var name_it: String = str(row.get("name_it", ""))
		var name_en: String = str(row.get("name_en", ""))
		assert_false(name_it.is_empty(), "il tratto %s ha il nome italiano" % id)
		assert_false(name_en.is_empty(), "il tratto %s ha il nome inglese" % id)
		assert_false(names_it.has(name_it), "il nome italiano %s non si ripete" % name_it)
		assert_false(names_en.has(name_en), "il nome inglese %s non si ripete" % name_en)
		names_it[name_it] = true
		names_en[name_en] = true
		assert_eq(persona.trait_name(id), "trait_" + id, "la chiave di traduzione di %s" % id)
	assert_eq(str(_trait_of(traits, "compassionate").get("name_it", "")), "Compassionevole",
			"compassionate è «Compassionevole»")
	assert_eq(str(_trait_of(traits, "compassionate").get("name_en", "")), "Compassionate",
			"compassionate è «Compassionate»")
	assert_eq(persona.trait_name("compassionate"), "trait_compassionate", "la chiave di compassionevole")
	assert_eq(persona.trait_name("tratto_che_non_esiste"), "", "un tratto che non c'è non ha chiave")
	var conflicts: Dictionary = _conflicts()
	var energetic_conflicts: PackedStringArray = conflicts["energetic"]
	assert_eq(energetic_conflicts.size(), 1, "energetic ha un conflitto")
	assert_true(_in_conflict(conflicts, "energetic", "lethargic"), "energetic contro lethargic")
	assert_true(_in_conflict(conflicts, "skeptical", "gullible"), "skeptical contro gullible")
	assert_false(_in_conflict(conflicts, "intelligent", "charitable"), "intelligent non confligge")
	var slots: int = int(data.get("trait_slots", 0))
	assert_eq(slots, 3, "tre posti tratto per persona")
	var rules: Array = data.get("exclusions", [])
	assert_eq(rules.size(), 4, "quattro regole di esclusione lette dalla vita")

## Un tratto nuovo si aggiunge con una riga nei dati, e le regole di Neighborly
## valgono lo stesso: chi ha già un tratto non prende un conflitto, non prende
## un doppione, e chi ha frequenza 0 non esce mai.
func test_a_handwritten_table_comes_from_the_data() -> void:
	var data: Dictionary = {
		"trait_slots": 3,
		"traits": [
			{"id": "audace", "name_it": "Audace", "name_en": "Bold",
					"spawn_frequency": 1, "conflicts_with": ["timido"]},
			{"id": "timido", "name_it": "Timido", "name_en": "Shy",
					"spawn_frequency": 1, "conflicts_with": ["audace"]},
			{"id": "mai", "name_it": "Mai", "name_en": "Never",
					"spawn_frequency": 0, "conflicts_with": []},
		],
	}
	assert_true(_write_json(HANDWRITTEN_DATA_PATH, data), "scrivo i dati di prova")
	var world: World = World.new(WORLD_SEED)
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
	var persona: PersonaSystem = PersonaSystem.new(HANDWRITTEN_DATA_PATH)
	world.add_system(persona)
	assert_eq(persona.all_traits().size(), 3, "i tre tratti scritti a mano")
	assert_eq(persona.trait_name("audace"), "trait_audace", "la chiave segue i dati")
	world.step()
	for person: int in life.alive_ids():
		var traits: PackedStringArray = persona.traits_of(person)
		assert_eq(traits.size(), 1, "due tratti in conflitto non convivono (persona %d): %s"
				% [person, str(traits)])
		assert_true(traits.has("audace") or traits.has("timido"),
				"il tratto viene dalla tabella scritta a mano (persona %d)" % person)
		assert_false(persona.has_trait(person, "mai"),
				"chi ha frequenza 0 non esce mai (persona %d)" % person)

## Un tratto della tabella dei dati, come dizionario; {} se non c'è.
func _trait_of(traits: Array, trait_id: String) -> Dictionary:
	for entry: Variant in traits:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == trait_id:
			return entry as Dictionary
	return {}

## Scrive un dizionario in un file JSON; falso se non ci riesce.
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
