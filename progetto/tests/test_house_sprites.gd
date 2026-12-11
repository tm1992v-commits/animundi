# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test delle case come sprite (compito 7b, adattato nel 7c): il `VillageRenderer`
## carica i fogli della fabbrica da `assets/sprite/case/` e disegna ogni casa del
## villaggio con il **tipo**, la **direzione** e l'**ingombro** che ha scelto la
## simulazione (una casa di pietra è lunga due caselle), alla scala scelta da
## Carmelo (0,6 × la scala del JSON). Il disegno legge e basta: il mondo non deve
## cambiare.

const WORLD_SEED: int = 12345
## Caselle di prova per la scelta del tipo (una griglia larga).
const PROVA_DA: int = -6
const PROVA_A: int = 12
## Quanti pixel al massimo può essere larga una casa: una casella sono 48.
const LARGHEZZA_MASSIMA: float = 48.0

## Un mondo pronto da disegnare (terreno, natura e vita generati dal seme).
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Renderer del villaggio agganciato al mondo.
func _village(runner: SimulationRunner) -> VillageRenderer:
	var village: VillageRenderer = VillageRenderer.new()
	village.clock = runner.world.clock
	village.setup(runner.life, runner.terrain)
	return village

func test_house_sheets_are_loaded() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	var nomi: PackedStringArray = village.house_sheet_names()
	for atteso: String in VillageRenderer.HOUSE_SHEETS:
		assert_true(nomi.has(atteso), "il foglio %s è caricato" % atteso)
	assert_true(nomi.has(VillageRenderer.HOUSE_SITE_SHEET),
			"c'è anche il foglio della casa in costruzione")
	assert_true(village.house_sprite_count() > 0, "il villaggio disegna delle case come sprite")
	village.free()
	runner.free()

func test_house_choice_comes_from_the_village() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	var houses: Array[Dictionary] = runner.life.houses()
	assert_true(houses.size() > 0, "il villaggio ha delle case")
	for house: Dictionary in houses:
		var x: int = int(house["x"])
		var y: int = int(house["y"])
		var scelta: Dictionary = village.house_choice(x, y)
		assert_false(scelta.is_empty(), "la casa in (%d, %d) ha il suo foglio" % [x, y])
		if scelta.is_empty():
			continue
		var atteso: String = VillageRenderer.HOUSE_SITE_SHEET if bool(house["building"]) \
				else str(house["type"])
		assert_eq(str(scelta["sheet"]), atteso,
				"il foglio della casa in (%d, %d) è quello scelto dalla simulazione" % [x, y])
		assert_eq(int(scelta["direction"]), int(house["direction"]),
				"la direzione della casa in (%d, %d) è quella del villaggio" % [x, y])
		var direction: int = int(scelta["direction"])
		assert_true(direction == LifeVillage.DIR_EAST or direction == LifeVillage.DIR_SOUTH,
				"la casa in (%d, %d) usa una direzione con la porta davanti" % [x, y])
		# Il ridisegno del villaggio (che rifà tutte le mesh) non cambia la scelta.
		village.refresh(true)
		assert_eq(village.house_choice(x, y), scelta,
				"dopo un ridisegno la casa in (%d, %d) è la stessa" % [x, y])
	assert_true(village.house_choice(-100, -100).is_empty(),
			"lontano dal villaggio non c'è nessuna casa da disegnare")
	village.free()
	runner.free()

func test_house_types_and_directions_are_chosen_by_the_cell() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	# Il tipo lo sceglie la simulazione dalla casella: sulle caselle della prova
	# escono tutti i fogli delle case e le due direzioni con la porta davanti.
	var fogli: Dictionary = {}
	for y: int in range(PROVA_DA, PROVA_A):
		for x: int in range(PROVA_DA, PROVA_A):
			fogli[LifeVillage.cell_hash(x, y, LifeSystem.HASH_HOUSE_TYPE)
					% VillageRenderer.HOUSE_SHEETS.size()] = true
	assert_eq(fogli.size(), VillageRenderer.HOUSE_SHEETS.size(),
			"col passare delle caselle escono tutti i tipi di casa")
	var direzioni: Dictionary = {}
	for house: Dictionary in runner.life.houses():
		direzioni[int(house["direction"])] = true
	assert_eq(direzioni.size(), LifeVillage.DIRECTION_COUNT,
			"il villaggio usa tutte e due le direzioni con la porta davanti")
	assert_true(direzioni.has(LifeVillage.DIR_EAST) and direzioni.has(LifeVillage.DIR_SOUTH),
			"una porta verso +y e una verso +x")
	village.free()
	runner.free()

func test_house_sprite_is_six_tenths_of_the_sheet() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	for house: Dictionary in runner.life.houses():
		var scelta: Dictionary = village.house_choice(int(house["x"]), int(house["y"]))
		if scelta.is_empty():
			continue
		var nome: String = str(scelta["sheet"])
		var dati: Dictionary = _foglio(nome)
		assert_false(dati.is_empty(), "il foglio %s si legge" % nome)
		var atteso: Vector2 = Vector2(float(dati["frame_w"]), float(dati["frame_h"])) \
				* float(dati["scale"]) * VillageRenderer.HOUSE_SPRITE_SCALE
		var misura: Vector2 = scelta["size"]
		assert_eq(misura, atteso, "la casa %s è a 0,6 della scala del foglio" % nome)
		assert_true(misura.x <= LARGHEZZA_MASSIMA,
				"la casa %s sta dentro una casella (%.1f px)" % [nome, misura.x])
	village.free()
	runner.free()

