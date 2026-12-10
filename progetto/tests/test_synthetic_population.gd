# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del carico sintetico del banco di prova: determinismo, movimento reale,
## confini della mappa, bisogni in 0..1, salvataggio e ripresa.
##
## Nota sul metodo: gli abitanti con indice `i` decidono ai tick con
## (i + tick) % 6 == 0, quindi i test che devono osservare un abitante senza
## che una nuova decisione gli cambi l'obiettivo usano l'indice 1 e i tick 0..4.

const WORLD_SEED: int = 4242
const OTHER_SEED: int = 99
const AGENTS: int = 50
const TICKS: int = 144
const HALF_TICKS: int = 72
const LONG_RUN_TICKS: int = 300
## Indice dell'abitante che non decide nei tick 0..4.
const QUIET_AGENT: int = 1
## Hash del mondo di riferimento (50 abitanti, 144 tick).
const GOLDEN_HASH: int = 1375869623

func _build_world(seed_value: int) -> World:
	var world: World = World.new(seed_value)
	var population: SyntheticPopulation = SyntheticPopulation.new()
	world.add_system(population)
	population.populate(world, AGENTS)
	return world

func _population_of(world: World) -> SyntheticPopulation:
	return world.systems[0] as SyntheticPopulation

## Mondo con pochi abitanti, per pilotare a mano i singoli abitanti.
func _build_small_world(count: int) -> World:
	var world: World = World.new(WORLD_SEED)
	var population: SyntheticPopulation = SyntheticPopulation.new()
	world.add_system(population)
	population.populate(world, count)
	return world

func _moved_count(world: World, start_x: PackedInt32Array, start_y: PackedInt32Array) -> int:
	var population: SyntheticPopulation = _population_of(world)
	var moved: int = 0
	for index: int in range(population.agent_count()):
		if population.pos_x[index] != start_x[index] or population.pos_y[index] != start_y[index]:
			moved += 1
	return moved

func _first_point_of_type(population: SyntheticPopulation, type_id: int) -> int:
	for point: int in range(population.resource_type.size()):
		if population.resource_type[point] == type_id:
			return point
	return -1

func test_same_seed_same_hash() -> void:
	var first: World = _build_world(WORLD_SEED)
	var second: World = _build_world(WORLD_SEED)
	first.run(TICKS)
	second.run(TICKS)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi tick devono dare lo stesso stato")
	assert_ne(first.state_hash(), _build_world(OTHER_SEED).state_hash(),
			"semi diversi devono dare stati diversi")
	# Valore fissato: dimostra che il risultato è lo stesso anche fra esecuzioni
	# diverse, non solo dentro la stessa partita.
	assert_eq(first.state_hash(), GOLDEN_HASH, "hash di riferimento del carico sintetico")

func test_save_and_resume_matches_uninterrupted() -> void:
	var reference: World = _build_world(WORLD_SEED)
	var interrupted: World = _build_world(WORLD_SEED)
	reference.run(HALF_TICKS)
	interrupted.run(HALF_TICKS)
	var saved: Dictionary = interrupted.to_dict()
	var fresh_systems: Array[SimSystem] = [SyntheticPopulation.new()]
	var resumed: World = World.from_dict(saved, fresh_systems)
	assert_eq(resumed.clock.tick, interrupted.clock.tick, "orologio ripristinato")
	assert_eq(resumed.state_hash(), interrupted.state_hash(), "stato ripristinato identico")
	reference.run(TICKS - HALF_TICKS)
	resumed.run(TICKS - HALF_TICKS)
	assert_eq(resumed.state_hash(), reference.state_hash(),
			"salvataggio e ripresa non cambiano il mondo")

func test_population_moves_and_stays_inside_map() -> void:
	var world: World = _build_world(WORLD_SEED)
	var population: SyntheticPopulation = _population_of(world)
	assert_eq(population.agent_count(), AGENTS, "una voce per abitante")
	var start_x: PackedInt32Array = population.pos_x.duplicate()
	var start_y: PackedInt32Array = population.pos_y.duplicate()
	world.run(TICKS)
	assert_eq(world.clock.tick, TICKS, "tick percorsi")
	assert_true(_moved_count(world, start_x, start_y) > 0,
			"dopo %d tick almeno un abitante deve aver cambiato posizione" % TICKS)
	var with_target: int = 0
	for index: int in range(population.agent_count()):
		assert_true(population.pos_x[index] >= 0 and population.pos_x[index] < SyntheticPopulation.MAP_SIZE,
				"x dentro la mappa all'indice %d" % index)
		assert_true(population.pos_y[index] >= 0 and population.pos_y[index] < SyntheticPopulation.MAP_SIZE,
				"y dentro la mappa all'indice %d" % index)
		if population.target_x[index] >= 0:
			with_target += 1
			assert_true(population.target_x[index] < SyntheticPopulation.MAP_SIZE,
					"obiettivo x dentro la mappa all'indice %d" % index)
			assert_true(population.target_y[index] >= 0
					and population.target_y[index] < SyntheticPopulation.MAP_SIZE,
					"obiettivo y dentro la mappa all'indice %d" % index)
			assert_ne(population.action[index], SyntheticPopulation.ACTION_NONE,
					"chi ha un obiettivo deve avere un'azione all'indice %d" % index)
		else:
			assert_true(population.target_y[index] == -1,
					"obiettivo x e y devono cadere insieme all'indice %d" % index)
			assert_eq(population.action[index], SyntheticPopulation.ACTION_NONE,
					"chi non ha obiettivo non deve avere un'azione all'indice %d" % index)
	assert_true(with_target > 0, "qualche abitante deve aver scelto un obiettivo")
	for index: int in range(population.age_ticks.size()):
		assert_eq(population.age_ticks[index], TICKS, "età avanzata di un tick per tick")

