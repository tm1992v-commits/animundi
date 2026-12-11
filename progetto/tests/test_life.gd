# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «vita»: villaggio fondato su prato vicino all'acqua,
## popolazione iniziale coerente, determinismo, nessuno che cammina sull'acqua,
## nascite dopo cinque anni con genitori vivi, niente coppie fra parenti
## stretti, fame che consuma la salute, poteri divini, salvataggio e ricarica,
## e i dati dei due file JSON.

const WORLD_SEED: int = 12345
const OTHER_SEED: int = 987654
const LIFE_PARAMS_PATH: String = "res://data/life.json"
const NAMES_PARAMS_PATH: String = "res://data/names.json"
const DAYS_FOR_DETERMINISM: int = 30
const DAYS_FOR_WATER_CHECK: int = 10
const DAYS_FOR_FIVE_YEARS: int = WorldClock.DAYS_PER_YEAR * 5
const START_HOUR: int = 8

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

func _terrain_of(world: World) -> TerrainSystem:
	return world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

func test_same_seed_same_hash_after_thirty_days() -> void:
	var first: World = _world_with_life(WORLD_SEED)
	first.run(DAYS_FOR_DETERMINISM * WorldClock.TICKS_PER_DAY)
	var second: World = _world_with_life(WORLD_SEED)
	second.run(DAYS_FOR_DETERMINISM * WorldClock.TICKS_PER_DAY)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi comandi: stesso stato dopo %d giorni" % DAYS_FOR_DETERMINISM)
	assert_true(_life_of(first).alive_count() > 0, "dopo un mese il villaggio è vivo")
	assert_eq(_life_of(first).population.to_dict(), _life_of(second).population.to_dict(),
			"stesse persone, stessi bisogni, stesse posizioni")

func test_different_seed_different_village() -> void:
	var first: World = _world_with_life(WORLD_SEED)
	var second: World = _world_with_life(OTHER_SEED)
	var first_life: LifeSystem = _life_of(first)
	var second_life: LifeSystem = _life_of(second)
	assert_ne(first_life.population.to_dict(), second_life.population.to_dict(),
			"semi diversi, persone e nomi diversi")

func test_village_on_grass_near_water() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var water_radius: int = int(life.section("village")["water_radius"])
	assert_true(life.village.plaza.x >= 0, "la piazza esiste")
	assert_eq(map.get_biome(life.village.plaza.x, life.village.plaza.y), TerrainMap.BIOME_GRASS,
			"la piazza è su prato, non sull'acqua")
	assert_eq(map.get_biome(life.village.warehouse.x, life.village.warehouse.y),
			TerrainMap.BIOME_GRASS, "il magazzino è su prato")
	var houses: Array[Dictionary] = life.houses()
	assert_eq(houses.size(), int(life.section("village")["adult_pairs"]),
			"una casa per ogni coppia iniziale")
	for house: Dictionary in houses:
		assert_eq(map.get_biome(int(house["x"]), int(house["y"])), TerrainMap.BIOME_GRASS,
				"ogni casa è su prato")
	assert_true(_has_water_within(map, life.village.plaza, water_radius),
			"il villaggio è vicino all'acqua")
	var center: Vector2i = Vector2i(int(float(map.size) / 2.0), int(float(map.size) / 2.0))
	assert_eq(_nearest_grass_near_water(life, map, water_radius, center), life.village.plaza,
			"la piazza è il prato vicino all'acqua più vicino al centro della mappa")

## Vero se c'è acqua entro `radius` caselle (distanza di Manhattan).
func _has_water_within(map: TerrainMap, center: Vector2i, radius: int) -> bool:
	for y: int in range(maxi(0, center.y - radius), mini(map.size, center.y + radius + 1)):
		for x: int in range(maxi(0, center.x - radius), mini(map.size, center.x + radius + 1)):
			if absi(x - center.x) + absi(y - center.y) > radius:
				continue
			if map.get_biome(x, y) == TerrainMap.BIOME_WATER:
				return true
	return false

