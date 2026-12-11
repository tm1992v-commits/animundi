# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test delle case come sprite (compito 7b): il `VillageRenderer` carica i fogli
## della fabbrica da `assets/sprite/case/` e sceglie la casa di ogni casella in
## modo **stabile** (la stessa casella dà sempre la stessa casa e la stessa
## direzione) e **vario** (caselle diverse, case diverse), alla scala scelta da
## Carmelo (0,6 × la scala del JSON). Il disegno legge e basta: il mondo non
## deve cambiare.

const WORLD_SEED: int = 12345
## Caselle di prova per la scelta della casa (una griglia larga).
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

func test_house_choice_is_stable() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	var prima: Dictionary = village.house_choice(3, 4)
	assert_false(prima.is_empty(), "la casella (3, 4) ha una casa")
	var dopo: Dictionary = village.house_choice(3, 4)
	assert_eq(dopo, prima, "la stessa casella dà sempre la stessa casa e la stessa direzione")
	# Il ridisegno del villaggio (che rifà tutte le mesh) non cambia la scelta.
	village.refresh(true)
	assert_eq(village.house_choice(3, 4), prima, "dopo un ridisegno la casa è la stessa")
	for y: int in range(PROVA_DA, PROVA_A):
		for x: int in range(PROVA_DA, PROVA_A):
			var scelta: Dictionary = village.house_choice(x, y)
			var direzione: int = int(scelta["direction"])
			assert_true(direzione >= 0 and direzione < 4,
					"la direzione della casa in (%d, %d) è una delle quattro" % [x, y])
	village.free()
	runner.free()

func test_house_choice_is_varied() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	var fogli: Dictionary = {}
	var direzioni: Dictionary = {}
	for y: int in range(PROVA_DA, PROVA_A):
		for x: int in range(PROVA_DA, PROVA_A):
			var scelta: Dictionary = village.house_choice(x, y)
			fogli[str(scelta["sheet"])] = true
			direzioni[int(scelta["direction"])] = true
	assert_eq(fogli.size(), VillageRenderer.HOUSE_SHEETS.size(),
			"col passare delle caselle escono tutti i tipi di casa")
	assert_eq(direzioni.size(), 4, "escono tutte e quattro le direzioni")
	village.free()
	runner.free()

func test_house_sprite_is_six_tenths_of_the_sheet() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var village: VillageRenderer = _village(runner)
	for y: int in range(PROVA_DA, PROVA_A):
		for x: int in range(PROVA_DA, PROVA_A):
			var scelta: Dictionary = village.house_choice(x, y)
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

func test_house_sprites_do_not_change_the_world() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var case_prima: int = runner.life.village.house_count()
	var cantieri_prima: int = runner.life.village.build_count()
	var scorta_prima: int = runner.life.village.stock
	var village: VillageRenderer = _village(runner)
	assert_eq(runner.life.village.house_count(), case_prima, "disegnare non aggiunge case")
	assert_eq(runner.life.village.build_count(), cantieri_prima, "disegnare non aggiunge cantieri")
	assert_eq(runner.life.village.stock, scorta_prima, "disegnare non tocca la scorta")
	assert_eq(village.house_sprite_count(), runner.life.houses().size(),
			"ogni casa del villaggio (finita o in costruzione) ha il suo sprite")
	village.free()
	runner.free()

## Il JSON di un foglio delle case (per confrontare la misura con la scala).
func _foglio(nome: String) -> Dictionary:
	var testo: String = FileAccess.get_file_as_string(
			VillageRenderer.HOUSE_SHEET_FOLDER + nome + ".json")
	var dati: Variant = JSON.parse_string(testo)
	if not (dati is Dictionary):
		return {}
	return dati
