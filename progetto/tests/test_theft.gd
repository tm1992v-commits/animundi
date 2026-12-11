# SPDX-License-Identifier: AGPL-3.0-or-later
# Logica dei testimoni adattata da Veloren rtsim (c) Veloren contributors, GPL-3.0-or-later (vedi COPYRIGHT.md).
extends TestCase
## Test del furto, dei testimoni e del ricordo (Veloren: `on_theft`,
## `check_inbox` ramo `ReportKind::Theft`, `remember_for`/`cleanup`): il comando
## `life_steal` e il cibo che passa di mano, il raggio dei testimoni in linea
## d'aria, l'opinione che scende di 20 col tetto di 60, un rapporto che non si
## conta due volte, il ricordo di un giorno e mezzo, la causa del furto nelle
## `relation_changed`, il determinismo con salvataggio a metà e i salvataggi
## vecchi senza le tabelle nuove.

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Lato della mappa (data/terrain.json): serve a tenere i furti di prova dentro
## la mappa ma lontani dal villaggio.
const MAP_SIZE: int = 128
## Parametri delle prove: nessuna regola dei tratti (così l'opinione è la sola
## base della reputazione), cambiamento lento spento e reputazione di famiglia a
## −80 (per la prova della base già sotto il tetto).
const THEFT_PARAMS_PATH: String = "/tmp/animundi_test_theft.json"
## Spostamenti dal centro della piazza dei due «angoli lontani» dove le prove
## fanno avvenire i furti: almeno 60 caselle dal villaggio e fra loro, così solo
## le persone che la prova ci mette vedono il furto.
const FAR_OFFSETS: Array[Vector2i] = [Vector2i(60, 60), Vector2i(-60, -60)]

## Mondo completo come nel gioco, senza i blocchi «persona» e «social».
func _world_with_life(seed_value: int) -> World:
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

## Lo stesso mondo con i blocchi «persona» e «social» in coda, come nel gioco.
func _world_with_social(seed_value: int, params_path: String) -> World:
	var world: World = _world_with_life(seed_value)
	world.add_system(PersonaSystem.new())
	world.add_system(SocialSystem.new(params_path))
	return world

## I blocchi freschi da dare a `World.from_dict`, nello stesso ordine del mondo.
func _fresh_systems() -> Array[SimSystem]:
	return [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new(),
			PersonaSystem.new(), SocialSystem.new()]

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

func _social_of(world: World) -> SocialSystem:
	return world.get_system(SocialSystem.SYSTEM_NAME) as SocialSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## L'ultimo evento del tipo dato con quel soggetto, {} se non c'è.
func _last_event_for(world: World, type: String, subject: int) -> Dictionary:
	var found: Dictionary = {}
	for event: Dictionary in _events_of_type(world, type):
		if int(event["subject"]) == subject:
			found = event
	return found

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

## Scrive i parametri delle prove dei furti e restituisce il percorso.
func _write_theft_params() -> String:
	var params: Dictionary = _params({
		"trait_rules": [],
		"passive_chance": 0.0,
		"family_start": -80,
	})
	assert_true(_write_json(THEFT_PARAMS_PATH, params), "scrivo i parametri delle prove")
	return THEFT_PARAMS_PATH

## Un angolo lontano dal villaggio, dentro la mappa: lontano almeno 60 caselle
## dalla piazza e dall'altro angolo, così i furti di prova hanno solo i
## testimoni che la prova ci mette.
func _far_spot(life: LifeSystem, which: int) -> Vector2i:
	var corner: Vector2i = life.village.plaza + FAR_OFFSETS[which % FAR_OFFSETS.size()]
	return Vector2i(clampi(corner.x, 0, MAP_SIZE - 1), clampi(corner.y, 0, MAP_SIZE - 1))

## Mette una persona su una casella, ferma: senza obiettivo non si muove e non
## fa niente (le prove dei furti hanno bisogno di posizioni esatte).
func _place(life: LifeSystem, id: int, cell: Vector2i) -> void:
	life.population.pos_x[id] = cell.x
	life.population.pos_y[id] = cell.y
	life.population.target_x[id] = -1
	life.population.target_y[id] = -1

## Il comando di furto applicato di persona (senza far girare il mondo), così le
## posizioni restano quelle fissate dalla prova. La reazione dei testimoni arriva
## col tick del blocco «social», che la prova chiama subito dopo.
func _steal(world: World, thief: int, victim: int) -> bool:
	var life: LifeSystem = _life_of(world)
	return life.apply_command(world, {
		"type": LifeSystem.COMMAND_STEAL,
		"args": {"thief": thief, "victim": victim},
	})

