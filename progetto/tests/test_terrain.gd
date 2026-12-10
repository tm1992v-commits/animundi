# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del blocco «terreno»: forma dell'isola, valori validi, determinismo,
## chunk sporchi, comandi divini e salvataggio.

const WORLD_SEED: int = 12345
const OTHER_SEED: int = 987654
## Frazione di caselle d'acqua ammessa sulla mappa generata.
const WATER_MIN_RATIO: float = 0.15
const WATER_MAX_RATIO: float = 0.65
## Attesa: 128 caselle per lato, 32 per chunk.
const EXPECTED_SIZE: int = 128
const EXPECTED_CHUNK_SIZE: int = 32
const EXPECTED_CHUNKS_PER_SIDE: int = 4
const EXPECTED_CHUNK_COUNT: int = 16
const PARAMS_PATH: String = "res://data/terrain.json"
## Semi su cui si controllano le regole della mappa: un mondo deve venire bene
## con qualunque seme, non solo con quello dei test.
const CHECK_SEEDS: PackedInt32Array = [12345, 987654, 0, 777]

func _world_with_terrain(seed_value: int) -> World:
	var world: World = World.new(seed_value)
	world.add_system(TerrainSystem.new())
	return world

func _terrain_of(world: World) -> TerrainSystem:
	return world.systems[0] as TerrainSystem

## Mondo col terreno già generato.
func _generated(seed_value: int) -> World:
	var world: World = _world_with_terrain(seed_value)
	_terrain_of(world).generate(world)
	return world

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

func _count_biome(system: TerrainSystem, biome_id: int) -> int:
	var found: int = 0
	for cell: int in range(system.map.biome.size()):
		if int(system.map.biome[cell]) == biome_id:
			found += 1
	return found

## Array già ordinato in PackedInt32Array, per confrontare i chunk sporchi.
func _chunks(values: Array[int]) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	result.resize(values.size())
	for i: int in range(values.size()):
		result[i] = values[i]
	return result

func test_same_seed_same_map() -> void:
	var first: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var second: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	assert_eq(first.map.height, second.map.height, "stesso seme, stesse altezze")
	assert_eq(first.map.biome, second.map.biome, "stesso seme, stessi biomi")
	assert_eq(first.map.moisture, second.map.moisture, "stesso seme, stessa umidità")
	assert_eq(first.map.to_dict(), second.map.to_dict(), "stesso seme, stessa mappa salvata")

func test_different_seed_different_map() -> void:
	var first: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var second: TerrainSystem = _terrain_of(_generated(OTHER_SEED))
	assert_ne(first.map.height, second.map.height, "semi diversi, altezze diverse")
	assert_ne(first.map.moisture, second.map.moisture, "semi diversi, umidità diversa")
	assert_ne(first.map.to_dict(), second.map.to_dict(), "semi diversi, mappe diverse")

func test_dimensions_and_valid_values() -> void:
	var system: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var map: TerrainMap = system.map
	var max_height: int = int(system.params["max_height"])
	assert_eq(map.size, EXPECTED_SIZE, "lato della mappa")
	assert_eq(map.chunk_size, EXPECTED_CHUNK_SIZE, "lato di un chunk")
	assert_eq(map.chunks_per_side(), EXPECTED_CHUNKS_PER_SIDE, "chunk per lato")
	assert_eq(map.chunk_count(), EXPECTED_CHUNK_COUNT, "numero di chunk")
	assert_eq(map.height.size(), EXPECTED_SIZE * EXPECTED_SIZE, "una altezza per casella")
	assert_eq(map.biome.size(), EXPECTED_SIZE * EXPECTED_SIZE, "un bioma per casella")
	assert_eq(map.moisture.size(), EXPECTED_SIZE * EXPECTED_SIZE, "una umidità per casella")
	var bad_heights: int = 0
	var bad_biomes: int = 0
	for cell: int in range(map.height.size()):
		if int(map.height[cell]) < 0 or int(map.height[cell]) > max_height:
			bad_heights += 1
		if int(map.biome[cell]) < 0 or int(map.biome[cell]) >= TerrainMap.BIOME_COUNT:
			bad_biomes += 1
	assert_eq(bad_heights, 0, "altezze fuori da 0..max_height")
	assert_eq(bad_biomes, 0, "biomi fuori da 0..6")

