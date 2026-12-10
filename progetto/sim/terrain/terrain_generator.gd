# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainGenerator
extends RefCounted
## Genera la mappa del mondo dal seme del flusso «terrain».
##
## Altezza = due ottave di rumore (grande + piccola) pesate, meno
## l'attenuazione dal centro verso il bordo: il risultato è un'isola con la
## costa frastagliata. Umidità = un terzo rumore indipendente. Bioma = altezza
## (con le soglie del JSON) più l'umidità per distinguere prato e foresta.
##
## Tutti i numeri vengono da `data/terrain.json`; qui non ci sono soglie
## scritte a mano, solo la forma del calcolo. Deterministico: l'unica fonte di
## casualità è il generatore di flusso passato da fuori.

## Valori predefiniti, identici a `data/terrain.json`: servono se il file manca,
## è rotto o è incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"size": 128,
	"chunk_size": 32,
	"max_height": 9,
	"sea_level": 0,
	"edge_water_band": 1,
	"island_edge_strength": 0.70,
	"height_bias": 0.22,
	"height_contrast": 1.4,
	"noise": {
		"large_scale": 26.0,
		"large_weight": 0.65,
		"small_scale": 11.0,
		"small_weight": 0.35,
		"moisture_scale": 18.0,
	},
	"biome_thresholds": {
		"sand_above_sea": 1,
		"hill": 5,
		"rock": 7,
		"snow": 8,
	},
	"forest_moisture": 130,
}

## Maschera per i semi del rumore: restano nei 32 bit bassi, come i semi del
## WorldRng, così il seme non trabocca mai.
const SEED_MASK: int = 0x7FFFFFFF
## I canali umidità sono a 8 bit.
const MOISTURE_MAX: int = 255

## Costruisce la mappa. `stream` è il flusso casuale del sistema terreno
## (`world.rng.stream("terrain")`): da lì escono i semi dei rumori.
static func generate(params: Dictionary, stream: RandomNumberGenerator) -> TerrainMap:
	var cfg: Dictionary = merged_params(params)
	var map_size: int = int(cfg["size"])
	var chunk_size: int = int(cfg["chunk_size"])
	var max_height: int = int(cfg["max_height"])
	var sea_level: int = int(cfg["sea_level"])
	var noise_cfg: Dictionary = cfg["noise"]
	var large_weight: float = float(noise_cfg["large_weight"])
	var small_weight: float = float(noise_cfg["small_weight"])
	var contrast: float = float(cfg["height_contrast"])
	var bias: float = float(cfg["height_bias"])
	var edge_strength: float = float(cfg["island_edge_strength"])
	var water_band: int = int(cfg["edge_water_band"])

	var large: FastNoiseLite = _make_noise(stream, float(noise_cfg["large_scale"]))
	var small: FastNoiseLite = _make_noise(stream, float(noise_cfg["small_scale"]))
	var wet_noise: FastNoiseLite = _make_noise(stream, float(noise_cfg["moisture_scale"]))

	var map: TerrainMap = TerrainMap.new(map_size, chunk_size)
	var half: float = float(map_size) * 0.5
	var half_squared: float = half * half

	for y: int in range(map_size):
		for x: int in range(map_size):
			var cell: int = map.index(x, y)
			var px: float = float(x) + 0.5
			var py: float = float(y) + 0.5
			var noise_value: float = large_weight * large.get_noise_2d(px, py) \
					+ small_weight * small.get_noise_2d(px, py)
			# 0..1, con più contrasto attorno a 0.5 e uno spostamento verso
			# l'alto: senza, quasi tutta la mappa resterebbe a mezza altezza.
			var level: float = (noise_value + 1.0) * 0.5
			level = 0.5 + (level - 0.5) * contrast + bias
			# Attenuazione verso il bordo: al centro 0, allo spigolo 2.
			var dx: float = px - half
			var dy: float = py - half
			var distance: float = (dx * dx + dy * dy) / half_squared
			var shaped: float = level - edge_strength * distance
			var cell_height: int = clampi(roundi(shaped * float(max_height)), 0, max_height)
			var cell_moisture: int = clampi(
					roundi(((wet_noise.get_noise_2d(px, py) + 1.0) * 0.5) * float(MOISTURE_MAX)),
					0, MOISTURE_MAX)
			# Il bordo esterno è sempre mare aperto.
			if x < water_band or y < water_band \
					or x >= map_size - water_band or y >= map_size - water_band:
				cell_height = sea_level
			map.height[cell] = cell_height
			map.moisture[cell] = cell_moisture
			map.biome[cell] = biome_for(cfg, cell_height, cell_moisture)
	return map

## Bioma della casella da altezza e umidità, con le soglie di `params`.
## `params` deve essere completo (JSON o DEFAULT_PARAMS passati da merged_params).
static func biome_for(params: Dictionary, height: int, moisture: int) -> int:
	var sea_level: int = int(params["sea_level"])
	var thresholds: Dictionary = params["biome_thresholds"]
	if height <= sea_level:
		return TerrainMap.BIOME_WATER
	if height <= sea_level + int(thresholds["sand_above_sea"]):
		return TerrainMap.BIOME_SAND
	if height >= int(thresholds["snow"]):
		return TerrainMap.BIOME_SNOW
	if height >= int(thresholds["rock"]):
		return TerrainMap.BIOME_ROCK
	if height >= int(thresholds["hill"]):
		return TerrainMap.BIOME_HILL
	if moisture >= int(params["forest_moisture"]):
		return TerrainMap.BIOME_FOREST
	return TerrainMap.BIOME_GRASS

## Completa i parametri caricati da JSON con i valori predefiniti: un file
## incompleto o con qualche chiave in più non blocca la generazione.
static func merged_params(loaded: Dictionary) -> Dictionary:
	var merged: Dictionary = DEFAULT_PARAMS.duplicate(true)
	for key: Variant in loaded:
		var name: String = str(key)
		if merged.has(name) and merged[name] is Dictionary and loaded[key] is Dictionary:
			var section: Dictionary = merged[name]
			var loaded_section: Dictionary = loaded[key]
			for sub_key: Variant in loaded_section:
				section[str(sub_key)] = loaded_section[sub_key]
		else:
			merged[name] = loaded[key]
	return merged

## Rumore con seme preso dal flusso: tre chiamate in ordine fisso, quindi
## stesso seme del mondo = stessi tre rumori.
static func _make_noise(stream: RandomNumberGenerator, scale: float) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = stream.randi() & SEED_MASK
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	if scale > 0.0:
		noise.frequency = 1.0 / scale
	return noise
