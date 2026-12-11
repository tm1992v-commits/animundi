# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test della parte «disegno» del compito 4c: piante dentro la mesh del loro
## chunk, stagioni senza scatti (O1), villaggio (case, piazza, magazzino) e
## figurine delle persone (misure, colori, scelta, interpolazione, profondità).
##
## Nessuno di questi test deve cambiare lo stato del mondo: la grafica legge e
## disegna, non tocca la simulazione. Nessuno apre una finestra.

const WORLD_SEED: int = 12345
## Oltre questa distanza dal centro della casella un vertice di pianta è sbagliato.
const PLANT_RADIUS: float = 70.0
## Tick di attesa prima di trovare qualcuno che cammina.
const WALK_SEARCH_TICKS: int = 400

## Un mondo pronto da disegnare (terreno, natura e vita generati dal seme).
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Renderer del terreno agganciato al mondo, con o senza le piante della natura.
func _terrain_renderer(runner: SimulationRunner, with_nature: bool) -> TerrainRenderer:
	var renderer: TerrainRenderer = TerrainRenderer.new()
	renderer.clock = runner.world.clock
	if with_nature:
		renderer.nature = runner.nature
	renderer.setup(runner.terrain)
	return renderer

func _count_color(colors: PackedColorArray, color: Color) -> int:
	var total: int = 0
	for entry: Color in colors:
		if entry.is_equal_approx(color):
			total += 1
	return total

## Indici delle piante che stanno nel chunk `chunk`.
func _plants_in_chunk(runner: SimulationRunner, chunk: int) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for plant: int in range(runner.nature.plant_count()):
		if runner.terrain.map.chunk_of(runner.nature.plant_x[plant],
				runner.nature.plant_y[plant]) == chunk:
			found.append(plant)
	return found

## Primo chunk che contiene almeno una pianta; -1 se non ce ne sono.
func _first_plant_chunk(runner: SimulationRunner) -> int:
	for plant: int in range(runner.nature.plant_count()):
		var chunk: int = runner.terrain.map.chunk_of(runner.nature.plant_x[plant],
				runner.nature.plant_y[plant])
		if chunk >= 0:
			return chunk
	return -1

## Prima casella che porta un cespuglio (non un albero da frutto).
func _bush_cell() -> Vector2i:
	var cell: Vector2i = Vector2i(0, 0)
	while PlantPainter.is_fruit_tree(cell.x, cell.y):
		cell.x += 1
	return cell

# --- piante ------------------------------------------------------------------

func test_plant_painter_follows_the_approved_seasons() -> void:
	assert_eq(PlantPainter.dot_count(TerrainPalette.SEASON_SPRING), 7, "fiori in primavera")
	assert_eq(PlantPainter.dot_count(TerrainPalette.SEASON_SUMMER), 10, "frutti d'estate")
	assert_eq(PlantPainter.dot_count(TerrainPalette.SEASON_AUTUMN), 3, "pochi d'autunno")
	assert_eq(PlantPainter.dot_count(TerrainPalette.SEASON_WINTER), 0, "niente d'inverno")
	assert_eq(PlantPainter.dot_color(TerrainPalette.SEASON_SPRING), PlantPainter.FLOWER_WHITE,
			"i fiori sono bianchi")
	assert_eq(PlantPainter.dot_color(TerrainPalette.SEASON_SUMMER), PlantPainter.BERRY_RED,
			"le bacche d'estate sono rosse")
	assert_true(PlantPainter.has_crown(TerrainPalette.SEASON_SPRING), "in primavera la chioma c'è")
	assert_false(PlantPainter.has_crown(TerrainPalette.SEASON_WINTER), "d'inverno è spoglio")
	assert_ne(PlantPainter.leaves_color(TerrainPalette.SEASON_SPRING),
			PlantPainter.leaves_color(TerrainPalette.SEASON_WINTER),
			"le foglie cambiano con la stagione")
	assert_ne(PlantPainter.crown_color(TerrainPalette.SEASON_SUMMER),
			PlantPainter.crown_color(TerrainPalette.SEASON_AUTUMN),
			"la chioma d'autunno è diversa da quella d'estate")

func test_plant_painter_without_food_shows_no_dots() -> void:
	for season: int in range(TerrainPalette.SEASON_COUNT):
		assert_false(PlantPainter.shows_dots(season, false),
				"una pianta senza cibo non mostra niente, stagione %d" % season)
	assert_true(PlantPainter.shows_dots(TerrainPalette.SEASON_SUMMER, true),
			"con il cibo d'estate mostra le bacche")
	assert_false(PlantPainter.shows_dots(TerrainPalette.SEASON_WINTER, true),
			"d'inverno non mostra niente nemmeno con il cibo")

