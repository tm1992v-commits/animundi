# SPDX-License-Identifier: AGPL-3.0-or-later
class_name SyntheticPopulation
extends SimSystem
## Carico sintetico per il banco di prova delle prestazioni.
## NON è il gioco: imita il lavoro che faranno le persone vere (bisogni che
## calano, decisione a punteggio una volta all'ora, un passo di movimento per
## tick) per misurare quanto regge GDScript.
## Dati in tabelle compatte: una voce per abitante, nessun oggetto per
## abitante. Deterministico: usa solo il flusso casuale del mondo, mai i
## generatori globali dell'engine e mai l'orologio di sistema.

## Nome del sistema e, insieme, nome del flusso casuale del mondo: così il
## seme deriva dal seme del mondo e aggiungere altri sistemi non lo cambia.
const SYSTEM_NAME: String = "synthetic_population"

const MAP_SIZE: int = 128
const RESOURCE_POINTS: int = 64
const RESOURCE_FOOD: int = 0
const RESOURCE_REST: int = 1
const RESOURCE_PLAZA: int = 2
const RESOURCE_TYPE_COUNT: int = 3
const FOOD_POINTS: int = 24
const REST_POINTS: int = 20
const PLAZA_POINTS: int = 20

## Azioni possibili; ACTION_NONE = nessun obiettivo in corso.
const ACTION_NONE: int = 0
const ACTION_EAT: int = 1
const ACTION_SLEEP: int = 2
const ACTION_SOCIALIZE: int = 3
const ACTION_WANDER: int = 4

## Un abitante decide quando (indice + tick) % 6 == 0: una decisione per ora
## di gioco (WorldClock.TICKS_PER_HOUR = 6), scaglionata fra gli abitanti.
const DECISION_PERIOD_TICKS: int = 6

## Calo dei bisogni per tick: valori diversi per bisogno (la fame corre più
## della voglia di socializzare).
const HUNGER_DECAY_PER_TICK: float = 0.0012
const ENERGY_DECAY_PER_TICK: float = 0.0018
const SOCIAL_DECAY_PER_TICK: float = 0.0009

## Recupero per tick mentre l'abitante è fermo sul punto risorsa giusto.
const EAT_RECOVERY_PER_TICK: float = 0.012
const REST_RECOVERY_PER_TICK: float = 0.008
const SOCIAL_RECOVERY_PER_TICK: float = 0.010

## Bisogni iniziali: mai del tutto sazi, mai disperati.
const INITIAL_NEED_MIN: float = 0.55
const INITIAL_NEED_MAX: float = 1.0

## Punteggio di base del vagare: vince quando i bisogni sono soddisfatti.
const WANDER_SCORE: float = 0.2
## Ogni casella di distanza (Manhattan) toglie questo al punteggio.
const DISTANCE_PENALTY_PER_CELL: float = 0.002
const SLEEP_MIDPOINT: float = 0.5
const SLEEP_STEEPNESS: float = 8.0
const SOCIAL_MIDPOINT: float = 0.55
const SOCIAL_STEEPNESS: float = 7.0
## Raggio massimo di una casella "vicina" scelta dal vagare.
const WANDER_RADIUS: int = 6

## Una voce per abitante. target_x = -1 significa "nessun obiettivo".
var pos_x: PackedInt32Array = PackedInt32Array()
var pos_y: PackedInt32Array = PackedInt32Array()
var target_x: PackedInt32Array = PackedInt32Array()
var target_y: PackedInt32Array = PackedInt32Array()
var action: PackedInt32Array = PackedInt32Array()
## Livello di soddisfazione in 0..1 (1 = bisogno pieno, 0 = disperato).
var hunger: PackedFloat32Array = PackedFloat32Array()
var energy: PackedFloat32Array = PackedFloat32Array()
var social: PackedFloat32Array = PackedFloat32Array()
var age_ticks: PackedInt32Array = PackedInt32Array()