## Ricerca a mano della casella scelta per il villaggio, per confrontarla: solo
## prato calpestabile, con acqua entro il raggio, il più vicino al centro.
func _nearest_grass_near_water(life: LifeSystem, map: TerrainMap, radius: int,
		center: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_distance: int = map.size * map.size + 1
	for y: int in range(map.size):
		for x: int in range(map.size):
			if map.get_biome(x, y) != TerrainMap.BIOME_GRASS:
				continue
			if not life._walkable(x, y):
				continue
			if not _has_water_within(map, Vector2i(x, y), radius):
				continue
			var distance: int = absi(x - center.x) + absi(y - center.y)
			if distance < best_distance:
				best_distance = distance
				best = Vector2i(x, y)
	return best

func test_initial_population_is_twentyfour_with_coherent_parents() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var population: LifePopulation = life.population
	var village: Dictionary = life.section("village")
	assert_eq(population.count(), 24, "24 persone iniziali")
	assert_eq(life.alive_count(), 24, "tutte vive all'inizio")
	var adults: int = 0
	var children: int = 0
	for id: int in range(population.count()):
		var info: Dictionary = life.person_info(id)
		assert_true(bool(info["alive"]), "la persona %d è viva" % id)
		assert_eq(str(info["death_cause"]), "none", "nessuna causa di morte")
		var years: int = int(info["age_years"])
		assert_true(float(info["health"]) > 0.0, "salute positiva")
		if int(info["mother"]) < 0 and int(info["father"]) < 0:
			adults += 1
			assert_true(years >= int(village["adult_age_min"]) and years <= int(village["adult_age_max"]),
					"gli adulti fondatori hanno fra %d e %d anni (ne ha %d)"
					% [int(village["adult_age_min"]), int(village["adult_age_max"]), years])
			continue
		children += 1
		var mother: int = int(info["mother"])
		var father: int = int(info["father"])
		assert_true(mother >= 0 and father >= 0, "ogni figlio ha madre e padre")
		assert_true(population.is_alive(mother), "la madre del figlio %d è viva" % id)
		assert_true(population.is_alive(father), "il padre del figlio %d è vivo" % id)
		assert_eq(int(population.partner[mother]), father, "i genitori sono una coppia")
		assert_eq(population.house[id], population.house[mother],
				"il figlio %d abita con la madre" % id)
		assert_eq(population.surname[id], population.surname[father],
				"il figlio %d prende il cognome del padre" % id)
		assert_true(population.is_female(mother), "la madre è femmina")
		assert_true(not population.is_female(father), "il padre è maschio")
		assert_true(population.age_days(mother, world.clock.tick) - population.age_days(id, world.clock.tick)
				>= int(village["min_parent_age"]) * WorldClock.DAYS_PER_YEAR,
				"la madre è più grande del figlio di almeno %d anni" % int(village["min_parent_age"]))
		assert_true(years >= int(village["child_age_min"]) and years <= int(village["child_age_max"]),
				"i figli iniziali hanno fra %d e %d anni (ne ha %d)"
				% [int(village["child_age_min"]), int(village["child_age_max"]), years])
	assert_eq(adults, int(village["adult_pairs"]) * 2, "8 coppie di adulti")
	assert_eq(children, int(village["adult_pairs"]) * int(village["children_per_pair"]),
			"8 figli, uno per coppia")
	assert_eq(int(life.village_info()["population"]), 24, "village_info conta la popolazione")
	assert_true(int(life.village_info()["stock"]) > 0, "il magazzino nasce con una scorta")

func test_nobody_walks_on_water() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var wet: int = 0
	for _tick: int in range(DAYS_FOR_WATER_CHECK * WorldClock.TICKS_PER_DAY):
		world.step()
		for id: int in life.alive_ids():
			if map.get_biome(int(life.population.pos_x[id]), int(life.population.pos_y[id])) \
					== TerrainMap.BIOME_WATER:
				wet += 1
	assert_eq(wet, 0, "nessuno mette piede sull'acqua in %d giorni" % DAYS_FOR_WATER_CHECK)

func test_walkable_rule() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var water: Vector2i = _first_cell_with_biome(map, TerrainMap.BIOME_WATER)
	var grass: Vector2i = _first_cell_with_biome(map, TerrainMap.BIOME_GRASS)
	assert_true(water.x >= 0, "la mappa ha acqua")
	assert_true(grass.x >= 0, "la mappa ha prato")
	assert_false(life._walkable(water.x, water.y), "l'acqua non si calpesta")
	assert_true(life._walkable(grass.x, grass.y), "il prato si calpesta")
	assert_eq(life._search_food_from(-50, -50, -1), -1, "fuori mappa non si cerca cibo")
	assert_false(life._walkable(-1, 0), "fuori mappa non si cammina")
	assert_false(life._walkable(map.size, 0), "nemmeno oltre il bordo")

func _first_cell_with_biome(map: TerrainMap, biome_id: int) -> Vector2i:
	for y: int in range(map.size):
		for x: int in range(map.size):
			if map.get_biome(x, y) == biome_id:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func test_world_save_and_resume_keeps_the_village() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	world.run(WorldClock.TICKS_PER_DAY * 40)
	var saved: Dictionary = world.to_dict()
	var fresh_systems: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new()]
	var resumed: World = World.from_dict(saved, fresh_systems)
	var resumed_life: LifeSystem = _life_of(resumed)
	assert_eq(resumed.state_hash(), world.state_hash(), "il salvataggio torna identico")
	assert_eq(resumed_life.population.to_dict(), life.population.to_dict(), "stesse persone")
	assert_eq(resumed_life.village.to_dict(), life.village.to_dict(), "stesso villaggio")
	world.run(WorldClock.TICKS_PER_DAY * 10)
	resumed.run(WorldClock.TICKS_PER_DAY * 10)
	assert_eq(resumed.state_hash(), world.state_hash(),
			"dopo la ricarica il mondo continua esattamente allo stesso modo")

## Un obiettivo raggiungibile si raggiunge: da venti caselle calpestabili sparse
## nella terra del villaggio (sempre le stesse) una persona con obiettivo
## «magazzino» arriva in tanti tick quanti sono i passi del percorso, uno in più
## di margine. Il percorso deve partire da dove sta, passare solo su terra
## calpestabile e finire sul magazzino.
func test_goal_reachable_from_twenty_cells() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var map_size: int = _terrain_of(world).map.size
	var warehouse: Vector2i = life.village.warehouse_door
	var cells: Array[Vector2i] = _village_cells(life, map_size, warehouse, 20)
	assert_eq(cells.size(), 20, "venti caselle di prova nella terra del villaggio")
	var person: int = life.alive_ids()[0]
	for cell: Vector2i in cells:
		life.population.pos_x[person] = cell.x
		life.population.pos_y[person] = cell.y
		assert_true(life._set_goal(person, LifePopulation.ACTION_COLLECT,
				warehouse.x, warehouse.y),
				"il magazzino è raggiungibile da (%d, %d)" % [cell.x, cell.y])
		var route: PackedInt32Array = life.population.path[person]
		assert_true(route.size() > 0, "il percorso da (%d, %d) non è vuoto" % [cell.x, cell.y])
		assert_eq(_cell_of(route[0], map_size), cell,
				"il percorso parte da dove sta la persona")
		assert_eq(_cell_of(route[route.size() - 1], map_size), warehouse,
				"il percorso finisce sul magazzino")
		var previous: Vector2i = cell
		for index: int in range(1, route.size()):
			var step: Vector2i = _cell_of(route[index], map_size)
			assert_eq(absi(step.x - previous.x) + absi(step.y - previous.y), 1,
					"il passo %d del percorso è adiacente al precedente" % index)
			assert_true(life._walkable(step.x, step.y),
					"il passo %d del percorso è su terra calpestabile" % index)
			previous = step
		var arrived: bool = false
		for _tick: int in range(route.size() + 1):
			if int(life.population.pos_x[person]) == warehouse.x \
					and int(life.population.pos_y[person]) == warehouse.y:
				arrived = true
				break
			assert_true(life._follow_path(person),
					"un passo del percorso da (%d, %d) è possibile" % [cell.x, cell.y])
		assert_true(arrived, "da (%d, %d) si arriva al magazzino entro %d tick"
				% [cell.x, cell.y, route.size() + 1])
		life._clear_goal(person)

