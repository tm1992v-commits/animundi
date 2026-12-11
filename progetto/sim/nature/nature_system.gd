# SPDX-License-Identifier: AGPL-3.0-or-later
class_name NatureSystem
extends SimSystem
## Blocco «natura»: le piante da mangiare (cespugli di bacche e alberi da
## frutto) sparse su prato e foresta e la legna delle caselle di foresta. Il cibo
## e la legna ricrescono con le stagioni; il cibo si raccoglie (`harvest`), la
## legna si taglia (`chop`).
##
## Legge la mappa dal blocco «terreno» con world.get_system("terrain") e ne
## chiama soltanto le funzioni pubbliche (get_biome, in_bounds, chunk_of...):
## non tocca mai i suoi array interni. Tutti i numeri vengono da
## `data/nature.json`; qui c'è solo la forma del calcolo.
##
## Dati compatti: tabelle parallele (x, y, cibo) invece di un oggetto per pianta
## e (x, y, legna) invece di un oggetto per casella di bosco, più due indici
## chunk -> voci per cercare in fretta le vicine.

const DEFAULT_PARAMS_PATH: String = "res://data/nature.json"
## Nome del sistema e, insieme, nome del flusso casuale: il seme deriva dal
## seme del mondo e dal nome, quindi gli altri sistemi restano indipendenti.
const SYSTEM_NAME: String = "nature"

const COMMAND_GROW_FOREST: String = "nature_grow_forest"
const EVENT_CHANGED: String = "nature_changed"
## Un bosco tagliato troppo si dirada: una casella di foresta scende sotto la
## soglia di legna del JSON e il mondo lo registra.
const EVENT_WOOD_THINNED: String = "wood_thinned"

## Valori predefiniti, identici a `data/nature.json`: servono se il file manca,
## è rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"density": {
		"prato": 0.03,
		"foresta": 0.10,
	},
	"max_food": 16,
	"initial_food_ratio": 0.6,
	"growth_per_day": [4, 5, 3, 0],
	"max_grow_radius": 24,
	"wood": {
		"biome": "foresta",
		"max_wood": 24,
		"initial_wood_ratio": 0.75,
		"growth_per_day": [2, 3, 1, 0],
		"thin_threshold": 6,
	},
}

## Parametri della natura (da JSON, completati con i predefiniti).
var params: Dictionary = {}

## Tabelle parallele delle piante: coordinata x, coordinata y e cibo presente.
var plant_x: PackedInt32Array = PackedInt32Array()
var plant_y: PackedInt32Array = PackedInt32Array()
var plant_food: PackedInt32Array = PackedInt32Array()

## Tabelle parallele della legna: una voce per casella di bosco, con la
## coordinata x, la y e la legna che ci resta.
var wood_x: PackedInt32Array = PackedInt32Array()
var wood_y: PackedInt32Array = PackedInt32Array()
var wood_amount: PackedInt32Array = PackedInt32Array()

## Geometria dei chunk, letta dal terreno alla generazione (serve a
## find_nearest_food, che non riceve il mondo). Salvata con lo stato.
var _chunk_size: int = 0
var _chunks_per_side: int = 0
## Indice derivato: indice del chunk -> indici delle piante, crescenti.
var _by_chunk: Dictionary = {}
## Indice derivato: Vector2i della casella -> true, per non piantare doppioni.
var _occupied: Dictionary = {}
## Indice derivato: indice del chunk -> indici delle caselle di bosco, crescenti.
var _wood_by_chunk: Dictionary = {}
## Indice derivato: Vector2i della casella di bosco -> indice della legna.
var _wood_cell: Dictionary = {}
## Vero quando le caselle di legna sono state create (o ricreate dopo un
## caricamento vecchio): senza il dato salvato si ricavano dalla mappa una volta.
var _wood_ready: bool = false
## Caselle scese sotto la soglia di legna e non ancora annunciate al mondo: il
## comando che taglia non riceve il mondo, quindi l'evento parte al tick dopo.
var _thin_pending: PackedInt32Array = PackedInt32Array()

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Genera le piante dal flusso «nature» del mondo, secondo la densità per
## bioma del JSON. La mappa deve essere già pronta nel blocco «terreno»:
## senza mappa non nasce nessuna pianta e l'errore finisce nei log.
func generate(world: World) -> void:
	_clear_plants()
	_clear_woods()
	var terrain: TerrainSystem = world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem
	if terrain == null or terrain.map == null:
		push_error("NatureSystem: manca il blocco «terreno» (o la sua mappa): nessuna pianta generata")
		return
	var map: TerrainMap = terrain.map
	_chunk_size = map.chunk_size
	_chunks_per_side = map.chunks_per_side()
	var densities: Dictionary = params["density"]
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	var initial: int = _initial_food()
	for y: int in range(map.size):
		for x: int in range(map.size):
			var density: float = _density_of(map.get_biome(x, y))
			if density <= 0.0:
				continue
			if stream.randf() < density:
				_add_plant(x, y, initial)
	_build_woods(map)

