# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainSystem
extends SimSystem
## Blocco «terreno»: genera la mappa dal seme del mondo, la salva, accetta i
## comandi dei poteri divini e dice al rendering quali chunk sono cambiati.
##
## Parla con il resto solo tramite World (orologio, flusso casuale, eventi) e
## comandi; non conosce nessun altro sistema e nessun nodo.
##
## Nessun tick per ora: il terreno cambia solo quando lo genera il seme o
## quando arriva un comando. L'erosione arriverà in un compito successivo.

const DEFAULT_PARAMS_PATH: String = "res://data/terrain.json"
## Nome del sistema e, insieme, nome del flusso casuale: il seme deriva dal
## seme del mondo e dal nome, quindi gli altri sistemi restano indipendenti.
const SYSTEM_NAME: String = "terrain"

const COMMAND_SET_HEIGHT: String = "terrain_set_height"
const COMMAND_SET_BIOME: String = "terrain_set_biome"

const EVENT_GENERATED: String = "terrain_generated"
const EVENT_CHANGED: String = "terrain_changed"

## Parametri del terreno (da JSON, completati con i predefiniti).
var params: Dictionary = {}
## La mappa; null finché qualcuno non chiama generate() o from_dict().
var map: TerrainMap = null

## Chunk da ridisegnare, tenuti come insieme (indice -> true) per non avere
## doppioni; take_dirty_chunks() li restituisce ordinati e svuota.
var _dirty: Dictionary = {}

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Genera la mappa dal flusso «terrain» del mondo, segna sporchi tutti i chunk
## e registra l'evento con le dimensioni e il conteggio dei biomi.
func generate(world: World) -> void:
	map = TerrainGenerator.generate(params, world.rng.stream(SYSTEM_NAME))
	_mark_all_dirty()
	world.events.add(world.clock.tick, EVENT_GENERATED, -1, {
		"size": map.size,
		"chunk_size": map.chunk_size,
		"chunk_count": map.chunk_count(),
		"biome_counts": biome_counts(),
	})

## Chunk cambiati dall'ultima chiamata: ordinati, senza doppioni, e la lista
## si svuota (il rendering li ridisegna una volta sola).
func take_dirty_chunks() -> PackedInt32Array:
	var ordered: Array[int] = []
	for key: Variant in _dirty:
		ordered.append(int(key))
	_dirty.clear()
	ordered.sort()
	var result: PackedInt32Array = PackedInt32Array()
	result.resize(ordered.size())
	for i: int in range(ordered.size()):
		result[i] = ordered[i]
	return result

func apply_command(world: World, cmd: Dictionary) -> bool:
	var type: String = str(cmd.get("type", ""))
	if type != COMMAND_SET_HEIGHT and type != COMMAND_SET_BIOME:
		return false
	if map == null:
		return false
	var args: Dictionary = cmd.get("args", {})
	var x: int = int(args.get("x", -1))
	var y: int = int(args.get("y", -1))
	if not map.in_bounds(x, y):
		return false
	var old_height: int = map.get_height(x, y)
	var old_biome: int = map.get_biome(x, y)
	if type == COMMAND_SET_HEIGHT:
		var new_height: int = int(args.get("height", -1))
		if new_height < 0 or new_height > max_height():
			return false
		map.set_height(x, y, new_height)
		_mark_cell_dirty(x, y)
		world.events.add(world.clock.tick, EVENT_CHANGED, -1, {
			"x": x, "y": y, "field": "height",
			"old_height": old_height, "new_height": new_height,
		})
		return true
	var new_biome: int = int(args.get("biome", -1))
	if new_biome < 0 or new_biome >= TerrainMap.BIOME_COUNT:
		return false
	map.set_biome(x, y, new_biome)
	_mark_cell_dirty(x, y)
	world.events.add(world.clock.tick, EVENT_CHANGED, -1, {
		"x": x, "y": y, "field": "biome",
		"old_biome": old_biome, "new_biome": new_biome,
	})
	return true

## Numero di caselle per bioma, con tutti i nomi presenti (anche a zero).
func biome_counts() -> Dictionary:
	var counts: Dictionary = {}
	for biome_id: int in range(TerrainMap.BIOME_COUNT):
		counts[TerrainMap.biome_name(biome_id)] = 0
	if map == null:
		return counts
	for cell: int in range(map.biome.size()):
		var name: String = TerrainMap.biome_name(int(map.biome[cell]))
		counts[name] = int(counts[name]) + 1
	return counts

## Altezza massima ammessa per una casella (dal file dei dati).
func max_height() -> int:
	return int(params["max_height"])

## Stato per il salvataggio: solo la mappa. I chunk sporchi non si salvano,
## dopo un caricamento sono tutti da ridisegnare.
func to_dict() -> Dictionary:
	if map == null:
		return {"map": {}}
	return {"map": map.to_dict()}

func from_dict(d: Dictionary) -> void:
	_dirty.clear()
	var saved: Dictionary = d.get("map", {})
	if saved.is_empty():
		map = null
		return
	if map == null:
		map = TerrainMap.new()
	map.from_dict(saved)
	_mark_all_dirty()

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = TerrainGenerator.DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("TerrainSystem: impossibile leggere %s, uso i valori predefiniti" % path)
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("TerrainSystem: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("TerrainSystem: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		return
	params = TerrainGenerator.merged_params(loaded as Dictionary)

func _mark_all_dirty() -> void:
	_dirty.clear()
	if map == null:
		return
	for chunk: int in range(map.chunk_count()):
		_dirty[chunk] = true

## Segna il chunk della casella e, se la casella tocca il bordo del chunk, i
## chunk vicini: i fianchi del quadretto si disegnano sul chunk di chi guarda.
func _mark_cell_dirty(x: int, y: int) -> void:
	if map == null:
		return
	var per_side: int = map.chunks_per_side()
	var chunk_x: int = x / map.chunk_size
	var chunk_y: int = y / map.chunk_size
	_dirty[chunk_y * per_side + chunk_x] = true
	if x % map.chunk_size == 0 and chunk_x > 0:
		_dirty[chunk_y * per_side + chunk_x - 1] = true
	if x % map.chunk_size == map.chunk_size - 1 and chunk_x + 1 < per_side:
		_dirty[chunk_y * per_side + chunk_x + 1] = true
	if y % map.chunk_size == 0 and chunk_y > 0:
		_dirty[(chunk_y - 1) * per_side + chunk_x] = true
	if y % map.chunk_size == map.chunk_size - 1 and chunk_y + 1 < per_side:
		_dirty[(chunk_y + 1) * per_side + chunk_x] = true
