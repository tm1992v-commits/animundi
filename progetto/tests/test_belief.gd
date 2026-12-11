# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «credenze»: chi è vivo attorno a un miracolo se lo ricorda,
## chi sta fuori raggio no, il colpito sempre (se vivo), il tipo di miracolo
## preso dai dati, il tetto dei ricordi per persona, la fede e la paura che
## crescono e calano, i racconti in piazza, l'oblio dei ricordi deboli e dei
## morti, il miracolo dimenticato quando nessun vivo lo ricorda, le tabelle che
## non crescono più senza limite, il salvataggio a metà (anche di un mondo con
## racconti e anche da un salvataggio vecchio), il determinismo e un potere
## nuovo aggiunto solo nei dati.

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Dove si portano le persone che non devono entrare in scena: fuori dalla
## mappa, così nessun raggio di prova le tocca.
const FAR: int = 5000
const CEILING_PARAMS_PATH: String = "/tmp/animundi_test_belief_ceiling.json"
const NEW_KIND_PARAMS_PATH: String = "/tmp/animundi_test_belief_new_kind.json"
const TALK_PARAMS_PATH: String = "/tmp/animundi_test_belief_talk.json"
const SILENT_PARAMS_PATH: String = "/tmp/animundi_test_belief_silent.json"
const OBLIVION_PARAMS_PATH: String = "/tmp/animundi_test_belief_oblivion.json"
const PLACE_PARAMS_PATH: String = "/tmp/animundi_test_belief_place.json"
## Persone messe in scena per un luogo di prova: bastano a superare la soglia
## con due miracoli (ogni testimone vale 1,0 per miracolo).
const PLACE_GROUP: int = 8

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

## Mette una persona dove vuole e le dà l'azione «socializza» con la
## destinazione già raggiunta: è così che il blocco delle credenze la vede in
## piazza a raccontare e ascoltare.
func _make_socializing(life: LifeSystem, person: int, x: int, y: int) -> void:
	_place(life, person, x, y)
	life.population.action[person] = LifePopulation.ACTION_SOCIALIZE
	life.population.target_x[person] = x
	life.population.target_y[person] = y

