# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «natura»: piante solo su prato e foresta, crescita solo al
## cambio di giorno e secondo la stagione, ricerca della pianta più vicina,
## raccolta senza numeri negativi, comando divino, salvataggio e indipendenza
## dal flusso casuale del terreno.

const WORLD_SEED: int = 12345
const OTHER_SEED: int = 987654
const PARAMS_PATH: String = "res://data/nature.json"
## Passo della griglia di punti su cui si confronta la ricerca della pianta
## più vicina con la ricerca su tutte le piante.
const QUERY_STEP: int = 13

func _world_with_nature(seed_value: int) -> World:
	var world: World = World.new(seed_value)
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	var nature: NatureSystem = NatureSystem.new()
	world.add_system(nature)
	nature.generate(world)
	return world

func _terrain_of(world: World) -> TerrainSystem:
	return world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem

func _nature_of(world: World) -> NatureSystem:
	return world.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## Somma del cibo che crescerebbe in un giorno con la stagione `season`,
## contando il tetto del massimo per ogni pianta.
func _expected_daily_growth(nature: NatureSystem, season: int) -> int:
	var growth: int = nature.growth_for_season(season)
	var limit: int = nature.max_food()
	var total: int = 0
	for i: int in range(nature.plant_count()):
		total += mini(growth, limit - int(nature.plant_food[i]))
	return total

## Ricerca della pianta più vicina su TUTTE le piante, senza indice per chunk:
## è il termine di paragone di find_nearest_food. A parità di distanza vince
## l'indice più basso.
func _brute_nearest(nature: NatureSystem, x: int, y: int, max_radius: int) -> int:
	var best: int = -1
	var best_distance: int = max_radius + 1
	for i: int in range(nature.plant_count()):
		if int(nature.plant_food[i]) <= 0:
			continue
		var distance: int = absi(nature.plant_x[i] - x) + absi(nature.plant_y[i] - y)
		if distance > max_radius:
			continue
		if distance < best_distance or (distance == best_distance and (best < 0 or i < best)):
			best = i
			best_distance = distance
	return best

func _first_cell_with_biome(map: TerrainMap, biome_id: int) -> Vector2i:
	for y: int in range(map.size):
		for x: int in range(map.size):
			if map.get_biome(x, y) == biome_id:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## Mondo con la mappa tutta acqua tranne una casella di prato e densità 1.0:
## così c'è esattamente una pianta, in una posizione nota.
func _single_plant_world(at_x: int, at_y: int) -> World:
	var world: World = World.new(WORLD_SEED)
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	var map: TerrainMap = terrain.map
	for y: int in range(map.size):
		for x: int in range(map.size):
			map.set_biome(x, y, TerrainMap.BIOME_WATER)
	map.set_biome(at_x, at_y, TerrainMap.BIOME_GRASS)
	var nature: NatureSystem = NatureSystem.new()
	var densities: Dictionary = nature.params["density"]
	densities[TerrainMap.biome_name(TerrainMap.BIOME_GRASS)] = 1.0
	nature.params["density"] = densities
	world.add_system(nature)
	nature.generate(world)
	return world

func test_same_seed_same_plants() -> void:
	var first: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	var second: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	assert_true(first.plant_count() > 0, "il seme di prova deve produrre piante")
	assert_eq(first.plant_count(), second.plant_count(), "stesso seme, stesso numero di piante")
	assert_eq(first.plant_x, second.plant_x, "stesso seme, stesse x")
	assert_eq(first.plant_y, second.plant_y, "stesso seme, stesse y")
	assert_eq(first.plant_food, second.plant_food, "stesso seme, stesso cibo")
	assert_eq(first.to_dict(), second.to_dict(), "stesso seme, stesso stato salvato")

func test_different_seed_different_plants() -> void:
	var first: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	var second: NatureSystem = _nature_of(_world_with_nature(OTHER_SEED))
	assert_ne(first.plant_x, second.plant_x, "semi diversi, piante in posti diversi")
	assert_ne(first.to_dict(), second.to_dict(), "semi diversi, stati diversi")

