# SPDX-License-Identifier: AGPL-3.0-or-later
class_name SmoothMotion
extends RefCounted
## Movimento fluido delle figurine: **solo disegno**, nessun nodo e nessun legame
## con la simulazione.
##
## La simulazione sposta una persona di una casella per tick; qui si ricorda da
## dove è partita e dove arriva (in coordinate del mondo isometriche, altezza
## della casella compresa, così anche salite e discese sono morbide) e quanto è
## avanti nel passo (0..1). Chi disegna mette la figura a metà strada invece di
## farla saltare da una casella all'altra.
##
## Lo usano le persone e, in futuro, gli animali: dentro non c'è niente che parli
## di `LifeSystem` né di caselle, solo posizioni del mondo.
##
## Le tabelle sono impacchettate e indicizzate per id, crescono quando arriva un
## id nuovo e non si riallocano a ogni fotogramma: nessun oggetto per figura.

## Verso della figura, per gli sprite di domani (le figurine geometriche di oggi
## non lo usano). Sono i quattro versi del **mondo**, non quelli dello schermo:
## con la proiezione isometrica «est» scende a destra e «nord» sale a destra.
const FACING_NONE: int = -1
const FACING_NORTH: int = 0
const FACING_EAST: int = 1
const FACING_SOUTH: int = 2
const FACING_WEST: int = 3
## I quattro versi in fila, per provarli tutti senza allocare niente.
const FACINGS: PackedInt32Array = [FACING_NORTH, FACING_EAST, FACING_SOUTH, FACING_WEST]

## Oltre due passi di casella il salto è istantaneo: nascita, potere divino,
## teletrasporto, salvataggio appena caricato, mondo nuovo. Serve a non veder
## scivolare una figura attraverso le case.
const SNAP_STEPS: float = 2.0
## Sotto questa distanza (unità del mondo) il passo è già finito.
const ARRIVED_EPSILON: float = 0.001

## Oltre questa distanza (unità del mondo) un `set_target` è un salto: si arriva
## subito. È pubblica perché due passi di casella sono una misura del disegno, non
## una regola del mondo, e chi chiama può volerne una diversa.
var snap_distance: float = 0.0

## Punto di partenza, punto d'arrivo e avanzamento (0..1) di ogni id.
var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _progress: PackedFloat32Array = PackedFloat32Array()
## Verso di ogni id (`FACING_*`).
var _facing: PackedInt32Array = PackedInt32Array()
## 1 se l'id sta ancora percorrendo il passo, 0 se è arrivato.
var _moving: PackedByteArray = PackedByteArray()
## 1 se la posizione dell'id è nota: un id nuovo si mette subito dove arriva.
var _known: PackedByteArray = PackedByteArray()
## Quanti id stanno ancora percorrendo il passo (a zero non c'è niente da fare).
var _moving_count: int = 0

func _init() -> void:
	snap_distance = SNAP_STEPS * step_length()

# --- misure del disegno isometrico -------------------------------------------

## Lunghezza (unità del mondo) di un passo da una casella a quella accanto.
static func step_length() -> float:
	return Iso.tile_to_screen(1.0, 0.0, 0.0).length()

## Spostamento nel mondo di un passo in quel verso, alla stessa altezza.
static func step_vector(facing: int) -> Vector2:
	match facing:
		FACING_NORTH:
			return Iso.tile_to_screen(0.0, -1.0, 0.0)
		FACING_EAST:
			return Iso.tile_to_screen(1.0, 0.0, 0.0)
		FACING_SOUTH:
			return Iso.tile_to_screen(0.0, 1.0, 0.0)
		FACING_WEST:
			return Iso.tile_to_screen(-1.0, 0.0, 0.0)
	return Vector2.ZERO

## Verso di uno spostamento nel mondo. Lo spostamento comprende anche l'altezza
## (una salita porta il punto più in alto), quindi si prova ognuno dei quattro
## passi e si tiene quello che spiega meglio lo spostamento, contando la salita
## arrotondata al gradino più vicino: così una rampa ripida non fa sembrare
## «nord» chi sta salendo verso est.
static func facing_of_delta(delta: Vector2) -> int:
	if delta.is_zero_approx():
		return FACING_NONE
	var best: int = FACING_NONE
	var best_error: float = INF
	for facing: int in FACINGS:
		var step: Vector2 = step_vector(facing)
		# Lo scarto orizzontale conta in caselle, la salita in gradini: due
		# errori confrontabili fra loro.
		var sideways: float = absf(delta.x - step.x) / Iso.HALF_TILE_WIDTH
		var rise: float = step.y - delta.y
		var climbed: float = absf(rise - roundf(rise / Iso.HEIGHT_STEP)
				* Iso.HEIGHT_STEP) / Iso.HEIGHT_STEP
		var error: float = sideways + climbed
		if error < best_error:
			best_error = error
			best = facing
	return best