## Una coppia di vivi che non si conosce (nessun rapporto in nessuno dei due
## sensi, nessun legame di famiglia): [ladro, testimone].
func _unrelated_pair(social: SocialSystem, life: LifeSystem) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for first: int in life.alive_ids():
		for second: int in life.alive_ids():
			if second <= first:
				continue
			if social.label(first, second) != SocialSystem.LABEL_UNKNOWN:
				continue
			if social.label(second, first) != SocialSystem.LABEL_UNKNOWN:
				continue
			if social.is_family(first, second):
				continue
			result.append(first)
			result.append(second)
			return result
	return result

## Una persona viva diversa dalle due indicate, -1 se non c'è.
func _third_person(life: LifeSystem, first: int, second: int) -> int:
	for person: int in life.alive_ids():
		if person != first and person != second:
			return person
	return -1

# ------------------------------------------------------------------- comando

func test_steal_command_moves_the_food() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var base: Vector2i = life.village.plaza
	var capacity: int = int(life.section("food")["carry_capacity"])
	_place(life, thief, base)
	# In diagonale: una casella di distanza anche in diagonale, come da comando.
	_place(life, victim, base + Vector2i(1, 1))
	life.population.carried_food[thief] = 0
	life.population.carried_food[victim] = 3
	var command_id: int = world.commands.push(LifeSystem.COMMAND_STEAL,
			{"thief": thief, "victim": victim}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_applied").size(), 1, "il furto è accettato")
	var events: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_THEFT)
	assert_eq(events.size(), 1, "un evento theft")
	if events.is_empty():
		return
	var data: Dictionary = events[0]["data"]
	assert_eq(int(events[0]["subject"]), thief, "il soggetto dell'evento è il ladro")
	assert_eq(int(data["command_id"]), command_id, "l'evento porta l'id del comando")
	assert_eq(int(data["victim"]), victim, "l'evento dice la vittima")
	assert_eq(int(data["amount"]), 3, "il ladro prende tutto il cibo della vittima")
	assert_eq(int(data["x"]), base.x, "l'evento porta la casella del furto")
	assert_eq(int(data["y"]), base.y, "l'evento porta la casella del furto")
	assert_eq(int(life.population.carried_food[thief]), 3, "il cibo è passato al ladro")
	assert_eq(int(life.population.carried_food[victim]), 0, "e non c'è più dalla vittima")
	# Quanto ne sta nel posto libero: il ladro prende solo quello che ci cabe.
	life.population.carried_food[thief] = capacity - 2
	life.population.carried_food[victim] = 5
	assert_true(_steal(world, thief, victim), "il furto con poco posto libero è accettato")
	assert_eq(int(life.population.carried_food[thief]), capacity, "il ladro si riempie")
	assert_eq(int(life.population.carried_food[victim]), 3, "la vittima perde solo quello")
	var last: Dictionary = _last_event_for(world, LifeSystem.EVENT_THEFT, thief)
	assert_eq(int(last["data"]["amount"]), 2, "l'evento dice quanto è stato rubato davvero")

func test_steal_command_is_rejected_when_invalid() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 2, "il villaggio ha almeno due persone")
	if alive.size() < 2:
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var base: Vector2i = life.village.plaza
	var capacity: int = int(life.section("food")["carry_capacity"])
	_place(life, thief, base)
	life.population.carried_food[thief] = 0
	life.population.carried_food[victim] = 4
	# Lontani: due caselle in orizzontale.
	_place(life, victim, base + Vector2i(2, 0))
	assert_false(_steal(world, thief, victim), "a due caselle di distanza il furto è rifiutato")
	# Lontani: due caselle in verticale.
	_place(life, victim, base + Vector2i(0, 2))
	assert_false(_steal(world, thief, victim), "a due caselle di distanza il furto è rifiutato")
	# Vicini ma senza cibo.
	_place(life, victim, base + Vector2i(1, 0))
	life.population.carried_food[victim] = 0
	assert_false(_steal(world, thief, victim), "chi non porta cibo non si deruba")
	# Ladro e vittima sono la stessa persona.
	assert_false(_steal(world, thief, thief), "non si deruba se stessi")
	# Il ladro non ha posto.
	life.population.carried_food[victim] = 4
	life.population.carried_food[thief] = capacity
	assert_false(_steal(world, thief, victim), "col ladro pieno il furto è rifiutato")
	# Persone che non ci sono.
	life.population.carried_food[thief] = 0
	assert_false(_steal(world, thief, 99999), "un id inesistente è rifiutato")
	assert_false(_steal(world, -1, victim), "un id negativo è rifiutato")
	assert_eq(_events_of_type(world, LifeSystem.EVENT_THEFT).size(), 0,
			"nessun furto rifiutato lascia un evento")
	assert_eq(int(life.population.carried_food[victim]), 4, "e il cibo resta dov'era")