## Una volta al giorno fa ricrescere il cibo e la legna secondo la stagione, fino
## al massimo; negli altri tick non fa niente (ma annuncia i boschi diradati).
func tick(world: World) -> void:
	_announce_thin(world)
	if not world.clock.is_new_day():
		return
	var terrain: TerrainSystem = world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem
	if not _wood_ready and terrain != null and terrain.map != null:
		# Salvataggio vecchio, senza legna: le caselle di bosco si ricavano qui.
		_chunk_size = terrain.map.chunk_size
		_chunks_per_side = terrain.map.chunks_per_side()
		_build_woods(terrain.map)
	var season: int = world.clock.season()
	var growth: int = growth_for_season(season)
	if growth > 0:
		var limit: int = max_food()
		for i: int in range(plant_food.size()):
			plant_food[i] = mini(limit, plant_food[i] + growth)
	var wood_growth: int = wood_growth_for_season(season)
	if wood_growth > 0:
		var wood_limit: int = max_wood()
		for i: int in range(wood_amount.size()):
			wood_amount[i] = mini(wood_limit, wood_amount[i] + wood_growth)

## Indice della pianta con cibo più vicina a (x, y) entro `max_radius`
## (distanza di Manhattan), -1 se non ce n'è nessuna. A parità di distanza
## vince l'indice più basso, così il risultato non dipende dall'ordine di
## visita dei chunk. Guarda solo i chunk che toccano il quadrato del raggio.
func find_nearest_food(x: int, y: int, max_radius: int) -> int:
	if max_radius < 0 or plant_x.is_empty() or _chunk_size <= 0 or _chunks_per_side <= 0:
		return -1
	var limit: int = _chunks_per_side - 1
	var min_cx: int = clampi(_floor_div(x - max_radius, _chunk_size), 0, limit)
	var max_cx: int = clampi(_floor_div(x + max_radius, _chunk_size), 0, limit)
	var min_cy: int = clampi(_floor_div(y - max_radius, _chunk_size), 0, limit)
	var max_cy: int = clampi(_floor_div(y + max_radius, _chunk_size), 0, limit)
	var best: int = -1
	var best_distance: int = max_radius + 1
	for chunk_y: int in range(min_cy, max_cy + 1):
		for chunk_x: int in range(min_cx, max_cx + 1):
			var chunk: int = chunk_y * _chunks_per_side + chunk_x
			if not _by_chunk.has(chunk):
				continue
			var plants: PackedInt32Array = _by_chunk[chunk]
			for plant: int in plants:
				if plant_food[plant] <= 0:
					continue
				var distance: int = absi(plant_x[plant] - x) + absi(plant_y[plant] - y)
				if distance > max_radius:
					continue
				if distance < best_distance or (distance == best_distance and plant < best):
					best = plant
					best_distance = distance
	return best

## Toglie fino a `amount` di cibo dalla pianta e restituisce quanto ne ha
## tolto davvero: il cibo non va mai sotto zero e un indice o una quantità
## sbagliati non fanno nulla.
func harvest(plant: int, amount: int) -> int:
	if plant < 0 or plant >= plant_food.size() or amount <= 0:
		return 0
	var taken: int = mini(amount, plant_food[plant])
	plant_food[plant] -= taken
	return taken