func test_plant_painter_is_pure_and_deterministic() -> void:
	var first: Array[Vector2] = []
	var first_colors: Array[Color] = []
	var second: Array[Vector2] = []
	var second_colors: Array[Color] = []
	PlantPainter.append_plant(first, first_colors, 20, 30, 2.0, Vector2(96.0, 48.0),
			TerrainPalette.SEASON_SUMMER, true, TerrainPalette.GRASS_SPRING)
	PlantPainter.append_plant(second, second_colors, 20, 30, 2.0, Vector2(96.0, 48.0),
			TerrainPalette.SEASON_SUMMER, true, TerrainPalette.GRASS_SPRING)
	assert_eq(first, second, "la stessa pianta due volte dà gli stessi vertici")
	assert_eq(first_colors, second_colors, "la stessa pianta due volte dà gli stessi colori")
	assert_eq(first.size(), first_colors.size(), "un colore per vertice")

func test_plant_geometry_sits_on_its_cell() -> void:
	var vertices: Array[Vector2] = []
	var colors: Array[Color] = []
	PlantPainter.append_plant(vertices, colors, 10, 12, 2.0, Vector2.ZERO,
			TerrainPalette.SEASON_SUMMER, true, TerrainPalette.GRASS_SPRING)
	assert_true(vertices.size() > 0, "la pianta ha dei vertici")
	assert_eq(vertices.size() % 3, 0, "i vertici sono triangoli")
	var centre: Vector2 = Iso.cell_center_to_screen(10, 12, 2.0)
	var far: int = 0
	for point: Vector2 in vertices:
		if point.distance_to(centre) > PLANT_RADIUS:
			far += 1
	assert_eq(far, 0, "tutti i vertici stanno attorno alla casella della pianta")

func test_plant_dots_disappear_when_the_food_is_gone() -> void:
	var cell: Vector2i = _bush_cell()
	assert_false(PlantPainter.is_fruit_tree(cell.x, cell.y), "la casella scelta ha un cespuglio")
	var with_food: Array[Vector2] = []
	var with_food_colors: Array[Color] = []
	var empty: Array[Vector2] = []
	var empty_colors: Array[Color] = []
	PlantPainter.append_plant(with_food, with_food_colors, cell.x, cell.y, 1.0, Vector2.ZERO,
			TerrainPalette.SEASON_SUMMER, true, TerrainPalette.GRASS_SPRING)
	PlantPainter.append_plant(empty, empty_colors, cell.x, cell.y, 1.0, Vector2.ZERO,
			TerrainPalette.SEASON_SUMMER, false, TerrainPalette.GRASS_SPRING)
	assert_eq(_count_color(empty_colors, PlantPainter.BERRY_RED), 0,
			"senza cibo non ci sono bacche")
	assert_true(_count_color(with_food_colors, PlantPainter.BERRY_RED) > 0,
			"con il cibo le bacche ci sono")
	assert_eq(with_food.size() - empty.size(),
			PlantPainter.dot_count(TerrainPalette.SEASON_SUMMER) * PlantPainter.DOT_VERTICES,
			"i vertici in più sono esattamente i puntini")

func test_plants_are_drawn_inside_their_own_chunk() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var with_nature: TerrainRenderer = _terrain_renderer(runner, true)
	var without_nature: TerrainRenderer = _terrain_renderer(runner, false)
	var map: TerrainMap = runner.terrain.map
	var plant_chunks: Dictionary = {}
	for plant: int in range(runner.nature.plant_count()):
		plant_chunks[map.chunk_of(runner.nature.plant_x[plant],
				runner.nature.plant_y[plant])] = true
	assert_true(plant_chunks.size() > 0, "il mondo ha piante")
	var grown: int = 0
	var changed_without_plants: int = 0
	for chunk: int in range(map.chunk_count()):
		var with_plants: Array = with_nature.build_chunk_arrays(chunk,
				TerrainPalette.SEASON_SPRING)
		var plain: Array = without_nature.build_chunk_arrays(chunk, TerrainPalette.SEASON_SPRING)
		var with_vertices: PackedVector2Array = with_plants[0]
		var plain_vertices: PackedVector2Array = plain[0]
		if plant_chunks.has(chunk):
			if with_vertices.size() > plain_vertices.size():
				grown += 1
		elif with_vertices != plain_vertices:
			changed_without_plants += 1
	assert_true(grown > 0, "i chunk con le piante hanno più vertici")
	assert_eq(changed_without_plants, 0, "i chunk senza piante non cambiano")
	with_nature.free()
	without_nature.free()
	runner.free()

func test_renderer_rebuilds_only_the_chunk_of_plants_that_lose_food() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	var chunks: int = runner.terrain.map.chunk_count()
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, chunks, "il primo fotogramma costruisce tutto")
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 0, "senza cambiamenti non si rifà niente")
	var chunk: int = _first_plant_chunk(runner)
	var plants: PackedInt32Array = _plants_in_chunk(runner, chunk)
	assert_true(plants.size() > 0, "il chunk scelto ha delle piante")
	for plant: int in plants:
		runner.nature.plant_food[plant] = 0
	runner.world.clock.advance()
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 1,
			"cambiano solo le piante di un chunk: si rifà un chunk solo")
	var colors: PackedColorArray = renderer.build_chunk_arrays(chunk,
			TerrainPalette.SEASON_SPRING)[1]
	assert_eq(_count_color(colors, PlantPainter.FLOWER_WHITE), 0,
			"le piante senza cibo non mostrano più i fiori")
	runner.world.clock.advance()
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 0, "e poi non c'è più niente da rifare")
	renderer.free()
	runner.free()

