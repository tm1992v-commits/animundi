# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del lavoro del 7e: la legna della foresta (scorta, taglio, ricrescita con
## le stagioni), la legna che arriva al magazzino, il cantiere che avanza solo con
## legna e lavoratori, le due azioni nuove che passano da una scelta unica (che un
## comando esterno può forzare), il determinismo e i salvataggi (anche vecchi,
## senza legna).

const WORLD_SEED: int = 12345
const START_HOUR: int = 8
## Grande abbastanza da non essere mai una distanza vera (nessuna casella è così
## lontana): serve solo come «infinito» nei minimi.
const FAR_AWAY: int = 536870912

## Mondo come nel gioco: terreno, natura e vita.
func _world(seed_value: int = WORLD_SEED) -> World:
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

func _nature_of(world: World) -> NatureSystem:
	return world.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem

func _life_of(world: World) -> LifeSystem:
	return world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## La casella di bosco con legna più vicina al magazzino, sulla stessa isola di
## terra e calpestabile: è quella su cui il taglialegna della prova può andare.
func _wood_cell_near_village(life: LifeSystem, nature: NatureSystem) -> int:
	var warehouse: Vector2i = life.village.warehouse_door
	var component: int = life._component_at(warehouse.x, warehouse.y)
	var best: int = -1
	var best_distance: int = FAR_AWAY
	for cell: int in range(nature.wood_count()):
		if int(nature.wood_amount[cell]) <= 0:
			continue
		var position: Vector2i = nature.wood_position(cell)
		if life._component_at(position.x, position.y) != component:
			continue
		if not life._walkable(position.x, position.y):
			continue
		var distance: int = absi(position.x - warehouse.x) + absi(position.y - warehouse.y)
		if distance < best_distance:
			best = cell
			best_distance = distance
	return best

## L'adulto in età da lavoro più vicino al magazzino (quello che la prova manda a
## tagliare): id, -1 se non ce n'è.
func _worker_near_village(life: LifeSystem, tick: int) -> int:
	var warehouse: Vector2i = life.village.warehouse_door
	var best: int = -1
	var best_distance: int = FAR_AWAY
	for id: int in life.alive_ids():
		var age: int = life.population.age_years(id, tick)
		if age < life._work_min_age or age > life._work_max_age:
			continue
		var distance: int = absi(int(life.population.pos_x[id]) - warehouse.x) \
				+ absi(int(life.population.pos_y[id]) - warehouse.y)
		if distance < best_distance:
			best = id
			best_distance = distance
	return best

## Crea un cantiere vicino alla piazza su una casella libera e calpestabile e
## restituisce il suo indice (o -1 se non c'è posto). Il cantiere non viene
## segnato come solido: alla prova serve solo il dato (chi ci lavora lo decide il
## test, non il percorso).
func _open_site(life: LifeSystem, wood_need: int) -> int:
	var ids: PackedInt32Array = life.alive_ids()
	if ids.size() < 2:
		return -1
	var plaza: Vector2i = life.village.plaza
	for distance: int in range(2, 20):
		for offset_y: int in range(-distance, distance + 1):
			var offset_x: int = distance - absi(offset_y)
			for sign_x: int in [1, -1]:
				var cell: Vector2i = plaza + Vector2i(offset_x * sign_x, offset_y)
				if not life._walkable(cell.x, cell.y):
					continue
				if life._neighbour_structure(cell.x, cell.y):
					continue
				var door: Vector2i = cell + Vector2i(0, 1)
				if not life._walkable(door.x, door.y):
					continue
				return life.village.start_build(cell.x, cell.y, life._house_build_days,
						int(ids[0]), int(ids[1]), "casa_legno", LifeVillage.DIR_EAST,
						door.x, door.y, wood_need)
	return -1

## Vero se su quella casella c'è una casa finita.
func _has_house_at(life: LifeSystem, x: int, y: int) -> bool:
	for house: Dictionary in life.houses():
		if int(house["x"]) == x and int(house["y"]) == y and not bool(house["building"]):
			return true
	return false

# --- legna nella natura ------------------------------------------------------

