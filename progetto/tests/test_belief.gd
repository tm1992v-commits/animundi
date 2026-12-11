# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «credenze»: chi è vivo attorno a un miracolo se lo ricorda,
## chi sta fuori raggio no, il colpito sempre (se vivo), il tipo di miracolo
## preso dai dati, il tetto dei ricordi per persona, il salvataggio a metà, il
## determinismo e un potere nuovo aggiunto solo nei dati.

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Dove si portano le persone che non devono entrare in scena: fuori dalla
## mappa, così nessun raggio di prova le tocca.
const FAR: int = 5000
const CEILING_PARAMS_PATH: String = "/tmp/animundi_test_belief_ceiling.json"
const NEW_KIND_PARAMS_PATH: String = "/tmp/animundi_test_belief_new_kind.json"

## Mondo completo come nel gioco: terreno, natura, vita e credenze.
func _world_with_belief(seed_value: int,
		params_path: String = BeliefSystem.DEFAULT_PARAMS_PATH) -> World:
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
	var belief: BeliefSystem = BeliefSystem.new(params_path)
	world.add_system(belief)
	return world

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

func _belief_of(world: World) -> BeliefSystem:
	return world.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## Mette una persona in una casella scelta a mano e le toglie l'obiettivo, così
## nel tick di prova non si sposta.
func _place(life: LifeSystem, person: int, x: int, y: int) -> void:
	life.population.pos_x[person] = x
	life.population.pos_y[person] = y
	life.population.target_x[person] = -1
	life.population.target_y[person] = -1

## Porta tutti fuori scena: solo chi viene rimesso a mano può essere testimone.
func _hide_everyone(life: LifeSystem) -> void:
	for id: int in life.alive_ids():
		_place(life, id, FAR, FAR)

## Un miracolo di guarigione sulla prima persona viva, con il suo tick.
func _heal_first(world: World) -> void:
	var life: LifeSystem = _life_of(world)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": life.alive_ids()[0]}, world.clock.tick)
	world.step()

func test_nearby_people_remember_far_ones_do_not() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var victim: int = ids[0]
	var near: int = ids[1]
	var far: int = ids[2]
	_place(life, victim, 20, 20)
	_place(life, near, 23, 20)
	_place(life, far, 40, 40)
	var miracle_tick: int = world.clock.tick
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": victim}, miracle_tick)
	world.step()
	var divine: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(divine.size(), 1, "il comando di guarigione è stato applicato")
	if divine.is_empty():
		return
	var event_id: int = int(divine[0]["id"])
	assert_eq(belief.witnesses_of(event_id), PackedInt32Array([victim, near]),
			"vedono il miracolo solo i vivi entro il raggio, in ordine di id")
	var near_memories: Array[Dictionary] = belief.memories_of(near)
	assert_eq(near_memories.size(), 1, "chi è vicino se lo ricorda")
	if not near_memories.is_empty():
		var memory: Dictionary = near_memories[0]
		assert_eq(int(memory["event_id"]), event_id, "il ricordo porta l'id dell'evento")
		assert_eq(int(memory["tick"]), miracle_tick, "e il tick del miracolo")
		assert_eq(Vector2i(int(memory["x"]), int(memory["y"])), Vector2i(20, 20),
				"e il luogo, cioè dove stava il colpito")
		assert_true(is_equal_approx(float(memory["strength"]),
				float(belief.params["initial_strength"])), "la forza iniziale viene dai dati")
		assert_eq(str(memory["source"]), BeliefSystem.SOURCE_SEEN, "il ricordo è di persona")
	assert_eq(belief.memories_of(far).size(), 0, "chi è fuori raggio non lo ricorda")
	assert_eq(belief.memories_of(victim).size(), 1, "il colpito se lo ricorda")
	assert_eq(belief.remembering_count(event_id), 2, "due vivi lo ricordano")
	var witnessed: Array[Dictionary] = _events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED)
	assert_eq(witnessed.size(), 1, "il registro ha un miracle_witnessed")
	if not witnessed.is_empty():
		assert_eq(int(witnessed[0]["subject"]), event_id, "che punta all'evento divino")
		assert_eq(witnessed[0]["data"], {"witnesses": 2, "kind": BeliefSystem.KIND_GIFT},
				"con numero di testimoni e tipo")
	# Gli eventi già esaminati non si rileggono a ogni tick.
	world.step()
	assert_eq(belief.memories_of(near).size(), 1, "i ricordi non si duplicano")
	assert_eq(_events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED).size(), 1,
			"e il miracolo non si annota due volte")