func test_needs_stay_within_bounds() -> void:
	var world: World = _build_world(WORLD_SEED)
	var population: SyntheticPopulation = _population_of(world)
	world.run(LONG_RUN_TICKS)
	for index: int in range(population.agent_count()):
		var hunger: float = population.hunger[index]
		var energy: float = population.energy[index]
		var social: float = population.social[index]
		assert_true(hunger >= 0.0 and hunger <= 1.0, "fame in 0..1 all'indice %d: %f" % [index, hunger])
		assert_true(energy >= 0.0 and energy <= 1.0, "energia in 0..1 all'indice %d: %f" % [index, energy])
		assert_true(social >= 0.0 and social <= 1.0, "socialità in 0..1 all'indice %d: %f" % [index, social])

func test_needs_decline_with_different_rates() -> void:
	var world: World = _build_small_world(SyntheticPopulation.DECISION_PERIOD_TICKS)
	var population: SyntheticPopulation = _population_of(world)
	population.target_x[QUIET_AGENT] = -1
	population.target_y[QUIET_AGENT] = -1
	population.action[QUIET_AGENT] = SyntheticPopulation.ACTION_NONE
	population.hunger[QUIET_AGENT] = 0.5
	population.energy[QUIET_AGENT] = 0.6
	population.social[QUIET_AGENT] = 0.7
	world.step()
	var hunger_drop: float = 0.5 - population.hunger[QUIET_AGENT]
	var energy_drop: float = 0.6 - population.energy[QUIET_AGENT]
	var social_drop: float = 0.7 - population.social[QUIET_AGENT]
	assert_true(hunger_drop > 0.0, "senza obiettivo la fame cala: %f" % hunger_drop)
	assert_true(energy_drop > 0.0, "senza obiettivo l'energia cala: %f" % energy_drop)
	assert_true(social_drop > 0.0, "senza obiettivo la socialità cala: %f" % social_drop)
	assert_true(absf(hunger_drop - energy_drop) > 0.0, "fame ed energia calano a velocità diverse")
	assert_true(absf(energy_drop - social_drop) > 0.0, "energia e socialità calano a velocità diverse")
	assert_eq(population.age_ticks[QUIET_AGENT], 1, "un tick di età")

func test_one_step_per_tick_first_x_then_y() -> void:
	var world: World = _build_small_world(SyntheticPopulation.DECISION_PERIOD_TICKS)
	var population: SyntheticPopulation = _population_of(world)
	population.pos_x[QUIET_AGENT] = 10
	population.pos_y[QUIET_AGENT] = 10
	population.target_x[QUIET_AGENT] = 20
	population.target_y[QUIET_AGENT] = 30
	population.action[QUIET_AGENT] = SyntheticPopulation.ACTION_WANDER
	world.step()
	assert_eq(population.pos_x[QUIET_AGENT], 11, "prima x: una sola casella")
	assert_eq(population.pos_y[QUIET_AGENT], 10, "y ferma finché x non è arrivata")
	population.pos_x[QUIET_AGENT] = 20
	world.step()
	assert_eq(population.pos_x[QUIET_AGENT], 20, "x già sull'obiettivo")
	assert_eq(population.pos_y[QUIET_AGENT], 11, "poi y, una sola casella")

func test_arriving_on_resource_raises_need() -> void:
	var world: World = _build_small_world(SyntheticPopulation.DECISION_PERIOD_TICKS)
	var population: SyntheticPopulation = _population_of(world)
	var food_point: int = _first_point_of_type(population, SyntheticPopulation.RESOURCE_FOOD)
	assert_true(food_point >= 0, "esiste almeno un punto cibo")
	population.pos_x[QUIET_AGENT] = population.resource_x[food_point]
	population.pos_y[QUIET_AGENT] = population.resource_y[food_point]
	population.target_x[QUIET_AGENT] = population.resource_x[food_point]
	population.target_y[QUIET_AGENT] = population.resource_y[food_point]
	population.action[QUIET_AGENT] = SyntheticPopulation.ACTION_EAT
	population.hunger[QUIET_AGENT] = 0.25
	world.run(3)
	assert_true(population.hunger[QUIET_AGENT] > 0.25,
			"sul punto cibo la sazietà deve risalire: %f" % population.hunger[QUIET_AGENT])