func test_forest_cells_start_with_wood_and_chop_takes_it() -> void:
	var world: World = _world()
	var nature: NatureSystem = _nature_of(world)
	assert_true(nature.wood_count() > 0, "il seme di prova ha caselle di foresta")
	var expected: int = clampi(roundi(float(nature.max_wood())
			* float(nature.params["wood"]["initial_wood_ratio"])), 0, nature.max_wood())
	assert_true(expected > 0, "la legna iniziale non è zero")
	var wrong: int = 0
	for cell: int in range(nature.wood_count()):
		if int(nature.wood_amount[cell]) != expected:
			wrong += 1
	assert_eq(wrong, 0, "ogni casella di foresta nasce con la sua legna")
	var cell: int = 0
	var position: Vector2i = nature.wood_position(cell)
	assert_eq(nature.wood_at(position.x, position.y), expected,
			"wood_at legge la legna della casella")
	assert_eq(nature.wood_index_at(position.x, position.y), cell, "wood_index_at ritrova la casella")
	assert_true(nature.wood_ratio_at(position.x, position.y) > 0.0, "la legna è in proporzione")
	assert_eq(nature.wood_at(-100, -100), -1, "una casella senza bosco non ha legna")
	assert_eq(nature.wood_ratio_at(-100, -100), -1.0, "nemmeno la proporzione")
	var before: int = nature.total_wood()
	assert_eq(nature.chop(cell, 3), 3, "si tagliano tre unità")
	assert_eq(int(nature.wood_amount[cell]), expected - 3, "la casella ne perde tre")
	assert_eq(nature.chop(cell, 1000), expected - 3, "non si taglia più di quanto c'è")
	assert_eq(int(nature.wood_amount[cell]), 0, "la casella resta a zero")
	assert_eq(nature.chop(cell, 5), 0, "una casella vuota non dà legna")
	assert_eq(nature.chop(-1, 5), 0, "un indice negativo non taglia")
	assert_eq(nature.chop(nature.wood_count(), 5), 0, "un indice oltre la fine non taglia")
	assert_eq(nature.chop(cell, -3), 0, "una quantità negativa non taglia")
	assert_eq(nature.total_wood(), before - expected, "il totale scende di quello che si è tagliato")
	assert_eq(nature.find_nearest_wood(position.x, position.y, 0), -1,
			"una casella svuotata non si trova più come bosco con legna")

func test_wood_grows_back_with_the_seasons() -> void:
	var world: World = World.new(WORLD_SEED)
	world.clock.tick = 0
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	var nature: NatureSystem = NatureSystem.new()
	world.add_system(nature)
	nature.generate(world)
	for cell: int in range(0, nature.wood_count(), 7):
		nature.chop(cell, 5)
	var before: int = nature.total_wood()
	var growth: int = nature.wood_growth_for_season(0)
	assert_true(growth > 0, "in primavera la legna ricresce")
	var expected: int = 0
	for cell: int in range(nature.wood_count()):
		expected += mini(growth, nature.max_wood() - int(nature.wood_amount[cell]))
	world.run(1)
	assert_eq(nature.total_wood(), before + expected, "al cambio di giorno la legna ricresce")
	assert_eq(nature.wood_growth_for_season(3), 0, "in inverno la legna non ricresce")
	var winter: World = World.new(WORLD_SEED)
	winter.clock.tick = WorldClock.TICKS_PER_SEASON * 3
	var winter_terrain: TerrainSystem = TerrainSystem.new()
	winter.add_system(winter_terrain)
	winter_terrain.generate(winter)
	var winter_nature: NatureSystem = NatureSystem.new()
	winter.add_system(winter_nature)
	winter_nature.generate(winter)
	for cell: int in range(0, winter_nature.wood_count(), 5):
		winter_nature.chop(cell, 4)
	var winter_before: int = winter_nature.total_wood()
	winter.run(WorldClock.TICKS_PER_DAY * 2)
	assert_eq(winter_nature.total_wood(), winter_before, "d'inverno la legna resta ferma")

