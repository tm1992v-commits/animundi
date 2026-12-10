# SPDX-License-Identifier: AGPL-3.0-or-later
class_name PathfindingBench
extends RefCounted
## Misura quanto costa cercare percorsi con AStarGrid2D su una mappa 128×128
## con il 20% di caselle bloccate. Serve a sapere quanto pesa il pathfinding
## prima di scrivere quello vero: non è il gioco, è un metro.
## La griglia e i percorsi sono deterministici (generatore locale col seme
## fisso), quindi due esecuzioni misurano lo stesso lavoro.

const MAP_SIZE: int = 128
const BLOCKED_FRACTION: float = 0.2
const GRID_SEED: int = 987654321

var _grid: AStarGrid2D
var _rng: RandomNumberGenerator
## Voce di ogni casella libera, codificata come y * MAP_SIZE + x.
var _free_cells: PackedInt32Array = PackedInt32Array()

func _init() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = GRID_SEED
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, MAP_SIZE, MAP_SIZE)
	_grid.cell_size = Vector2(1, 1)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.update()
	_block_cells()
	_collect_free_cells()

## Blocca il 20% delle caselle, pescandole a caso senza ripetizioni.
func _block_cells() -> void:
	var wanted: int = int(round(BLOCKED_FRACTION * float(MAP_SIZE * MAP_SIZE)))
	var blocked: int = 0
	while blocked < wanted:
		var cell: Vector2i = Vector2i(
				_rng.randi_range(0, MAP_SIZE - 1), _rng.randi_range(0, MAP_SIZE - 1))
		if _grid.is_point_solid(cell):
			continue
		_grid.set_point_solid(cell, true)
		blocked += 1

func _collect_free_cells() -> void:
	_free_cells = PackedInt32Array()
	for y: int in range(MAP_SIZE):
		for x: int in range(MAP_SIZE):
			if not _grid.is_point_solid(Vector2i(x, y)):
				_free_cells.append(y * MAP_SIZE + x)

## Casella libera a caso. La divisione intera serve a separare x e y dalla voce.
@warning_ignore("integer_division")
func _random_free_cell() -> Vector2i:
	var packed: int = _free_cells[_rng.randi_range(0, _free_cells.size() - 1)]
	return Vector2i(packed % MAP_SIZE, packed / MAP_SIZE)

## Calcola `paths` percorsi fra caselle libere estratte a caso e ne misura il
## tempo. Il flusso casuale si riazzera a ogni misura, così due misure
## confrontano gli stessi percorsi.
## Restituisce {"paths": n, "ms_total": x, "ms_per_path": y, "found": k}, dove
## `found` conta i percorsi davvero trovati (può essere minore di n: due caselle
## libere possono essere separate da un muro).
func measure(paths: int) -> Dictionary:
	if paths <= 0:
		return {"paths": 0, "ms_total": 0.0, "ms_per_path": 0.0, "found": 0}
	_rng.seed = GRID_SEED
	var found: int = 0
	var total_usec: int = 0
	for _i: int in range(paths):
		var from_cell: Vector2i = _random_free_cell()
		var to_cell: Vector2i = _random_free_cell()
		var started: int = Time.get_ticks_usec()
		var path: Array[Vector2i] = _grid.get_id_path(from_cell, to_cell)
		total_usec += Time.get_ticks_usec() - started
		if not path.is_empty():
			found += 1
	var ms_total: float = float(total_usec) / 1000.0
	return {
		"paths": paths,
		"ms_total": ms_total,
		"ms_per_path": ms_total / float(paths),
		"found": found,
	}

## Numero di caselle bloccate nella griglia (per i controlli del banco).
func blocked_count() -> int:
	return MAP_SIZE * MAP_SIZE - _free_cells.size()

## Numero di caselle libere, cioè gli estremi possibili dei percorsi.
func free_cell_count() -> int:
	return _free_cells.size()