func test_outer_border_is_water() -> void:
	for seed_value: int in CHECK_SEEDS:
		var system: TerrainSystem = _terrain_of(_generated(seed_value))
		var map: TerrainMap = system.map
		var sea_level: int = int(system.params["sea_level"])
		var dry_border: int = 0
		for i: int in range(map.size):
			for point: Vector2i in [
					Vector2i(i, 0), Vector2i(i, map.size - 1),
					Vector2i(0, i), Vector2i(map.size - 1, i)]:
				if map.get_biome(point.x, point.y) != TerrainMap.BIOME_WATER:
					dry_border += 1
				if map.get_height(point.x, point.y) > sea_level:
					dry_border += 1
		assert_eq(dry_border, 0,
				"seme %d: il bordo esterno deve essere acqua al livello del mare" % seed_value)

func test_water_fraction_is_reasonable() -> void:
	for seed_value: int in CHECK_SEEDS:
		var system: TerrainSystem = _terrain_of(_generated(seed_value))
		var cells: int = system.map.biome.size()
		var water: int = _count_biome(system, TerrainMap.BIOME_WATER)
		var ratio: float = float(water) / float(cells)
		assert_true(ratio >= WATER_MIN_RATIO,
				"seme %d: troppa poca acqua: %.3f (minimo %.2f)"
						% [seed_value, ratio, WATER_MIN_RATIO])
		assert_true(ratio <= WATER_MAX_RATIO,
				"seme %d: troppa acqua: %.3f (massimo %.2f)"
						% [seed_value, ratio, WATER_MAX_RATIO])

func test_biome_variety() -> void:
	for seed_value: int in CHECK_SEEDS:
		var system: TerrainSystem = _terrain_of(_generated(seed_value))
		assert_true(_count_biome(system, TerrainMap.BIOME_GRASS) > 0,
				"seme %d: manca il prato" % seed_value)
		assert_true(_count_biome(system, TerrainMap.BIOME_FOREST) > 0,
				"seme %d: manca la foresta" % seed_value)
		assert_true(_count_biome(system, TerrainMap.BIOME_SAND) > 0,
				"seme %d: manca la sabbia" % seed_value)
	var system: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var counts: Dictionary = system.biome_counts()
	assert_eq(counts.size(), TerrainMap.BIOME_COUNT, "un conteggio per ogni bioma")
	var total: int = 0
	for name: String in counts:
		total += int(counts[name])
	assert_eq(total, system.map.biome.size(), "i conteggi coprono tutte le caselle")

func test_heights_agree_with_biomes() -> void:
	var system: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var sea_level: int = int(system.params["sea_level"])
	var water_above_sea: int = 0
	var land_at_sea: int = 0
	var soft_land_at_sea: int = 0
	for cell: int in range(system.map.biome.size()):
		var biome_id: int = int(system.map.biome[cell])
		var cell_height: int = int(system.map.height[cell])
		if biome_id == TerrainMap.BIOME_WATER and cell_height > sea_level:
			water_above_sea += 1
		if cell_height <= sea_level and biome_id != TerrainMap.BIOME_WATER:
			land_at_sea += 1
		if (biome_id == TerrainMap.BIOME_GRASS or biome_id == TerrainMap.BIOME_FOREST) \
				and cell_height <= sea_level:
			soft_land_at_sea += 1
	assert_eq(water_above_sea, 0, "acqua sopra il livello del mare")
	assert_eq(land_at_sea, 0, "terraferma al livello del mare")
	assert_eq(soft_land_at_sea, 0, "prato o foresta al livello del mare")

func test_biome_rules_follow_thresholds() -> void:
	var system: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var params: Dictionary = system.params
	var sea_level: int = int(params["sea_level"])
	var thresholds: Dictionary = params["biome_thresholds"]
	var sand_top: int = sea_level + int(thresholds["sand_above_sea"])
	var hill_top: int = int(thresholds["hill"])
	var dry_moisture: int = int(params["forest_moisture"]) - 1
	var wet_moisture: int = int(params["forest_moisture"])
	assert_eq(TerrainGenerator.biome_for(params, sea_level, 0), TerrainMap.BIOME_WATER,
			"al livello del mare c'è acqua")
	assert_eq(TerrainGenerator.biome_for(params, sand_top, 0), TerrainMap.BIOME_SAND,
			"la riva è sabbia")
	assert_eq(TerrainGenerator.biome_for(params, hill_top - 1, dry_moisture),
			TerrainMap.BIOME_GRASS, "terra asciutta sotto la collina è prato")
	assert_eq(TerrainGenerator.biome_for(params, hill_top - 1, wet_moisture),
			TerrainMap.BIOME_FOREST, "terra umida sotto la collina è foresta")
	assert_eq(TerrainGenerator.biome_for(params, hill_top, 0), TerrainMap.BIOME_HILL,
			"sopra la soglia c'è collina")
	assert_eq(TerrainGenerator.biome_for(params, int(thresholds["rock"]), 0),
			TerrainMap.BIOME_ROCK, "in alto c'è roccia")
	assert_eq(TerrainGenerator.biome_for(params, int(thresholds["snow"]), 0),
			TerrainMap.BIOME_SNOW, "in cima c'è neve")