func test_the_season_change_swaps_the_prepared_meshes() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	renderer._process(0.0)
	var chunks: int = runner.terrain.map.chunk_count()
	# La preparazione delle altre stagioni finisce in pochi fotogrammi.
	renderer.prepare_all_now()
	assert_eq(renderer.pending_preparations(), 0, "tutte le mesh sono pronte")
	for season: int in range(TerrainRenderer.SEASON_COUNT):
		for chunk: int in range(chunks):
			assert_true(renderer.is_terrain_ready(chunk, season),
					"terreno pronto, chunk %d stagione %d" % [chunk, season])
	runner.world.clock.tick = WorldClock.TICKS_PER_SEASON
	var before: int = runner.world.state_hash()
	var frames: int = 0
	var swapped: int = 0
	while frames < 100 and swapped < chunks:
		renderer._process(0.0)
		assert_true(renderer.swapped_chunks_last_frame <= TerrainRenderer.MAX_SWAPS_PER_FRAME,
				"al massimo %d chunk per fotogramma, non %d"
						% [TerrainRenderer.MAX_SWAPS_PER_FRAME,
								renderer.swapped_chunks_last_frame])
		swapped += renderer.swapped_chunks_last_frame
		frames += 1
	assert_eq(renderer.season, TerrainPalette.SEASON_SUMMER, "la stagione è cambiata")
	assert_eq(swapped, chunks, "a tutti i chunk si è scambiata la mesh")
	assert_eq(renderer.rebuilt_chunks_last_frame, 0,
			"al cambio di stagione non si ricostruisce niente: si scambia e basta")
	assert_true(frames <= ceili(float(chunks) / float(TerrainRenderer.MAX_SWAPS_PER_FRAME)),
			"il cambio finisce entro %d fotogrammi, non %d"
					% [ceili(float(chunks) / float(TerrainRenderer.MAX_SWAPS_PER_FRAME)), frames])
	# La mesh mostrata è proprio quella preparata per l'estate.
	for chunk: int in range(chunks):
		assert_eq(renderer.shown_terrain_mesh(chunk),
				renderer.cached_terrain_mesh(chunk, TerrainPalette.SEASON_SUMMER),
				"il chunk %d mostra la mesh d'estate preparata prima" % chunk)
	assert_eq(runner.world.state_hash(), before, "il cambio di stagione non cambia il mondo")
	renderer.free()
	runner.free()

func test_the_prepared_meshes_are_the_ones_the_renderer_would_build() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	renderer._process(0.0)
	renderer.prepare_all_now()
	var map: TerrainMap = runner.terrain.map
	var mismatches: String = ""
	for season: int in range(TerrainRenderer.SEASON_COUNT):
		for chunk: int in range(map.chunk_count()):
			var fresh_terrain: Array = renderer.build_terrain_arrays(chunk, season)
			var prepared_terrain: Array = _mesh_arrays_of(
					renderer.cached_terrain_mesh(chunk, season))
			if prepared_terrain[0] != fresh_terrain[0]:
				mismatches += " terreno %d/%d" % [chunk, season]
			elif not _same_colors(prepared_terrain[1], fresh_terrain[1]):
				mismatches += " colori terreno %d/%d" % [chunk, season]
			var fresh_plants: Array = renderer.build_plant_arrays(chunk, season)
			var prepared_plants: Array = _mesh_arrays_of(
					renderer.cached_plant_mesh(chunk, season))
			if prepared_plants[0] != fresh_plants[0]:
				mismatches += " piante %d/%d" % [chunk, season]
			elif not _same_colors(prepared_plants[1], fresh_plants[1]):
				mismatches += " colori piante %d/%d" % [chunk, season]
	assert_eq(mismatches, "", "mesh preparate diverse da quelle appena costruite:")
	renderer.free()
	runner.free()

## Vertici e colori di tutte le superfici di una mesh (ogni fetta è una
## superficie), nell'ordine in cui sono state aggiunte.
func _mesh_arrays_of(mesh: ArrayMesh) -> Array:
	var vertices: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	if mesh == null:
		return [vertices, colors]
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
	return [vertices, colors]

## Vero se due tabelle di colori sono uguali: la mesh conserva i colori a 8 bit
## per canale (troncando), quindi si accetta meno di due passi di 1/255.
func _same_colors(first: PackedColorArray, second: PackedColorArray) -> bool:
	if first.size() != second.size():
		return false
	var tolerance: float = 1.5 / 255.0
	for index: int in range(first.size()):
		var left: Color = first[index]
		var right: Color = second[index]
		for channel: int in [0, 1, 2, 3]:
			if absf(left[channel] - right[channel]) > tolerance:
				return false
	return true