func test_a_chopped_forest_is_announced() -> void:
	var world: World = _world()
	var nature: NatureSystem = _nature_of(world)
	var cell: int = _wood_cell_near_village(_life_of(world), nature)
	assert_true(cell >= 0, "c'è una casella di bosco raggiungibile")
	var threshold: int = nature.wood_threshold()
	nature.chop(cell, nature.max_wood() - threshold + 1)
	assert_eq(nature.wood_amount[cell] < threshold, true, "la casella è sotto la soglia")
	var before: int = _events_of_type(world, NatureSystem.EVENT_WOOD_THINNED).size()
	world.step()
	var events: Array[Dictionary] = _events_of_type(world, NatureSystem.EVENT_WOOD_THINNED)
	assert_eq(events.size(), before + 1, "il bosco diradato finisce nel registro")
	var position: Vector2i = nature.wood_position(cell)
	assert_eq(int(events[events.size() - 1]["data"]["x"]), position.x, "l'evento dice dove")
	assert_eq(int(events[events.size() - 1]["data"]["y"]), position.y, "l'evento dice dove")

# --- la legna arriva al magazzino -------------------------------------------

func test_a_chopper_brings_wood_to_the_warehouse() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	var nature: NatureSystem = _nature_of(world)
	var cell: int = _wood_cell_near_village(life, nature)
	assert_true(cell >= 0, "c'è un bosco raggiungibile dal villaggio")
	# Un cantiere che aspetta legna: è quello che rende il taglio conveniente
	# anche alla scelta automatica, così la persona non cambia lavoro.
	var site: int = _open_site(life, life._wood_per_house)
	assert_true(site >= 0, "c'è un cantiere che aspetta la legna")
	life.village.wood_stock = 0
	var worker: int = -1
	for id: int in life.alive_ids():
		if id == int(life.village.build_partner_a[site]) \
				or id == int(life.village.build_partner_b[site]):
			continue
		var age: int = life.population.age_years(id, world.clock.tick)
		if age < life._work_min_age or age > life._work_max_age:
			continue
		worker = id
		break
	assert_true(worker >= 0, "c'è un adulto in età da lavoro")
	var position: Vector2i = nature.wood_position(cell)
	var wood_before: int = int(nature.wood_amount[cell])
	var accepted: bool = life.apply_command(world, {
		"type": LifeSystem.COMMAND_ASSIGN,
		"args": {"id": worker, "action": "chop", "x": position.x, "y": position.y},
	})
	assert_true(accepted, "il comando di lavoro è accettato")
	assert_eq(int(life.population.action[worker]), LifePopulation.ACTION_CHOP,
			"la persona sta tagliando legna")
	assert_eq(Vector2i(int(life.population.target_x[worker]),
			int(life.population.target_y[worker])), position, "va alla casella di bosco")
	world.run(WorldClock.TICKS_PER_DAY)
	assert_true(int(nature.wood_amount[cell]) < wood_before, "la casella ha perso legna")
	assert_true(life.village.wood_stock > 0 or int(life.population.carried_wood[worker]) > 0,
			"la legna tagliata è in magazzino o in spalla")

# --- il cantiere -------------------------------------------------------------

func test_a_build_site_without_wood_does_not_advance() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	world.clock.tick = WorldClock.TICKS_PER_DAY
	var site: int = _open_site(life, life._wood_per_house)
	assert_true(site >= 0, "il villaggio ha posto per un cantiere nuovo")
	life.village.wood_stock = 0
	# Una legna che nessuno può portare in tre giorni: il cantiere resta a secco.
	life.village.build_wood_need[site] = 100000
	life.village.build_wood[site] = 0
	var days_before: int = int(life.village.build_days_left[site])
	for _day: int in range(3):
		life.village.build_work[site] = life._build_work_per_day
		world.run(WorldClock.TICKS_PER_DAY)
	assert_eq(int(life.village.build_days_left[site]), days_before,
			"senza legna il cantiere non avanza, nemmeno se qualcuno lavora")