# ------------------------------------------------------------------ testimoni

func test_witnesses_within_the_witness_radius() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	var alive: PackedInt32Array = life.alive_ids()
	assert_true(alive.size() >= 4, "il villaggio ha almeno quattro persone")
	if alive.size() < 4:
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var near: int = int(alive[2])
	var far: int = int(alive[3])
	var radius: int = int(SocialSystem.DEFAULT_PARAMS["witness_radius"])
	var base: Vector2i = life.village.plaza
	_place(life, thief, base)
	_place(life, victim, base + Vector2i(1, 1))
	_place(life, near, base + Vector2i(radius, 0))
	_place(life, far, base + Vector2i(radius + 1, 0))
	life.population.carried_food[victim] = 2
	assert_true(_steal(world, thief, victim), "il furto riesce")
	social.tick(world)
	var witnessed: Dictionary = _last_event_for(world, SocialSystem.EVENT_THEFT_WITNESSED, thief)
	assert_false(witnessed.is_empty(), "il registro riceve un theft_witnessed")
	if witnessed.is_empty():
		return
	var data: Dictionary = witnessed["data"]
	var witnesses: Array = data["witnesses"]
	assert_eq(int(data["victim"]), victim, "l'evento dice la vittima")
	assert_true(witnesses.has(victim), "la vittima è un testimone (è lì accanto)")
	assert_false(witnesses.has(thief), "il ladro non è fra i testimoni")
	assert_true(witnesses.has(near), "chi sta a %d caselle vede il furto" % radius)
	assert_false(witnesses.has(far), "chi sta a %d caselle non lo vede" % (radius + 1))
	var previous: int = -1
	for person: Variant in witnesses:
		assert_true(int(person) > previous, "i testimoni sono in ordine crescente di id")
		previous = int(person)
	# Il rapporto è ricordato da chi l'ha ricevuto, non dal ladro.
	assert_eq(social.thefts_known_by(victim).size(), 1, "la vittima ricorda il rapporto")
	assert_eq(social.thefts_known_by(thief).size(), 0, "il ladro no")
	assert_eq(social.thefts_known_by(near).size(), 1, "e chi l'ha visto nemmeno")
	var known: Array[Dictionary] = social.thefts_known_by(victim)
	var thefts: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_THEFT)
	assert_eq(thefts.size(), 1, "un solo evento di furto")
	if not known.is_empty() and not thefts.is_empty():
		assert_eq(int(known[0]["thief"]), thief, "il rapporto dice il ladro")
		assert_eq(int(known[0]["victim"]), victim, "e la vittima")
		assert_eq(int(known[0]["report"]), int(thefts[0]["id"]),
				"l'id del rapporto è quello dell'evento di furto")

func test_a_theft_with_nobody_around_has_only_the_victim_as_witness() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	var alive: PackedInt32Array = life.alive_ids()
	if alive.size() < 3:
		assert_true(false, "il villaggio ha almeno tre persone")
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var other: int = int(alive[2])
	var spot: Vector2i = _far_spot(life, 0)
	# Il ladro e la vittima sono vicini, ma lontanissimi da tutti gli altri.
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	life.population.carried_food[victim] = 2
	assert_true(_steal(world, thief, victim), "il furto riesce")
	social.tick(world)
	var witnessed: Dictionary = _last_event_for(world, SocialSystem.EVENT_THEFT_WITNESSED, thief)
	assert_false(witnessed.is_empty(), "il registro riceve un theft_witnessed")
	if witnessed.is_empty():
		return
	var witnesses: Array = witnessed["data"]["witnesses"]
	assert_eq(witnesses.size(), 1, "l'unico testimone è la vittima, che è lì accanto")
	assert_true(witnesses.has(victim), "ed è la vittima")
	assert_eq(social.thefts_known_by(other).size(), 0,
			"chi è rimasto in villaggio non sa niente di un furto così lontano")