## Caselle calpestabili della terra del villaggio, prese a intervalli regolari
## nella mappa: sempre le stesse e sparse su tutta l'isola.
@warning_ignore("integer_division")
func _village_cells(life: LifeSystem, map_size: int, center: Vector2i,
		how_many: int) -> Array[Vector2i]:
	var component: int = life._component_at(center.x, center.y)
	var all: Array[Vector2i] = []
	for y: int in range(map_size):
		for x: int in range(map_size):
			if life._walkable(x, y) and life._component_at(x, y) == component:
				all.append(Vector2i(x, y))
	var chosen: Array[Vector2i] = []
	if all.is_empty():
		return chosen
	for index: int in range(how_many):
		chosen.append(all[index * all.size() / how_many])
	return chosen

## Casella (x, y) dell'indice salvato nei percorsi: y * lato mappa + x.
@warning_ignore("integer_division")
func _cell_of(index: int, map_size: int) -> Vector2i:
	var x: int = index % map_size
	return Vector2i(x, (index - x) / map_size)

## Nessuna morte per fame nei primi due anni, con la scorta di cibo sempre sopra
## cento: se qualcuno muore di fame col magazzino pieno, il movimento è rotto.
func test_no_hunger_deaths_in_the_first_two_years() -> void:
	for seed_value: int in [WORLD_SEED, 777, 2024]:
		var world: World = _world_with_life(seed_value)
		var life: LifeSystem = _life_of(world)
		var lowest_stock: int = life.village.stock
		world.run(WorldClock.TICKS_PER_DAY)
		for _day: int in range(2 * WorldClock.DAYS_PER_YEAR):
			world.run(WorldClock.TICKS_PER_DAY)
			lowest_stock = mini(lowest_stock, life.village.stock)
		assert_eq(int(life.stats()["deaths"]["hunger"]), 0,
				"nessuno muore di fame nei primi due anni (seme %d)" % seed_value)
		assert_true(lowest_stock > 100, "la scorta resta sopra cento (seme %d: minimo %d)"
				% [seed_value, lowest_stock])
		assert_true(life.alive_count() > 0, "il villaggio è vivo dopo due anni (seme %d)" % seed_value)

## Quante persone stanno a metà di un percorso.
func _mid_path_count(life: LifeSystem) -> int:
	var walking: int = 0
	for id: int in life.alive_ids():
		var step: int = int(life.population.path_step[id])
		if step > 0 and step < life.population.path[id].size():
			walking += 1
	return walking

## Salvare a metà percorso e ricaricare non cambia niente: i percorsi fanno parte
## dello stato, quindi i due mondi continuano identici per altri cinquecento tick.
func test_save_and_reload_mid_path_keeps_the_hash() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var saved_day: int = 0
	for day: int in range(1, 41):
		world.run(WorldClock.TICKS_PER_DAY)
		saved_day = day
		if _mid_path_count(life) > 0:
			break
	assert_true(_mid_path_count(life) > 0, "entro %d giorni qualcuno è a metà di un percorso"
			% saved_day)
	var saved: Dictionary = world.to_dict()
	var fresh_systems: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new()]
	var resumed: World = World.from_dict(saved, fresh_systems)
	assert_eq(resumed.state_hash(), world.state_hash(), "il salvataggio a metà percorso torna identico")
	assert_eq(_mid_path_count(_life_of(resumed)), _mid_path_count(life),
			"anche i percorsi sono nello stato salvato")
	world.run(500)
	resumed.run(500)
	assert_eq(resumed.state_hash(), world.state_hash(),
			"dopo altri cinquecento tick i due mondi coincidono ancora")

func test_five_years_births_ages_and_couples() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var population: LifePopulation = life.population
	world.run(DAYS_FOR_FIVE_YEARS * WorldClock.TICKS_PER_DAY)
	var births: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_BIRTH)
	assert_true(births.size() > 0, "dopo cinque anni è nato almeno un figlio")
	assert_eq(int(life.stats()["births"]), births.size(), "stats conta le nascite")
	var births_seen: int = 0
	for event: Dictionary in births:
		var child: int = int(event["subject"])
		assert_true(population.exists(child), "il neonato %d è nelle tabelle" % child)
		var data: Dictionary = event["data"]
		var mother: int = int(data["mother"])
		var father: int = int(data["father"])
		var born: int = int(event["tick"])
		assert_eq(int(population.birth_tick[child]), born, "il neonato nasce al tick dell'evento")
		assert_true(population.is_female(mother), "la madre è femmina")
		assert_true(int(population.partner[mother]) == father
				or (population.alive[father] == 0 and int(population.death_tick[father]) > born),
				"i genitori erano una coppia")
		assert_true(population.is_alive(mother) or int(population.death_tick[mother]) > born,
				"la madre era viva quando è nato")
		assert_true(population.is_alive(father) or int(population.death_tick[father]) > born,
				"il padre era vivo quando è nato")
		assert_eq(population.surname[child], population.surname[father],
				"il neonato prende il cognome del padre")
		assert_true(population.age_years(mother, born) >= int(life.section("birth")["min_age"]),
				"la madre aveva almeno l'età minima per avere figli")
		births_seen += 1
	assert_eq(births_seen, births.size(), "tutte le nascite controllate")
	var min_parent_age: int = int(life.section("village")["min_parent_age"])
	for id: int in life.alive_ids():
		var info: Dictionary = life.person_info(id)
		var years: int = int(info["age_years"])
		assert_true(years >= 0 and years < 120, "età credibile per la persona %d (%d)" % [id, years])
		assert_true(int(info["age_days"]) >= 0 and int(info["age_days"]) < WorldClock.DAYS_PER_YEAR,
				"i giorni dall'ultimo compleanno stanno dentro l'anno")
		var mother: int = int(info["mother"])
		if mother >= 0:
			assert_true(population.age_days(mother, world.clock.tick)
					- population.age_days(id, world.clock.tick)
					>= min_parent_age * WorldClock.DAYS_PER_YEAR,
					"la madre è più grande del figlio %d di almeno %d anni" % [id, min_parent_age])
		var partner: int = int(info["partner"])
		if partner >= 0:
			assert_eq(int(population.partner[partner]), id, "la coppia è reciproca")
			assert_false(population.is_close_relative(id, partner),
					"nessuna coppia fra parenti stretti (%d e %d)" % [id, partner])
			assert_ne(int(population.sex[id]), int(population.sex[partner]),
					"la coppia è di sesso diverso")
			assert_eq(population.house[id], population.house[partner],
					"i due partner vivono nella stessa casa")