func test_the_slices_of_a_chunk_add_up_to_the_whole_chunk() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	var map: TerrainMap = runner.terrain.map
	var problems: String = ""
	for season: int in range(TerrainRenderer.SEASON_COUNT):
		for chunk: int in range(map.chunk_count()):
			var whole: Array = renderer.build_terrain_arrays(chunk, season)
			var sliced_vertices: PackedVector2Array = PackedVector2Array()
			var sliced_colors: PackedColorArray = PackedColorArray()
			var diagonals: int = renderer._diagonal_count(chunk)
			for slice: int in range(TerrainRenderer.SLICES_PER_CHUNK):
				var from_diagonal: int = (slice * diagonals) / TerrainRenderer.SLICES_PER_CHUNK
				var to_diagonal: int = ((slice + 1) * diagonals) / TerrainRenderer.SLICES_PER_CHUNK
				var part: Array = renderer.build_terrain_arrays(chunk, season, from_diagonal,
						to_diagonal)
				sliced_vertices.append_array(part[0])
				sliced_colors.append_array(part[1])
			if sliced_vertices != whole[0]:
				problems += " vertici %d/%d" % [chunk, season]
			elif sliced_colors != whole[1]:
				problems += " colori %d/%d" % [chunk, season]
	assert_eq(problems, "", "fette diverse dal chunk intero:")
	renderer.free()
	runner.free()

func test_the_preparation_is_spread_over_frames() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	renderer._process(0.0)
	var chunks: int = runner.terrain.map.chunk_count()
	var slots: int = chunks * TerrainRenderer.SEASON_COUNT
	# Al primo fotogramma è pronta solo la stagione corrente.
	for chunk: int in range(chunks):
		assert_true(renderer.is_terrain_ready(chunk, renderer.season),
				"il chunk %d della stagione corrente è pronto" % chunk)
		assert_true(renderer.is_plants_ready(chunk, renderer.season),
				"le piante del chunk %d sono pronte" % chunk)
	for season: int in range(TerrainRenderer.SEASON_COUNT):
		if season == renderer.season:
			continue
		assert_false(renderer.is_terrain_ready(0, season),
				"la stagione %d non è ancora pronta" % season)
	# Nei fotogrammi dopo, un pezzo per volta, senza fretta.
	var frames: int = 0
	var leftover: int = -1
	while renderer.pending_preparations() > 0 and frames < 500:
		renderer._process(0.0)
		var now: int = 0
		for season: int in range(TerrainRenderer.SEASON_COUNT):
			for chunk: int in range(chunks):
				if not renderer.is_terrain_ready(chunk, season):
					now += 1
		if frames == 0:
			assert_true(now > 0, "dopo un fotogramma c'è ancora lavoro da fare")
		leftover = now
		frames += 1
		assert_eq(renderer.rebuilt_chunks_last_frame, 0,
				"preparare una mesh non è ricostruire quello che si vede")
	assert_eq(leftover, 0, "alla fine tutte le mesh sono pronte")
	assert_true(frames > 1, "il lavoro è stato diviso in più fotogrammi: %d" % frames)
	assert_eq(renderer.pending_preparations(), 0, "la coda è vuota")
	assert_true(slots > 0, "il mondo ha %d caselle di cache" % slots)
	renderer.free()
	runner.free()

func test_a_terrain_command_invalidates_only_its_chunk() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	renderer._process(0.0)
	renderer.prepare_all_now()
	var chunks: int = runner.terrain.map.chunk_count()
	runner.world.commands.push(TerrainSystem.COMMAND_SET_HEIGHT,
			{"x": 40, "y": 4, "height": 3}, runner.world.clock.tick)
	runner.world.step()
	var touched: int = runner.terrain.map.chunk_of(40, 4)
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 1, "si rifà un chunk solo")
	for chunk: int in range(chunks):
		for season: int in range(TerrainRenderer.SEASON_COUNT):
			if chunk == touched:
				continue
			assert_true(renderer.is_terrain_ready(chunk, season),
					"il chunk %d stagione %d è rimasto pronto" % [chunk, season])
	assert_true(renderer.is_terrain_ready(touched, renderer.season),
			"il chunk toccato è già rifatto nella stagione corrente")
	assert_false(renderer.is_terrain_ready(touched,
			(renderer.season + 1) % TerrainRenderer.SEASON_COUNT),
			"le altre stagioni del chunk toccato tornano in coda")
	renderer.prepare_all_now()
	assert_eq(renderer.pending_preparations(), 0, "e poi si preparano tutte")
	var prepared: Array = _mesh_arrays_of(
			renderer.cached_terrain_mesh(touched, TerrainPalette.SEASON_AUTUMN))
	var fresh: Array = renderer.build_terrain_arrays(touched, TerrainPalette.SEASON_AUTUMN)
	assert_eq(prepared[0], fresh[0], "la mesh preparata dopo il comando è quella giusta")
	assert_true(_same_colors(prepared[1], fresh[1]), "anche i colori")
	renderer.free()
	runner.free()