## I 64 punti risorsa fissi: posizione e tipo.
var resource_x: PackedInt32Array = PackedInt32Array()
var resource_y: PackedInt32Array = PackedInt32Array()
var resource_type: PackedInt32Array = PackedInt32Array()

func _init() -> void:
	system_name = SYSTEM_NAME

## Numero di abitanti vivi (una voce per abitante negli array).
func agent_count() -> int:
	return pos_x.size()

## Crea `count` abitanti in posizioni casuali. I punti risorsa si generano
## alla prima chiamata e poi restano fissi: popolare di nuovo non li sposta.
func populate(world: World, count: int) -> void:
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	if resource_x.is_empty():
		_generate_resources(stream)
	pos_x.resize(count)
	pos_y.resize(count)
	target_x.resize(count)
	target_y.resize(count)
	action.resize(count)
	hunger.resize(count)
	energy.resize(count)
	social.resize(count)
	age_ticks.resize(count)
	for index: int in range(count):
		pos_x[index] = stream.randi_range(0, MAP_SIZE - 1)
		pos_y[index] = stream.randi_range(0, MAP_SIZE - 1)
		target_x[index] = -1
		target_y[index] = -1
		action[index] = ACTION_NONE
		hunger[index] = stream.randf_range(INITIAL_NEED_MIN, INITIAL_NEED_MAX)
		energy[index] = stream.randf_range(INITIAL_NEED_MIN, INITIAL_NEED_MAX)
		social[index] = stream.randf_range(INITIAL_NEED_MIN, INITIAL_NEED_MAX)
		age_ticks[index] = 0

## Un tick: per ogni abitante bisogni che calano, età +1, al massimo un passo
## verso l'obiettivo e, se tocca a lui, una nuova decisione.
func tick(world: World) -> void:
	var count: int = pos_x.size()
	if count == 0:
		return
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	var current_tick: int = world.clock.tick
	for index: int in range(count):
		age_ticks[index] += 1
		hunger[index] = maxf(0.0, hunger[index] - HUNGER_DECAY_PER_TICK)
		energy[index] = maxf(0.0, energy[index] - ENERGY_DECAY_PER_TICK)
		social[index] = maxf(0.0, social[index] - SOCIAL_DECAY_PER_TICK)
		if target_x[index] >= 0:
			if pos_x[index] == target_x[index] and pos_y[index] == target_y[index]:
				_serve_target(index)
			else:
				_step_towards_target(index)
		if (index + current_tick) % DECISION_PERIOD_TICKS == 0:
			_decide(index, stream)

func to_dict() -> Dictionary:
	return {
		"pos_x": pos_x.duplicate(),
		"pos_y": pos_y.duplicate(),
		"target_x": target_x.duplicate(),
		"target_y": target_y.duplicate(),
		"action": action.duplicate(),
		"hunger": hunger.duplicate(),
		"energy": energy.duplicate(),
		"social": social.duplicate(),
		"age_ticks": age_ticks.duplicate(),
		"resource_x": resource_x.duplicate(),
		"resource_y": resource_y.duplicate(),
		"resource_type": resource_type.duplicate(),
	}

func from_dict(d: Dictionary) -> void:
	var saved_pos_x: PackedInt32Array = d.get("pos_x", PackedInt32Array())
	var saved_pos_y: PackedInt32Array = d.get("pos_y", PackedInt32Array())
	var saved_target_x: PackedInt32Array = d.get("target_x", PackedInt32Array())
	var saved_target_y: PackedInt32Array = d.get("target_y", PackedInt32Array())
	var saved_action: PackedInt32Array = d.get("action", PackedInt32Array())
	var saved_hunger: PackedFloat32Array = d.get("hunger", PackedFloat32Array())
	var saved_energy: PackedFloat32Array = d.get("energy", PackedFloat32Array())
	var saved_social: PackedFloat32Array = d.get("social", PackedFloat32Array())
	var saved_age: PackedInt32Array = d.get("age_ticks", PackedInt32Array())
	var saved_resource_x: PackedInt32Array = d.get("resource_x", PackedInt32Array())
	var saved_resource_y: PackedInt32Array = d.get("resource_y", PackedInt32Array())
	var saved_resource_type: PackedInt32Array = d.get("resource_type", PackedInt32Array())
	pos_x = saved_pos_x
	pos_y = saved_pos_y
	target_x = saved_target_x
	target_y = saved_target_y
	action = saved_action
	hunger = saved_hunger
	energy = saved_energy
	social = saved_social
	age_ticks = saved_age
	resource_x = saved_resource_x
	resource_y = saved_resource_y
	resource_type = saved_resource_type