func test_decisions_happen_once_per_hour_per_agent() -> void:
	var world: World = World.new(WORLD_SEED)
	var population: SyntheticPopulation = SyntheticPopulation.new()
	world.add_system(population)
	population.populate(world, SyntheticPopulation.DECISION_PERIOD_TICKS)
	# Un solo tick: decidono solo gli abitanti con (indice + tick) % 6 == 0.
	world.step()
	var decided: int = 0
	for index: int in range(population.agent_count()):
		if population.target_x[index] >= 0:
			decided += 1
	assert_eq(decided, 1, "a ogni tick decide una persona su sei")
	world.run(SyntheticPopulation.DECISION_PERIOD_TICKS - 1)
	var all_decided: int = 0
	for index: int in range(population.agent_count()):
		if population.target_x[index] >= 0:
			all_decided += 1
	assert_eq(all_decided, population.agent_count(), "in un'ora di gioco hanno deciso tutti")

func test_resource_points_shape() -> void:
	assert_eq(SyntheticPopulation.FOOD_POINTS + SyntheticPopulation.REST_POINTS
			+ SyntheticPopulation.PLAZA_POINTS, SyntheticPopulation.RESOURCE_POINTS,
			"i tre tipi coprono tutti i 64 punti")
	var world: World = _build_world(WORLD_SEED)
	var population: SyntheticPopulation = _population_of(world)
	assert_eq(population.resource_x.size(), SyntheticPopulation.RESOURCE_POINTS, "punti risorsa generati")
	assert_eq(population.resource_y.size(), SyntheticPopulation.RESOURCE_POINTS, "y dei punti risorsa")
	assert_eq(population.resource_type.size(), SyntheticPopulation.RESOURCE_POINTS, "tipi dei punti risorsa")
	var per_type: PackedInt32Array = PackedInt32Array()
	per_type.resize(SyntheticPopulation.RESOURCE_TYPE_COUNT)
	for point: int in range(population.resource_x.size()):
		assert_true(population.resource_x[point] >= 0
				and population.resource_x[point] < SyntheticPopulation.MAP_SIZE,
				"punto x %d dentro la mappa" % point)
		assert_true(population.resource_y[point] >= 0
				and population.resource_y[point] < SyntheticPopulation.MAP_SIZE,
				"punto y %d dentro la mappa" % point)
		per_type[population.resource_type[point]] += 1
	assert_eq(per_type[SyntheticPopulation.RESOURCE_FOOD], SyntheticPopulation.FOOD_POINTS, "punti cibo")
	assert_eq(per_type[SyntheticPopulation.RESOURCE_REST], SyntheticPopulation.REST_POINTS, "punti riposo")
	assert_eq(per_type[SyntheticPopulation.RESOURCE_PLAZA], SyntheticPopulation.PLAZA_POINTS, "punti piazza")

func test_populate_is_deterministic() -> void:
	var first_population: SyntheticPopulation = _population_of(_build_world(WORLD_SEED))
	var second_population: SyntheticPopulation = _population_of(_build_world(WORLD_SEED))
	assert_eq(first_population.pos_x, second_population.pos_x, "posizioni casuali ripetibili")
	assert_eq(first_population.pos_y, second_population.pos_y, "posizioni casuali ripetibili (y)")
	assert_eq(first_population.hunger, second_population.hunger, "bisogni iniziali ripetibili")
	assert_eq(first_population.resource_x, second_population.resource_x, "punti risorsa ripetibili")
	assert_eq(first_population.resource_type, second_population.resource_type, "tipi dei punti ripetibili")
	var other_population: SyntheticPopulation = _population_of(_build_world(OTHER_SEED))
	assert_ne(first_population.pos_x, other_population.pos_x,
			"il seme del mondo deve cambiare davvero le posizioni")

func test_reloaded_population_keeps_arrays() -> void:
	var world: World = _build_world(WORLD_SEED)
	world.run(HALF_TICKS)
	var population: SyntheticPopulation = _population_of(world)
	var saved: Dictionary = world.to_dict()
	var systems_state: Array = saved["systems"]
	var first_system: Dictionary = systems_state[0]
	var first_state: Dictionary = first_system["state"]
	var restored: SyntheticPopulation = SyntheticPopulation.new()
	restored.from_dict(first_state)
	assert_eq(restored.to_dict(), population.to_dict(), "to_dict/from_dict conservano tutto lo stato")
	assert_eq(restored.agent_count(), AGENTS, "abitanti ripristinati")
	assert_eq(restored.resource_x.size(), SyntheticPopulation.RESOURCE_POINTS, "punti risorsa ripristinati")
	assert_eq(restored.system_name, "synthetic_population", "nome del sistema")