func test_plants_only_on_grass_and_forest() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	var map: TerrainMap = _terrain_of(world).map
	assert_true(nature.plant_count() > 0, "il seme di prova deve produrre piante")
	var on_forbidden_biomes: int = 0
	for i: int in range(nature.plant_count()):
		var position: Vector2i = nature.plant_position(i)
		var biome_id: int = map.get_biome(position.x, position.y)
		if biome_id != TerrainMap.BIOME_GRASS and biome_id != TerrainMap.BIOME_FOREST:
			on_forbidden_biomes += 1
	assert_eq(on_forbidden_biomes, 0, "nessuna pianta su acqua, sabbia, collina, roccia o neve")

func test_initial_food_is_fraction_of_maximum() -> void:
	var nature: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	var limit: int = nature.max_food()
	var expected: int = clampi(roundi(float(limit) * float(nature.params["initial_food_ratio"])),
			0, limit)
	assert_true(expected > 0, "le piante nascono con del cibo")
	assert_true(expected < limit, "e non già pieno, altrimenti la crescita non si vedrebbe")
	for i: int in range(nature.plant_count()):
		assert_eq(int(nature.plant_food[i]), expected, "cibo iniziale della pianta %d" % i)

func test_position_count_and_total_food() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var count: int = nature.plant_count()
	assert_eq(nature.plant_x.size(), count, "una x per pianta")
	assert_eq(nature.plant_y.size(), count, "una y per pianta")
	assert_eq(nature.plant_food.size(), count, "un cibo per pianta")
	var sum: int = 0
	for i: int in range(count):
		var position: Vector2i = nature.plant_position(i)
		assert_true(map.in_bounds(position.x, position.y), "posizione della pianta %d dentro la mappa" % i)
		sum += int(nature.plant_food[i])
	assert_eq(nature.total_food(), sum, "total_food somma il cibo delle piante")
	assert_eq(nature.plant_position(-1), Vector2i(-1, -1), "indice negativo: nessuna posizione")
	assert_eq(nature.plant_position(count), Vector2i(-1, -1), "indice oltre la fine: nessuna posizione")

func test_growth_only_on_new_day() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	world.clock.tick = 1
	var before: int = nature.total_food()
	var expected: int = _expected_daily_growth(nature, 0)
	# Dal tick 1 al 143: nessun cambio di giorno, il cibo resta fermo.
	world.run(WorldClock.TICKS_PER_DAY - 1)
	assert_eq(world.clock.tick, WorldClock.TICKS_PER_DAY, "siamo arrivati al cambio di giorno")
	assert_eq(nature.total_food(), before, "negli altri tick il cibo non cresce")
	# Il tick del cambio di giorno fa crescere una volta sola.
	world.run(1)
	assert_eq(nature.total_food(), before + expected, "al cambio di giorno cresce il cibo della stagione")

func test_winter_grows_nothing() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	world.clock.tick = WorldClock.TICKS_PER_SEASON * 3
	assert_eq(world.clock.season(), 3, "siamo in inverno")
	assert_true(world.clock.is_new_day(), "e su un cambio di giorno")
	var before: int = nature.total_food()
	world.step()
	assert_eq(nature.total_food(), before, "in inverno non cresce niente")
	world.run(WorldClock.TICKS_PER_DAY * 3)
	assert_eq(nature.total_food(), before, "nemmeno nei giorni d'inverno successivi")

func test_summer_grows_more_than_autumn() -> void:
	var summer_world: World = _world_with_nature(WORLD_SEED)
	var summer: NatureSystem = _nature_of(summer_world)
	summer_world.clock.tick = WorldClock.TICKS_PER_SEASON
	assert_eq(summer_world.clock.season(), 1, "siamo in estate")
	var summer_expected: int = _expected_daily_growth(summer, 1)
	var summer_before: int = summer.total_food()
	summer_world.run(1)
	assert_eq(summer.total_food(), summer_before + summer_expected, "in estate cresce il cibo dell'estate")

	var autumn_world: World = _world_with_nature(WORLD_SEED)
	var autumn: NatureSystem = _nature_of(autumn_world)
	autumn_world.clock.tick = WorldClock.TICKS_PER_SEASON * 2
	assert_eq(autumn_world.clock.season(), 2, "siamo in autunno")
	var autumn_expected: int = _expected_daily_growth(autumn, 2)
	var autumn_before: int = autumn.total_food()
	autumn_world.run(1)
	assert_eq(autumn.total_food(), autumn_before + autumn_expected, "in autunno cresce il cibo dell'autunno")
	assert_true(summer_expected > autumn_expected,
			"l'estate fa crescere più cibo dell'autunno")
	assert_true(autumn_expected > 0, "in autunno qualcosa cresce comunque")