# ------------------------------------------------------------------ opinione

func test_opinion_drops_twenty_per_theft_up_to_sixty() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	# Primo giro del blocco: i legami di famiglia dei fondatori.
	social.tick(world)
	var pair: PackedInt32Array = _unrelated_pair(social, life)
	assert_eq(pair.size(), 2, "c'è una coppia di persone che non si conosce")
	if pair.size() < 2:
		return
	var thief: int = int(pair[0])
	var witness: int = int(pair[1])
	var victim: int = _third_person(life, thief, witness)
	assert_true(victim >= 0, "c'è una terza persona da derubare")
	if victim < 0:
		return
	var spot: Vector2i = _far_spot(life, 0)
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	_place(life, witness, spot + Vector2i(3, 0))
	assert_eq(social.label(witness, thief), SocialSystem.LABEL_UNKNOWN,
			"prima del furto il testimone non conosce il ladro")
	assert_eq(social.opinion(witness, thief), 0, "e non ha nessuna opinione")
	for theft: int in range(4):
		life.population.carried_food[thief] = 0
		life.population.carried_food[victim] = 5
		assert_true(_steal(world, thief, victim), "furto %d accettato" % (theft + 1))
		social.tick(world)
		var expected: int = maxi(-20 * (theft + 1), -60)
		assert_eq(social.opinion(witness, thief), expected,
				"dopo %d furti l'opinione del testimone è %d" % [theft + 1, expected])
		assert_eq(social.thefts_seen(witness, thief), theft + 1,
				"il contatore dei furti visti sale")
	# La base già sotto il tetto non viene alzata: qui il testimone è il partner
	# del ladro, con la reputazione di famiglia a −80. In un mondo a parte, così
	# nessuno dei due ha già visto i furti di sopra.
	var other_path: String = _write_theft_params()
	var other_world: World = _world_with_social(WORLD_SEED, other_path)
	DirAccess.remove_absolute(other_path)
	var other_life: LifeSystem = _life_of(other_world)
	var other_social: SocialSystem = _social_of(other_world)
	other_social.tick(other_world)
	var partner_thief: int = -1
	for person: int in other_life.alive_ids():
		if int(other_life.person_info(person)["partner"]) >= 0:
			partner_thief = person
			break
	assert_true(partner_thief >= 0, "fra i fondatori c'è una coppia")
	if partner_thief < 0:
		return
	var partner: int = int(other_life.person_info(partner_thief)["partner"])
	var other_victim: int = _third_person(other_life, partner_thief, partner)
	var other_spot: Vector2i = _far_spot(other_life, 1)
	_place(other_life, partner_thief, other_spot)
	_place(other_life, other_victim, other_spot + Vector2i(1, 0))
	_place(other_life, partner, other_spot + Vector2i(2, 0))
	assert_eq(other_social.opinion(partner, partner_thief), -80, "il partner parte da −80")
	other_life.population.carried_food[partner_thief] = 0
	other_life.population.carried_food[other_victim] = 2
	assert_true(_steal(other_world, partner_thief, other_victim), "il furto del partner riesce")
	other_social.tick(other_world)
	assert_eq(other_social.opinion(partner, partner_thief), -80,
			"una base già a −80 non viene alzata dal tetto di −60")
	assert_eq(other_social.thefts_seen(partner, partner_thief), 1,
			"ma il furto è stato visto e contato")

# ------------------------------------------------- rapporto contato una volta

func test_the_same_report_is_never_counted_twice() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	social.tick(world)
	var pair: PackedInt32Array = _unrelated_pair(social, life)
	if pair.size() < 2:
		assert_true(false, "c'è una coppia di persone che non si conosce")
		return
	var thief: int = int(pair[0])
	var witness: int = int(pair[1])
	var victim: int = _third_person(life, thief, witness)
	var spot: Vector2i = _far_spot(life, 0)
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	_place(life, witness, spot + Vector2i(2, 0))
	life.population.carried_food[victim] = 3
	assert_true(_steal(world, thief, victim), "il furto riesce")
	social.tick(world)
	assert_eq(social.opinion(witness, thief), -20, "il testimone ha visto un furto")
	assert_eq(social.thefts_seen(witness, thief), 1, "e ne conta uno")
	var witnessed_before: int = _events_of_type(world, SocialSystem.EVENT_THEFT_WITNESSED).size()
	# Un salvataggio con l'ultimo evento visto vecchio (0) fa rileggere al blocco
	# gli stessi eventi: il rapporto è già conosciuto e non si conta due volte.
	var state: Dictionary = social.to_dict()
	state["last_event_id"] = 0
	social.from_dict(state)
	social.tick(world)
	assert_eq(social.opinion(witness, thief), -20, "rielaborare gli eventi non cambia l'opinione")
	assert_eq(social.thefts_seen(witness, thief), 1, "né il contatore dei furti visti")
	assert_eq(social.thefts_known_by(witness).size(), 1, "né i rapporti conosciuti")
	assert_eq(_events_of_type(world, SocialSystem.EVENT_THEFT_WITNESSED).size(), witnessed_before,
			"e non si scrive un secondo theft_witnessed")