func test_the_healed_remembers_and_the_killed_does_not_count() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var healed: int = ids[0]
	_place(life, healed, 30, 30)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": healed}, world.clock.tick)
	world.step()
	var heal_event: int = int(_events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)[0]["id"])
	assert_eq(belief.witnesses_of(heal_event), PackedInt32Array([healed]),
			"il colpito, anche da solo, è sempre testimone")
	assert_eq(belief.memories_of(healed).size(), 1, "e se lo ricorda")
	assert_eq(belief.remembering_count(heal_event), 1, "vivo: conta fra chi ricorda")
	var killed: int = ids[1]
	_place(life, killed, 60, 60)
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": killed}, world.clock.tick)
	world.step()
	var kill_event: int = int(_events_of_type(world, LifeSystem.EVENT_DIVINE_KILL)[0]["id"])
	assert_false(life.population.is_alive(killed), "il colpito è morto")
	assert_true(belief.witnesses_of(kill_event).is_empty(), "un morto non è testimone")
	assert_eq(belief.memories_of(killed).size(), 0, "e non riceve ricordi")
	assert_eq(belief.remembering_count(kill_event), 0, "nessun vivo lo ricorda")

func test_kinds_come_from_the_data() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var victim: int = ids[0]
	var witness: int = ids[1]
	_place(life, victim, 50, 50)
	_place(life, witness, 52, 50)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": victim}, world.clock.tick)
	world.step()
	world.commands.push(LifeSystem.COMMAND_HARM, {"id": victim, "amount": 0.3}, world.clock.tick)
	world.step()
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": victim}, world.clock.tick)
	world.step()
	var memories: Array[Dictionary] = belief.memories_of(witness)
	assert_eq(memories.size(), 3, "il testimone ricorda tutti e tre i miracoli")
	if memories.size() == 3:
		assert_eq(str(memories[0]["kind"]), BeliefSystem.KIND_GIFT, "guarire è un dono")
		assert_eq(str(memories[1]["kind"]), BeliefSystem.KIND_PUNISHMENT, "ferire è una punizione")
		assert_eq(str(memories[2]["kind"]), BeliefSystem.KIND_PUNISHMENT, "uccidere è una punizione")
	# Il tipo scritto nel registro è quello dei dati, per il Libro degli interventi.
	for event: Dictionary in _events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED):
		var divine: Dictionary = world.events.get_event(int(event["subject"]))
		assert_eq(str(event["data"]["kind"]),
				str(belief.section("event_kinds").get(str(divine["type"]), "")),
				"il tipo del registro è quello scritto nei dati")

