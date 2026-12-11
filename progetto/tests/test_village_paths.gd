# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del compito 7c: case solide, porte e strade. Nessuno cammina sopra una
## struttura, ogni porta si raggiunge dalla piazza, dormire porta alla porta e
## mette la persona «dentro», un salvataggio vecchio ritrova porte e strade, e
## due corse uguali danno lo stesso villaggio.

const WORLD_SEED: int = 12345
const OTHER_SEEDS: Array[int] = [777, 2024]
const START_HOUR: int = 8
const DAYS_FOR_DETERMINISM: int = 60
const YEARS_FOR_STRUCTURES: int = 5
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

## Mondo completo come nel gioco: terreno, natura e vita.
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

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

## Criterio 1: in cinque anni, seme 12345 e altri due semi, nessuno sta mai su
## una casella struttura (controllo a ogni tick).
func test_nobody_stands_on_a_structure_for_five_years() -> void:
	for seed_value: int in [WORLD_SEED, int(OTHER_SEEDS[0]), int(OTHER_SEEDS[1])]:
		var world: World = _world_with_life(seed_value)
		var life: LifeSystem = _life_of(world)
		var ticks: int = YEARS_FOR_STRUCTURES * WorldClock.DAYS_PER_YEAR \
				* WorldClock.TICKS_PER_DAY
		var on_structure: int = 0
		var indoors_seen: int = 0
		for _tick: int in range(ticks):
			world.step()
			for id: int in life.alive_ids():
				if life.indoors(id):
					indoors_seen += 1
				if life.is_structure(int(life.population.pos_x[id]),
						int(life.population.pos_y[id])):
					on_structure += 1
		assert_eq(on_structure, 0,
				"nessuno mette piede su una casa in %d anni (seme %d)"
				% [YEARS_FOR_STRUCTURES, seed_value])
		assert_true(life.alive_count() > 0, "il villaggio è vivo (seme %d)" % seed_value)
		assert_true(indoors_seen > 0, "qualcuno è entrato in casa (seme %d)" % seed_value)

## Criterio 2: dalla piazza si arriva a ogni porta e nessuna struttura chiude il
## passaggio (né verso le porte né verso la campagna, dove si raccoglie).
func test_every_door_is_reachable_from_the_plaza() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	world.run(WorldClock.TICKS_PER_DAY * WorldClock.DAYS_PER_YEAR * 2)
	assert_true(life.village.house_count() > 0, "il villaggio ha delle case")
	var reachable: Dictionary = _reachable_from_plaza(life)
	var doors: int = 0
	for index: int in range(life.village.house_count()):
		var door: Vector2i = life.village.house_door(index)
		assert_true(door.x >= 0 and door.y >= 0, "la casa %d ha una porta" % index)
		assert_true(life.is_door(door.x, door.y), "la porta della casa %d è segnata" % index)
		assert_true(reachable.has(door), "la porta della casa %d si raggiunge dalla piazza" % index)
		doors += 1
	if life.village.warehouse_door.x >= 0:
		assert_true(reachable.has(life.village.warehouse_door),
				"la porta del magazzino si raggiunge dalla piazza")
		doors += 1
	assert_eq(doors, life.village.house_count() + 1, "tutte le porte controllate")
	# Nessuno chiuso dentro: ogni persona viva sta su una casella calpestabile.
	for id: int in life.alive_ids():
		assert_true(life._walkable(int(life.population.pos_x[id]),
				int(life.population.pos_y[id])), "la persona %d sta su una casella libera" % id)
	# Le strade: caselle calpestabili, collegate alla piazza e non sulle strutture.
	assert_true(life.road_cells().size() > 0, "il villaggio ha delle strade")
	for cell: Vector2i in life.road_cells():
		assert_true(life.is_road(cell.x, cell.y), "la casella %s è strada" % str(cell))
		assert_true(life._walkable(cell.x, cell.y), "la strada %s si calpesta" % str(cell))
		assert_false(life.is_structure(cell.x, cell.y), "la strada %s non è una casa" % str(cell))
	assert_true(reachable.has(life.village.plaza), "la piazza è calpestabile")

## Caselle calpestabili raggiungibili a piedi dalla piazza (visita in ampiezza).
func _reachable_from_plaza(life: LifeSystem) -> Dictionary:
	var seen: Dictionary = {}
	var plaza: Vector2i = life.village.plaza
	if not life._walkable(plaza.x, plaza.y):
		return seen
	var queue: Array[Vector2i] = [plaza]
	seen[plaza] = true
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for offset: Vector2i in NEIGHBOURS:
			var next: Vector2i = cell + offset
			if seen.has(next) or not life._walkable(next.x, next.y):
				continue
			seen[next] = true
			queue.append(next)
	return seen