## Posizione della pianta; (-1, -1) se l'indice non esiste.
func plant_position(plant: int) -> Vector2i:
	if plant < 0 or plant >= plant_x.size():
		return Vector2i(-1, -1)
	return Vector2i(plant_x[plant], plant_y[plant])

func plant_count() -> int:
	return plant_x.size()

# --- legna -------------------------------------------------------------------

## Indice della casella di bosco con legna più vicina a (x, y) entro
## `max_radius` (distanza di Manhattan), -1 se non ce n'è nessuna. Stesso schema
## di find_nearest_food: guarda solo i chunk che toccano il quadrato del raggio e
## a parità di distanza vince l'indice più basso.
func find_nearest_wood(x: int, y: int, max_radius: int) -> int:
	if max_radius < 0 or wood_x.is_empty() or _chunk_size <= 0 or _chunks_per_side <= 0:
		return -1
	var limit: int = _chunks_per_side - 1
	var min_cx: int = clampi(_floor_div(x - max_radius, _chunk_size), 0, limit)
	var max_cx: int = clampi(_floor_div(x + max_radius, _chunk_size), 0, limit)
	var min_cy: int = clampi(_floor_div(y - max_radius, _chunk_size), 0, limit)
	var max_cy: int = clampi(_floor_div(y + max_radius, _chunk_size), 0, limit)
	var best: int = -1
	var best_distance: int = max_radius + 1
	for chunk_y: int in range(min_cy, max_cy + 1):
		for chunk_x: int in range(min_cx, max_cx + 1):
			var chunk: int = chunk_y * _chunks_per_side + chunk_x
			if not _wood_by_chunk.has(chunk):
				continue
			var cells: PackedInt32Array = _wood_by_chunk[chunk]
			for cell: int in cells:
				if wood_amount[cell] <= 0:
					continue
				var distance: int = absi(wood_x[cell] - x) + absi(wood_y[cell] - y)
				if distance > max_radius:
					continue
				if distance < best_distance or (distance == best_distance and cell < best):
					best = cell
					best_distance = distance
	return best

## Quanta legna è stata tagliata da quando il mondo è nato: solo una misura per
## il banco di prova, non entra nello stato salvato.
var chopped_total: int = 0

## Taglia fino a `amount` di legna dalla casella di bosco `cell` e restituisce
## quanta ne ha tolta davvero: la legna non va mai sotto zero e un indice o una
## quantità sbagliati non fanno nulla. Una casella che scende sotto la soglia di
## diradamento viene annunciata al mondo (evento `wood_thinned`) al tick dopo.
func chop(cell: int, amount: int) -> int:
	if cell < 0 or cell >= wood_amount.size() or amount <= 0:
		return 0
	var before: int = wood_amount[cell]
	var taken: int = mini(amount, before)
	if taken <= 0:
		return 0
	wood_amount[cell] = before - taken
	chopped_total += taken
	if before >= wood_threshold() and int(wood_amount[cell]) < wood_threshold():
		if not _thin_pending.has(cell):
			_thin_pending.append(cell)
	return taken

## Posizione della casella di bosco `cell`; (-1, -1) se l'indice non esiste.
func wood_position(cell: int) -> Vector2i:
	if cell < 0 or cell >= wood_x.size():
		return Vector2i(-1, -1)
	return Vector2i(wood_x[cell], wood_y[cell])

## Indice della casella di bosco che sta su (x, y), -1 se lì non c'è legna.
func wood_index_at(x: int, y: int) -> int:
	return int(_wood_cell.get(Vector2i(x, y), -1))

## Legna che resta su una casella; -1 se la casella non è di bosco.
func wood_at(x: int, y: int) -> int:
	var cell: int = wood_index_at(x, y)
	if cell < 0:
		return -1
	return int(wood_amount[cell])

## Quanta legna resta su una casella rispetto al massimo (0..1); -1 se la
## casella non è di bosco. La usa il disegno del terreno: un bosco tagliato ha
## meno alberi.
func wood_ratio_at(x: int, y: int) -> float:
	var cell: int = wood_index_at(x, y)
	if cell < 0:
		return -1.0
	var limit: int = maxi(1, max_wood())
	return clampf(float(wood_amount[cell]) / float(limit), 0.0, 1.0)

