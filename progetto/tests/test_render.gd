# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test della grafica e del motore della scena: proiezione isometrica, colori
## del terreno e delle stagioni, luce del giorno e della notte, mesh dei chunk e
## velocità del `SimulationRunner`.
##
## Nessuno di questi test deve cambiare lo stato del mondo: quella è la regola
## d'oro della grafica.

const WORLD_SEED: int = 12345
const MAX_HEIGHT: int = 9
## Passo e ampiezza della griglia controllata nell'andata e ritorno isometrica.
const ISO_SPAN: int = 72
const ISO_STEP_X: int = 7
const ISO_STEP_Y: int = 4
## Nessun salto di colore più grande di così fra due minuti vicini.
const CONTINUITY_LIMIT: float = 0.05
const MINUTES_PER_DAY: int = 1440
## Quante caselle controllare per la variazione di luce.
const VARIATION_SPAN: int = 40

func _generated(seed_value: int) -> World:
	var world: World = World.new(seed_value)
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	return world

func _terrain_of(world: World) -> TerrainSystem:
	return world.systems[0] as TerrainSystem

## Finta mappa delle altezze per la proiezione inversa: solo `cell` è alta
## `height`, tutte le altre caselle rispondono -1 (cioè «non esiste»).
func _lookup_fixed(cell: Vector2i, height: int) -> Callable:
	return func(x: int, y: int) -> int:
		if x == cell.x and y == cell.y:
			return height
		return -1

func _is_valid_color(color: Color) -> bool:
	return color.r >= 0.0 and color.r <= 1.0 and color.g >= 0.0 and color.g <= 1.0 \
			and color.b >= 0.0 and color.b <= 1.0

func _channel_distance(first: Color, second: Color) -> float:
	return maxf(absf(first.r - second.r), maxf(absf(first.g - second.g), absf(first.b - second.b)))

func test_iso_measures_follow_the_example() -> void:
	assert_eq(Iso.tile_to_screen(1.0, 0.0, 0.0), Vector2(24.0, 12.0),
			"un passo in x vale mezzo quadretto")
	assert_eq(Iso.tile_to_screen(0.0, 1.0, 0.0), Vector2(-24.0, 12.0),
			"un passo in y va in su a sinistra")
	assert_eq(Iso.tile_to_screen(0.0, 0.0, 1.0), Vector2(0.0, -9.0),
			"un gradino di altezza vale 9 pixel")
	assert_eq(Iso.tile_to_screen(3.0, 1.0, 2.0), Vector2(48.0, 30.0),
			"proiezione di una casella qualsiasi")

func test_iso_round_trip_cell_to_screen_to_cell() -> void:
	var mismatches: int = 0
	var sample: String = ""
	for height: int in range(MAX_HEIGHT + 1):
		for x: int in range(0, ISO_SPAN, ISO_STEP_X):
			for y: int in range(0, ISO_SPAN, ISO_STEP_Y):
				var screen: Vector2 = Iso.cell_center_to_screen(x, y, float(height))
				var cell: Vector2i = Iso.screen_to_tile(screen,
						_lookup_fixed(Vector2i(x, y), height), MAX_HEIGHT)
				if cell != Vector2i(x, y):
					mismatches += 1
					if sample.is_empty():
						sample = "casella (%d, %d) altezza %d torna come (%d, %d)" \
								% [x, y, height, cell.x, cell.y]
	assert_eq(mismatches, 0, "andata e ritorno casella -> schermo -> casella " + sample)

func test_iso_screen_to_tile_uses_the_heights() -> void:
	var map: TerrainMap = TerrainMap.new(32, 8)
	# Collina sintetica: alcune caselle alte 3, tutte le altre al livello del mare.
	var bumps: Array[Vector2i] = [Vector2i(10, 10), Vector2i(20, 6), Vector2i(4, 18)]
	for bump: Vector2i in bumps:
		map.set_height(bump.x, bump.y, 3)
	for bump: Vector2i in bumps:
		var screen: Vector2 = Iso.cell_center_to_screen(bump.x, bump.y, 3.0)
		assert_eq(Iso.screen_to_tile(screen, Callable(map, "get_height"), MAX_HEIGHT), bump,
				"il mouse sulla collina in (%d, %d) trova quella casella" % [bump.x, bump.y])
	var flat: Vector2i = Vector2i(2, 2)
	assert_eq(Iso.screen_to_tile(Iso.cell_center_to_screen(flat.x, flat.y, 0.0),
			Callable(map, "get_height"), MAX_HEIGHT), flat,
			"il mouse sul piano trova la casella piatta")
	assert_eq(Iso.screen_to_tile(Iso.cell_center_to_screen(100, 100, 0.0),
			Callable(map, "get_height"), MAX_HEIGHT), Vector2i(100, 100),
			"fuori dalla mappa la proiezione resta coerente")