func test_the_plant_mesh_of_every_season_follows_the_food() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, true)
	renderer._process(0.0)
	renderer.prepare_all_now()
	var chunk: int = _first_plant_chunk(runner)
	var plants: PackedInt32Array = _plants_in_chunk(runner, chunk)
	assert_true(plants.size() > 0, "il chunk scelto ha delle piante")
	for plant: int in plants:
		runner.nature.plant_food[plant] = 0
	runner.world.clock.advance()
	renderer._process(0.0)
	assert_eq(renderer.rebuilt_chunks_last_frame, 1, "si rifà un chunk solo")
	for season: int in range(TerrainRenderer.SEASON_COUNT):
		var prepared: Array = _mesh_arrays_of(renderer.cached_plant_mesh(chunk, season))
		var fresh: Array = renderer.build_plant_arrays(chunk, season)
		assert_eq(prepared[0], fresh[0], "piante senza cibo, stagione %d" % season)
		assert_true(_same_colors(prepared[1], fresh[1]),
				"colori delle piante senza cibo, stagione %d" % season)
	# E dopo il cambio di stagione si vede la mesh senza fiori.
	runner.world.clock.tick = WorldClock.TICKS_PER_SEASON
	for frame: int in range(50):
		renderer._process(0.0)
		if renderer.season == TerrainPalette.SEASON_SUMMER:
			break
	assert_eq(renderer.season, TerrainPalette.SEASON_SUMMER, "la stagione è cambiata")
	var summer_plants: PackedColorArray = _mesh_arrays_of(renderer.shown_plant_mesh(chunk))[1]
	assert_eq(_count_color(summer_plants, PlantPainter.FLOWER_WHITE), 0,
			"le piante senza cibo non mostrano fiori")
	renderer.free()
	runner.free()

func test_renderer_without_camera_has_no_visible_chunks() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var renderer: TerrainRenderer = _terrain_renderer(runner, false)
	assert_eq(renderer.visible_chunks().size(), 0, "senza camera non si sa cosa si vede")
	assert_eq(renderer.visible_world_rect(), Rect2(), "senza camera non c'è rettangolo")
	var rect: Rect2 = renderer.chunk_screen_rect(0)
	assert_true(rect.size.x > 0.0 and rect.size.y > 0.0, "il chunk ha una misura sullo schermo")
	assert_true(renderer.world_bounds().encloses(rect), "il chunk sta dentro l'isola")
	assert_eq(renderer.chunk_screen_rect(-1), Rect2(), "un chunk inesistente non ha rettangolo")
	renderer.free()
	runner.free()

# --- profondità --------------------------------------------------------------

func test_depth_order_grows_with_the_distance_from_the_viewer() -> void:
	var near: int = DepthOrder.z_for(0, 4, DepthOrder.TERRAIN)
	var far: int = DepthOrder.z_for(15, 4, DepthOrder.TERRAIN)
	assert_true(far > near, "il chunk in fondo si disegna dopo")
	assert_true(DepthOrder.z_for(5, 4, DepthOrder.PEOPLE)
			> DepthOrder.z_for(5, 4, DepthOrder.VILLAGE),
			"le persone stanno sopra il villaggio")
	assert_true(DepthOrder.z_for(5, 4, DepthOrder.VILLAGE)
			> DepthOrder.z_for(5, 4, DepthOrder.TERRAIN),
			"il villaggio sta sopra il terreno")
	assert_true(DepthOrder.z_for(5, 4, DepthOrder.PEOPLE)
			< DepthOrder.z_for(6, 4, DepthOrder.TERRAIN),
			"chi sta in un chunk più avanti copre tutto il chunk dietro")
	assert_eq(DepthOrder.depth_key(3.0, 4.0), 7.0, "la profondità di una casella è x + y")

# --- villaggio ---------------------------------------------------------------

func test_village_renderer_draws_plaza_warehouse_and_houses() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	var chunks: PackedInt32Array = village.built_chunks()
	assert_true(chunks.size() > 0, "il villaggio ha dei chunk da disegnare")
	var vertices_total: int = 0
	var has_paving: bool = false
	var has_warehouse: bool = false
	for chunk: int in chunks:
		var arrays: Array = village.built_arrays(chunk)
		var vertices: Array[Vector2] = arrays[0]
		var colors: Array[Color] = arrays[1]
		assert_eq(vertices.size() % 3, 0, "vertice ogni tre di un triangolo nel chunk %d" % chunk)
		assert_eq(colors.size(), vertices.size(), "un colore per vertice nel chunk %d" % chunk)
		vertices_total += vertices.size()
		var packed: PackedColorArray = PackedColorArray(colors)
		has_paving = has_paving or _count_color(packed, VillageRenderer.PAVING_DARK) > 0
		has_warehouse = has_warehouse or _count_color(packed,
				VillageRenderer.WAREHOUSE_ROOF_LIGHT) > 0
	assert_true(vertices_total > 0, "il villaggio ha dei vertici")
	assert_true(has_paving, "la piazza è lastricata")
	assert_true(has_warehouse, "il magazzino c'è")
	# Le case non sono più poligoni: sono ritagli del foglio della fabbrica
	# (il tetto, la porta e la finestra stanno dentro lo sprite).
	assert_eq(village.house_sprite_count(), runner.life.houses().size(),
			"ogni casa del villaggio è disegnata come sprite")
	village.free()
	runner.free()