func wood_count() -> int:
	return wood_x.size()

## Legna presente su tutte le caselle di bosco.
func total_wood() -> int:
	var total: int = 0
	for amount: int in wood_amount:
		total += amount
	return total

## Legna massima di una casella di bosco (dal file dei dati).
func max_wood() -> int:
	return int(_wood_params()["max_wood"])

## Sotto questa legna il bosco è «diradato» (dal file dei dati).
func wood_threshold() -> int:
	return int(_wood_params()["thin_threshold"])

## Legna che ricresce in un giorno nella stagione `season` (0 = primavera,
## 3 = inverno); 0 per una stagione che non esiste.
func wood_growth_for_season(season: int) -> int:
	var table: Array = _wood_params()["growth_per_day"]
	if season < 0 or season >= table.size():
		return 0
	return int(table[season])

## Cibo presente su tutte le piante.
func total_food() -> int:
	var total: int = 0
	for food: int in plant_food:
		total += food
	return total

## Cibo massimo di una pianta (dal file dei dati).
func max_food() -> int:
	return int(params["max_food"])

## Cibo che ricresce in un giorno nella stagione `season` (0 = primavera,
## 3 = inverno); 0 per una stagione che non esiste.
func growth_for_season(season: int) -> int:
	var table: Array = params["growth_per_day"]
	if season < 0 or season >= table.size():
		return 0
	return int(table[season])

## Comando «nature_grow_forest» (argomenti x, y, radius): aggiunge piante
## sulle caselle adatte dentro il raggio di Manhattan, cioè i biomi con
## densità maggiore di zero (prato e foresta nei dati), saltando quelle che ne
## hanno già una. Il centro deve stare nella mappa e il raggio nei limiti del
## JSON; un comando accettato registra sempre l'evento «nature_changed».
func apply_command(world: World, cmd: Dictionary) -> bool:
	if str(cmd.get("type", "")) != COMMAND_GROW_FOREST:
		return false
	var terrain: TerrainSystem = world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem
	if terrain == null or terrain.map == null:
		return false
	var map: TerrainMap = terrain.map
	var args: Dictionary = cmd.get("args", {})
	var x: int = int(args.get("x", -1))
	var y: int = int(args.get("y", -1))
	var radius: int = int(args.get("radius", 0))
	if not map.in_bounds(x, y) or radius < 1 or radius > int(params["max_grow_radius"]):
		return false
	var added: int = _grow_around(map, x, y, radius)
	world.events.add(world.clock.tick, EVENT_CHANGED, -1, {
		"x": x, "y": y, "radius": radius, "added": added,
	})
	return true

## Stato per il salvataggio: le tabelle delle piante e quelle della legna più la
## geometria dei chunk. Gli indici derivati si ricostruiscono al caricamento.
func to_dict() -> Dictionary:
	return {
		"chunk_size": _chunk_size,
		"chunks_per_side": _chunks_per_side,
		"plant_x": plant_x.duplicate(),
		"plant_y": plant_y.duplicate(),
		"plant_food": plant_food.duplicate(),
		"wood_ready": _wood_ready,
		"wood_x": wood_x.duplicate(),
		"wood_y": wood_y.duplicate(),
		"wood_amount": wood_amount.duplicate(),
	}

func from_dict(d: Dictionary) -> void:
	_clear_plants()
	_clear_woods()
	_chunk_size = int(d.get("chunk_size", 0))
	_chunks_per_side = int(d.get("chunks_per_side", 0))
	var saved_x: PackedInt32Array = _int_array(d.get("plant_x", null))
	var saved_y: PackedInt32Array = _int_array(d.get("plant_y", null))
	var saved_food: PackedInt32Array = _int_array(d.get("plant_food", null))
	var count: int = mini(saved_x.size(), mini(saved_y.size(), saved_food.size()))
	for i: int in range(count):
		_add_plant(saved_x[i], saved_y[i], saved_food[i])
	var saved_wood_x: PackedInt32Array = _int_array(d.get("wood_x", null))
	var saved_wood_y: PackedInt32Array = _int_array(d.get("wood_y", null))
	var saved_wood: PackedInt32Array = _int_array(d.get("wood_amount", null))
	var woods: int = mini(saved_wood_x.size(), mini(saved_wood_y.size(), saved_wood.size()))
	for i: int in range(woods):
		_add_wood(saved_wood_x[i], saved_wood_y[i], saved_wood[i])
	# Un salvataggio vecchio non ha la legna: si ricava dalla mappa al primo tick.
	_wood_ready = bool(d.get("wood_ready", false)) or woods > 0