func test_hunger_zero_reduces_health() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var person: int = life.alive_ids()[0]
	var before: float = float(life.person_info(person)["health"])
	# Fame a zero e nessun modo di mangiare: si consuma la salute.
	life.population.hunger[person] = 0.0
	world.step()
	assert_true(float(life.person_info(person)["health"]) < before,
			"con la fame a zero la salute scende già dopo un tick")
	var health_drop: float = float(life.section("health")["drop_per_tick"])
	assert_true(is_equal_approx(before - float(life.person_info(person)["health"]), health_drop),
			"il calo di salute è quello scritto nei dati")
	var days_to_die: int = int(ceil(1.0 / health_drop)) + WorldClock.TICKS_PER_DAY
	for _tick: int in range(days_to_die):
		life.population.hunger[person] = 0.0
		life.population.energy[person] = 1.0
		world.step()
		if not life.population.is_alive(person):
			break
	assert_true(not life.population.is_alive(person), "chi resta senza cibo finisce per morire di fame")
	assert_eq(int(life.population.death_cause[person]), LifePopulation.CAUSE_HUNGER,
			"la causa della morte è la fame")
	assert_true(int(life.stats()["deaths"]["hunger"]) >= 1, "stats conta la morte per fame")

func test_divine_commands_work_and_are_recorded() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var person: int = life.alive_ids()[0]
	world.run(WorldClock.TICKS_PER_DAY)
	# Guarisci
	life.population.health[person] = 0.3
	life.population.hunger[person] = 0.1
	var heal_id: int = world.commands.push(LifeSystem.COMMAND_HEAL, {"id": person}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_applied").size(), 1, "il comando di guarigione è accettato")
	var heals: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL)
	assert_eq(heals.size(), 1, "un evento divine_heal")
	assert_eq(int(heals[0]["subject"]), person, "l'evento riguarda la persona curata")
	assert_eq(int(heals[0]["data"]["command_id"]), heal_id, "l'evento porta l'id del comando")
	assert_true(is_equal_approx(float(heals[0]["data"]["health_before"]), 0.3),
			"l'evento dice com'era la salute prima")
	var healed: Dictionary = life.person_info(person)
	assert_eq(float(healed["health"]), 1.0, "la salute torna al massimo")
	assert_true(float(healed["hunger"]) > 0.99, "la fame torna al massimo")
	assert_true(float(healed["energy"]) > 0.99, "l'energia torna al massimo")
	assert_true(float(healed["social"]) > 0.99, "la voglia di stare insieme torna al massimo")
	# Ferisci
	var harm_id: int = world.commands.push(LifeSystem.COMMAND_HARM,
			{"id": person, "amount": 0.4}, world.clock.tick)
	world.step()
	var harms: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_HARM)
	assert_eq(harms.size(), 1, "un evento divine_harm")
	assert_eq(int(harms[0]["data"]["command_id"]), harm_id, "l'evento porta l'id del comando")
	assert_true(is_equal_approx(float(harms[0]["data"]["health_before"])
			- float(harms[0]["data"]["health_after"]), 0.4),
			"la ferita toglie esattamente la quantità chiesta")
	assert_true(float(life.person_info(person)["health"]) < 0.7, "la salute scende davvero")
	# Elimina
	var deaths_before: int = _events_of_type(world, LifeSystem.EVENT_DEATH).size()
	var kill_id: int = world.commands.push(LifeSystem.COMMAND_KILL, {"id": person}, world.clock.tick)
	world.step()
	assert_true(not life.population.is_alive(person), "il comando elimina la persona")
	assert_eq(int(life.population.death_cause[person]), LifePopulation.CAUSE_DIVINE,
			"la causa della morte è divina")
	var kills: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DIVINE_KILL)
	assert_eq(kills.size(), 1, "un evento divine_kill")
	assert_eq(int(kills[0]["data"]["command_id"]), kill_id, "l'evento porta l'id del comando")
	var deaths: Array[Dictionary] = _events_of_type(world, LifeSystem.EVENT_DEATH)
	assert_eq(deaths.size(), deaths_before + 1, "e anche l'evento di morte, per la biografia")
	assert_eq(str(deaths[deaths.size() - 1]["data"]["cause"]), "divine",
			"la morte è registrata come divina")
	assert_eq(int(deaths[deaths.size() - 1]["data"]["age_years"]),
			int(life.person_info(person)["age_years"]), "la morte porta l'età")
	# Comandi rifiutati: id sbagliati, quantità non positiva, persona già morta
	var rejected_before: int = _events_of_type(world, "command_rejected").size()
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": -1}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_HEAL, {"id": 9999}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_HEAL, {}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_HARM, {"id": person, "amount": 0.5}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_KILL, {"id": person}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_HARM, {"id": life.alive_ids()[0], "amount": 0.0},
			world.clock.tick)
	world.commands.push("comando_di_un_altro_blocco", {"id": 0}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_rejected").size(), rejected_before + 7,
			"tutti i comandi sbagliati sono rifiutati")
	assert_eq(_events_of_type(world, LifeSystem.EVENT_DIVINE_HEAL).size(), 1,
			"nessuna guarigione in più")
	assert_eq(_events_of_type(world, LifeSystem.EVENT_DIVINE_HARM).size(), 1,
			"nessuna ferita in più")
	assert_false(life.apply_command(world, {"type": "village_other", "args": {}}),
			"un comando non suo non viene applicato")