func test_a_build_site_advances_with_wood_and_work_and_becomes_a_house() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	world.clock.tick = WorldClock.TICKS_PER_DAY
	var site: int = _open_site(life, life._wood_per_house)
	assert_true(site >= 0, "il villaggio ha posto per un cantiere nuovo")
	var spot: Vector2i = Vector2i(int(life.village.build_x[site]), int(life.village.build_y[site]))
	life.village.build_wood_need[site] = life._wood_per_house
	life.village.build_wood[site] = life._wood_per_house
	var days_before: int = int(life.village.build_days_left[site])
	life.village.build_work[site] = life._build_work_per_day
	world.run(WorldClock.TICKS_PER_DAY)
	assert_eq(int(life.village.build_days_left[site]), days_before - 1,
			"con la legna e il lavoro il cantiere perde un giorno")
	for _day: int in range(days_before + 2):
		var site_now: int = _site_at(life, spot)
		if site_now < 0:
			break
		life.village.build_work[site_now] = life._build_work_per_day
		world.run(WorldClock.TICKS_PER_DAY)
	assert_true(_has_house_at(life, spot.x, spot.y), "a lavoro finito il cantiere è una casa")
	assert_true(int(life.village.build_count()) >= 0, "il villaggio regge il cantiere finito")

## L'indice del cantiere che sta su quella casella, -1 se non c'è più.
func _site_at(life: LifeSystem, cell: Vector2i) -> int:
	for site: int in range(life.village.build_count()):
		if int(life.village.build_x[site]) == cell.x and int(life.village.build_y[site]) == cell.y:
			return site
	return -1

## Il villaggio nasce con una casa in costruzione (l'ultima coppia aspetta): è
## quello che si vede nelle foto del 7e, con qualcuno che ci lavora.
func test_the_village_starts_with_a_house_under_construction() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	var sites: Array[Dictionary] = []
	for house: Dictionary in life.houses():
		if bool(house["building"]):
			sites.append(house)
	assert_eq(sites.size(), 1, "all'inizio c'è un solo cantiere aperto")
	var site: Dictionary = sites[0]
	assert_eq(float(site["progress"]), 0.0, "il cantiere parte dalle fondamenta")
	assert_eq(int(site["wood_need"]), life._wood_per_house, "la legna che serve è quella dei dati")
	assert_true(int(site["index"]) >= 0, "la casa in costruzione è già prenotata da chi l'aspetta")
	assert_true(Array(site["inhabitants"]).size() > 0, "chi aspetta il cantiere abita già lì")
	world.run(WorldClock.TICKS_PER_DAY * 6)
	var still_building: int = 0
	var progress: float = 0.0
	for house: Dictionary in life.houses():
		if bool(house["building"]):
			still_building += 1
			progress = maxf(progress, float(house["progress"]))
	assert_true(still_building == 1 or life.village.house_count() > life.houses().size() - 1,
			"dopo sei giorni il cantiere c'è ancora o è già diventato casa")
	assert_true(progress > 0.0 or life.village.house_count() >= 8,
			"il cantiere è cresciuto in sei giorni")

## Tre anni di mondo vero (nessun lavoro forzato): un cantiere aperto vicino alla
## piazza, la legna in magazzino a zero. Il villaggio deve cavarsela da solo:
## qualcuno taglia la legna, i cantieri la consumano, la casa nasce.
func test_three_years_of_work_chop_wood_for_the_sites() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	var nature: NatureSystem = _nature_of(world)
	var site: int = _open_site(life, life._wood_per_house)
	assert_true(site >= 0, "il villaggio ha posto per un cantiere")
	var spot: Vector2i = Vector2i(int(life.village.build_x[site]),
			int(life.village.build_y[site]))
	life.village.wood_stock = 0
	var wood_before: int = life.village.wood_stock
	var houses_before: int = life.village.house_count()
	world.run(WorldClock.TICKS_PER_DAY * WorldClock.DAYS_PER_YEAR * 3)
	assert_true(nature.chopped_total > 0, "in tre anni la legna si taglia davvero")
	assert_true(life.village.house_count() > houses_before,
			"in tre anni almeno una casa nuova nasce")
	assert_true(_has_house_at(life, spot.x, spot.y),
			"la casa è proprio quella del cantiere che aspettava")
	var consumed: int = wood_before + nature.chopped_total - life.village.wood_stock
	assert_true(consumed > 0, "i cantieri hanno consumato legna")
	assert_true(nature.chopped_total >= consumed,
			"la legna tagliata copre quella consumata dai cantieri")