## Genera i 64 punti risorsa: prima i 24 di cibo, poi i 20 di riposo, poi i 20
## della piazza. Unica fonte di casualità: il flusso del mondo.
func _generate_resources(stream: RandomNumberGenerator) -> void:
	resource_x.resize(RESOURCE_POINTS)
	resource_y.resize(RESOURCE_POINTS)
	resource_type.resize(RESOURCE_POINTS)
	var placed: int = _place_resources(stream, 0, FOOD_POINTS, RESOURCE_FOOD)
	placed = _place_resources(stream, placed, REST_POINTS, RESOURCE_REST)
	_place_resources(stream, placed, PLAZA_POINTS, RESOURCE_PLAZA)

## Colloca `amount` punti del tipo `type_id` a partire dalla voce `first`.
## Restituisce l'indice della prima voce libera dopo di loro.
func _place_resources(stream: RandomNumberGenerator, first: int, amount: int, type_id: int) -> int:
	for index: int in range(first, first + amount):
		resource_x[index] = stream.randi_range(0, MAP_SIZE - 1)
		resource_y[index] = stream.randi_range(0, MAP_SIZE - 1)
		resource_type[index] = type_id
	return first + amount

## UN passo di una casella verso l'obiettivo: prima x, poi y.
func _step_towards_target(index: int) -> void:
	var dx: int = target_x[index] - pos_x[index]
	if dx != 0:
		pos_x[index] += 1 if dx > 0 else -1
		return
	var dy: int = target_y[index] - pos_y[index]
	if dy != 0:
		pos_y[index] += 1 if dy > 0 else -1

## L'abitante è sul suo punto risorsa: il bisogno relativo risale a ogni tick.
## Quando il bisogno è pieno l'obiettivo si chiude; il vagare si chiude subito.
func _serve_target(index: int) -> void:
	match action[index]:
		ACTION_EAT:
			hunger[index] = minf(1.0, hunger[index] + EAT_RECOVERY_PER_TICK)
			if hunger[index] >= 1.0:
				_clear_target(index)
		ACTION_SLEEP:
			energy[index] = minf(1.0, energy[index] + REST_RECOVERY_PER_TICK)
			if energy[index] >= 1.0:
				_clear_target(index)
		ACTION_SOCIALIZE:
			social[index] = minf(1.0, social[index] + SOCIAL_RECOVERY_PER_TICK)
			if social[index] >= 1.0:
				_clear_target(index)
		_:
			_clear_target(index)

func _clear_target(index: int) -> void:
	target_x[index] = -1
	target_y[index] = -1
	action[index] = ACTION_NONE