func test_houses_and_people_lookup() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var houses: Array[Dictionary] = life.houses()
	assert_eq(houses.size(), int(life.section("village")["adult_pairs"]), "otto case iniziali")
	var residents: int = 0
	for house: Dictionary in houses:
		var inhabitants: Array = house["inhabitants"]
		residents += inhabitants.size()
		for id: Variant in inhabitants:
			assert_eq(int(life.person_info(int(id))["house"]), int(house["index"]),
					"l'abitante %s abita nella casa %d" % [str(id), int(house["index"])])
	assert_eq(residents, life.alive_count(), "tutti abitano in una casa")
	var person: int = life.alive_ids()[0]
	var info: Dictionary = life.person_info(person)
	assert_eq(life.person_at(int(info["x"]), int(info["y"])), person,
			"person_at trova chi sta sulla casella")
	assert_eq(life.person_at(-5, -5), -1, "fuori mappa non c'è nessuno")
	var nearest: int = life.nearest_person(int(info["x"]), int(info["y"]), 0)
	assert_true(nearest >= 0, "nearest_person a raggio zero trova chi sta lì")
	assert_eq(life.nearest_person(-100, -100, 3), -1, "lontano da tutti non c'è nessuno")
	assert_eq(life.person_info(-1), {}, "un id che non esiste non ha scheda")
	assert_eq(life.person_info(9999), {}, "nemmeno un id oltre la fine")

## Persone vive entro un raggio, in ordine di id: è la funzione con cui il blocco
## delle credenze trova i testimoni di un miracolo.
func test_people_within_radius_in_id_order() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	assert_true(ids.size() >= 4, "servono almeno quattro persone vive")
	if ids.size() < 4:
		return
	# Tutti fuori scena, poi quattro posizioni scelte a mano: nessuno che passi di
	# lì per caso può entrare nel raggio di prova.
	for id: int in ids:
		life.population.pos_x[id] = 5000
		life.population.pos_y[id] = 5000
		life.population.target_x[id] = -1
		life.population.target_y[id] = -1
	var center: Vector2i = life.village.plaza
	life.population.pos_x[ids[0]] = center.x
	life.population.pos_y[ids[0]] = center.y
	life.population.pos_x[ids[1]] = center.x + 3
	life.population.pos_y[ids[1]] = center.y
	life.population.pos_x[ids[2]] = center.x
	life.population.pos_y[ids[2]] = center.y - 4
	life.population.pos_x[ids[3]] = center.x + 6
	life.population.pos_y[ids[3]] = center.y
	assert_eq(life.people_within(center.x, center.y, 0), PackedInt32Array([ids[0]]),
			"raggio zero: solo chi sta sulla casella")
	assert_eq(life.people_within(center.x, center.y, 2), PackedInt32Array([ids[0]]),
			"raggio 2: la persona a tre caselle resta fuori")
	assert_eq(life.people_within(center.x, center.y, 3),
			PackedInt32Array([ids[0], ids[1]]), "raggio 3: entra quella a tre caselle")
	assert_eq(life.people_within(center.x, center.y, 4),
			PackedInt32Array([ids[0], ids[1], ids[2]]), "raggio 4: anche quella in alto")
	assert_eq(life.people_within(center.x, center.y, 5).size(), 3,
			"raggio 5: la persona a sei caselle è ancora fuori")
	assert_eq(life.people_within(center.x + 6, center.y, 6),
			PackedInt32Array([ids[0], ids[1], ids[3]]),
			"da un'altra casella cambia il gruppo, sempre in ordine di id")
	assert_eq(life.nearest_person(center.x, center.y, 6), ids[0],
			"la più vicina è la prima dell'elenco")
	assert_true(life.people_within(center.x, center.y, -1).is_empty(),
			"raggio negativo: nessuno")
	assert_true(life.people_within(-100, -100, 3).is_empty(), "lontano da tutti: nessuno")
	# I morti non sono persone presenti.
	life.population.set_dead(ids[3], 0, LifePopulation.CAUSE_OLD_AGE)
	assert_eq(life.people_within(center.x, center.y, 6),
			PackedInt32Array([ids[0], ids[1], ids[2]]), "un morto esce dall'elenco")
	# Gli altri venti, tutti fuori scena, si trovano solo dal loro angolo.
	var crowd: PackedInt32Array = life.people_within(5000, 5000, 0)
	assert_eq(crowd.size(), ids.size() - 4, "fuori scena ci sono tutti gli altri")
	for index: int in range(1, crowd.size()):
		assert_true(crowd[index - 1] < crowd[index], "l'elenco è in ordine crescente di id")