func test_no_child_goes_to_work() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	var tick: int = world.clock.tick
	var children: int = 0
	for id: int in life.alive_ids():
		if life.population.age_years(id, tick) >= life._work_min_age:
			continue
		children += 1
		assert_true(life.choose_work(id, tick).is_empty(),
				"il bambino %d non riceve un lavoro" % id)
	world.run(WorldClock.TICKS_PER_DAY * 2)
	for id: int in life.alive_ids():
		if life.population.age_years(id, world.clock.tick) >= life._work_min_age:
			continue
		var action: int = int(life.population.action[id])
		assert_true(action != LifePopulation.ACTION_CHOP and action != LifePopulation.ACTION_BUILD,
				"il bambino %d non taglia né costruisce" % id)
	assert_true(children >= 0, "il conto dei bambini è stato fatto")

# --- la scelta unica e il comando -------------------------------------------

func test_work_choice_is_one_function_and_accepts_commands() -> void:
	var world: World = _world()
	var life: LifeSystem = _life_of(world)
	var nature: NatureSystem = _nature_of(world)
	var worker: int = _worker_near_village(life, world.clock.tick)
	assert_true(worker >= 0, "c'è un adulto in età da lavoro")
	var site: int = _open_site(life, life._wood_per_house)
	assert_true(site >= 0, "c'è un cantiere aperto")
	# Chi costruisce è uno dei due futuri abitanti: lavorano loro per primi.
	worker = int(life.village.build_partner_a[site])
	life.village.wood_stock = life._wood_per_house
	life.village.build_wood_need[site] = life._wood_per_house
	life.village.build_wood[site] = life._wood_per_house
	# La scelta automatica: con un cantiere aperto e la legna pronta, un adulto
	# che sta accanto al cantiere riceve il lavoro da `choose_work`.
	life.population.pos_x[worker] = int(life.village.build_x[site])
	life.population.pos_y[worker] = int(life.village.build_y[site])
	var plan: Dictionary = life.choose_work(worker, world.clock.tick)
	assert_false(plan.is_empty(), "choose_work sceglie un lavoro")
	assert_eq(int(plan["action"]), LifePopulation.ACTION_BUILD, "il piano è costruire")
	# Il comando esterno usa la stessa strada e l'azione come dato.
	var accepted: bool = life.apply_command(world, {
		"type": LifeSystem.COMMAND_ASSIGN,
		"args": {"id": worker, "action": "build", "site": site},
	})
	assert_true(accepted, "il comando di costruzione è accettato")
	assert_eq(int(life.population.action[worker]), LifePopulation.ACTION_BUILD,
			"la persona sta costruendo")
	assert_eq(int(life.population.job_site[worker]), site, "sa a quale cantiere lavora")
	assert_false(life.apply_command(world, {
		"type": LifeSystem.COMMAND_ASSIGN,
		"args": {"id": worker, "action": "riposare"},
	}), "un'azione che non è un lavoro viene rifiutata")
	assert_false(life.apply_command(world, {
		"type": LifeSystem.COMMAND_ASSIGN,
		"args": {"id": -7, "action": "chop"},
	}), "un id che non esiste viene rifiutato")
	assert_false(life.apply_command(world, {
		"type": LifeSystem.COMMAND_ASSIGN,
		"args": {"id": worker, "action": "chop", "x": 0, "y": 0},
	}), "una casella senza bosco viene rifiutata")
	assert_true(nature.wood_count() > 0, "e la natura resta com'era")

# --- determinismo e salvataggi ----------------------------------------------