func test_iso_map_rect_contains_the_island() -> void:
	var size: int = 128
	var rect: Rect2 = Iso.map_screen_rect(size, MAX_HEIGHT)
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(size - 1, 0), Vector2i(0, size - 1),
			Vector2i(size - 1, size - 1)]:
		var point: Vector2 = Iso.tile_to_screen(float(corner.x), float(corner.y), 0.0)
		assert_true(rect.has_point(point), "angolo (%d, %d) dentro il rettangolo" % [corner.x, corner.y])
	assert_true(rect.has_point(Iso.tile_to_screen(64.0, 64.0, float(MAX_HEIGHT))),
			"la cima più alta sta dentro il rettangolo")
	assert_true(rect.size.x > 0.0 and rect.size.y > 0.0, "rettangolo con dimensioni vere")

func test_palette_spring_colors_are_the_example_ones() -> void:
	var expected: Dictionary = {
		TerrainMap.BIOME_WATER: Color8(58, 128, 190),
		TerrainMap.BIOME_SAND: Color8(222, 206, 142),
		TerrainMap.BIOME_GRASS: Color8(112, 178, 82),
		TerrainMap.BIOME_FOREST: Color8(76, 146, 66),
		TerrainMap.BIOME_ROCK: Color8(140, 134, 126),
		TerrainMap.BIOME_SNOW: Color8(236, 240, 246),
	}
	for biome_id: int in expected:
		var color: Color = TerrainPalette.biome_color(
				int(biome_id), TerrainPalette.SEASON_SPRING)
		assert_true(color.is_equal_approx(expected[biome_id]),
				"colore di primavera del bioma %d" % int(biome_id))

func test_palette_colors_valid_for_every_biome_and_season() -> void:
	var bad: int = 0
	var sample: String = ""
	for biome_id: int in range(TerrainMap.BIOME_COUNT):
		for season: int in range(TerrainPalette.SEASON_COUNT):
			var top: Color = TerrainPalette.biome_color(biome_id, season)
			var cell: Color = TerrainPalette.cell_color(biome_id, season, 11, 5)
			var light: Color = TerrainPalette.side_color(biome_id, true)
			var dark: Color = TerrainPalette.side_color(biome_id, false)
			if not (_is_valid_color(top) and _is_valid_color(cell) \
					and _is_valid_color(light) and _is_valid_color(dark)):
				bad += 1
				if sample.is_empty():
					sample = "bioma %d, stagione %d" % [biome_id, season]
	assert_eq(bad, 0, "colori fuori da 0..1: " + sample)
	assert_true(TerrainPalette.biome_color(-1, 0).is_equal_approx(TerrainPalette.FALLBACK_COLOR),
			"bioma inesistente: colore di ripiego")

func test_palette_seasons_change_grass_and_forest() -> void:
	var grass_winter: Color = TerrainPalette.biome_color(
			TerrainMap.BIOME_GRASS, TerrainPalette.SEASON_WINTER)
	var grass_summer: Color = TerrainPalette.biome_color(
			TerrainMap.BIOME_GRASS, TerrainPalette.SEASON_SUMMER)
	var grass_autumn: Color = TerrainPalette.biome_color(
			TerrainMap.BIOME_GRASS, TerrainPalette.SEASON_AUTUMN)
	assert_ne(grass_winter, grass_summer, "il prato d'inverno è diverso da quello d'estate")
	assert_ne(grass_autumn, grass_summer, "il prato d'autunno è diverso da quello d'estate")
	assert_true(grass_winter.get_luminance() > grass_summer.get_luminance(),
			"d'inverno il prato è più chiaro (coperto di neve)")
	assert_true(grass_autumn.r > grass_summer.r, "d'autunno il prato vira verso l'arancio")
	assert_ne(TerrainPalette.biome_color(TerrainMap.BIOME_FOREST, TerrainPalette.SEASON_WINTER),
			TerrainPalette.biome_color(TerrainMap.BIOME_FOREST, TerrainPalette.SEASON_AUTUMN),
			"la foresta cambia con la stagione")