func test_growth_for_season_follows_data() -> void:
	var nature: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	var table: Array = nature.params["growth_per_day"]
	assert_eq(table.size(), WorldClock.SEASONS_PER_YEAR, "una crescita per ogni stagione")
	for season: int in range(WorldClock.SEASONS_PER_YEAR):
		assert_eq(nature.growth_for_season(season), int(table[season]),
				"crescita della stagione %d" % season)
	assert_eq(nature.growth_for_season(WorldClock.SEASONS_PER_YEAR), 0,
			"una stagione che non esiste non fa crescere niente")
	assert_eq(nature.growth_for_season(-1), 0, "nemmeno una stagione negativa")

func test_find_nearest_food_matches_full_search() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	var size: int = _terrain_of(world).map.size
	var radius: int = 6
	for y: int in range(0, size, QUERY_STEP):
		for x: int in range(0, size, QUERY_STEP):
			assert_eq(nature.find_nearest_food(x, y, radius), _brute_nearest(nature, x, y, radius),
					"pianta più vicina alla casella %d,%d" % [x, y])

func test_find_nearest_food_with_radius_zero() -> void:
	var world: World = _single_plant_world(10, 10)
	var nature: NatureSystem = _nature_of(world)
	assert_eq(nature.plant_count(), 1, "una sola pianta sulla mappa controllata")
	assert_eq(nature.find_nearest_food(10, 10, 0), 0, "sulla pianta stessa si trova lei, anche a raggio zero")
	assert_eq(nature.find_nearest_food(11, 10, 0), -1, "a una casella di distanza, raggio zero non basta")

func test_find_nearest_food_respects_manhattan_radius() -> void:
	var world: World = _single_plant_world(10, 10)
	var nature: NatureSystem = _nature_of(world)
	assert_eq(nature.find_nearest_food(20, 20, 5), -1, "niente nel raggio")
	assert_eq(nature.find_nearest_food(12, 11, 2), -1, "distanza 3: fuori da un raggio di 2")
	assert_eq(nature.find_nearest_food(12, 11, 3), 0, "distanza 3: dentro un raggio di 3")
	assert_eq(nature.find_nearest_food(10, 10, -1), -1, "un raggio negativo non trova niente")

func test_find_nearest_food_ignores_empty_plants() -> void:
	var world: World = _single_plant_world(10, 10)
	var nature: NatureSystem = _nature_of(world)
	var initial: int = int(nature.plant_food[0])
	assert_true(initial > 0, "la pianta nasce con del cibo")
	assert_eq(nature.harvest(0, initial), initial, "si raccoglie tutto il cibo")
	assert_eq(nature.find_nearest_food(10, 10, 4), -1, "una pianta vuota non si trova più")

func test_harvest_never_goes_below_zero() -> void:
	var nature: NatureSystem = _nature_of(_world_with_nature(WORLD_SEED))
	var initial: int = int(nature.plant_food[0])
	assert_eq(nature.harvest(0, initial + 100), initial, "non si raccoglie più di quanto c'è")
	assert_eq(int(nature.plant_food[0]), 0, "la pianta resta a zero")
	assert_eq(nature.harvest(0, 10), 0, "una pianta vuota non dà altro cibo")
	assert_eq(nature.harvest(0, -5), 0, "una quantità negativa non raccoglie niente")
	assert_eq(nature.harvest(-1, 5), 0, "un indice negativo non raccoglie niente")
	assert_eq(nature.harvest(nature.plant_count(), 5), 0, "un indice oltre la fine non raccoglie niente")
	var before: int = nature.total_food()
	assert_eq(nature.harvest(0, 0), 0, "una quantità zero non raccoglie niente")
	assert_eq(nature.total_food(), before, "e non cambia il cibo totale")
	for i: int in range(nature.plant_count()):
		assert_true(int(nature.plant_food[i]) >= 0, "nessuna pianta con cibo negativo")