# -------------------------------------------------------------------- ricordo

func test_a_report_is_forgotten_after_a_day_and_a_half() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	social.tick(world)
	var pair: PackedInt32Array = _unrelated_pair(social, life)
	if pair.size() < 2:
		assert_true(false, "c'è una coppia di persone che non si conosce")
		return
	var thief: int = int(pair[0])
	var witness: int = int(pair[1])
	var victim: int = _third_person(life, thief, witness)
	var spot: Vector2i = _far_spot(life, 0)
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	_place(life, witness, spot + Vector2i(2, 0))
	life.population.carried_food[victim] = 3
	assert_true(_steal(world, thief, victim), "il furto riesce")
	social.tick(world)
	var memory_ticks: int = int(round(
			float(SocialSystem.DEFAULT_PARAMS["theft_memory_days"]) * WorldClock.TICKS_PER_DAY))
	assert_eq(memory_ticks, 216, "un giorno e mezzo sono 216 tick")
	assert_eq(social.thefts_known_by(witness).size(), 1, "il rapporto c'è subito")
	# La gente torna in villaggio: i giorni che seguono devono girare come sempre.
	var base: Vector2i = life.village.plaza
	_place(life, thief, base)
	_place(life, victim, base + Vector2i(1, 0))
	_place(life, witness, base + Vector2i(2, 0))
	world.run(memory_ticks)
	assert_eq(social.thefts_known_by(witness).size(), 1,
			"prima di un giorno e mezzo il rapporto è ancora ricordato")
	world.run(1)
	assert_eq(social.thefts_known_by(witness).size(), 0,
			"dopo un giorno e mezzo il rapporto si dimentica")
	assert_eq(social.thefts_known_by(victim).size(), 0, "e nessuno se lo ricorda più")

# ------------------------------------------------------------------- cause

func test_relation_changed_names_the_theft() -> void:
	var params_path: String = _write_theft_params()
	var world: World = _world_with_social(WORLD_SEED, params_path)
	DirAccess.remove_absolute(params_path)
	var life: LifeSystem = _life_of(world)
	var social: SocialSystem = _social_of(world)
	social.tick(world)
	var pair: PackedInt32Array = _unrelated_pair(social, life)
	if pair.size() < 2:
		assert_true(false, "c'è una coppia di persone che non si conosce")
		return
	var thief: int = int(pair[0])
	var witness: int = int(pair[1])
	var victim: int = _third_person(life, thief, witness)
	var spot: Vector2i = _far_spot(life, 0)
	_place(life, thief, spot)
	_place(life, victim, spot + Vector2i(1, 0))
	_place(life, witness, spot + Vector2i(2, 0))
	life.population.carried_food[victim] = 3
	assert_true(_steal(world, thief, victim), "il furto riesce")
	social.tick(world)
	var found: Dictionary = {}
	for event: Dictionary in _events_of_type(world, SocialSystem.EVENT_RELATION_CHANGED):
		if int(event["subject"]) == witness and int(event["data"]["other"]) == thief:
			found = event
	assert_false(found.is_empty(), "il cambio di etichetta del testimone è nel registro")
	if found.is_empty():
		return
	var data: Dictionary = found["data"]
	assert_eq(str(data["label"]), SocialSystem.LABEL_DISLIKE,
			"da conoscente il testimone passa ad antipatia")
	assert_eq(int(data["reputation"]), -20, "con la reputazione scesa di 20")
	var cause: Array = data["cause"]
	assert_true(cause.has("theft_seen x1 -20"), "fra le cause c'è il furto visto")
	assert_eq(social.label(witness, thief), SocialSystem.LABEL_DISLIKE,
			"e l'etichetta resta quella dell'evento")