func test_palette_hash_and_variation_are_pure() -> void:
	assert_eq(TerrainPalette.hash01(7, 3, TerrainPalette.SALT_TREE),
			TerrainPalette.hash01(7, 3, TerrainPalette.SALT_TREE), "lo stesso hash due volte")
	assert_ne(TerrainPalette.hash01(7, 3, TerrainPalette.SALT_TREE),
			TerrainPalette.hash01(3, 7, TerrainPalette.SALT_TREE), "l'ordine conta")
	assert_ne(TerrainPalette.hash01(7, 3, TerrainPalette.SALT_TREE),
			TerrainPalette.hash01(7, 3, TerrainPalette.SALT_ROCK), "il sale conta")
	var out_of_range: int = 0
	var lowest: float = 1.0
	var highest: float = 0.0
	for x: int in range(VARIATION_SPAN):
		for y: int in range(VARIATION_SPAN):
			var value: float = TerrainPalette.hash01(x, y, TerrainPalette.SALT_COLOR)
			if value < 0.0 or value >= 1.0:
				out_of_range += 1
			var variation: float = TerrainPalette.cell_variation(x, y)
			lowest = minf(lowest, variation)
			highest = maxf(highest, variation)
	assert_eq(out_of_range, 0, "hash sempre in 0..1")
	assert_true(lowest >= TerrainPalette.VARIATION_MIN - 0.0001, "variazione non sotto il minimo")
	assert_true(highest <= TerrainPalette.VARIATION_MIN + TerrainPalette.VARIATION_RANGE + 0.0001,
			"variazione non sopra il massimo")
	assert_true(highest - lowest > 0.05, "la variazione per casella si vede davvero")

func test_day_night_noon_is_brighter_than_midnight() -> void:
	var noon: Color = DayNight.color_for_minute(720)
	var midnight: Color = DayNight.color_for_minute(0)
	assert_true(noon.get_luminance() > midnight.get_luminance(),
			"mezzogiorno più chiaro di mezzanotte")
	assert_true(noon.is_equal_approx(DayNight.DAY), "a mezzogiorno la luce è bianca")
	assert_true(midnight.b > midnight.r, "di notte la luce è blu")
	assert_true(DayNight.color_for_minute(390).r > DayNight.color_for_minute(390).b,
			"all'alba la luce è aranciata")
	assert_true(DayNight.color_for_minute(1110).r > DayNight.color_for_minute(1110).b,
			"al tramonto la luce è aranciata")

func test_day_night_changes_smoothly() -> void:
	var biggest: float = 0.0
	var biggest_minute: int = 0
	for minute: int in range(MINUTES_PER_DAY):
		var step: float = _channel_distance(DayNight.color_for_minute(minute),
				DayNight.color_for_minute(minute + 1))
		if step > biggest:
			biggest = step
			biggest_minute = minute
	assert_true(biggest <= CONTINUITY_LIMIT,
			"salto troppo grande al minuto %d: %.3f" % [biggest_minute, biggest])
	assert_eq(DayNight.color_for_minute(0), DayNight.color_for_minute(MINUTES_PER_DAY),
			"la giornata si chiude su se stessa")
	assert_eq(DayNight.color_for_minute(-60), DayNight.color_for_minute(MINUTES_PER_DAY - 60),
			"i minuti negativi rientrano nel giro")

func test_chunk_arrays_are_triangles_with_colors() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.terrain = _terrain_of(world)
	var map: TerrainMap = renderer.terrain.map
	var problems: String = ""
	for chunk: int in range(map.chunk_count()):
		var arrays: Array = renderer.build_chunk_arrays(chunk, TerrainPalette.SEASON_SPRING)
		var vertices: PackedVector2Array = arrays[0]
		var colors: PackedColorArray = arrays[1]
		if vertices.size() == 0:
			problems += " chunk %d vuoto;" % chunk
		if vertices.size() % 3 != 0:
			problems += " chunk %d: %d vertici non è multiplo di 3;" \
					% [chunk, vertices.size()]
		if colors.size() != vertices.size():
			problems += " chunk %d: %d colori per %d vertici;" \
					% [chunk, colors.size(), vertices.size()]
	assert_eq(problems, "", "mesh dei chunk:")
	renderer.free()