func test_grow_forest_command_adds_plants() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	world.clock.tick = 1
	var nature: NatureSystem = _nature_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var center: Vector2i = _first_cell_with_biome(map, TerrainMap.BIOME_GRASS)
	assert_true(center.x >= 0, "il seme di prova ha una casella di prato")
	var radius: int = 2
	var before: int = nature.plant_count()
	var existing: Dictionary = {}
	for i: int in range(before):
		existing[nature.plant_position(i)] = true
	var expected: Array[Vector2i] = []
	for y: int in range(maxi(0, center.y - radius), mini(map.size, center.y + radius + 1)):
		for x: int in range(maxi(0, center.x - radius), mini(map.size, center.x + radius + 1)):
			if absi(x - center.x) + absi(y - center.y) > radius:
				continue
			var position: Vector2i = Vector2i(x, y)
			if existing.has(position):
				continue
			var biome_id: int = map.get_biome(x, y)
			if biome_id == TerrainMap.BIOME_GRASS or biome_id == TerrainMap.BIOME_FOREST:
				expected.append(position)
	assert_true(expected.size() > 0, "il comando deve avere caselle libere su cui piantare")
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": center.x, "y": center.y, "radius": radius}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_applied").size(), 1, "il comando è accettato")
	var changed: Array[Dictionary] = _events_of_type(world, NatureSystem.EVENT_CHANGED)
	assert_eq(changed.size(), 1, "un solo evento di cambiamento")
	var data: Dictionary = changed[0]["data"]
	assert_eq(int(data["x"]), center.x, "x nell'evento")
	assert_eq(int(data["y"]), center.y, "y nell'evento")
	assert_eq(int(data["radius"]), radius, "raggio nell'evento")
	assert_eq(int(data["added"]), expected.size(), "l'evento dice quante piante ha aggiunto")
	assert_eq(nature.plant_count(), before + expected.size(), "plant_count segue le piante aggiunte")
	var after: Dictionary = {}
	for i: int in range(nature.plant_count()):
		after[nature.plant_position(i)] = true
	assert_eq(after.size(), nature.plant_count(), "nessuna pianta doppia sulla stessa casella")
	for position: Vector2i in expected:
		assert_true(after.has(position), "pianta aggiunta sulla casella %s" % var_to_str(position))
	var initial: int = int(nature.plant_food[0])
	for i: int in range(before, nature.plant_count()):
		assert_eq(int(nature.plant_food[i]), initial, "le piante nuove nascono con il cibo iniziale")
	var nearest: int = nature.find_nearest_food(center.x, center.y, radius)
	assert_true(nearest >= 0, "dopo il comando c'è cibo vicino al centro")
	assert_true(absi(nature.plant_position(nearest).x - center.x)
			+ absi(nature.plant_position(nearest).y - center.y) <= radius,
			"la pianta trovata è dentro il raggio")

