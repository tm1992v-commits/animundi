# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TerrainMap
extends RefCounted
## La mappa a quadretti del mondo: tre canali compatti (altezza, bioma,
## umidità) per tutte le caselle, più la divisione in chunk che serve al
## rendering per ridisegnare solo ciò che cambia.
##
## Non è un nodo e non sa niente di grafica: si salva e si carica come
## dizionario, quindi funziona anche con `--headless`.

const BIOME_WATER: int = 0
const BIOME_SAND: int = 1
const BIOME_GRASS: int = 2
const BIOME_FOREST: int = 3
const BIOME_HILL: int = 4
const BIOME_ROCK: int = 5
const BIOME_SNOW: int = 6
const BIOME_COUNT: int = 7

## Nomi italiani dei biomi, nell'ordine degli id delle costanti qui sopra.
const BIOME_NAMES: PackedStringArray = ["acqua", "sabbia", "prato", "foresta", "collina", "roccia", "neve"]
## Risposta di biome_name per un id che non esiste.
const BIOME_UNKNOWN_NAME: String = "sconosciuto"

## Lato della mappa in caselle.
var size: int = 0
## Lato di un chunk in caselle.
var chunk_size: int = 0
## Altezza di ogni casella, 0..max_height (0 = livello del mare).
var height: PackedByteArray = PackedByteArray()
## Bioma di ogni casella (le costanti BIOME_*).
var biome: PackedByteArray = PackedByteArray()
## Umidità di ogni casella, 0..255.
var moisture: PackedByteArray = PackedByteArray()

## Crea una mappa vuota; con `p_size` e `p_chunk_size` validi alloca subito i
## canali, altrimenti li alloca `resize()` o `from_dict()`.
func _init(p_size: int = 0, p_chunk_size: int = 0) -> void:
	if p_size > 0 and p_chunk_size > 0:
		resize(p_size, p_chunk_size)

## Alloca (o rialloca azzerandoli) i canali per una mappa `p_size` × `p_size`.
func resize(p_size: int, p_chunk_size: int) -> void:
	size = p_size
	chunk_size = p_chunk_size
	var cells: int = size * size
	height.resize(cells)
	biome.resize(cells)
	moisture.resize(cells)

## Nome italiano del bioma `id`.
static func biome_name(id: int) -> String:
	if id < 0 or id >= BIOME_COUNT:
		return BIOME_UNKNOWN_NAME
	return BIOME_NAMES[id]

## Posizione della casella (x, y) nei canali compatti: una riga dopo l'altra.
func index(x: int, y: int) -> int:
	return y * size + x

## Vero se (x, y) è dentro la mappa.
func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < size and y < size

## Altezza della casella; 0 se la casella è fuori mappa.
func get_height(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 0
	return int(height[index(x, y)])

## Cambia l'altezza della casella; fuori mappa la chiamata non fa nulla.
func set_height(x: int, y: int, value: int) -> void:
	if not in_bounds(x, y):
		return
	height[index(x, y)] = clampi(value, 0, 255)

## Bioma della casella; BIOME_WATER se la casella è fuori mappa.
func get_biome(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return BIOME_WATER
	return int(biome[index(x, y)])

## Cambia il bioma della casella; fuori mappa la chiamata non fa nulla.
func set_biome(x: int, y: int, value: int) -> void:
	if not in_bounds(x, y):
		return
	biome[index(x, y)] = clampi(value, 0, 255)

## Indice del chunk che contiene la casella; -1 se la casella è fuori mappa.
func chunk_of(x: int, y: int) -> int:
	var per_side: int = chunks_per_side()
	if per_side <= 0 or not in_bounds(x, y):
		return -1
	return (y / chunk_size) * per_side + (x / chunk_size)

## Quanti chunk stanno su un lato della mappa. Se `size` non è multiplo di
## `chunk_size` l'ultimo chunk del lato resta parziale, ma non nasce mai un
## indice di chunk fuori elenco.
func chunks_per_side() -> int:
	if chunk_size <= 0:
		return 0
	return ceili(float(size) / float(chunk_size))

## Numero totale di chunk: quelli per lato, al quadrato.
func chunk_count() -> int:
	var per_side: int = chunks_per_side()
	return per_side * per_side

## Angolo in alto a sinistra (casella) del chunk; (-1, -1) se non esiste.
func chunk_origin(chunk: int) -> Vector2i:
	var per_side: int = chunks_per_side()
	if per_side <= 0 or chunk < 0 or chunk >= chunk_count():
		return Vector2i(-1, -1)
	return Vector2i((chunk % per_side) * chunk_size, (chunk / per_side) * chunk_size)

## Stato completo della mappa; è anche il formato di salvataggio.
func to_dict() -> Dictionary:
	return {
		"size": size,
		"chunk_size": chunk_size,
		"height": height.duplicate(),
		"biome": biome.duplicate(),
		"moisture": moisture.duplicate(),
	}

## Ripristina la mappa da un salvataggio, riallocando i canali.
## Canali mancanti o di lunghezza sbagliata vengono completati con zeri:
## meglio una mappa leggibile che un caricamento che si ferma.
func from_dict(d: Dictionary) -> void:
	resize(int(d.get("size", 0)), int(d.get("chunk_size", 0)))
	var cells: int = size * size
	height = _channel_from(d.get("height", null), cells)
	biome = _channel_from(d.get("biome", null), cells)
	moisture = _channel_from(d.get("moisture", null), cells)

## Converte un canale salvato in un PackedByteArray lungo esattamente
## `expected`, troncando o riempiendo di zeri se non combacia.
static func _channel_from(saved: Variant, expected: int) -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	result.resize(expected)
	if not (saved is PackedByteArray):
		return result
	var source: PackedByteArray = saved
	if source.size() == expected:
		return source.duplicate()
	var count: int = mini(source.size(), expected)
	for i: int in range(count):
		result[i] = source[i]
	return result