func test_biome_names_are_italian() -> void:
	var expected: PackedStringArray = ["acqua", "sabbia", "prato", "foresta", "collina", "roccia", "neve"]
	for biome_id: int in range(TerrainMap.BIOME_COUNT):
		assert_eq(TerrainMap.biome_name(biome_id), expected[biome_id],
				"nome del bioma %d" % biome_id)
	assert_eq(TerrainMap.biome_name(-1), TerrainMap.BIOME_UNKNOWN_NAME, "id negativo")
	assert_eq(TerrainMap.biome_name(TerrainMap.BIOME_COUNT), TerrainMap.BIOME_UNKNOWN_NAME,
			"id troppo grande")

func test_chunk_of_and_origin_agree() -> void:
	var system: TerrainSystem = _terrain_of(_generated(WORLD_SEED))
	var map: TerrainMap = system.map
	var chunk_size: int = map.chunk_size
	for chunk: int in range(map.chunk_count()):
		var origin: Vector2i = map.chunk_origin(chunk)
		assert_true(map.in_bounds(origin.x, origin.y), "origine del chunk %d dentro la mappa" % chunk)
		assert_eq(origin.x % chunk_size, 0, "origine x del chunk %d allineata" % chunk)
		assert_eq(origin.y % chunk_size, 0, "origine y del chunk %d allineata" % chunk)
		assert_eq(map.chunk_of(origin.x, origin.y), chunk,
				"l'origine appartiene al chunk %d" % chunk)
		assert_eq(map.chunk_of(origin.x + chunk_size - 1, origin.y + chunk_size - 1), chunk,
				"l'ultima casella appartiene al chunk %d" % chunk)
	assert_eq(map.chunk_of(-1, 0), -1, "casella fuori mappa: nessun chunk")
	assert_eq(map.chunk_of(0, map.size), -1, "casella fuori mappa: nessun chunk")
	assert_eq(map.chunk_origin(map.chunk_count()), Vector2i(-1, -1), "chunk inesistente")
	# con chunk da 32: x=100 è nella colonna 3, y=40 nella riga 1, quindi 1*4+3.
	assert_eq(map.chunk_of(100, 40), 1 * map.chunks_per_side() + 3, "chunk della casella 100,40")

func test_chunk_math_with_partial_last_chunk() -> void:
	var partial: TerrainMap = TerrainMap.new(100, EXPECTED_CHUNK_SIZE)
	assert_eq(partial.chunks_per_side(), 4, "lato da 100 caselle: 4 chunk (l'ultimo parziale)")
	assert_eq(partial.chunk_count(), 16, "16 chunk anche con l'ultimo parziale")
	assert_eq(partial.chunk_of(99, 99), 15, "l'ultima casella cade nell'ultimo chunk")
	assert_eq(partial.chunk_origin(15), Vector2i(96, 96), "origine dell'ultimo chunk parziale")
	assert_eq(partial.chunk_of(partial.chunk_origin(15).x, partial.chunk_origin(15).y), 15,
			"l'origine dell'ultimo chunk appartiene a quel chunk")

func test_generate_marks_every_chunk_dirty() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	var dirty: PackedInt32Array = system.take_dirty_chunks()
	assert_eq(dirty.size(), EXPECTED_CHUNK_COUNT, "dopo la generazione sono sporchi tutti i chunk")
	assert_eq(dirty[0], 0, "primo chunk sporco")
	assert_eq(dirty[dirty.size() - 1], EXPECTED_CHUNK_COUNT - 1, "ultimo chunk sporco")
	assert_eq(system.take_dirty_chunks().size(), 0, "la seconda lettura è vuota")