func test_chunk_arrays_are_deterministic() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.terrain = _terrain_of(world)
	for season: int in range(TerrainPalette.SEASON_COUNT):
		var first: Array = renderer.build_chunk_arrays(5, season)
		var second: Array = renderer.build_chunk_arrays(5, season)
		assert_eq(first[0], second[0], "stessi vertici due volte, stagione %d" % season)
		assert_eq(first[1], second[1], "stessi colori due volte, stagione %d" % season)
	renderer.free()

func test_chunk_arrays_change_with_season() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.terrain = _terrain_of(world)
	var spring: Array = renderer.build_chunk_arrays(0, TerrainPalette.SEASON_SPRING)
	var winter: Array = renderer.build_chunk_arrays(0, TerrainPalette.SEASON_WINTER)
	assert_eq(spring[0].size(), winter[0].size(), "la forma del chunk non cambia con la stagione")
	assert_ne(spring[1], winter[1], "i colori del chunk cambiano con la stagione")
	renderer.free()

func test_renderer_without_terrain_gives_empty_arrays() -> void:
	var renderer: TerrainRenderer = TerrainRenderer.new()
	var arrays: Array = renderer.build_chunk_arrays(0, TerrainPalette.SEASON_SPRING)
	assert_eq((arrays[0] as PackedVector2Array).size(), 0, "senza terreno non ci sono vertici")
	assert_eq((arrays[1] as PackedColorArray).size(), 0, "senza terreno non ci sono colori")
	assert_eq(renderer.world_bounds(), Rect2(), "senza terreno non c'è rettangolo")
	renderer.free()

func test_building_all_chunks_does_not_change_the_world() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.terrain = _terrain_of(world)
	var before: int = world.state_hash()
	var vertices: int = 0
	for season: int in range(TerrainPalette.SEASON_COUNT):
		for chunk: int in range(renderer.terrain.map.chunk_count()):
			var arrays: Array = renderer.build_chunk_arrays(chunk, season)
			vertices += (arrays[0] as PackedVector2Array).size()
	assert_true(vertices > 0, "ho costruito davvero delle mesh: %d vertici" % vertices)
	assert_eq(world.state_hash(), before, "disegnare non cambia lo stato del mondo")
	renderer.free()

func _has_vertex_with_color(vertices: PackedVector2Array, colors: PackedColorArray,
		point: Vector2, color: Color) -> bool:
	for index: int in range(vertices.size()):
		if vertices[index].distance_to(point) < 0.01 and colors[index].is_equal_approx(color):
			return true
	return false

func test_renderer_sides_follow_the_neighbour_heights() -> void:
	var map: TerrainMap = TerrainMap.new(8, 8)
	for y: int in range(8):
		for x: int in range(8):
			map.set_biome(x, y, TerrainMap.BIOME_GRASS)
	# Una collina alta 5 con due vicini di altezza diversa: il fianco chiaro
	# guarda il vicino in y + 1, quello scuro il vicino in x + 1.
	map.set_height(3, 3, 5)
	map.set_height(3, 4, 2)
	map.set_height(4, 3, 1)
	var terrain: TerrainSystem = TerrainSystem.new()
	terrain.map = map
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.terrain = terrain
	var arrays: Array = renderer.build_chunk_arrays(0, TerrainPalette.SEASON_SPRING)
	var vertices: PackedVector2Array = arrays[0]
	var colors: PackedColorArray = arrays[1]
	assert_true(_has_vertex_with_color(vertices, colors, Iso.tile_to_screen(3.0, 4.0, 2.0),
			TerrainPalette.side_color(TerrainMap.BIOME_GRASS, true)),
			"il fianco chiaro scende fino al vicino in y + 1")
	assert_true(_has_vertex_with_color(vertices, colors, Iso.tile_to_screen(4.0, 3.0, 1.0),
			TerrainPalette.side_color(TerrainMap.BIOME_GRASS, false)),
			"il fianco scuro scende fino al vicino in x + 1")
	# Il tetto della collina è alla sua altezza, non a quella dei vicini.
	assert_true(_has_vertex_with_color(vertices, colors, Iso.tile_to_screen(3.0, 3.0, 5.0),
			TerrainPalette.cell_color(TerrainMap.BIOME_GRASS, TerrainPalette.SEASON_SPRING, 3, 3)),
			"il tetto della collina sta alla sua altezza")
	renderer.free()