## Chi socializza ed è già arrivato sul posto è nell'elenco; chi è ancora in
## cammino, chi fa altro e chi è morto no. È la funzione con cui il blocco delle
## credenze fa raccontare i miracoli in piazza.
func test_socializing_ids_lists_only_those_arrived() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var ids: PackedInt32Array = life.alive_ids()
	assert_true(ids.size() >= 3, "servono almeno tre persone vive")
	if ids.size() < 3:
		return
	var plaza: Vector2i = life.village.plaza
	# Tutti fuori scena, senza azione: nessuno socializza.
	for id: int in ids:
		life.population.pos_x[id] = 5000
		life.population.pos_y[id] = 5000
		life.population.target_x[id] = -1
		life.population.target_y[id] = -1
		life.population.action[id] = LifePopulation.ACTION_NONE
	assert_true(life.socializing_ids().is_empty(), "senza azione nessuno socializza")
	# ids[0] è in cammino verso la piazza: non è ancora arrivato.
	life.population.pos_x[ids[0]] = plaza.x + 5
	life.population.pos_y[ids[0]] = plaza.y
	life.population.target_x[ids[0]] = plaza.x
	life.population.target_y[ids[0]] = plaza.y
	life.population.action[ids[0]] = LifePopulation.ACTION_SOCIALIZE
	assert_true(life.socializing_ids().is_empty(), "chi è in cammino non è nell'elenco")
	# ids[1] è arrivato in piazza e socializza; ids[2] fa altro.
	life.population.pos_x[ids[1]] = plaza.x
	life.population.pos_y[ids[1]] = plaza.y
	life.population.target_x[ids[1]] = plaza.x
	life.population.target_y[ids[1]] = plaza.y
	life.population.action[ids[1]] = LifePopulation.ACTION_SOCIALIZE
	life.population.pos_x[ids[2]] = plaza.x - 1
	life.population.pos_y[ids[2]] = plaza.y
	life.population.target_x[ids[2]] = plaza.x - 1
	life.population.target_y[ids[2]] = plaza.y
	life.population.action[ids[2]] = LifePopulation.ACTION_SLEEP
	assert_eq(life.socializing_ids(), PackedInt32Array([ids[1]]),
			"nell'elenco c'è solo chi socializza ed è arrivato")
	# Anche ids[0] arriva: l'elenco è in ordine crescente di id.
	life.population.pos_x[ids[0]] = plaza.x
	life.population.pos_y[ids[0]] = plaza.y
	assert_eq(life.socializing_ids(), PackedInt32Array([ids[0], ids[1]]),
			"due arrivati, in ordine crescente di id")
	# Un morto esce dall'elenco anche se l'azione è rimasta «socializza».
	life.population.set_dead(ids[0], 0, LifePopulation.CAUSE_OLD_AGE)
	assert_eq(life.socializing_ids(), PackedInt32Array([ids[1]]), "un morto non socializza")
	# Chi ha chiuso l'obiettivo (destinazione tolta) non è più in piazza a parlare.
	life.population.target_x[ids[1]] = -1
	life.population.target_y[ids[1]] = -1
	assert_true(life.socializing_ids().is_empty(), "senza destinazione non si racconta niente")