func test_village_renderer_rebuilds_only_when_something_changes() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	assert_eq(village.rebuilds, 1, "il primo disegno si fa subito")
	village.refresh(false)
	assert_eq(village.rebuilds, 1, "senza cambiamenti non si rifà niente")
	runner.world.clock.advance()
	village.refresh(false)
	assert_eq(village.rebuilds, 1, "il tempo passa ma il villaggio non cambia")
	runner.life.village.stock += VillageRenderer.STOCK_STEP
	runner.world.clock.advance()
	village.refresh(false)
	assert_eq(village.rebuilds, 2, "con la scorta cambiata il mucchio si rifà")
	runner.world.clock.advance()
	village.refresh(false)
	assert_eq(village.rebuilds, 2, "e poi basta")
	village.free()
	runner.free()

## Vero se una delle mesh del villaggio contiene un vertice di quel colore.
func _has_color(village: VillageRenderer, color: Color) -> bool:
	for chunk: int in village.built_chunks():
		var colors: Array[Color] = village.built_arrays(chunk)[1]
		if _count_color(PackedColorArray(colors), color) > 0:
			return true
	return false

func test_village_houses_take_the_night_tone_only_at_night() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	assert_false(village.night, "il mondo comincia di giorno")
	assert_eq(village.house_tint(), Color.WHITE, "di giorno le case hanno il colore del foglio")
	runner.world.clock.tick = VillageRenderer.NIGHT_FROM_HOUR * WorldClock.TICKS_PER_HOUR
	village.refresh(false)
	assert_true(village.night, "a quell'ora è notte")
	assert_eq(village.house_tint(), VillageRenderer.HOUSE_NIGHT_TINT,
			"di notte le case si scaldano di tono")
	village.free()
	runner.free()

func test_village_heap_grows_with_the_stock() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	var info: Dictionary = runner.life.village_info()
	var chunk: int = runner.terrain.map.chunk_of(int(info["warehouse_x"]),
			int(info["warehouse_y"]))
	runner.life.village.stock = 0
	village.refresh(true)
	var empty_top: float = _heap_top(village, chunk)
	runner.life.village.stock = int(info["stock_capacity"])
	village.refresh(true)
	var full_top: float = _heap_top(village, chunk)
	assert_true(is_finite(empty_top) and is_finite(full_top), "il mucchio si vede in tutte e due")
	assert_true(full_top < empty_top, "con la scorta piena il mucchio è più alto (%.1f < %.1f)"
			% [full_top, empty_top])
	village.free()
	runner.free()

## Punto più alto (y minima) del mucchio di cibo nel chunk del magazzino.
func _heap_top(village: VillageRenderer, chunk: int) -> float:
	var arrays: Array = village.built_arrays(chunk)
	if arrays.is_empty():
		return INF
	var vertices: Array[Vector2] = arrays[0]
	var colors: Array[Color] = arrays[1]
	var top: float = INF
	for index: int in range(vertices.size()):
		var color: Color = colors[index]
		if color == VillageRenderer.HEAP_LIGHT or color == VillageRenderer.HEAP_DARK:
			top = minf(top, vertices[index].y)
	return top

# --- luoghi sacri e maledetti ------------------------------------------------

## Sposta tutti fuori scena (nessun testimone per caso), poi mette un gruppo su
## una casella e fa lì i miracoli chiesti, uno per passo.
func _stage_place(runner: SimulationRunner, ids: PackedInt32Array, start: int, count: int,
		cell: Vector2i, command_type: String, times: int) -> void:
	var life: LifeSystem = runner.life
	for step: int in range(times):
		for index: int in range(start, start + count):
			life.population.pos_x[int(ids[index])] = cell.x
			life.population.pos_y[int(ids[index])] = cell.y
			life.population.target_x[int(ids[index])] = -1
			life.population.target_y[int(ids[index])] = -1
		var victim: int = int(ids[start + step])
		var args: Dictionary = {"id": victim}
		if command_type == LifeSystem.COMMAND_HARM:
			args["amount"] = 0.3
		runner.world.commands.push(command_type, args, runner.world.clock.tick)
		runner.world.step()