## La casa lunga (pietra) occupa due caselle nella simulazione, ha la porta
## accanto alla seconda e il disegno la mette al centro dell'ingombro: una sola
## casa, non una per casella. L'ingombro si controlla sui dati del villaggio
## (una casa di pietra piantata apposta) e su tutte le case vere del mondo.
func test_long_house_occupies_two_cells_with_its_door() -> void:
	var village_data: LifeVillage = LifeVillage.new()
	village_data.type_names = PackedStringArray(["casa_legno", "casa_pietra"])
	village_data.type_cells = PackedInt32Array([1, 2])
	assert_eq(village_data.type_cells_of("casa_pietra"), 2, "la pietra è lunga due caselle")
	var origin: Vector2i = Vector2i(10, 10)
	for direction: int in LifeVillage.directions():
		var footprint: Array[Vector2i] = LifeVillage.footprint(origin, 2, direction)
		assert_eq(footprint.size(), 2, "l'ingombro della pietra ha due caselle")
		assert_eq(absi(footprint[1].x - footprint[0].x) + absi(footprint[1].y - footprint[0].y), 1,
				"le due caselle si toccano")
		var door: Vector2i = LifeVillage.door_of(origin, 2, direction)
		assert_eq(absi(door.x - footprint[1].x) + absi(door.y - footprint[1].y), 1,
				"la porta è accanto all'ultima casella dell'ingombro")
		assert_eq(door, footprint[1] + LifeVillage.door_side(direction),
				"la porta è dal lato che lo sprite mostra")
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	for house: Dictionary in runner.life.houses():
		var cells: int = int(house.get("cells", 1))
		var position: Vector2i = Vector2i(int(house["x"]), int(house["y"]))
		var direction: int = int(house["direction"])
		var footprint: Array[Vector2i] = LifeVillage.footprint(position, cells, direction)
		assert_eq(footprint.size(), cells, "l'ingombro ha le caselle del tipo")
		for cell: Vector2i in footprint:
			assert_true(runner.life.is_structure(cell.x, cell.y),
					"la casella %s della casa è solida" % str(cell))
		var door: Vector2i = Vector2i(int(house["door_x"]), int(house["door_y"]))
		assert_eq(door, LifeVillage.door_of(position, cells, direction),
				"la porta è sul lato che lo sprite mostra")
		assert_true(runner.life.is_door(door.x, door.y), "la porta è segnata come porta")
		assert_true(runner.life._walkable(door.x, door.y), "la porta si calpesta")
		assert_eq(absi(door.x - footprint[cells - 1].x) + absi(door.y - footprint[cells - 1].y),
				1, "la porta è accanto all'ultima casella dell'ingombro")
	assert_eq(village.house_sprite_count(), runner.life.houses().size(),
			"una casa lunga resta una sola casa disegnata")
	village.free()
	runner.free()

## Le strade si vedono: le caselle strada del villaggio finiscono nelle mesh con
## il colore della terra battuta (nessun nodo per casella) e non coprono la piazza.
func test_roads_are_drawn_under_the_village() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	assert_true(runner.life.road_cells().size() > 0, "il villaggio ha delle strade")
	var roads: int = 0
	for chunk: int in village.built_chunks():
		var colors: Array[Color] = village.built_arrays(chunk)[1]
		roads += _count_color(PackedColorArray(colors), VillageRenderer.ROAD_LIGHT)
	assert_true(roads > 0, "le strade sono disegnate come terra battuta")
	village.free()
	runner.free()

func test_house_sprites_do_not_change_the_world() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var case_prima: int = runner.life.village.house_count()
	var cantieri_prima: int = runner.life.village.build_count()
	var scorta_prima: int = runner.life.village.stock
	var strade_prima: int = runner.life.village.road_count()
	var village: VillageRenderer = _village(runner)
	assert_eq(runner.life.village.house_count(), case_prima, "disegnare non aggiunge case")
	assert_eq(runner.life.village.build_count(), cantieri_prima, "disegnare non aggiunge cantieri")
	assert_eq(runner.life.village.stock, scorta_prima, "disegnare non tocca la scorta")
	assert_eq(runner.life.village.road_count(), strade_prima, "disegnare non aggiunge strade")
	assert_eq(village.house_sprite_count(), runner.life.houses().size(),
			"ogni casa del villaggio (finita o in costruzione) ha il suo sprite")
	village.free()
	runner.free()

## Quante volte un colore compare fra i vertici (per guardare dentro il disegno).
func _count_color(colors: PackedColorArray, color: Color) -> int:
	var found: int = 0
	for entry: Color in colors:
		if entry.is_equal_approx(color):
			found += 1
	return found

## Il JSON di un foglio delle case (per confrontare la misura con la scala).
func _foglio(nome: String) -> Dictionary:
	var testo: String = FileAccess.get_file_as_string(
			VillageRenderer.HOUSE_SHEET_FOLDER + nome + ".json")
	var dati: Variant = JSON.parse_string(testo)
	if not (dati is Dictionary):
		return {}
	return dati