func test_close_relations() -> void:
	var population: LifePopulation = LifePopulation.new()
	var grandpa: int = population.add_person("A", "S", LifePopulation.SEX_MALE, 0, -1, -1, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var grandma: int = population.add_person("B", "S", LifePopulation.SEX_FEMALE, 0, -1, -1, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var father: int = population.add_person("C", "S", LifePopulation.SEX_MALE, 0, grandma, grandpa, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var uncle: int = population.add_person("D", "S", LifePopulation.SEX_MALE, 0, grandma, grandpa, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var mother: int = population.add_person("E", "T", LifePopulation.SEX_FEMALE, 0, -1, -1, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var child: int = population.add_person("F", "S", LifePopulation.SEX_FEMALE, 0, mother, father, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var cousin: int = population.add_person("G", "S", LifePopulation.SEX_MALE, 0, -1, uncle, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var half_brother: int = population.add_person("H", "T", LifePopulation.SEX_MALE, 0, mother, -1, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	var stranger: int = population.add_person("I", "U", LifePopulation.SEX_MALE, 0, -1, -1, 0, 0, 0, 1.0, 1.0, 1.0, 0.5, 0.5, 0.5)
	assert_true(population.is_close_relative(father, child), "padre e figlia sono parenti stretti")
	assert_true(population.is_close_relative(mother, child), "madre e figlia sono parenti stretti")
	assert_true(population.is_close_relative(uncle, child), "zio e nipote sono parenti stretti")
	assert_true(population.is_close_relative(grandpa, child), "nonno e nipote sono parenti stretti")
	assert_true(population.is_close_relative(child, cousin), "i cugini primi sono parenti stretti")
	assert_true(population.is_close_relative(child, half_brother),
			"i fratellastri sono parenti stretti")
	assert_true(population.is_close_relative(father, uncle), "i fratelli sono parenti stretti")
	assert_false(population.is_close_relative(child, stranger), "due estranei non sono parenti")
	assert_false(population.is_close_relative(mother, father), "suoceri non sono parenti di sangue")
	assert_eq(population.children_of(father).size(), 1, "un solo figlio per il padre")
	assert_eq(population.siblings_of(child).size(), 1, "una sola sorellastra per la bambina")
	assert_eq(population.siblings_of(child)[0], half_brother, "ed è il fratellastro")
	assert_false(population.is_close_relative(-1, 0), "un id che non esiste non è parente di nessuno")

func test_life_json_matches_defaults() -> void:
	var loaded: Variant = _load_json(LIFE_PARAMS_PATH)
	assert_true(loaded is Dictionary, "data/life.json è un oggetto JSON")
	if not (loaded is Dictionary):
		return
	assert_true(_same_values(loaded, LifeSystem.DEFAULT_PARAMS),
			"i valori predefiniti nel codice devono restare uguali a data/life.json")
	assert_true(_same_values(LifeSystem.merged_params(loaded as Dictionary),
			LifeSystem.DEFAULT_PARAMS), "i parametri completi coincidono con i predefiniti")

func test_names_json_matches_defaults() -> void:
	var loaded: Variant = _load_json(NAMES_PARAMS_PATH)
	assert_true(loaded is Dictionary, "data/names.json è un oggetto JSON")
	if not (loaded is Dictionary):
		return
	var names: LifeNames = LifeNames.new()
	assert_true(_same_values(loaded, LifeNames.DEFAULT_PARAMS),
			"i valori predefiniti dei nomi devono restare uguali a data/names.json")
	var male_stream: RandomNumberGenerator = RandomNumberGenerator.new()
	male_stream.seed = 42
	var male: String = names.first_name(male_stream, false)
	var female_stream: RandomNumberGenerator = RandomNumberGenerator.new()
	female_stream.seed = 42
	var female: String = names.first_name(female_stream, true)
	var surname_stream: RandomNumberGenerator = RandomNumberGenerator.new()
	surname_stream.seed = 42
	var surname: String = names.surname(surname_stream)
	assert_true(not male.is_empty(), "il nome maschile non è vuoto")
	assert_true(not female.is_empty(), "il nome femminile non è vuoto")
	assert_true(not surname.is_empty(), "il cognome non è vuoto")
	male_stream.seed = 42
	assert_eq(names.first_name(male_stream, false), male, "stesso seme, stesso nome maschile")
	female_stream.seed = 42
	assert_eq(names.first_name(female_stream, true), female, "stesso seme, stesso nome femminile")
	surname_stream.seed = 42
	assert_eq(names.surname(surname_stream), surname, "stesso seme, stesso cognome")
	assert_true(not names.params.is_empty(), "i nomi hanno i loro parametri")

## Il comando `life_avoid_area` è accettato con argomenti giusti (e li
## aggiorna), rifiutato con argomenti sbagliati; `active: false` spegne l'area
## senza toglierla dall'elenco.
func test_avoid_area_command_accepts_and_rejects() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var plaza: Vector2i = life.village.plaza
	var applied_before: int = _events_of_type(world, "command_applied").size()
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 7, "x": plaza.x + 3, "y": plaza.y, "radius": 2, "active": true},
			world.clock.tick)
	world.step()
	var areas: Array[Dictionary] = life.avoid_areas()
	assert_eq(areas.size(), 1, "il comando valido aggiunge un'area")
	if not areas.is_empty():
		assert_eq(int(areas[0]["area"]), 7, "con l'id del luogo")
		assert_eq(Vector2i(int(areas[0]["x"]), int(areas[0]["y"])),
				Vector2i(plaza.x + 3, plaza.y), "il centro chiesto")
		assert_eq(int(areas[0]["radius"]), 2, "il raggio chiesto")
		assert_true(bool(areas[0]["active"]), "e attiva")
	assert_eq(_events_of_type(world, "command_applied").size(), applied_before + 1,
			"un solo comando accettato")
	var rejected_before: int = _events_of_type(world, "command_rejected").size()
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "y": plaza.y, "radius": 1, "active": true}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "x": "a", "y": plaza.y, "radius": 1, "active": true}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "x": plaza.x, "y": plaza.y, "radius": -1, "active": true}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": -1, "x": plaza.x, "y": plaza.y, "radius": 1, "active": true}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "x": plaza.x, "y": plaza.y, "radius": 1, "active": "sì"}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "x": -5, "y": plaza.y, "radius": 1, "active": true}, world.clock.tick)
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 2, "x": plaza.x, "y": 9999, "radius": 1, "active": true}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_rejected").size(), rejected_before + 7,
			"sette comandi sbagliati vengono rifiutati")
	assert_eq(life.avoid_areas().size(), 1, "e non aggiungono aree")
	assert_false(life.apply_command(world, {"type": LifeSystem.COMMAND_AVOID_AREA, "args": {}}),
			"senza argomenti il comando è rifiutato")
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 7, "x": plaza.x + 3, "y": plaza.y, "radius": 2, "active": false},
			world.clock.tick)
	world.step()
	areas = life.avoid_areas()
	assert_eq(areas.size(), 1, "l'area spenta resta nell'elenco")
	if not areas.is_empty():
		assert_false(bool(areas[0]["active"]), "con active falso")
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 7, "x": plaza.x + 3, "y": plaza.y, "radius": 2, "active": true},
			world.clock.tick)
	world.step()
	assert_true(bool(life.avoid_areas()[0]["active"]), "e si può riaccendere")

## Cerca un punto dove un'area non tocca nessuna casa ma è abbastanza vicina a
## una casa perché i gironzolii dei suoi abitanti ci finiscano dentro.
func _area_near_houses(life: LifeSystem) -> Vector2i:
	var houses: Array[Dictionary] = life.houses()
	var plaza: Vector2i = life.village.plaza
	for distance: int in range(1, 15):
		for dy: int in range(-distance, distance + 1):
			var dx_span: int = distance - absi(dy)
			for sx: int in [-1, 1]:
				var dx: int = dx_span * sx
				var cell: Vector2i = Vector2i(plaza.x + dx, plaza.y + dy)
				if not life._walkable(cell.x, cell.y):
					continue
				var nearest: int = 999
				var far_enough: bool = true
				for house: Dictionary in houses:
					var house_distance: int = absi(int(house["x"]) - cell.x) \
							+ absi(int(house["y"]) - cell.y)
					nearest = mini(nearest, house_distance)
					if house_distance < 5:
						far_enough = false
				if far_enough and nearest <= 6:
					return cell
	return Vector2i(-1, -1)