func test_renderer_rebuilds_only_dirty_chunks() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.setup(_terrain_of(world))
	# Due mesh per chunk: il terreno e le sue piante (si rifanno separatamente).
	assert_eq(renderer.get_child_count(), 32, "due nodi mesh per ogni chunk")
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 16,
			"al primo fotogramma si costruiscono tutti i chunk")
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 0, "senza cambiamenti non si ricostruisce niente")
	# Un comando divino cambia una casella lontana dai bordi di chunk: si rifà
	# solo il chunk che la contiene.
	world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": 40, "y": 4, "height": 3}, world.clock.tick)
	world.step()
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 1, "ricostruito un chunk solo")
	renderer.free()

func test_renderer_rebuilds_all_on_season_change() -> void:
	var world: World = _generated(WORLD_SEED)
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.clock = world.clock
	renderer.setup(_terrain_of(world))
	renderer._process(0.0)
	assert_eq(renderer.season, TerrainPalette.SEASON_SPRING, "si parte dalla primavera")
	var chunks: int = renderer.terrain.map.chunk_count()
	# Le altre stagioni si preparano una volta sola, prima che servano.
	renderer.prepare_all_now()
	assert_eq(renderer.pending_preparations(), 0, "tutte le stagioni sono pronte")
	world.clock.tick = WorldClock.TICKS_PER_SEASON
	var before: int = world.state_hash()
	renderer._process(0.0)
	assert_eq(renderer.season, TerrainPalette.SEASON_SUMMER, "la stagione segue l'orologio")
	# O1 bis: al cambio di stagione non si ricostruisce nessuna mesh, si
	# scambiano quelle preparate, poche per fotogramma.
	assert_eq(renderer.rebuilt_chunks_last_frame, 0, "niente da ricostruire")
	assert_eq(renderer.swapped_chunks_last_frame, TerrainRenderer.MAX_SWAPS_PER_FRAME,
			"al cambio di stagione si scambiano poche mesh per fotogramma")
	var frames: int = 1
	var total: int = renderer.swapped_chunks_last_frame
	while total < chunks and frames < 100:
		renderer._process(0.0)
		total += renderer.swapped_chunks_last_frame
		frames += 1
	assert_eq(total, chunks, "alla fine tutti i chunk mostrano la stagione nuova")
	assert_true(frames <= ceili(float(chunks) / float(TerrainRenderer.MAX_SWAPS_PER_FRAME)),
			"tutti i chunk scambiati entro %d fotogrammi, non in %d"
					% [ceili(float(chunks) / float(TerrainRenderer.MAX_SWAPS_PER_FRAME)), frames])
	assert_eq(world.state_hash(), before, "ridisegnare non cambia lo stato del mondo")
	renderer.free()

func test_runner_starts_in_daylight() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	assert_eq(runner.world.clock.hour(), SimulationRunner.START_HOUR,
			"il mondo comincia all'ora di partenza")
	assert_true(DayNight.color_for_minute(runner.world.clock.minute_of_day()).get_luminance() > 0.9,
			"a quell'ora la luce è quella piena del giorno")
	runner.free()

func test_runner_speed_multiplies_ticks() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	var before: int = runner.world.clock.tick
	runner.set_speed(10)
	var executed: int = runner.run_frame(1.0)
	assert_eq(executed, 10, "a 10x un secondo reale vale dieci tick")
	assert_eq(runner.world.clock.tick, before + 10, "il mondo è avanzato di dieci tick")
	assert_true(runner.real_speed > 0.0, "la velocità reale sale sopra zero")
	runner.free()

func test_runner_paused_does_not_advance() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	var before: int = runner.world.clock.tick
	runner.set_speed(0)
	assert_eq(runner.run_frame(5.0), 0, "in pausa nessun tick")
	assert_eq(runner.world.clock.tick, before, "in pausa il mondo non avanza")
	runner.free()

func test_runner_ignores_unknown_speeds() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	runner.set_speed(77)
	assert_eq(runner.speed, 1, "una velocità non ammessa non cambia niente")
	runner.set_speed(1000)
	assert_eq(runner.speed, 1000, "una velocità ammessa viene presa")
	runner.free()