# ------------------------------------------------- determinismo e salvataggi

## Furti, uno per passo, sempre fra le stesse due persone rimesse una accanto
## all'altra: serve a costruire uno stato con rapporti di furto dentro.
func _theft_round(world: World, thefts: int) -> void:
	var life: LifeSystem = _life_of(world)
	var alive: PackedInt32Array = life.alive_ids()
	if alive.size() < 2:
		return
	var thief: int = int(alive[0])
	var victim: int = int(alive[1])
	var base: Vector2i = life.village.plaza
	for _theft: int in range(thefts):
		_place(life, thief, base)
		_place(life, victim, base + Vector2i(1, 0))
		life.population.carried_food[thief] = 0
		life.population.carried_food[victim] = 2
		world.commands.push(LifeSystem.COMMAND_STEAL, {"thief": thief, "victim": victim},
				world.clock.tick)
		world.step()

func test_save_and_resume_mid_way_keeps_the_hash() -> void:
	var first: World = _world_with_social(WORLD_SEED, SocialSystem.DEFAULT_PARAMS_PATH)
	var twin: World = _world_with_social(WORLD_SEED, SocialSystem.DEFAULT_PARAMS_PATH)
	_theft_round(first, 3)
	_theft_round(twin, 3)
	# Un giorno solo: i rapporti di furto (1,5 giorni di ricordo) sono ancora vivi
	# quando si salva.
	_run_days(first, 1)
	_run_days(twin, 1)
	assert_eq(first.state_hash(), twin.state_hash(),
			"stesso seme e stessi furti: stesso mondo")
	var saved: Dictionary = first.to_dict()
	var resumed: World = World.from_dict(saved, _fresh_systems())
	assert_eq(resumed.state_hash(), first.state_hash(),
			"il salvataggio torna identico, rapporti di furto compresi")
	var resumed_social: SocialSystem = _social_of(resumed)
	assert_eq(resumed_social.to_dict(), _social_of(first).to_dict(),
			"rapporti, furti, conoscenti e conti sono nello stato salvato")
	var theft_state: Dictionary = resumed_social.to_dict()["thefts"]
	var reports: Variant = theft_state["id"]
	assert_true(reports is PackedInt32Array and (reports as PackedInt32Array).size() >= 3,
			"lo stato salvato contiene davvero i furti")
	_theft_round(first, 2)
	_theft_round(twin, 2)
	_theft_round(resumed, 2)
	_run_days(first, 3)
	_run_days(resumed, 3)
	_run_days(twin, 3)
	assert_eq(resumed.state_hash(), twin.state_hash(),
			"salvato e ripreso continua esattamente come un mondo mai salvato")
	assert_eq(first.state_hash(), twin.state_hash(),
			"e il mondo che non è stato ricaricato fa lo stesso")

## Un salvataggio vecchio, senza le tabelle dei furti e senza il contatore dei
## testimoni, si carica lo stesso.
func test_an_old_save_without_the_new_tables_loads() -> void:
	var world: World = _world_with_social(WORLD_SEED, SocialSystem.DEFAULT_PARAMS_PATH)
	_theft_round(world, 2)
	_run_days(world, 1)
	var old: Dictionary = world.to_dict()
	var systems: Array = old.get("systems", [])
	for entry: Variant in systems:
		var saved_system: Dictionary = entry
		if str(saved_system.get("name", "")) != SocialSystem.SYSTEM_NAME:
			continue
		var state: Dictionary = saved_system.get("state", {})
		state.erase("thefts")
		state.erase("known_reports")
		var relations: Variant = state.get("relations", {})
		if relations is Dictionary:
			(relations as Dictionary).erase("seen")
	var loaded: World = World.from_dict(old, _fresh_systems())
	var social: SocialSystem = _social_of(loaded)
	assert_true(int(social.stats()["relations"]) > 0, "i rapporti normali si caricano lo stesso")
	assert_eq(social.thefts_known_by(0).size(), 0, "senza tabelle dei furti nessuno ricorda niente")
	assert_eq(social.thefts_seen(0, 1), 0, "e il contatore dei testimoni riparte da zero")
	_run_days(loaded, 2)
	assert_true(int(social.stats()["relations"]) > 0, "e il mondo continua a girare")

## Giorni interi di simulazione (il mondo comincia alle 08:00 del primo giorno).
func _run_days(world: World, days: int) -> void:
	world.run(WorldClock.TICKS_PER_DAY * days)