# --- comandi -----------------------------------------------------------------

## Fissa dove deve arrivare l'id `id` (coordinate del mondo, altezza compresa).
## La figura riparte da dove è disegnata in questo momento, così un cambio di
## casella a metà passo non fa scatti. Un salto più lungo di `snap_distance` e il
## primo bersaglio di un id mai visto sono istantanei.
func set_target(id: int, world_pos: Vector2) -> void:
	if id < 0:
		return
	_grow(id)
	if _known[id] == 0:
		snap(id, world_pos)
		return
	var from: Vector2 = position_of(id)
	if from.distance_to(world_pos) <= ARRIVED_EPSILON:
		snap(id, world_pos)
		return
	if from.distance_to(world_pos) > snap_distance:
		snap(id, world_pos)
		return
	var facing: int = facing_of_delta(world_pos - from)
	if facing != FACING_NONE:
		_facing[id] = facing
	_from[id] = from
	_to[id] = world_pos
	_progress[id] = 0.0
	if _moving[id] == 0:
		_moving[id] = 1
		_moving_count += 1

## Mette l'id `id` subito su `world_pos`, senza scivolare: nascita, potere,
## teletrasporto, mondo nuovo. Il verso resta quello di prima (è ancora quello in
## cui la figura guardava).
func snap(id: int, world_pos: Vector2) -> void:
	if id < 0:
		return
	_grow(id)
	_known[id] = 1
	if _moving[id] != 0:
		_moving[id] = 0
		_moving_count -= 1
	_from[id] = world_pos
	_to[id] = world_pos
	_progress[id] = 1.0

## Fa passare `delta` secondi reali. Un passo dura `seconds_per_tick` secondi
## (1 diviso la velocità del mondo): con zero — il mondo in pausa — non si muove
## niente, la figura resta dov'è e alla ripresa riparte da lì.
func advance(delta: float, seconds_per_tick: float) -> void:
	if _moving_count <= 0 or delta <= 0.0 or seconds_per_tick <= 0.0:
		return
	var step: float = delta / seconds_per_tick
	for id: int in range(_progress.size()):
		if _moving[id] == 0:
			continue
		var progress: float = _progress[id] + step
		if progress >= 1.0:
			_progress[id] = 1.0
			_moving[id] = 0
			_moving_count -= 1
		else:
			_progress[id] = progress

## Dimentica tutti gli id (mondo nuovo, salvataggio caricato).
func reset() -> void:
	_from.clear()
	_to.clear()
	_progress.clear()
	_facing.clear()
	_moving.clear()
	_known.clear()
	_moving_count = 0

# --- lettura -----------------------------------------------------------------

## Punto del mondo dove si disegna l'id `id` (coordinate isometriche, altezza
## compresa). (0, 0) per un id mai visto.
func position_of(id: int) -> Vector2:
	if id < 0 or id >= _progress.size():
		return Vector2.ZERO
	return _from[id].lerp(_to[id], _progress[id])

## Verso dell'id `id` (`FACING_*`); `FACING_NONE` se non si sa.
func facing_of(id: int) -> int:
	if id < 0 or id >= _facing.size():
		return FACING_NONE
	return _facing[id]

## Avanzamento del passo dell'id `id`: 1 è «arrivato».
func progress_of(id: int) -> float:
	if id < 0 or id >= _progress.size():
		return 1.0
	return _progress[id]

## Vero se l'id `id` sta percorrendo un passo (e quindi va disegnato in cammino).
func is_moving(id: int) -> bool:
	return id >= 0 and id < _moving.size() and _moving[id] != 0

## Vero se l'id `id` ha già una posizione (è stato messo o è arrivato).
func has(id: int) -> bool:
	return id >= 0 and id < _known.size() and _known[id] != 0

## Quanti id stanno percorrendo un passo in questo momento.
func moving_count() -> int:
	return _moving_count

## Quanti id sono nelle tabelle (compresi quelli arrivati).
func count() -> int:
	return _progress.size()

## Fa crescere le tabelle fino a comprendere l'id `id`: i nuovi arrivano già
## «arrivati» e senza posizione nota (il primo `set_target` li mette a posto).
func _grow(id: int) -> void:
	while _progress.size() <= id:
		_from.append(Vector2.ZERO)
		_to.append(Vector2.ZERO)
		_progress.append(1.0)
		_facing.append(FACING_NONE)
		_moving.append(0)
		_known.append(0)