func test_generate_event_reports_biomes() -> void:
	var world: World = _generated(WORLD_SEED)
	var events: Array[Dictionary] = _events_of_type(world, TerrainSystem.EVENT_GENERATED)
	assert_eq(events.size(), 1, "un solo evento di generazione")
	var data: Dictionary = events[0]["data"]
	assert_eq(int(data["size"]), EXPECTED_SIZE, "l'evento dice la dimensione della mappa")
	assert_eq(int(data["chunk_count"]), EXPECTED_CHUNK_COUNT, "l'evento dice quanti chunk ci sono")
	var counts: Dictionary = data["biome_counts"]
	assert_eq(counts.size(), TerrainMap.BIOME_COUNT, "l'evento elenca ogni bioma")
	assert_true(int(counts[TerrainMap.biome_name(TerrainMap.BIOME_GRASS)]) > 0,
			"l'evento conta il prato")

func test_height_command_changes_cell_and_marks_chunk() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	system.take_dirty_chunks()
	var old_height: int = system.map.get_height(5, 5)
	var new_height: int = (old_height + 3) % (int(system.params["max_height"]) + 1)
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": 5, "y": 5, "height": new_height}, world.clock.tick)
	world.step()
	assert_eq(system.map.get_height(5, 5), new_height, "l'altezza è cambiata")
	assert_eq(_events_of_type(world, "command_applied").size(), 1, "il comando è stato accettato")
	var changed: Array[Dictionary] = _events_of_type(world, TerrainSystem.EVENT_CHANGED)
	assert_eq(changed.size(), 1, "un evento di cambiamento")
	var data: Dictionary = changed[0]["data"]
	assert_eq(int(data["x"]), 5, "x nell'evento")
	assert_eq(int(data["y"]), 5, "y nell'evento")
	assert_eq(int(data["old_height"]), old_height, "vecchia altezza nell'evento")
	assert_eq(int(data["new_height"]), new_height, "nuova altezza nell'evento")
	assert_eq(system.take_dirty_chunks(), _chunks([0]), "sporco solo il chunk della casella")

func test_biome_command_changes_cell() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	system.take_dirty_chunks()
	var old_biome: int = system.map.get_biome(100, 40)
	var new_biome: int = TerrainMap.BIOME_SNOW if old_biome != TerrainMap.BIOME_SNOW \
			else TerrainMap.BIOME_GRASS
	world.commands.push(TerrainSystem.COMMAND_SET_BIOME,
			{"x": 100, "y": 40, "biome": new_biome}, world.clock.tick)
	world.step()
	assert_eq(system.map.get_biome(100, 40), new_biome, "il bioma è cambiato")
	var changed: Array[Dictionary] = _events_of_type(world, TerrainSystem.EVENT_CHANGED)
	assert_eq(changed.size(), 1, "un evento di cambiamento")
	var data: Dictionary = changed[0]["data"]
	assert_eq(int(data["old_biome"]), old_biome, "vecchio bioma nell'evento")
	assert_eq(int(data["new_biome"]), new_biome, "nuovo bioma nell'evento")
	# x=100 è nella colonna 3 di chunk, y=40 nella riga 1.
	var expected_chunk: int = 1 * system.map.chunks_per_side() + 3
	assert_eq(system.take_dirty_chunks(), _chunks([expected_chunk]),
			"sporco il chunk della casella 100,40")

func test_command_on_chunk_border_marks_neighbours() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	var chunk_size: int = system.map.chunk_size
	system.take_dirty_chunks()
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": chunk_size, "y": 10, "height": 2}, world.clock.tick)
	world.step()
	assert_eq(system.take_dirty_chunks(), _chunks([0, 1]),
			"casella sul bordo sinistro: sporchi il chunk suo e quello a sinistra")
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": chunk_size - 1, "y": chunk_size - 1, "height": 3}, world.clock.tick)
	world.step()
	assert_eq(system.take_dirty_chunks(), _chunks([0, 1, 4]),
			"spigolo di chunk: sporchi anche i vicini in x e in y")