## Ricordi sentiti dire (fonte «heard») di una persona.
func _heard_memories(belief: BeliefSystem, person: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for memory: Dictionary in belief.memories_of(person):
		if str(memory["source"]) == BeliefSystem.SOURCE_HEARD:
			found.append(memory)
	return found

## Porta il mondo a eseguire un tick di nuova giornata (quello in cui il blocco
## delle credenze fa sbiadire i ricordi e annota i miracoli dimenticati).
func _run_to_new_day(world: World) -> void:
	var missing: int = (WorldClock.TICKS_PER_DAY - world.clock.tick % WorldClock.TICKS_PER_DAY) \
			% WorldClock.TICKS_PER_DAY
	world.run(missing + 1)

## Parametri predefiniti con la probabilità di racconto indicata.
func _params_with_tell_chance(chance: float) -> Dictionary:
	var params: Dictionary = BeliefSystem.DEFAULT_PARAMS.duplicate(true)
	params["tell_chance"] = chance
	return params

## Un miracolo di guarigione sulla prima persona viva, con il suo tick.
func _heal_first(world: World) -> void:
	var life: LifeSystem = _life_of(world)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": life.alive_ids()[0]}, world.clock.tick)
	world.step()

## Parametri predefiniti senza racconti: i ricordi restano solo in chi era lì,
## così i pesi dei luoghi si contano a mano.
func _silent_params() -> Dictionary:
	var params: Dictionary = BeliefSystem.DEFAULT_PARAMS.duplicate(true)
	params["tell_chance"] = 0.0
	return params

## Mette un gruppo di persone su una casella e fa lì `times` miracoli dello
## stesso tipo, uno per passo (il primo colpito è `ids[start]`, poi il
## successivo). Ogni volta il gruppo torna sul posto, così i testimoni sono
## sempre gli stessi.
func _stage_cluster(world: World, ids: PackedInt32Array, start: int, count: int,
		x: int, y: int, command_type: String, times: int) -> void:
	var life: LifeSystem = _life_of(world)
	for step: int in range(times):
		for index: int in range(start, start + count):
			_place(life, int(ids[index]), x, y)
		var victim: int = int(ids[start + step])
		var args: Dictionary = {"id": victim}
		if command_type == LifeSystem.COMMAND_HARM:
			args["amount"] = 0.3
		world.commands.push(command_type, args, world.clock.tick)
		world.step()

## Il comando di area mandato alla vita è stato applicato? Cerca fra gli eventi
## `command_applied` quello con il tipo chiesto.
func _command_applied(world: World, type: String) -> int:
	var total: int = 0
	for event: Dictionary in _events_of_type(world, "command_applied"):
		if str(event["data"].get("type", "")) == type:
			total += 1
	return total

## Il primo evento di un tipo, {} se non c'è.
func _first_event(world: World, type: String) -> Dictionary:
	var found: Array[Dictionary] = _events_of_type(world, type)
	return found[0] if not found.is_empty() else {}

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
	assert_eq(belief.witness_count(event_id), 2,
			"vedono il miracolo solo i vivi entro il raggio: due")
	assert_eq(belief.memories_of(victim).size(), 1, "il colpito se lo ricorda")
	assert_eq(belief.memories_of(near).size(), 1, "e chi gli sta vicino pure")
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
	assert_eq(belief.witness_count(heal_event), 1, "il colpito, anche da solo, è sempre testimone")
	assert_eq(belief.memories_of(healed).size(), 1, "e se lo ricorda")
	assert_eq(belief.remembering_count(heal_event), 1, "vivo: conta fra chi ricorda")
	var killed: int = ids[1]
	_place(life, killed, 60, 60)
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": killed}, world.clock.tick)
	world.step()
	var kill_event: int = int(_events_of_type(world, LifeSystem.EVENT_DIVINE_KILL)[0]["id"])
	assert_false(life.population.is_alive(killed), "il colpito è morto")
	assert_eq(belief.witness_count(kill_event), 0, "un morto non è testimone")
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
		assert_eq(belief.witness_count(int(heals[0]["id"])), 1,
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

## Prepara una piazza con un narratore che ha visto un miracolo e un ascoltatore
## che non l'ha visto; tutti gli altri restano fuori scena. Il magazzino pieno e
## i bisogni appagati tengono i due in piazza a socializzare invece di mandarli a
## raccogliere. Restituisce gli id in gioco e il miracolo visto.
func _stage_story(world: World) -> Dictionary:
	var life: LifeSystem = _life_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var narrator: int = ids[0]
	var listener: int = ids[1]
	var plaza: Vector2i = life.village.plaza
	_place(life, narrator, plaza.x, plaza.y)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": narrator}, world.clock.tick)
	world.step()
	var event_id: int = -1
	var divine: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	if not divine.is_empty():
		event_id = int(divine[0]["id"])
	life.village.stock = int(life.village_info()["stock_capacity"])
	for person: int in [narrator, listener]:
		life.population.hunger[person] = 1.0
		life.population.energy[person] = 1.0
		life.population.social[person] = 0.0
		_make_socializing(life, person, plaza.x, plaza.y)
	return {
		"narrator": narrator,
		"listener": listener,
		"event_id": event_id,
		"x": plaza.x,
		"y": plaza.y,
	}

## Vero se nel blocco c'è almeno un ricordo sentito dire.
func _has_heard(belief: BeliefSystem) -> bool:
	var saved: Dictionary = belief.to_dict()
	var memories: Dictionary = saved["memories"]
	var sources: PackedStringArray = memories["source"]
	return sources.has(BeliefSystem.SOURCE_HEARD)

## Fede e paura: un dono alza la fede, una punizione la paura, il tetto è 1,0 e
## a ogni nuova giornata i due valori calano.
func test_gifts_raise_faith_and_punishments_raise_fear() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var victim: int = ids[0]
	_place(life, victim, 20, 20)
	var faith_gain: float = float(belief.params["faith_gain"])
	var fear_gain: float = float(belief.params["fear_gain"])
	var initial: float = float(belief.params["initial_strength"])
	assert_eq(belief.faith_of(victim), 0.0, "chi non ha visto niente non ha fede")
	assert_eq(belief.fear_of(victim), 0.0, "e nemmeno paura")
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": victim}, world.clock.tick)
	world.step()
	assert_true(is_equal_approx(belief.faith_of(victim), faith_gain * initial),
			"un dono alza la fede di faith_gain volte la forza del ricordo")
	assert_eq(belief.fear_of(victim), 0.0, "e non tocca la paura")
	world.commands.push(LifeSystem.COMMAND_HARM, {"id": victim, "amount": 0.2}, world.clock.tick)
	world.step()
	assert_true(is_equal_approx(belief.fear_of(victim), fear_gain * initial),
			"una punizione alza la paura di fear_gain volte la forza del ricordo")
	assert_true(is_equal_approx(belief.faith_of(victim), faith_gain * initial),
			"e non tocca la fede")
	for _gift: int in range(10):
		world.commands.push(LifeSystem.COMMAND_HEAL, {"id": victim}, world.clock.tick)
		world.step()
	assert_eq(belief.faith_of(victim), 1.0, "dieci doni non portano la fede oltre 1,0")
	var faith_before: float = belief.faith_of(victim)
	var fear_before: float = belief.fear_of(victim)
	_run_to_new_day(world)
	assert_true(belief.faith_of(victim) < faith_before, "la fede cala a ogni nuova giornata")
	assert_true(belief.fear_of(victim) < fear_before, "la paura cala a ogni nuova giornata")
	assert_true(belief.faith_of(victim) >= 0.0 and belief.fear_of(victim) >= 0.0,
			"e nessuna delle due va sotto zero")

## I racconti: due persone che socializzano in piazza, una ricorda il miracolo e
## l'altra no; dopo qualche ora l'altra ne ha un ricordo «sentito dire», più
## debole di `story_factor`.
func test_a_memory_passes_from_mouth_to_mouth() -> void:
	assert_true(_write_json(TALK_PARAMS_PATH, _params_with_tell_chance(1.0)),
			"scrivo i parametri con il racconto sempre riuscito")
	var world: World = _world_with_belief(WORLD_SEED, TALK_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	assert_true(life.alive_count() >= 2, "servono almeno due persone vive")
	var stage: Dictionary = _stage_story(world)
	var narrator: int = int(stage["narrator"])
	var listener: int = int(stage["listener"])
	var event_id: int = int(stage["event_id"])
	var story_factor: float = float(belief.params["story_factor"])
	var seen: Array[Dictionary] = belief.memories_of(narrator)
	var heard: Array[Dictionary] = []
	if event_id >= 0 and seen.size() == 1:
		assert_eq(belief.memories_of(listener).size(), 0, "l'ascoltatore non c'era al miracolo")
		for _hour: int in range(4):
			world.run(WorldClock.TICKS_PER_HOUR)
			heard = _heard_memories(belief, listener)
			if not heard.is_empty():
				break
	DirAccess.remove_absolute(TALK_PARAMS_PATH)
	assert_eq(seen.size(), 1, "il narratore ricorda il miracolo di persona")
	assert_eq(heard.size(), 1, "dopo qualche ora in piazza l'ascoltatore ha il racconto")
	if heard.is_empty() or seen.is_empty():
		return
	var story: Dictionary = heard[0]
	assert_eq(str(story["source"]), BeliefSystem.SOURCE_HEARD, "il ricordo è «sentito dire»")
	assert_eq(int(story["event_id"]), event_id, "è lo stesso miracolo")
	assert_eq(str(story["kind"]), BeliefSystem.KIND_GIFT, "dello stesso tipo")
	assert_eq(Vector2i(int(story["x"]), int(story["y"])),
			Vector2i(int(stage["x"]), int(stage["y"])), "e dello stesso luogo")
	assert_true(is_equal_approx(float(story["strength"]),
			float(seen[0]["strength"]) * story_factor),
			"la forza è quella del narratore ridotta da story_factor")
	assert_eq(int(story["tick"]) % WorldClock.TICKS_PER_HOUR, 0,
			"il ricordo è datato all'ora del racconto")
	assert_true(belief.faith_of(listener) > 0.0, "e il dono sentito alza la fede di chi ascolta")

## Con `tell_chance` a zero in piazza non si racconta niente.
func test_with_no_tell_chance_nothing_is_told() -> void:
	assert_true(_write_json(SILENT_PARAMS_PATH, _params_with_tell_chance(0.0)),
			"scrivo i parametri con il racconto impossibile")
	var world: World = _world_with_belief(WORLD_SEED, SILENT_PARAMS_PATH)
	var belief: BeliefSystem = _belief_of(world)
	var stage: Dictionary = _stage_story(world)
	var listener: int = int(stage["listener"])
	for _hour: int in range(6):
		world.run(WorldClock.TICKS_PER_HOUR)
	DirAccess.remove_absolute(SILENT_PARAMS_PATH)
	assert_true(_belief_of(world).memories_of(int(stage["narrator"])).size() >= 1,
			"il narratore ricorda il suo miracolo")
	assert_eq(belief.memories_of(listener).size(), 0,
			"con tell_chance 0 l'ascoltatore non riceve niente")
	assert_eq(belief.faith_of(listener), 0.0, "e la sua fede resta a zero")

## Oblio: un ricordo nato sotto `forget_below` sparisce alla nuova giornata.
func test_weak_memories_fade_away() -> void:
	var params: Dictionary = BeliefSystem.DEFAULT_PARAMS.duplicate(true)
	params["initial_strength"] = 0.05
	assert_true(_write_json(OBLIVION_PARAMS_PATH, params), "scrivo i parametri di prova")
	var world: World = _world_with_belief(WORLD_SEED, OBLIVION_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var seer: int = ids[0]
	_place(life, seer, 25, 25)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": seer}, world.clock.tick)
	world.step()
	DirAccess.remove_absolute(OBLIVION_PARAMS_PATH)
	var memories: Array[Dictionary] = belief.memories_of(seer)
	assert_eq(memories.size(), 1, "il ricordo nasce lo stesso")
	if not memories.is_empty():
		assert_true(float(memories[0]["strength"]) < float(belief.params["forget_below"]),
				"ed è già sotto la soglia dell'oblio")
	_run_to_new_day(world)
	assert_eq(belief.memories_of(seer).size(), 0,
			"alla nuova giornata il ricordo sotto forget_below sparisce")

## I morti non ricordano: i loro ricordi si tolgono alla nuova giornata.
func test_dead_people_do_not_remember() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var seer: int = ids[0]
	_place(life, seer, 25, 25)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": seer}, world.clock.tick)
	world.step()
	var divine: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(divine.size(), 1, "il miracolo è avvenuto")
	assert_eq(belief.memories_of(seer).size(), 1, "il vivo se lo ricorda")
	life.population.set_dead(seer, world.clock.tick, LifePopulation.CAUSE_OLD_AGE)
	assert_eq(belief.memories_of(seer).size(), 1,
			"un morto porta il ricordo con sé fino alla fine della giornata")
	_run_to_new_day(world)
	assert_eq(belief.memories_of(seer).size(), 0,
			"alla nuova giornata i ricordi dei morti si tolgono")
	if not divine.is_empty():
		assert_eq(belief.remembering_count(int(divine[0]["id"])), 0, "e nessun vivo lo ricorda")

## Quando muore l'ultimo che ricorda, il miracolo è dimenticato: un solo evento
## nel registro, una volta sola, e `miracle_info` lo dice.
func test_the_last_witness_death_forgets_the_miracle_once() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var first: int = ids[0]
	var second: int = ids[1]
	_place(life, first, 30, 30)
	_place(life, second, 32, 30)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": first}, world.clock.tick)
	world.step()
	var divine: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(divine.size(), 1, "il miracolo è avvenuto")
	if divine.is_empty():
		return
	var event_id: int = int(divine[0]["id"])
	assert_eq(belief.witness_count(event_id), 2, "l'hanno visto in due")
	assert_eq(belief.remembering_count(event_id), 2, "e in due lo ricordano")
	var info: Dictionary = belief.miracle_info(event_id)
	assert_false(bool(info.get("forgotten", true)), "finché qualcuno ricorda non è dimenticato")
	assert_eq(int(info.get("forgotten_tick", -2)), BeliefSystem.NOT_FORGOTTEN,
			"e non ha un tick di oblio")
	life.population.set_dead(first, world.clock.tick, LifePopulation.CAUSE_OLD_AGE)
	life.population.set_dead(second, world.clock.tick, LifePopulation.CAUSE_OLD_AGE)
	_run_to_new_day(world)
	var forgotten: Array[Dictionary] = _events_of_type(world,
			BeliefSystem.EVENT_MIRACLE_FORGOTTEN)
	assert_eq(forgotten.size(), 1, "un solo miracle_forgotten nel registro")
	info = belief.miracle_info(event_id)
	assert_true(bool(info.get("forgotten", false)), "miracle_info dice che è dimenticato")
	assert_eq(int(info.get("witnesses", 0)), 2, "con i due testimoni di quando è avvenuto")
	assert_eq(int(info.get("remembering", -1)), 0, "e nessuno che lo ricorda oggi")
	assert_eq(belief.remembering_count(event_id), 0, "nessun vivo lo ricorda")
	if not forgotten.is_empty():
		assert_eq(int(forgotten[0]["subject"]), event_id, "l'evento punta al miracolo")
		var data: Dictionary = forgotten[0]["data"]
		assert_eq(int(data["witnesses"]), 2, "con quanti l'avevano visto")
		assert_eq(int(data["days"]), 1, "e i giorni passati dal miracolo")
	_run_to_new_day(world)
	assert_eq(_events_of_type(world, BeliefSystem.EVENT_MIRACLE_FORGOTTEN).size(), 1,
			"e non si annota una seconda volta")

## Tabelle limitate: cinque anni di mondo vero con una guarigione a stagione. Le
## righe dei miracoli sono una per miracolo (mai una per testimone), i ricordi
## restano sotto il tetto per persona e i racconti avvengono davvero.
func test_tables_stay_bounded_over_five_years() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var max_memories: int = int(belief.params["max_memories_per_person"])
	var seasons: int = WorldClock.SEASONS_PER_YEAR * 5
	var over_ceiling: bool = false
	var heard_seen: bool = false
	for season: int in range(seasons):
		var alive: PackedInt32Array = life.alive_ids()
		if alive.is_empty():
			break
		var target_person: int = alive[season % alive.size()]
		world.commands.push(LifeSystem.COMMAND_HEAL, {"id": target_person}, world.clock.tick)
		for _day: int in range(WorldClock.DAYS_PER_SEASON):
			world.run(WorldClock.TICKS_PER_DAY)
			if heard_seen and over_ceiling:
				continue
			var living: PackedInt32Array = life.alive_ids()
			var total: int = 0
			for person: int in living:
				var count: int = belief.memories_of(person).size()
				if count > max_memories:
					over_ceiling = true
				total += count
			if total > living.size() * max_memories:
				over_ceiling = true
			if not heard_seen:
				heard_seen = _has_heard(belief)
	var divine: int = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL).size()
	assert_true(divine >= seasons - 1, "le guarigioni di prova sono state applicate")
	assert_eq(belief.miracles().size(), divine,
			"le righe dei miracoli sono una per miracolo, mai una per testimone")
	assert_false(over_ceiling, "nessuno supera il tetto dei ricordi per persona")
	assert_true(heard_seen, "in cinque anni i racconti avvengono davvero")
	var mood: Dictionary = belief.village_mood()
	assert_true(float(mood["faith"]) >= 0.0 and float(mood["faith"]) <= 1.0,
			"la fede media del villaggio resta fra 0 e 1")
	assert_true(int(mood["believers"]) <= life.alive_count(),
			"i credenti sono al massimo i vivi")
	# La cronaca resta leggera: oltre ai miracoli visti e dimenticati non si annota
	# niente, nessun evento per ogni racconto.
	var witnessed: int = _events_of_type(world, BeliefSystem.EVENT_MIRACLE_WITNESSED).size()
	var forgotten: int = _events_of_type(world, BeliefSystem.EVENT_MIRACLE_FORGOTTEN).size()
	assert_eq(witnessed, divine, "un miracle_witnessed per miracolo")
	assert_true(forgotten <= divine, "al massimo un miracle_forgotten per miracolo")

## Salvataggio a metà con racconti già avvenuti: salva e riprende identico,
## stesso seme e stessi comandi danno lo stesso `state_hash`.
func test_save_and_resume_keeps_faith_fear_and_stories() -> void:
	assert_true(_write_json(TALK_PARAMS_PATH, _params_with_tell_chance(1.0)),
			"scrivo i parametri con il racconto sempre riuscito")
	var saved_world: World = _world_with_belief(WORLD_SEED, TALK_PARAMS_PATH)
	var twin: World = _world_with_belief(WORLD_SEED, TALK_PARAMS_PATH)
	for world: World in [saved_world, twin]:
		_stage_story(world)
		world.run(WorldClock.TICKS_PER_HOUR * 2)
	assert_true(_has_heard(_belief_of(saved_world)), "prima del salvataggio un racconto è avvenuto")
	var saved: Dictionary = saved_world.to_dict()
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			BeliefSystem.new(TALK_PARAMS_PATH)]
	var resumed: World = World.from_dict(saved, fresh)
	assert_eq(resumed.state_hash(), saved_world.state_hash(),
			"il salvataggio torna identico, fede, paura e racconti compresi")
	var resumed_belief: BeliefSystem = resumed.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem
	assert_eq(resumed_belief.to_dict(), _belief_of(saved_world).to_dict(),
			"ricordi, fede, paura, miracoli e ultimo id visto sono nello stato salvato")
	# Un altro miracolo e due ore di racconti dopo la ricarica: i tre mondi devono
	# restare identici.
	for world: World in [saved_world, resumed, twin]:
		_stage_story(world)
		world.run(WorldClock.TICKS_PER_HOUR * 3)
	DirAccess.remove_absolute(TALK_PARAMS_PATH)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua esattamente come un mondo mai salvato")
	assert_eq(saved_world.state_hash(), twin.state_hash(),
			"e il mondo che non è stato ricaricato fa lo stesso")

## Un salvataggio del 5a (senza fede, paura e tabella dei miracoli, con la vecchia
## tabella dei testimoni) si carica senza errori.
func test_a_save_without_the_new_keys_loads() -> void:
	var world: World = _world_with_belief(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var seer: int = ids[0]
	_place(life, seer, 30, 30)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": seer}, world.clock.tick)
	world.step()
	var divine: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(divine.size(), 1, "un miracolo prima del salvataggio")
	if divine.is_empty():
		return
	var event_id: int = int(divine[0]["id"])
	assert_eq(belief.memories_of(seer).size(), 1, "con il suo ricordo")
	var saved: Dictionary = world.to_dict()
	var entries: Array = saved["systems"]
	var legacy_done: bool = false
	for index: int in range(entries.size()):
		var entry: Dictionary = entries[index]
		if str(entry["name"]) != BeliefSystem.SYSTEM_NAME:
			continue
		var state: Dictionary = entry["state"]
		var memories: Dictionary = state["memories"]
		var persons: PackedInt32Array = memories["person"]
		var events: PackedInt32Array = memories["event"]
		var witness_event: PackedInt32Array = PackedInt32Array()
		var witness_person: PackedInt32Array = PackedInt32Array()
		for memory_index: int in range(persons.size()):
			witness_event.append(events[memory_index])
			witness_person.append(persons[memory_index])
		var legacy: Dictionary = {
			"last_event_id": int(state["last_event_id"]),
			"memories": memories.duplicate(true),
			"witnesses": {"event": witness_event, "person": witness_person},
		}
		entries[index] = {"name": BeliefSystem.SYSTEM_NAME, "state": legacy}
		legacy_done = true
	assert_true(legacy_done, "lo stato delle credenze è riscritto nel formato del 5a")
	saved["systems"] = entries
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			BeliefSystem.new()]
	var resumed: World = World.from_dict(saved, fresh)
	var resumed_belief: BeliefSystem = resumed.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem
	assert_eq(resumed_belief.memories_of(seer), belief.memories_of(seer),
			"i ricordi del salvataggio vecchio si caricano")
	assert_eq(resumed_belief.faith_of(seer), 0.0, "senza fede salvata si riparte da zero")
	assert_eq(resumed_belief.fear_of(seer), 0.0, "e senza paura")
	assert_true(resumed_belief.miracles().is_empty(),
			"senza la tabella dei miracoli non se ne conosce nessuno")
	assert_eq(resumed_belief.witness_count(event_id), 0, "nemmeno i testimoni")
	assert_eq(resumed_belief.miracle_info(event_id), {}, "e la scheda del miracolo è vuota")
	# Il mondo continua senza errori: la nuova giornata non deve rompere niente.
	resumed.run(WorldClock.TICKS_PER_DAY)
	assert_true(_life_of(resumed).alive_count() > 0, "dopo la ricarica il mondo va avanti")

## Due doni vicini, visti da otto persone: nasce un luogo sacro nel punto del
## miracolo che ha dato il peso più alto. Il peso resta sopra soglia e il luogo
## copre le caselle attorno al centro.
func test_two_gifts_build_a_sacred_place() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var world: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var spot: Vector2i = Vector2i(30, 30)
	_stage_cluster(world, ids, 0, PLACE_GROUP, spot.x, spot.y, LifeSystem.COMMAND_HEAL, 2)
	_run_to_new_day(world)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	var places: Array[Dictionary] = belief.places()
	assert_eq(places.size(), 1, "due doni sopra soglia fanno nascere un luogo")
	if places.is_empty():
		return
	var place: Dictionary = places[0]
	assert_eq(int(place["id"]), 1, "gli id dei luoghi partono da 1")
	assert_eq(str(place["kind"]), BeliefSystem.KIND_SACRED, "dai doni nasce un luogo sacro")
	assert_eq(Vector2i(int(place["x"]), int(place["y"])), spot,
			"il centro è il posto del miracolo che ha dato il peso più alto")
	assert_true(float(place["weight"]) >= float(belief.params["place_threshold"]),
			"il peso del luogo è sopra la soglia")
	assert_eq(int(place["born_tick"]), WorldClock.TICKS_PER_DAY,
			"il luogo nasce alla prima nuova giornata")
	var born: Array[Dictionary] = _events_of_type(world, BeliefSystem.EVENT_PLACE_BORN)
	assert_eq(born.size(), 1, "il registro ha un place_born")
	if not born.is_empty():
		assert_eq(int(born[0]["subject"]), int(place["id"]), "place_born punta al luogo")
		assert_eq(born[0]["data"], {"kind": BeliefSystem.KIND_SACRED, "x": spot.x, "y": spot.y},
				"con tipo e centro")
	assert_eq(int(belief.place_at(spot.x, spot.y).get("id", -1)), int(place["id"]),
			"place_at trova il luogo sulla sua casella")
	assert_eq(belief.place_at(spot.x + int(belief.params["place_radius"]) + 1, spot.y), {},
			"fuori dal raggio non c'è nessun luogo")
	assert_true(life.avoid_areas().is_empty(), "un luogo sacro non fa evitare niente")

## Un solo miracolo, anche visto da venti persone, non basta: servono almeno
## `place_min_miracles` miracoli diversi.
func test_one_miracle_is_not_enough() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var world: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	_stage_cluster(world, ids, 0, 20, 40, 40, LifeSystem.COMMAND_HEAL, 1)
	var memories: float = 0.0
	var first: Dictionary = _first_event(world, LifeSystem.EVENT_DIVINE_HEAL)
	if not first.is_empty():
		memories = float(belief.witness_count(int(first["id"])))
	assert_true(memories >= float(belief.params["place_threshold"]),
			"il solo miracolo peserebbe abbastanza")
	_run_to_new_day(world)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	assert_true(belief.places().is_empty(), "con un miracolo solo non nasce nessun luogo")

## Due punizioni vicine fanno nascere un luogo maledetto, che manda alla vita il
## comando per farlo evitare; quando svanisce manda il comando che lo toglie.
func test_a_cursed_place_sends_the_avoid_command() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var world: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	var spot: Vector2i = Vector2i(50, 50)
	_stage_cluster(world, ids, 0, PLACE_GROUP, spot.x, spot.y, LifeSystem.COMMAND_HARM, 2)
	_run_to_new_day(world)
	var places: Array[Dictionary] = belief.places()
	assert_eq(places.size(), 1, "due punizioni fanno nascere un luogo")
	if places.is_empty():
		DirAccess.remove_absolute(PLACE_PARAMS_PATH)
		return
	var place: Dictionary = places[0]
	assert_eq(str(place["kind"]), BeliefSystem.KIND_CURSED, "dalle punizioni nasce un maledetto")
	world.step()
	assert_eq(_command_applied(world, LifeSystem.COMMAND_AVOID_AREA), 1,
			"alla nascita la vita riceve un life_avoid_area")
	var areas: Array[Dictionary] = life.avoid_areas()
	assert_eq(areas.size(), 1, "la vita conosce un'area da evitare")
	if not areas.is_empty():
		assert_eq(int(areas[0]["area"]), int(place["id"]), "l'area porta l'id del luogo")
		assert_eq(Vector2i(int(areas[0]["x"]), int(areas[0]["y"])), spot, "col centro del luogo")
		assert_eq(int(areas[0]["radius"]), int(belief.params["place_radius"]), "e il suo raggio")
		assert_true(bool(areas[0]["active"]), "ed è attiva")
	# Muoiono tutti quelli che ricordano: alla nuova giornata il luogo svanisce e
	# la vita riceve il comando che spegne l'area.
	for index: int in range(PLACE_GROUP):
		life.population.set_dead(int(ids[index]), world.clock.tick, LifePopulation.CAUSE_OLD_AGE)
	_run_to_new_day(world)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	assert_true(belief.places().is_empty(), "senza ricordi il luogo svanisce")
	var faded: Array[Dictionary] = _events_of_type(world, BeliefSystem.EVENT_PLACE_FADED)
	assert_eq(faded.size(), 1, "un solo place_faded")
	if not faded.is_empty():
		assert_eq(int(faded[0]["subject"]), int(place["id"]), "place_faded punta al luogo")
		assert_eq(str(faded[0]["data"]["kind"]), BeliefSystem.KIND_CURSED, "col tipo")
		assert_eq(int(faded[0]["data"]["days"]), 1, "e i giorni di vita")
	world.step()
	assert_eq(_command_applied(world, LifeSystem.COMMAND_AVOID_AREA), 2,
			"alla fine la vita riceve il comando che toglie l'area")
	areas = life.avoid_areas()
	assert_eq(areas.size(), 1, "l'area resta nell'elenco, spenta")
	if not areas.is_empty():
		assert_false(bool(areas[0]["active"]), "con active falso")
	assert_eq(belief.place_at(spot.x, spot.y), {}, "il luogo svanito non copre più niente")

## Un luogo sacro svanisce quando i suoi ricordi si spengono, e gli eventi di
## nascita e fine restano uno per uno anche passando altre giornate.
func test_a_place_fades_once_when_memories_die() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var world: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var life: LifeSystem = _life_of(world)
	var belief: BeliefSystem = _belief_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	_hide_everyone(life)
	_stage_cluster(world, ids, 0, PLACE_GROUP, 22, 22, LifeSystem.COMMAND_HEAL, 2)
	_run_to_new_day(world)
	assert_eq(belief.places().size(), 1, "il luogo sacro è nato")
	for index: int in range(PLACE_GROUP):
		life.population.set_dead(int(ids[index]), world.clock.tick, LifePopulation.CAUSE_OLD_AGE)
	_run_to_new_day(world)
	assert_true(belief.places().is_empty(), "senza ricordi vivi il luogo svanisce")
	_run_to_new_day(world)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	assert_eq(_events_of_type(world, BeliefSystem.EVENT_PLACE_BORN).size(), 1,
			"il place_born resta uno")
	assert_eq(_events_of_type(world, BeliefSystem.EVENT_PLACE_FADED).size(), 1,
			"e il place_faded pure")

## Due gruppi di doni vicini non fanno due luoghi: il secondo centro sarebbe
## dentro il raggio del primo. Lontani, invece, i luoghi sono due.
func test_places_keep_their_distance() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var near: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var near_life: LifeSystem = _life_of(near)
	var near_belief: BeliefSystem = _belief_of(near)
	var near_ids: PackedInt32Array = near_life.alive_ids()
	_hide_everyone(near_life)
	_stage_cluster(near, near_ids, 0, PLACE_GROUP, 30, 30, LifeSystem.COMMAND_HEAL, 2)
	_stage_cluster(near, near_ids, PLACE_GROUP, PLACE_GROUP, 34, 30,
			LifeSystem.COMMAND_HEAL, 2)
	_run_to_new_day(near)
	assert_eq(near_belief.places().size(), 1,
			"due gruppi a meno di place_radius fanno un luogo solo")
	var far: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var far_life: LifeSystem = _life_of(far)
	var far_belief: BeliefSystem = _belief_of(far)
	var far_ids: PackedInt32Array = far_life.alive_ids()
	_hide_everyone(far_life)
	_stage_cluster(far, far_ids, 0, PLACE_GROUP, 30, 30, LifeSystem.COMMAND_HEAL, 2)
	_stage_cluster(far, far_ids, PLACE_GROUP, PLACE_GROUP, 46, 30,
			LifeSystem.COMMAND_HEAL, 2)
	_run_to_new_day(far)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	var places: Array[Dictionary] = far_belief.places()
	assert_eq(places.size(), 2, "due gruppi lontani fanno due luoghi")
	if places.size() == 2:
		assert_eq(Vector2i(int(places[0]["x"]), int(places[0]["y"])), Vector2i(30, 30),
				"il primo luogo sta sul primo gruppo")
		assert_eq(Vector2i(int(places[1]["x"]), int(places[1]["y"])), Vector2i(46, 30),
				"il secondo sul secondo")

## Luoghi nel salvataggio: salvato e ripreso torna identico, e due mondi con lo
## stesso seme e gli stessi comandi fanno gli stessi luoghi.
func test_places_survive_save_and_determinism() -> void:
	assert_true(_write_json(PLACE_PARAMS_PATH, _silent_params()), "scrivo i parametri dei luoghi")
	var saved_world: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	var twin: World = _world_with_belief(WORLD_SEED, PLACE_PARAMS_PATH)
	for world: World in [saved_world, twin]:
		var life: LifeSystem = _life_of(world)
		var ids: PackedInt32Array = life.alive_ids()
		_hide_everyone(life)
		_stage_cluster(world, ids, 0, PLACE_GROUP, 36, 36, LifeSystem.COMMAND_HEAL, 2)
		_run_to_new_day(world)
	var saved_belief: BeliefSystem = _belief_of(saved_world)
	var twin_belief: BeliefSystem = _belief_of(twin)
	assert_eq(saved_belief.places(), twin_belief.places(),
			"stesso seme e stessi comandi: stessi luoghi")
	assert_true(saved_belief.places().size() >= 1, "il luogo di prova è nato")
	var saved: Dictionary = saved_world.to_dict()
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			BeliefSystem.new(PLACE_PARAMS_PATH)]
	var resumed: World = World.from_dict(saved, fresh)
	var resumed_belief: BeliefSystem = resumed.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem
	assert_eq(resumed.state_hash(), saved_world.state_hash(),
			"il salvataggio torna identico, luoghi compresi")
	assert_eq(resumed_belief.to_dict(), saved_belief.to_dict(),
			"ricordi, miracoli e luoghi sono nello stato salvato")
	saved_world.run(3 * WorldClock.TICKS_PER_DAY)
	resumed.run(3 * WorldClock.TICKS_PER_DAY)
	twin.run(3 * WorldClock.TICKS_PER_DAY)
	DirAccess.remove_absolute(PLACE_PARAMS_PATH)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua come un mondo mai salvato")
	assert_eq(saved_world.state_hash(), twin.state_hash(),
			"e il mondo mai ricaricato fa lo stesso")
	assert_eq(resumed_belief.places(), twin_belief.places(), "con gli stessi luoghi vivi")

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