func test_grow_forest_command_rejects_bad_values() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	world.clock.tick = 1
	var nature: NatureSystem = _nature_of(world)
	var map: TerrainMap = _terrain_of(world).map
	var limit: int = int(nature.params["max_grow_radius"])
	var before: int = nature.plant_count()
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": -1, "y": 4, "radius": 2}, world.clock.tick)
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": map.size, "y": 4, "radius": 2}, world.clock.tick)
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": 4, "y": 4, "radius": 0}, world.clock.tick)
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": 4, "y": 4, "radius": -3}, world.clock.tick)
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": 4, "y": 4, "radius": limit + 1}, world.clock.tick)
	world.commands.push(NatureSystem.COMMAND_GROW_FOREST,
			{"x": 4, "y": 4}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_rejected").size(), 6, "tutti rifiutati")
	assert_eq(nature.plant_count(), before, "nessuna pianta aggiunta")
	assert_eq(_events_of_type(world, NatureSystem.EVENT_CHANGED).size(), 0,
			"nessun evento di cambiamento")
	assert_false(nature.apply_command(world, {"type": "comando_di_un_altro_blocco", "args": {}}),
			"un comando non suo non viene applicato")

func test_save_and_load_roundtrip() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	world.run(WorldClock.TICKS_PER_DAY)
	var saved: Dictionary = nature.to_dict()
	var restored: NatureSystem = NatureSystem.new()
	restored.from_dict(saved)
	assert_eq(restored.to_dict(), saved, "lo stato salvato torna identico")
	assert_eq(restored.plant_count(), nature.plant_count(), "stesse piante")
	assert_eq(restored.plant_x, nature.plant_x, "stesse x")
	assert_eq(restored.plant_y, nature.plant_y, "stesse y")
	assert_eq(restored.plant_food, nature.plant_food, "stesso cibo")
	assert_eq(restored.total_food(), nature.total_food(), "stesso cibo totale")
	var size: int = _terrain_of(world).map.size
	for y: int in range(0, size, 17):
		for x: int in range(0, size, 17):
			assert_eq(restored.find_nearest_food(x, y, 7), nature.find_nearest_food(x, y, 7),
					"stessa ricerca dopo il caricamento a %d,%d" % [x, y])

func test_world_save_and_resume_keeps_nature() -> void:
	var world: World = _world_with_nature(WORLD_SEED)
	var nature: NatureSystem = _nature_of(world)
	world.run(5)
	var saved: Dictionary = world.to_dict()
	var restored_systems: Array[SimSystem] = [TerrainSystem.new(), NatureSystem.new()]
	var resumed: World = World.from_dict(saved, restored_systems)
	var restored: NatureSystem = resumed.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem
	assert_true(restored != null, "il blocco natura è riagganciato per nome")
	assert_eq(restored.to_dict(), nature.to_dict(), "il mondo ripristina le stesse piante")
	assert_eq(restored.find_nearest_food(20, 20, 5), nature.find_nearest_food(20, 20, 5),
			"la ricerca funziona anche dopo il caricamento")
	assert_eq(resumed.state_hash(), world.state_hash(), "la natura non rompe il salvataggio del mondo")

func test_nature_does_not_change_terrain_flow() -> void:
	var bare_world: World = World.new(WORLD_SEED)
	var bare_terrain: TerrainSystem = TerrainSystem.new()
	bare_world.add_system(bare_terrain)
	bare_terrain.generate(bare_world)
	var mixed_world: World = _world_with_nature(WORLD_SEED)
	var mixed_terrain: TerrainSystem = _terrain_of(mixed_world)
	assert_eq(mixed_terrain.map.to_dict(), bare_terrain.map.to_dict(),
			"aggiungere la natura non cambia la mappa")
	var bare_stream: RandomNumberGenerator = bare_world.rng.stream(TerrainSystem.SYSTEM_NAME)
	var mixed_stream: RandomNumberGenerator = mixed_world.rng.stream(TerrainSystem.SYSTEM_NAME)
	assert_eq(mixed_stream.state, bare_stream.state,
			"aggiungere la natura non consuma i numeri del flusso del terreno")
	var bare_other: RandomNumberGenerator = bare_world.rng.stream("altro")
	var mixed_other: RandomNumberGenerator = mixed_world.rng.stream("altro")
	for _i: int in range(5):
		assert_eq(mixed_other.randi(), bare_other.randi(),
				"nemmeno un altro flusso cambia")
	assert_true(_nature_of(mixed_world).plant_count() > 0, "e le piante ci sono davvero")

func test_source_nature_json_matches_defaults() -> void:
	var file: FileAccess = FileAccess.open(PARAMS_PATH, FileAccess.READ)
	assert_true(file != null, "il file dei dati deve esistere")
	if file == null:
		return
	var json: JSON = JSON.new()
	assert_eq(json.parse(file.get_as_text()), OK, "il file dei dati deve essere JSON valido")
	file.close()
	var loaded: Variant = json.data
	assert_true(loaded is Dictionary, "il file dei dati deve essere un oggetto JSON")
	if not (loaded is Dictionary):
		return
	assert_true(_same_values(loaded as Dictionary, NatureSystem.DEFAULT_PARAMS),
			"i valori predefiniti nel codice devono restare uguali a data/nature.json")
	assert_true(_same_values(NatureSystem.merged_params(loaded as Dictionary),
			NatureSystem.DEFAULT_PARAMS),
			"i parametri completi devono coincidere con i predefiniti")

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