func test_runner_discards_backlog_over_budget() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	runner.set_speed(1000)
	# Budget a zero: dopo il primo tick il fotogramma è finito, gli altri 999
	# vengono buttati via invece di accumularsi.
	runner.frame_budget_usec = 0
	var before: int = runner.world.clock.tick
	var executed: int = runner.run_frame(1.0)
	assert_eq(executed, 1, "eseguito un solo tick")
	assert_eq(runner.discarded_ticks_last_frame, 999, "gli altri tick sono scartati")
	assert_eq(runner.world.clock.tick, before + 1, "il mondo avanza di un tick solo")
	assert_eq(runner.run_frame(0.0), 0, "l'arretrato non torna nel fotogramma dopo")
	assert_eq(runner.world.clock.tick, before + 1, "il mondo non è avanzato ancora")
	runner.free()

func test_runner_new_world_changes_seed_and_map() -> void:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	var first_heights: PackedByteArray = runner.terrain.map.height.duplicate()
	runner.new_world(WORLD_SEED + 1)
	assert_eq(runner.world_seed, WORLD_SEED + 1, "il seme è quello nuovo")
	assert_eq(runner.world.world_seed, WORLD_SEED + 1, "anche il mondo ha il seme nuovo")
	assert_ne(runner.terrain.map.height, first_heights, "la mappa è rigenerata")
	assert_eq(runner.world.clock.hour(), SimulationRunner.START_HOUR,
			"il mondo nuovo riparte dall'ora di partenza")
	assert_eq(runner.world.clock.day_of_season(), 0, "il mondo nuovo riparte dal primo giorno")
	runner.free()

func test_camera_fits_the_island() -> void:
	var camera: CameraController = CameraController.new()
	var viewport: Vector2 = Vector2(1280.0, 720.0)
	# Isola piccola (mappa da 32 caselle): entra tutta nella finestra.
	var small: Rect2 = Iso.map_screen_rect(32, MAX_HEIGHT)
	camera.fit_to_rect(small, viewport)
	assert_eq(camera.position, small.get_center(), "la camera guarda il centro dell'isola")
	assert_true(camera.zoom.x >= CameraController.MIN_ZOOM, "zoom non sotto il minimo")
	assert_true(camera.zoom.x <= CameraController.MAX_ZOOM, "zoom non sopra il massimo")
	assert_true(small.size.x * camera.zoom.x <= viewport.x, "l'isola ci sta in larghezza")
	assert_true(small.size.y * camera.zoom.y <= viewport.y, "l'isola ci sta in altezza")
	# La mappa vera (128 caselle) è larga 6144 pixel di mondo: con lo zoom
	# minimo (0.0625, abbassato per stare a 480×320) ora entra tutta anche a
	# 1280×720, quindi la camera usa lo zoom che serve davvero e resta al centro.
	var full: Rect2 = Iso.map_screen_rect(128, MAX_HEIGHT)
	camera.fit_to_rect(full, viewport)
	assert_eq(camera.position, full.get_center(), "al centro anche con la mappa vera")
	assert_true(full.size.x * camera.zoom.x <= viewport.x,
			"con lo zoom minimo attuale la mappa vera ci sta in larghezza")
	assert_true(full.size.y * camera.zoom.y <= viewport.y,
			"con lo zoom minimo attuale la mappa vera ci sta in altezza")
	assert_true(camera.zoom.x > CameraController.MIN_ZOOM,
			"a 1280×720 lo zoom minimo non serve: basta quello calcolato")
	# Con una finestra grande l'isola intera ci sta.
	var wide: Vector2 = Vector2(8192.0, 4096.0)
	camera.fit_to_rect(full, wide)
	assert_true(full.size.x * camera.zoom.x <= wide.x, "in una finestra grande ci sta tutta")
	assert_true(full.size.y * camera.zoom.y <= wide.y, "in una finestra grande ci sta tutta")
	camera.free()

func test_camera_zoom_limits() -> void:
	var camera: CameraController = CameraController.new()
	camera.fit_to_rect(Rect2(-1.0, -1.0, 2.0, 2.0), Vector2(1280.0, 720.0))
	assert_eq(camera.zoom.x, CameraController.MAX_ZOOM, "un'isola minuscola arriva allo zoom massimo")
	camera.fit_to_rect(Rect2(-10000.0, -10000.0, 20000.0, 20000.0), Vector2(1280.0, 720.0))
	assert_eq(camera.zoom.x, CameraController.MIN_ZOOM, "un'isola enorme arriva allo zoom minimo")
	camera.free()