## Sceglie l'azione col punteggio più alto fra mangiare, dormire, socializzare
## e vagare, e ne fissa l'obiettivo.
func _decide(index: int, stream: RandomNumberGenerator) -> void:
	var x: int = pos_x[index]
	var y: int = pos_y[index]
	var hunger_level: float = hunger[index]
	var energy_level: float = energy[index]
	var social_level: float = social[index]
	# Un solo passaggio sui 64 punti risorsa: il più vicino per ogni tipo.
	var nearest: PackedInt32Array = _nearest_points(x, y)
	var best_score: float = -INF
	var best_action: int = ACTION_NONE
	var best_target: Vector2i = Vector2i(-1, -1)

	# Mangiare: curva di risposta quadratica 1 - x*x, massima a sazietà zero.
	var food_point: int = nearest[RESOURCE_FOOD]
	if food_point >= 0:
		var food_score: float = (1.0 - hunger_level * hunger_level) \
				- _distance_penalty(x, y, food_point)
		if food_score > best_score:
			best_score = food_score
			best_action = ACTION_EAT
			best_target = Vector2i(resource_x[food_point], resource_y[food_point])
	# Dormire: logistica sul bisogno insoddisfatto (1 - energy).
	var rest_point: int = nearest[RESOURCE_REST]
	if rest_point >= 0:
		var rest_score: float = _logistic(1.0 - energy_level, SLEEP_MIDPOINT, SLEEP_STEEPNESS) \
				- _distance_penalty(x, y, rest_point)
		if rest_score > best_score:
			best_score = rest_score
			best_action = ACTION_SLEEP
			best_target = Vector2i(resource_x[rest_point], resource_y[rest_point])
	# Socializzare: logistica sul bisogno insoddisfatto (1 - social).
	var plaza_point: int = nearest[RESOURCE_PLAZA]
	if plaza_point >= 0:
		var social_score: float = _logistic(1.0 - social_level, SOCIAL_MIDPOINT, SOCIAL_STEEPNESS) \
				- _distance_penalty(x, y, plaza_point)
		if social_score > best_score:
			best_score = social_score
			best_action = ACTION_SOCIALIZE
			best_target = Vector2i(resource_x[plaza_point], resource_y[plaza_point])
	# Vagare: punteggio fisso, nessuna penalità di distanza (la casella è
	# vicina). Vince sui bisogni soddisfatti; a parità restano le altre azioni.
	# La casella casuale si estrae solo se il vagare vince, così il flusso
	# consuma esattamente i numeri che servono.
	if WANDER_SCORE > best_score:
		best_action = ACTION_WANDER
		best_target = _wander_target(x, y, stream)

	action[index] = best_action
	target_x[index] = best_target.x
	target_y[index] = best_target.y

## Passa una volta sola sui 64 punti risorsa e restituisce, per ogni tipo, la
## voce del punto più vicino in distanza di Manhattan (-1 se quel tipo non ha
## punti). L'ordine del risultato segue RESOURCE_FOOD/REST/PLAZA.
func _nearest_points(x: int, y: int) -> PackedInt32Array:
	var nearest: PackedInt32Array = PackedInt32Array()
	var nearest_distance: PackedInt32Array = PackedInt32Array()
	nearest.resize(RESOURCE_TYPE_COUNT)
	nearest_distance.resize(RESOURCE_TYPE_COUNT)
	nearest.fill(-1)
	nearest_distance.fill(MAP_SIZE * 2)
	for point: int in range(resource_x.size()):
		var distance: int = abs(x - resource_x[point]) + abs(y - resource_y[point])
		var type_id: int = resource_type[point]
		if distance < nearest_distance[type_id]:
			nearest_distance[type_id] = distance
			nearest[type_id] = point
	return nearest

func _distance_penalty(x: int, y: int, point: int) -> float:
	var distance: int = abs(x - resource_x[point]) + abs(y - resource_y[point])
	return DISTANCE_PENALTY_PER_CELL * float(distance)

## Curva logistica: ~0 sotto il centro, ~1 sopra.
static func _logistic(value: float, midpoint: float, steepness: float) -> float:
	return 1.0 / (1.0 + exp(-steepness * (value - midpoint)))

## Una casella casuale vicina; se il caso propone la casella dove l'abitante è
## già, si sposta di una casella verso l'interno della mappa.
func _wander_target(x: int, y: int, stream: RandomNumberGenerator) -> Vector2i:
	var next_x: int = clampi(x + stream.randi_range(-WANDER_RADIUS, WANDER_RADIUS), 0, MAP_SIZE - 1)
	var next_y: int = clampi(y + stream.randi_range(-WANDER_RADIUS, WANDER_RADIUS), 0, MAP_SIZE - 1)
	if next_x == x and next_y == y:
		next_x = x + 1 if x < MAP_SIZE - 1 else x - 1
	return Vector2i(next_x, next_y)