func test_command_out_of_bounds_is_rejected() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	system.take_dirty_chunks()
	var before: PackedByteArray = system.map.height.duplicate()
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": system.map.size, "y": 0, "height": 1}, world.clock.tick)
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": 4, "y": 4, "height": int(system.params["max_height"]) + 1}, world.clock.tick)
	world.commands.push(TerrainSystem.COMMAND_SET_BIOME,
			{"x": -1, "y": 4, "biome": TerrainMap.BIOME_SAND}, world.clock.tick)
	world.commands.push(TerrainSystem.COMMAND_SET_BIOME,
			{"x": 4, "y": 4, "biome": TerrainMap.BIOME_COUNT}, world.clock.tick)
	world.step()
	assert_eq(_events_of_type(world, "command_rejected").size(), 4, "tutti rifiutati")
	assert_eq(_events_of_type(world, TerrainSystem.EVENT_CHANGED).size(), 0,
			"nessun cambiamento registrato")
	assert_eq(system.map.height, before, "la mappa non è cambiata")
	assert_eq(system.take_dirty_chunks().size(), 0, "nessun chunk sporcato")

func test_rejected_command_returns_false() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	assert_false(system.apply_command(world,
			{"type": TerrainSystem.COMMAND_SET_HEIGHT, "args": {"x": 0, "y": 0, "height": 99}}),
			"altezza fuori intervallo")
	assert_false(system.apply_command(world,
			{"type": TerrainSystem.COMMAND_SET_BIOME, "args": {"x": 0, "y": 0, "biome": -3}}),
			"bioma negativo")
	assert_false(system.apply_command(world,
			{"type": "comando_di_un_altro_blocco", "args": {}}),
			"un comando non suo non viene applicato")

func test_save_and_load_roundtrip() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	system.take_dirty_chunks()
	var saved: Dictionary = system.to_dict()
	var restored: TerrainSystem = TerrainSystem.new()
	restored.from_dict(saved)
	assert_eq(restored.map.to_dict(), system.map.to_dict(), "la mappa torna identica")
	assert_eq(restored.map.height, system.map.height, "altezze identiche")
	assert_eq(restored.map.biome, system.map.biome, "biomi identici")
	assert_eq(restored.map.moisture, system.map.moisture, "umidità identica")
	assert_eq(restored.biome_counts(), system.biome_counts(), "conteggi identici")
	var dirty: PackedInt32Array = restored.take_dirty_chunks()
	assert_eq(dirty.size(), EXPECTED_CHUNK_COUNT,
			"dopo un caricamento sono sporchi tutti i chunk")
	assert_eq(restored.take_dirty_chunks().size(), 0, "la seconda lettura è vuota")

func test_source_terrain_json_matches_defaults() -> void:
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
	assert_true(_same_values(loaded as Dictionary, TerrainGenerator.DEFAULT_PARAMS),
			"i valori predefiniti nel codice devono restare uguali a data/terrain.json")
	assert_true(_same_values(TerrainGenerator.merged_params(loaded as Dictionary),
			TerrainGenerator.DEFAULT_PARAMS),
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
	if expected is int or expected is float:
		if not (actual is int or actual is float):
			return false
		return is_equal_approx(float(actual), float(expected))
	return actual == expected

func test_generate_does_not_touch_other_streams() -> void:
	var reference: World = World.new(WORLD_SEED)
	var other_reference: RandomNumberGenerator = reference.rng.stream("altro")
	var expected: Array[int] = []
	for i: int in range(5):
		expected.append(other_reference.randi())
	var world: World = _generated(WORLD_SEED)
	var other: RandomNumberGenerator = world.rng.stream("altro")
	var actual: Array[int] = []
	for i: int in range(5):
		actual.append(other.randi())
	assert_eq(actual, expected, "il terreno non consuma i numeri degli altri flussi")
	var terrain_stream: RandomNumberGenerator = world.rng.stream(TerrainSystem.SYSTEM_NAME)
	assert_ne(terrain_stream.state, 0, "il flusso del terreno è stato usato")

func test_world_save_and_resume_keeps_terrain() -> void:
	var world: World = _generated(WORLD_SEED)
	var system: TerrainSystem = _terrain_of(world)
	world.run(3)
	var saved: Dictionary = world.to_dict()
	var restored_systems: Array[SimSystem] = [TerrainSystem.new()]
	var resumed: World = World.from_dict(saved, restored_systems)
	var restored: TerrainSystem = resumed.systems[0] as TerrainSystem
	assert_eq(restored.map.to_dict(), system.map.to_dict(), "il mondo ripristina la stessa mappa")
	assert_eq(resumed.state_hash(), world.state_hash(), "il terreno non rompe il salvataggio del mondo")
	assert_eq(restored.take_dirty_chunks().size(), EXPECTED_CHUNK_COUNT,
			"dopo il caricamento del mondo i chunk sono tutti da ridisegnare")