## Criterio 3: «a casa» porta alla porta e mette `indoors`; svegliandosi si esce.
func test_sleeping_at_home_sets_indoors_and_wakes_up() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var person: int = -1
	for id: int in life.alive_ids():
		var house: int = int(life.population.house[id])
		if house >= 0 and life._walkable(life.village.house_door(house).x,
				life.village.house_door(house).y):
			person = id
			break
	assert_true(person >= 0, "c'è una persona con una casa e la porta libera")
	if person < 0:
		return
	var door: Vector2i = life.village.house_door(int(life.population.house[person]))
	life.population.hunger[person] = 1.0
	life.population.energy[person] = 0.2
	assert_true(life._set_goal(person, LifePopulation.ACTION_SLEEP, door.x, door.y),
			"la porta di casa è raggiungibile")
	var arrived: bool = false
	for _tick: int in range(life.population.path[person].size() + 2):
		world.step()
		if int(life.population.pos_x[person]) == door.x \
				and int(life.population.pos_y[person]) == door.y:
			arrived = true
			break
	assert_true(arrived, "la persona arriva alla porta")
	assert_true(life.indoors(person), "arrivata alla porta la persona è «dentro»")
	assert_true(bool(life.person_info(person)["indoors"]), "e la scheda lo dice")
	# Col sonno pieno e di giorno ci si sveglia: si esce di casa.
	life.population.energy[person] = 1.0
	for _tick: int in range(4):
		world.step()
	assert_false(life.indoors(person), "svegliandosi la persona esce di casa")
	assert_false(bool(life.person_info(person)["indoors"]), "e la scheda torna a dire il vero")

## Criterio 4: un salvataggio vecchio (senza porte, tipi e strade) si carica e
## ottiene porte e strade, in modo deterministico.
func test_old_save_without_doors_gets_doors_and_roads() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	world.run(WorldClock.TICKS_PER_DAY * 30)
	var saved: Dictionary = world.to_dict()
	var village_state: Dictionary = {}
	var population_state: Dictionary = {}
	for entry: Variant in (saved["systems"] as Array):
		var record: Dictionary = entry
		if str(record.get("name", "")) != LifeSystem.SYSTEM_NAME:
			continue
		var state: Dictionary = record["state"]
		village_state = state["village"]
		population_state = state["population"]
	assert_false(village_state.is_empty(), "lo stato della vita è nel salvataggio")
	for key: String in ["house_type", "house_dir", "house_door_x", "house_door_y",
			"warehouse_door_x", "warehouse_door_y", "road_x", "road_y", "build_type",
			"build_dir", "build_door_x", "build_door_y"]:
		village_state.erase(key)
	population_state.erase("indoors")
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new()]
	var resumed: World = World.from_dict(saved, fresh)
	var life: LifeSystem = _life_of(resumed)
	resumed.step()
	assert_true(life.village.house_count() > 0, "le case ci sono ancora")
	for index: int in range(life.village.house_count()):
		var door: Vector2i = life.village.house_door(index)
		assert_true(door.x >= 0 and door.y >= 0, "la casa %d ha ritrovato la porta" % index)
		assert_true(life.is_door(door.x, door.y), "la porta della casa %d è segnata" % index)
		assert_true(life._walkable(door.x, door.y), "la porta della casa %d si calpesta" % index)
		assert_false(life.village.house_type_of(index).is_empty(),
				"la casa %d ha ritrovato il tipo" % index)
	assert_true(life.village.warehouse_door.x >= 0, "il magazzino ha ritrovato la porta")
	assert_true(life.road_cells().size() > 0, "le strade sono state ritracciate")
	assert_true(life.alive_count() > 0, "le persone sono ancora vive")
	resumed.run(WorldClock.TICKS_PER_DAY * 5)
	assert_true(life.alive_count() > 0, "il villaggio ripreso continua a vivere")

## Criterio 5: due corse uguali danno lo stesso mondo (case, porte, strade comprese).
func test_two_equal_runs_give_the_same_village() -> void:
	var first: World = _world_with_life(WORLD_SEED)
	first.run(DAYS_FOR_DETERMINISM * WorldClock.TICKS_PER_DAY)
	var second: World = _world_with_life(WORLD_SEED)
	second.run(DAYS_FOR_DETERMINISM * WorldClock.TICKS_PER_DAY)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi comandi: stesso mondo dopo %d giorni" % DAYS_FOR_DETERMINISM)
	var first_life: LifeSystem = _life_of(first)
	var second_life: LifeSystem = _life_of(second)
	assert_eq(first_life.village.to_dict(), second_life.village.to_dict(),
			"stesse case, stesse porte, stesse strade")
	assert_eq(first_life.population.to_dict(), second_life.population.to_dict(),
			"stesse persone, anche «dentro casa»")

## Il villaggio dei primi giorni non patisce la fame: a 12 giorni (seme 12345) il
## magazzino ha almeno 1600 di cibo, come prima delle case solide. È il numero
## con cui si controlla che la raccolta renda abbastanza.
func test_twelve_days_of_food_in_the_warehouse() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	world.run(WorldClock.TICKS_PER_DAY * 12)
	assert_true(life.village.stock >= 1600,
			"dopo 12 giorni il magazzino ha almeno 1600 di cibo (%d)" % life.village.stock)
	assert_eq(life.alive_count(), 24, "in dodici giorni non muore nessuno")
	assert_true(life.road_cells().size() > 0, "le strade ci sono già")

## Chi è dentro casa non si disegna per strada: il renderer legge il dato.
func test_people_indoors_are_not_drawn() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock)
	people.update_people(0.016)
	var alive: int = runner.life.alive_count()
	assert_eq(people.drawn_last_frame, alive, "all'inizio sono tutti fuori")
	var person: int = runner.life.alive_ids()[0]
	runner.life.population.indoors[person] = 1
	people.update_people(0.016)
	assert_eq(people.drawn_last_frame, alive - 1, "chi è in casa non si vede per strada")
	runner.life.population.indoors[person] = 0
	people.update_people(0.016)
	assert_eq(people.drawn_last_frame, alive, "uscito di casa torna a vedersi")
	people.free()
	runner.free()