## Biomi con densità maggiore di zero: sono le uniche caselle adatte alle
## piante, sia alla generazione sia per il comando divino.
func _density_of(biome: int) -> float:
	var densities: Dictionary = params["density"]
	return float(densities.get(TerrainMap.biome_name(biome), 0.0))

## Aggiunge le piante sulle caselle adatte dentro il raggio di Manhattan,
## saltando quelle che ne hanno già una. Restituisce quante ne ha aggiunte.
func _grow_around(map: TerrainMap, center_x: int, center_y: int, radius: int) -> int:
	var initial: int = _initial_food()
	var added: int = 0
	var min_x: int = maxi(0, center_x - radius)
	var max_x: int = mini(map.size - 1, center_x + radius)
	var min_y: int = maxi(0, center_y - radius)
	var max_y: int = mini(map.size - 1, center_y + radius)
	for y: int in range(min_y, max_y + 1):
		for x: int in range(min_x, max_x + 1):
			if absi(x - center_x) + absi(y - center_y) > radius:
				continue
			if _occupied.has(Vector2i(x, y)):
				continue
			if _density_of(map.get_biome(x, y)) <= 0.0:
				continue
			_add_plant(x, y, initial)
			added += 1
	return added

## Cibo con cui nasce una pianta: una frazione del massimo (dal JSON).
func _initial_food() -> int:
	var limit: int = max_food()
	return clampi(roundi(float(limit) * float(params["initial_food_ratio"])), 0, limit)

## Aggiunge una pianta in coda alle tabelle e la registra negli indici.
func _add_plant(x: int, y: int, food: int) -> void:
	var plant: int = plant_x.size()
	plant_x.append(x)
	plant_y.append(y)
	plant_food.append(clampi(food, 0, max_food()))
	_occupied[Vector2i(x, y)] = true
	var chunk: int = _chunk_of(x, y)
	if not _by_chunk.has(chunk):
		_by_chunk[chunk] = PackedInt32Array()
	var plants: PackedInt32Array = _by_chunk[chunk]
	plants.append(plant)
	_by_chunk[chunk] = plants

func _clear_plants() -> void:
	plant_x = PackedInt32Array()
	plant_y = PackedInt32Array()
	plant_food = PackedInt32Array()
	_by_chunk.clear()
	_occupied.clear()

## Parametri della legna (dal file dei dati, con i predefiniti già fusi).
func _wood_params() -> Dictionary:
	var value: Variant = params.get("wood", {})
	if value is Dictionary:
		return value
	return DEFAULT_PARAMS["wood"]

## Nome del bioma su cui cresce la legna (dal file dei dati).
func _wood_biome_name() -> String:
	return str(_wood_params().get("biome", "foresta"))

## Id del bioma della legna; -1 se il nome non è uno dei biomi del terreno.
func _wood_biome_id() -> int:
	var wanted: String = _wood_biome_name()
	for id: int in range(TerrainMap.BIOME_NAMES.size()):
		if TerrainMap.BIOME_NAMES[id] == wanted:
			return id
	return -1

## Legna con cui nasce una casella di bosco: una frazione del massimo.
func _initial_wood() -> int:
	var limit: int = max_wood()
	return clampi(roundi(float(limit) * float(_wood_params()["initial_wood_ratio"])), 0, limit)