## Con un'area attiva, in trenta giorni di partita nessun gironzolio sceglie un
## punto dentro l'area (e nemmeno la funzione chiamata a mano).
func test_idle_targets_stay_out_of_active_areas() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var center: Vector2i = _area_near_houses(life)
	assert_true(center.x >= 0, "c'è un punto adatto vicino alle case")
	if center.x < 0:
		return
	var radius: int = 4
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 1, "x": center.x, "y": center.y, "radius": radius, "active": true},
			world.clock.tick)
	world.step()
	assert_true(bool(life.avoid_areas()[0]["active"]), "l'area è attiva")
	var idle_seen: int = 0
	var inside: int = 0
	for _day: int in range(30):
		for _tick: int in range(WorldClock.TICKS_PER_DAY):
			world.step()
			for id: int in life.alive_ids():
				if int(life.population.action[id]) != LifePopulation.ACTION_IDLE:
					continue
				var target_x: int = int(life.population.target_x[id])
				var target_y: int = int(life.population.target_y[id])
				if target_x < 0:
					continue
				idle_seen += 1
				if absi(target_x - center.x) + absi(target_y - center.y) <= radius:
					inside += 1
	assert_true(idle_seen > 0, "in trenta giorni qualcuno gironzola davvero")
	assert_eq(inside, 0, "nessun gironzolio sceglie un punto dentro l'area attiva")
	# La stessa cosa chiamando la funzione a mano, con una casa vicina al bordo
	# dell'area: i punti estratti dentro l'area tornano alla casa.
	var person: int = -1
	for id: int in life.alive_ids():
		var house_index: int = int(life.population.house[id])
		if house_index < 0:
			continue
		var home: Vector2i = life.village.house_position(house_index)
		var distance: int = absi(home.x - center.x) + absi(home.y - center.y)
		if distance >= 5 and distance <= 6:
			person = id
			break
	assert_true(person >= 0, "c'è una persona con la casa vicino all'area")
	if person >= 0:
		var home: Vector2i = life.village.house_position(int(life.population.house[person]))
		var stream: RandomNumberGenerator = RandomNumberGenerator.new()
		stream.seed = 4242
		var sampled_inside: int = 0
		for _try: int in range(200):
			var spot: Vector2i = life._idle_target(person, home.x, home.y, 20, stream)
			if absi(spot.x - center.x) + absi(spot.y - center.y) <= radius:
				sampled_inside += 1
		assert_eq(sampled_inside, 0, "nemmeno a mano il gironzolio entra nell'area")

## Il cibo dentro un'area si prende solo se non ce n'è un altro raggiungibile
## nella ricerca normale.
func test_food_inside_an_area_is_the_last_choice() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var nature: NatureSystem = world.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem
	var start: Vector2i = _food_corridor(life)
	assert_true(start.x >= 0, "c'è un tratto di terra per la prova")
	if start.x < 0:
		return
	nature._clear_plants()
	nature._add_plant(start.x + 2, start.y, 50)
	nature._add_plant(start.x + 5, start.y, 50)
	assert_eq(life._search_food_from(start.x, start.y, -1), 0,
			"senza aree si prende la pianta più vicina, quella dentro l'area futura")
	assert_true(life.apply_command(world, {
		"type": LifeSystem.COMMAND_AVOID_AREA,
		"args": {"area": 1, "x": start.x + 2, "y": start.y, "radius": 1, "active": true},
	}), "l'area si accende")
	assert_eq(life._search_food_from(start.x, start.y, -1), 1,
			"con l'area attiva si sceglie l'altra pianta raggiungibile")
	nature.plant_food[1] = 0
	assert_eq(life._search_food_from(start.x, start.y, -1), 0,
			"se l'altra non ha cibo si torna a quella dentro l'area")
	nature.plant_food[1] = 50
	assert_true(life.apply_command(world, {
		"type": LifeSystem.COMMAND_AVOID_AREA,
		"args": {"area": 1, "x": start.x + 2, "y": start.y, "radius": 1, "active": false},
	}), "l'area si spegne")
	assert_eq(life._search_food_from(start.x, start.y, -1), 0,
			"spenta l'area si torna alla pianta più vicina")

## Primo tratto di sei caselle calpestabili in fila sulla stessa isola, a portata
## di cammino dal magazzino.
func _food_corridor(life: LifeSystem) -> Vector2i:
	var map: TerrainMap = life._map
	if map == null:
		return Vector2i(-1, -1)
	for y: int in range(map.size):
		for x: int in range(map.size - 6):
			if not life._walkable(x, y):
				continue
			var start_ground: int = life._ground_at(x, y)
			if start_ground < 0 or start_ground > life._max_walk:
				continue
			var component: int = life._component_at(x, y)
			var good: bool = true
			for step: int in range(1, 7):
				if not life._walkable(x + step, y) \
						or life._component_at(x + step, y) != component:
					good = false
					break
				var ground: int = life._ground_at(x + step, y)
				if ground < 0 or ground > life._max_walk:
					good = false
					break
			if good:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## Le aree da evitare sono nello stato salvato e il mondo ripreso continua
## identico.
func test_avoid_areas_survive_save_and_resume() -> void:
	var world: World = _world_with_life(WORLD_SEED)
	var life: LifeSystem = _life_of(world)
	var plaza: Vector2i = life.village.plaza
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 3, "x": plaza.x + 4, "y": plaza.y - 2, "radius": 4, "active": true},
			world.clock.tick)
	world.step()
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA,
			{"area": 5, "x": plaza.x - 3, "y": plaza.y + 3, "radius": 2, "active": false},
			world.clock.tick)
	world.step()
	world.run(500)
	var saved_areas: Array[Dictionary] = life.avoid_areas()
	assert_eq(saved_areas.size(), 2, "due aree, una attiva e una no")
	var saved: Dictionary = world.to_dict()
	var fresh: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new()]
	var resumed: World = World.from_dict(saved, fresh)
	var resumed_life: LifeSystem = _life_of(resumed)
	assert_eq(resumed_life.avoid_areas(), saved_areas, "le aree sono nel salvataggio")
	assert_eq(resumed.state_hash(), world.state_hash(), "il salvataggio torna identico")
	world.run(500)
	resumed.run(500)
	assert_eq(resumed.state_hash(), world.state_hash(),
			"dopo la ricarica il mondo continua allo stesso modo")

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
		for i: int in range(expected_list.size()):
			if not _same_values(actual_list[i], expected_list[i]):
				return false
		return true
	if expected is int or expected is float:
		if not (actual is int or actual is float):
			return false
		return is_equal_approx(float(actual), float(expected))
	return actual == expected