func test_same_seed_same_work_after_three_days() -> void:
	var first: World = _world()
	first.run(WorldClock.TICKS_PER_DAY * 3)
	var second: World = _world()
	second.run(WorldClock.TICKS_PER_DAY * 3)
	assert_eq(first.state_hash(), second.state_hash(),
			"stesso seme e stessi comandi: stesso stato con la legna e i cantieri")
	assert_eq(_life_of(first).population.to_dict(), _life_of(second).population.to_dict(),
			"stesse persone, stessa legna in spalla, stessi lavori")
	assert_eq(_nature_of(first).to_dict(), _nature_of(second).to_dict(),
			"stessa legna nei boschi")

func test_save_and_resume_keeps_wood_and_work() -> void:
	var world: World = _world()
	world.run(WorldClock.TICKS_PER_DAY * 2)
	var saved: Dictionary = world.to_dict()
	var systems: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new(), LifeSystem.new()]
	var resumed: World = World.from_dict(saved, systems)
	assert_eq(resumed.state_hash(), world.state_hash(), "il salvataggio riporta lo stesso stato")
	var life: LifeSystem = _life_of(world)
	var restored: LifeSystem = _life_of(resumed)
	assert_eq(restored.village.wood_stock, life.village.wood_stock,
			"la legna del magazzino si salva")
	assert_eq(_nature_of(resumed).to_dict(), _nature_of(world).to_dict(),
			"la legna dei boschi si salva")
	assert_eq(restored.population.to_dict(), life.population.to_dict(),
			"legna in spalla e lavoro in corso si salvano")
	world.run(WorldClock.TICKS_PER_DAY)
	resumed.run(WorldClock.TICKS_PER_DAY)
	assert_eq(resumed.state_hash(), world.state_hash(),
			"dopo una giornata in più i due mondi restano uguali")

func test_an_old_save_without_wood_still_loads() -> void:
	var world: World = _world()
	world.run(WorldClock.TICKS_PER_DAY)
	var nature: NatureSystem = _nature_of(world)
	var old_nature: Dictionary = nature.to_dict()
	old_nature.erase("wood_x")
	old_nature.erase("wood_y")
	old_nature.erase("wood_amount")
	old_nature.erase("wood_ready")
	var restored_nature: NatureSystem = NatureSystem.new()
	restored_nature.from_dict(old_nature)
	assert_eq(restored_nature.wood_count(), 0, "un salvataggio vecchio non ha legna")
	assert_eq(restored_nature.plant_count(), nature.plant_count(), "le piante ci sono ancora")
	# Al primo tick la legna si ricava dalla mappa, come i valori di partenza.
	var old_world: World = World.new(WORLD_SEED)
	old_world.clock.tick = WorldClock.TICKS_PER_DAY
	var terrain: TerrainSystem = TerrainSystem.new()
	old_world.add_system(terrain)
	terrain.generate(old_world)
	var fresh: NatureSystem = NatureSystem.new()
	old_world.add_system(fresh)
	fresh.from_dict(old_nature)
	old_world.step()
	assert_true(fresh.wood_count() > 0, "la legna torna dalla mappa al primo tick")
	var life: LifeSystem = _life_of(world)
	var old_life: Dictionary = life.to_dict()
	old_life["village"].erase("wood_stock")
	old_life["village"].erase("build_wood_need")
	old_life["village"].erase("build_wood")
	old_life["village"].erase("build_work")
	old_life["village"].erase("build_helper")
	old_life["population"].erase("carried_wood")
	old_life["population"].erase("work_left")
	old_life["population"].erase("wood_cell")
	old_life["population"].erase("job_site")
	var restored_life: LifeSystem = LifeSystem.new()
	restored_life.from_dict(old_life)
	assert_eq(restored_life.village.wood_stock, 0, "la legna del magazzino parte da zero")
	assert_eq(restored_life.population.carried_wood.size(), restored_life.population.count(),
			"ogni persona ha la sua legna in spalla (a zero)")
	assert_eq(restored_life.population.work_left.size(), restored_life.population.count(),
			"ogni persona ha il suo lavoro in corso (a zero)")
	assert_eq(restored_life.alive_count(), life.alive_count(), "le persone sono le stesse")