## Crea le caselle di legna su tutte le caselle del bioma del bosco: la legna
## non si sorteggia (non serve caso: una foresta ha legna ovunque), quindi il
## risultato dipende solo dalla mappa.
func _build_woods(map: TerrainMap) -> void:
	_clear_woods()
	var biome_id: int = _wood_biome_id()
	if biome_id < 0:
		push_error("NatureSystem: il bioma della legna «%s» non esiste" % _wood_biome_name())
		_wood_ready = true
		return
	var initial: int = _initial_wood()
	for y: int in range(map.size):
		for x: int in range(map.size):
			if map.get_biome(x, y) == biome_id:
				_add_wood(x, y, initial)
	_wood_ready = true

## Aggiunge una casella di legna in coda alle tabelle e la registra negli indici.
func _add_wood(x: int, y: int, amount: int) -> void:
	var cell: int = wood_x.size()
	wood_x.append(x)
	wood_y.append(y)
	wood_amount.append(clampi(amount, 0, maxi(1, max_wood())))
	_wood_cell[Vector2i(x, y)] = cell
	var chunk: int = _chunk_of(x, y)
	if not _wood_by_chunk.has(chunk):
		_wood_by_chunk[chunk] = PackedInt32Array()
	var cells: PackedInt32Array = _wood_by_chunk[chunk]
	cells.append(cell)
	_wood_by_chunk[chunk] = cells

func _clear_woods() -> void:
	wood_x = PackedInt32Array()
	wood_y = PackedInt32Array()
	wood_amount = PackedInt32Array()
	_wood_by_chunk.clear()
	_wood_cell.clear()
	_thin_pending = PackedInt32Array()
	_wood_ready = false

## Annuncia al mondo i boschi appena diradati (uno per casella, in ordine).
func _announce_thin(world: World) -> void:
	if _thin_pending.is_empty():
		return
	var pending: PackedInt32Array = _thin_pending
	_thin_pending = PackedInt32Array()
	for cell: int in pending:
		world.events.add(world.clock.tick, EVENT_WOOD_THINNED, -1, {
			"x": int(wood_x[cell]),
			"y": int(wood_y[cell]),
			"wood": int(wood_amount[cell]),
		})

## Indice del chunk della casella; -1 se la geometria non è nota.
func _chunk_of(x: int, y: int) -> int:
	if _chunk_size <= 0 or _chunks_per_side <= 0:
		return -1
	return _floor_div(y, _chunk_size) * _chunks_per_side + _floor_div(x, _chunk_size)

## Divisione intera che arrotonda verso il basso anche con numeri negativi
## (le coordinate di una ricerca possono uscire dalla mappa).
@warning_ignore("integer_division")
static func _floor_div(value: int, divisor: int) -> int:
	if value >= 0:
		return value / divisor
	return -((-value + divisor - 1) / divisor)

## Legge una tabella PackedInt32Array salvata, accettando anche un Array
## semplice; un valore assente o di tipo sbagliato dà una tabella vuota.
static func _int_array(saved: Variant) -> PackedInt32Array:
	if saved is PackedInt32Array:
		return (saved as PackedInt32Array).duplicate()
	var result: PackedInt32Array = PackedInt32Array()
	if not (saved is Array):
		return result
	var list: Array = saved
	result.resize(list.size())
	for i: int in range(list.size()):
		result[i] = int(list[i])
	return result

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("NatureSystem: impossibile leggere %s, uso i valori predefiniti" % path)
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("NatureSystem: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("NatureSystem: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		return
	params = merged_params(loaded as Dictionary)

## Completa i parametri caricati da JSON con i valori predefiniti: un file
## incompleto o con qualche chiave in più non ferma la generazione.
static func merged_params(loaded: Dictionary) -> Dictionary:
	var merged: Dictionary = DEFAULT_PARAMS.duplicate(true)
	for key: Variant in loaded:
		var key_name: String = str(key)
		if merged.has(key_name) and merged[key_name] is Dictionary and loaded[key] is Dictionary:
			var section: Dictionary = merged[key_name]
			var loaded_section: Dictionary = loaded[key]
			for sub_key: Variant in loaded_section:
				section[str(sub_key)] = loaded_section[sub_key]
		else:
			merged[key_name] = loaded[key]
	return merged