## Un punto calpestabile lontano dalla piazza (per il secondo luogo).
func _far_walkable(life: LifeSystem, plaza: Vector2i, minimum: int) -> Vector2i:
	var map: TerrainMap = life._map
	if map == null:
		return Vector2i(-1, -1)
	for y: int in range(map.size):
		for x: int in range(map.size):
			if absi(x - plaza.x) + absi(y - plaza.y) < minimum:
				continue
			if life._walkable(x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## Impronta del disegno del villaggio: serve a dire se la mesh è cambiata.
func _village_arrays(village: VillageRenderer) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for chunk: int in village.built_chunks():
		var arrays: Array = village.built_arrays(chunk)
		parts.append("%d:%s:%s" % [chunk, str(arrays[0]), str(arrays[1])])
	return "|".join(parts)

## Un luogo sacro e uno maledetto cambiano la mesh del villaggio; senza il
## blocco delle credenze il disegno resta quello di prima.
func test_village_renderer_draws_places() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var life: LifeSystem = runner.life
	var plaza: Vector2i = life.village.plaza
	var plain: VillageRenderer = VillageRenderer.new()
	plain.clock = runner.world.clock
	plain.setup(life, runner.terrain)
	var plain_arrays: String = _village_arrays(plain)
	var empty: VillageRenderer = VillageRenderer.new()
	empty.clock = runner.world.clock
	empty.setup(life, runner.terrain, runner.belief)
	assert_eq(_village_arrays(empty), plain_arrays,
			"senza luoghi il disegno con le credenze è identico a quello di prima")
	var ids: PackedInt32Array = life.alive_ids()
	for id: int in ids:
		life.population.pos_x[id] = 5000
		life.population.pos_y[id] = 5000
		life.population.target_x[id] = -1
		life.population.target_y[id] = -1
	var cursed_cell: Vector2i = _far_walkable(life, plaza, 10)
	assert_true(cursed_cell.x >= 0, "c'è un punto lontano per il luogo maledetto")
	if cursed_cell.x < 0:
		plain.free()
		empty.free()
		runner.free()
		return
	_stage_place(runner, ids, 0, 8, plaza, LifeSystem.COMMAND_HEAL, 2)
	_stage_place(runner, ids, 8, 8, cursed_cell, LifeSystem.COMMAND_HARM, 2)
	var missing: int = (WorldClock.TICKS_PER_DAY
			- runner.world.clock.tick % WorldClock.TICKS_PER_DAY) % WorldClock.TICKS_PER_DAY
	runner.world.run(missing + 1)
	assert_eq(runner.belief.places().size(), 2, "sono nati il luogo sacro e quello maledetto")
	empty.refresh(true)
	assert_ne(_village_arrays(empty), plain_arrays, "con i luoghi la mesh del villaggio cambia")
	assert_true(_has_color(empty, VillageRenderer.SACRED_FLAME),
			"il luogo sacro ha la fiamma dorata")
	assert_true(_has_color(empty, VillageRenderer.SACRED_STONE_LIGHT),
			"e le pietre chiare")
	assert_true(_has_color(empty, VillageRenderer.CURSED_GROUND),
			"il luogo maledetto ha la macchia sul terreno")
	assert_true(_has_color(empty, VillageRenderer.CURSED_STONE_DARK),
			"e le pietre scure")
	empty.free()
	plain.free()
	runner.free()

# --- persone -----------------------------------------------------------------

func _people_of(runner: SimulationRunner) -> PeopleRenderer:
	var people: PeopleRenderer = PeopleRenderer.new()
	people.setup(runner.life, runner.terrain, runner.world.clock)
	return people

func test_people_renderer_draws_every_alive_person_once() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.016)
	var alive: int = runner.life.alive_count()
	assert_true(alive > 0, "il mondo ha gente viva")
	assert_eq(people.drawn_last_frame, alive, "disegnate tutte le persone vive")
	var entries: Array[Dictionary] = people.entries_snapshot()
	assert_eq(entries.size(), alive, "una figurina per persona")
	var bounds: Rect2 = Iso.map_screen_rect(runner.terrain.map.size,
			runner.terrain.max_height()).grow(PLANT_RADIUS)
	var outside: int = 0
	for entry: Dictionary in entries:
		if not bounds.has_point(Vector2(float(entry["x"]), float(entry["y"]))):
			outside += 1
	assert_eq(outside, 0, "tutte le figurine stanno sull'isola")
	people.free()
	runner.free()

func test_people_renderer_sizes_children_and_elders() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	# Un anziano vero: si invecchia di settant'anni la prima persona viva, così
	# la regola «anziani più bassi e più chiari» si può vedere subito.
	var adult: int = runner.life.alive_ids()[0]
	runner.life.population.birth_tick[adult] -= 70 * WorldClock.TICKS_PER_YEAR
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.016)
	var tick: int = runner.world.clock.tick
	var children: int = 0
	var elders: int = 0
	for id: int in runner.life.alive_ids():
		var age: int = runner.life.population.age_years(id, tick)
		if age < PeopleRenderer.CHILD_AGE:
			children += 1
		elif age >= PeopleRenderer.ELDER_AGE:
			elders += 1
	assert_true(children > 0, "nel villaggio ci sono dei bambini")
	assert_true(elders > 0, "e almeno un anziano")
	var small: int = 0
	var old: int = 0
	var pale: int = 0
	for entry: Dictionary in people.entries_snapshot():
		var size: float = float(entry["size"])
		var skin: Color = entry["skin"]
		if is_equal_approx(size, PeopleRenderer.CHILD_SCALE):
			small += 1
		elif is_equal_approx(size, PeopleRenderer.ELDER_SCALE):
			old += 1
		if skin.is_equal_approx(PeopleRenderer.SKIN.lerp(PeopleRenderer.SKIN_LIGHT,
				PeopleRenderer.ELDER_LIGHTNESS)):
			pale += 1
	assert_eq(small, children, "i bambini sono disegnati più piccoli")
	assert_eq(old, elders, "gli anziani hanno la misura da anziani")
	assert_eq(pale, elders, "gli anziani hanno la pelle più chiara")
	people.free()
	runner.free()