func test_memory_ceiling_keeps_the_newest() -> void:
	var params: Dictionary = BeliefSystem.DEFAULT_PARAMS.duplicate(true)
	params["max_memories_per_person"] = 2
	assert_true(_write_json(CEILING_PARAMS_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_belief(WORLD_SEED, CEILING_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var victim: int = ids[0]
	_place(life, victim, 25, 25)
	for _time: int in range(4):
		world.commands.push(LifeSystem.COMMAND_HEAL, {"id": victim}, world.clock.tick)
		world.step()
	DirAccess.remove_absolute(CEILING_PARAMS_PATH)
	var heals: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(heals.size(), 4, "quattro guarigioni")
	var memories: Array[Dictionary] = belief.memories_of(victim)
	assert_eq(memories.size(), 2, "il tetto per persona è rispettato")
	if memories.size() == 2 and heals.size() == 4:
		assert_eq(int(memories[0]["event_id"]), int(heals[2]["id"]), "resta il penultimo ricordo")
		assert_eq(int(memories[1]["event_id"]), int(heals[3]["id"]), "e l'ultimo")
		assert_eq(belief.remembering_count(int(heals[0]["id"])), 0,
				"il ricordo buttato fuori non si conta più, anche se il testimone è vivo")
		assert_eq(belief.witnesses_of(int(heals[0]["id"])).size(), 1,
				"ma resta segnato che quel testimone ha visto")

func test_save_and_resume_mid_way_keeps_the_hash() -> void:
	var saved_world: World = _world_with_belief(WORLD_SEED)
	var twin: World = _world_with_belief(WORLD_SEED)
	_heal_first(saved_world)
	_heal_first(twin)
	saved_world.run(WorldClock.TICKS_PER_DAY)
	twin.run(WorldClock.TICKS_PER_DAY)
	var saved: Dictionary = saved_world.to_dict()
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			BeliefSystem.new()]
	var resumed: World = World.from_dict(saved, fresh)
	assert_eq(resumed.state_hash(), saved_world.state_hash(),
			"il salvataggio torna identico, ricordi compresi")
	var resumed_belief: BeliefSystem = resumed.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem
	assert_eq(resumed_belief.to_dict(), _belief_of(saved_world).to_dict(),
			"ricordi, testimoni e ultimo id visto sono nello stato salvato")
	# Un altro miracolo dopo la ricarica, poi avanti: salvato e mai salvato devono
	# restare identici.
	_heal_first(saved_world)
	_heal_first(resumed)
	_heal_first(twin)
	saved_world.run(500)
	resumed.run(500)
	twin.run(500)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua esattamente come un mondo mai salvato")
	assert_eq(saved_world.state_hash(), twin.state_hash(),
			"e il mondo che non è stato ricaricato fa lo stesso")
	assert_true(_events_of_type(twin, BeliefSystem.EVENT_MIRACLE_WITNESSED).size() >= 2,
			"i miracoli di prova sono stati visti")

func test_same_seed_same_commands_same_memories() -> void:
	var first: World = _world_with_belief(WORLD_SEED)
	var second: World = _world_with_belief(WORLD_SEED)
	for world: World in [first, second]:
		for _day: int in range(2):
			_heal_first(world)
			world.run(WorldClock.TICKS_PER_DAY)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi comandi: stesso stato")
	var first_belief: BeliefSystem = _belief_of(first)
	var second_belief: BeliefSystem = _belief_of(second)
	assert_eq(first_belief.to_dict(), second_belief.to_dict(), "stessi ricordi e testimoni")
	assert_true(_events_of_type(first, BeliefSystem.EVENT_MIRACLE_WITNESSED).size() >= 2,
			"i miracoli sono stati visti")
	var divine: Dictionary = _first_divine(first)
	assert_true(first_belief.remembering_count(int(divine["id"])) > 0,
			"qualcuno vivo ricorda il primo miracolo")

## Primo evento divino del registro (il test lo usa per contare chi lo ricorda).
func _first_divine(world: World) -> Dictionary:
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == LifeSystem.EVENT_DIVINE_HEAL:
			return event
	return {}

func test_a_new_power_kind_comes_from_the_data() -> void:
	var params: Dictionary = BeliefSystem.DEFAULT_PARAMS.duplicate(true)
	var kinds: Dictionary = params["event_kinds"]
	kinds["divine_rain"] = BeliefSystem.KIND_GIFT
	params["event_kinds"] = kinds
	assert_true(_write_json(NEW_KIND_PARAMS_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_belief(WORLD_SEED, NEW_KIND_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var subject: int = ids[0]
	_place(life, subject, 70, 70)
	world.events.add(world.clock.tick, "divine_rain", subject, {})
	world.step()
	DirAccess.remove_absolute(NEW_KIND_PARAMS_PATH)
	assert_eq(str(belief.section("event_kinds").get("divine_rain", "")), BeliefSystem.KIND_GIFT,
			"il tipo nuovo, scritto solo nei dati, è nei parametri")
	assert_eq(str(belief.section("event_kinds").get("divine_heal", "")), BeliefSystem.KIND_GIFT,
			"e i tipi predefiniti restano")
	var memories: Array[Dictionary] = belief.memories_of(subject)
	assert_eq(memories.size(), 1, "il tipo nuovo produce un ricordo")
	if not memories.is_empty():
		assert_eq(str(memories[0]["kind"]), BeliefSystem.KIND_GIFT, "col tipo scritto nei dati")
	var witnessed: Array[Dictionary] = _events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED)
	assert_eq(witnessed.size(), 1, "e il registro lo annota")
	if not witnessed.is_empty():
		assert_eq(str(witnessed[0]["data"]["kind"]), BeliefSystem.KIND_GIFT, "col tipo giusto")
	# Un evento di un tipo che non è nei dati non lascia niente.
	world.events.add(world.clock.tick, "divine_unknown", subject, {})
	world.step()
	assert_eq(belief.memories_of(subject).size(), 1, "un tipo non elencato non si ricorda")
	assert_eq(_events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED).size(), 1,
			"e non lascia eventi nel registro")

func test_belief_json_matches_defaults() -> void:
	var loaded: Variant = _load_json(BeliefSystem.DEFAULT_PARAMS_PATH)
	assert_true(loaded is Dictionary, "data/belief.json è un oggetto JSON")
	if not (loaded is Dictionary):
		return
	assert_true(_same_values(loaded, BeliefSystem.DEFAULT_PARAMS),
			"i valori predefiniti nel codice devono restare uguali a data/belief.json")
	assert_true(_same_values(BeliefSystem.merged_params(loaded as Dictionary),
			BeliefSystem.DEFAULT_PARAMS), "i parametri completi coincidono con i predefiniti")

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