func test_people_renderer_colours_follow_the_action() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.016)
	var expected: Dictionary = {}
	for id: int in runner.life.alive_ids():
		var action: int = clampi(int(runner.life.population.action[id]), 0,
				PeopleRenderer.ACTION_COLORS.size() - 1)
		expected[action] = int(expected.get(action, 0)) + 1
	var found: Dictionary = {}
	for entry: Dictionary in people.entries_snapshot():
		var body: Color = entry["body"]
		var action: int = PeopleRenderer.ACTION_COLORS.find(body)
		assert_true(action >= 0, "il colore del corpo è quello di un'azione")
		if action >= 0:
			found[action] = int(found.get(action, 0)) + 1
	assert_eq(found, expected, "il colore del corpo segue l'azione di ognuno")
	people.free()
	runner.free()

func test_people_renderer_highlights_the_chosen_person() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = _people_of(runner)
	var id: int = runner.life.alive_ids()[0]
	people.select(id)
	people.update_people(0.016)
	var marked: int = 0
	for entry: Dictionary in people.entries_snapshot():
		if bool(entry["selected"]):
			marked += 1
	assert_eq(marked, 1, "una sola persona è evidenziata")
	assert_eq(people.selected_id, id, "è quella scelta")
	people.select(runner.life.population.count() + 3)
	assert_eq(people.selected_id, -1, "un id che non esiste toglie la scelta")
	# Una persona morta non si sceglie più come viva, ma resta nelle tabelle.
	runner.world.commands.push(LifeSystem.COMMAND_KILL, {"id": id}, runner.world.clock.tick)
	runner.world.step()
	assert_false(runner.life.population.is_alive(id), "il comando divino l'ha uccisa")
	people.select_alive(id)
	assert_eq(people.selected_id, -1, "un morto non si sceglie come vivo")
	people.select(id)
	assert_eq(people.selected_id, id, "ma la sua scheda resta consultabile")
	people.free()
	runner.free()

func test_people_renderer_smooths_the_step_between_ticks() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var mover: int = -1
	var start: Vector2 = Vector2.ZERO
	var goal: Vector2 = Vector2.ZERO
	var found: bool = false
	for _step: int in range(WALK_SEARCH_TICKS):
		runner.world.step()
		var candidate: int = _first_mover(runner)
		if candidate < 0:
			continue
		mover = candidate
		start = Vector2(float(runner.life.population.pos_x[mover]),
				float(runner.life.population.pos_y[mover]))
		runner.world.step()
		goal = Vector2(float(runner.life.population.pos_x[mover]),
				float(runner.life.population.pos_y[mover]))
		if goal != start:
			found = true
			break
	assert_true(found, "dopo qualche tick qualcuno fa un passo")
	people.update_people(0.016)
	var shown: Vector2 = people.shown_cell(mover)
	var to_start: float = shown.distance_to(start)
	var to_goal: float = shown.distance_to(goal)
	assert_true(to_start > 0.0, "la figurina è partita dalla casella vecchia")
	assert_true(to_goal > 0.0, "ma non è ancora arrivata a quella nuova")
	assert_true(is_equal_approx(to_start + to_goal, start.distance_to(goal)),
			"il passo è morbido e sta sulla linea fra le due caselle")
	# Con il mondo fermo la posizione mostrata raggiunge quella vera.
	people.update_people(1.0)
	assert_true(people.shown_cell(mover).distance_to(goal) < 0.01,
			"fermandosi, la figurina arriva sulla casella")
	people.free()
	runner.free()

## Prima persona viva che sta camminando verso un obiettivo, -1 se nessuna.
func _first_mover(runner: SimulationRunner) -> int:
	for id: int in runner.life.alive_ids():
		if runner.life.population.target_x[id] >= 0:
			return id
	return -1

func test_people_renderer_does_not_change_the_world() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var people: PeopleRenderer = _people_of(runner)
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	people.select(runner.life.alive_ids()[0])
	var before: int = runner.world.state_hash()
	for _step: int in range(3):
		people.update_people(0.016)
		people.update_people(0.016)
		village.refresh(false)
	assert_eq(runner.world.state_hash(), before, "disegnare non cambia lo stato del mondo")
	village.free()
	people.free()
	runner.free()

func test_people_renderer_without_life_draws_nothing() -> void:
	var people: PeopleRenderer = PeopleRenderer.new()
	people.update_people(0.016)
	assert_eq(people.drawn_last_frame, 0, "senza vita non c'è nessuno da disegnare")
	assert_eq(people.entries_snapshot().size(), 0, "nessuna figurina")
	assert_eq(people.shown_cell(0), Vector2(-1.0, -1.0), "nessuna posizione da mostrare")
	people.select(3)
	assert_eq(people.selected_id, -1, "senza vita nessuna scelta")
	people.free()
