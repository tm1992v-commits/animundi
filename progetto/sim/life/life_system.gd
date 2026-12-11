# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LifeSystem
extends SimSystem
## Blocco «vita»: il villaggio delle persone. Un prato vicino all'acqua, case
## attorno alla piazza, un magazzino del cibo e gente che mangia, raccoglie,
## dorme, sta insieme, si innamora, fa figli, invecchia e muore.
##
## Legge gli altri blocchi solo dalle loro funzioni pubbliche:
## `world.get_system("terrain")` per la mappa (l'acqua non si calpesta) e
## `world.get_system("nature")` per le piante (find_nearest_food, harvest,
## plant_position). Non tocca mai i loro array interni.
##
## Tutti i numeri stanno in `data/life.json` e i nomi in `data/names.json`; qui
## c'è solo la forma del calcolo. Le persone sono tabelle Packed in
## LifePopulation: una voce per persona, nessun oggetto per persona.
##
## Deterministico: l'unica casualità è il flusso «life» del mondo, usato sempre
## nello stesso ordine (id crescenti), mai i generatori globali né l'orologio di
## sistema.

const DEFAULT_PARAMS_PATH: String = "res://data/life.json"
const DEFAULT_NAMES_PATH: String = "res://data/names.json"
## Nome del sistema e, insieme, nome del flusso casuale: il seme deriva dal seme
## del mondo e dal nome, quindi gli altri blocchi restano indipendenti.
const SYSTEM_NAME: String = "life"

const COMMAND_HEAL: String = "life_heal"
const COMMAND_HARM: String = "life_harm"
const COMMAND_KILL: String = "life_kill"

const EVENT_BIRTH: String = "birth"
const EVENT_COUPLE: String = "couple"
const EVENT_HOUSE_BUILT: String = "house_built"
const EVENT_DEATH: String = "death"
const EVENT_VILLAGE_FOUNDED: String = "village_founded"
const EVENT_DIVINE_HEAL: String = "divine_heal"
const EVENT_DIVINE_HARM: String = "divine_harm"
const EVENT_DIVINE_KILL: String = "divine_kill"

## Valori predefiniti, identici a `data/life.json`: servono se il file manca, è
## rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"village": {
		"adult_pairs": 8,
		"children_per_pair": 1,
		"adult_age_min": 20,
		"adult_age_max": 35,
		"child_age_min": 0,
		"child_age_max": 12,
		"min_parent_age": 16,
		"water_radius": 10,
		"house_min_distance": 2,
		"house_max_distance": 7,
		"warehouse_min_distance": 2,
		"warehouse_max_distance": 7,
		"initial_food_stock": 600,
		"stock_capacity": 2600,
		"house_build_days": 20,
		"narrow_strip_closed_sides": 2,
	},
	"needs": {
		"hunger_decay_per_tick": 0.0018,
		"energy_decay_per_tick": 0.001,
		"social_decay_per_tick": 0.0006,
		"sleep_recovery_per_tick": 0.02,
		"social_recovery_per_tick": 0.012,
		"initial_min": 0.55,
		"initial_max": 0.95,
	},
	"food": {
		"meal_cost": 2,
		"meal_gain": 0.6,
		"carry_capacity": 12,
		"daily_need_per_person": 2,
		"secure_days": 80,
		"search_near_radius": 6,
		"search_far_radius": 12,
		"max_walk_steps": 40,
		"food_block_size": 4,
	},
	"health": {
		"initial": 1.0,
		"drop_per_tick": 0.0012,
		"recover_per_tick": 0.0004,
		"recover_above": 0.5,
	},
	"mortality": {
		"old_age_onset": 60,
		"bands": [
			{"up_to_year": 1, "daily_probability": 0.0004},
			{"up_to_year": 5, "daily_probability": 0.00012},
			{"up_to_year": 15, "daily_probability": 0.00006},
			{"up_to_year": 40, "daily_probability": 0.00006},
			{"up_to_year": 60, "daily_probability": 0.0002},
			{"up_to_year": 70, "daily_probability": 0.0006},
			{"up_to_year": 80, "daily_probability": 0.0015},
			{"up_to_year": 90, "daily_probability": 0.004},
			{"up_to_year": 200, "daily_probability": 0.015},
		],
	},
	"couples": {
		"min_age": 16,
		"max_age": 55,
		"base_daily_probability": 0.05,
		"sociability_floor": 0.5,
		"sociability_weight": 0.8,
	},
	"birth": {
		"min_age": 18,
		"max_age": 40,
		"pregnancy_days": 90,
		"base_daily_probability": 0.004,
		"food_scarce_days": 5,
		"food_plenty_days": 40,
		"min_food_factor": 0.2,
		"children_free": 2,
		"children_penalty": 0.4,
		"female_chance": 0.5,
	},
	"actions": {
		"decision_period_ticks": 6,
		"night_start_hour": 21,
		"night_end_hour": 6,
		"wake_energy": 0.75,
		"night_sleep_bonus": 0.8,
		"evening_start_hour": 18,
		"evening_social_bonus": 0.25,
		"trait_weight": 0.6,
		"eat_weight": 1.3,
		"eat_midpoint": 0.8,
		"eat_steepness": 6.0,
		"sleep_weight": 0.9,
		"sleep_midpoint": 0.7,
		"sleep_steepness": 8.0,
		"social_weight": 0.8,
		"social_midpoint": 0.45,
		"social_steepness": 5.0,
		"collect_weight": 1.0,
		"collect_floor": 0.2,
		"collect_min_age": 12,
		"collect_max_age": 65,
		"idle_score": 0.12,
		"distance_penalty_per_cell": 0.006,
		"child_age": 8,
		"idle_radius": 3,
	},
}

## Parametri della vita (da JSON, completati con i predefiniti).
var params: Dictionary = {}
## Le persone, in tabelle compatte.
var population: LifePopulation = LifePopulation.new()
## Il villaggio: piazza, magazzino, case e cantieri.
var village: LifeVillage = LifeVillage.new()
## Generatore di nomi inventati.
var names: LifeNames = LifeNames.new()
## Tick dell'ultimo passo: serve a person_info per calcolare le età.
var last_tick: int = 0

## Blocchi letti dal mondo (ricavati dal mondo al primo uso, non salvati).
var _terrain: TerrainSystem = null
var _nature: NatureSystem = null
var _map: TerrainMap = null
var _map_size: int = 0
## Navigazione ricavata dalla mappa: caselle calpestabili (terra e non lingua
## di terra stretta), isola di terra di ogni casella e distanza a piedi dal
## magazzino. Non si salva: si ricostruisce dalla mappa quando il blocco si
## aggancia al mondo.
var _safe: PackedByteArray = PackedByteArray()
var _component: PackedInt32Array = PackedInt32Array()
var _ground: PackedInt32Array = PackedInt32Array()

## Contatori della cronaca.
var _births: int = 0
var _couples_formed: int = 0
var _deaths_by_cause: PackedInt32Array = PackedInt32Array()
## Scarsità del cibo stimata all'inizio della giornata (0 = scorta abbondante,
## 1 = scorta agli sgoccioli). È uno stato: le decisioni la leggono tutto il
## giorno, quindi si salva.
var _scarcity: float = 0.0
## Cache giornaliera della pianta più vicina per blocco di caselle (non si salva:
## è solo una scorciatoia, il risultato della ricerca è sempre lo stesso).
var _food_cache: Dictionary = {}
var _food_cache_day: int = -1

## Parametri caldi, copiati dal dizionario per non cercarli a ogni tick.
var _hunger_decay: float = 0.0
var _energy_decay: float = 0.0
var _social_decay: float = 0.0
var _sleep_recovery: float = 0.0
var _social_recovery: float = 0.0
var _need_min: float = 0.0
var _need_max: float = 0.0
var _meal_cost: int = 0
var _meal_gain: float = 0.0
var _carry_capacity: int = 0
var _daily_need: float = 0.0
var _secure_days: float = 0.0
var _search_near: int = 0
var _search_far: int = 0
var _max_walk: int = 0
var _food_block: int = 1
var _health_initial: float = 1.0
var _health_drop: float = 0.0
var _health_recover: float = 0.0
var _health_above: float = 0.0
var _old_age_onset: int = 0
var _mortality_up_to: PackedInt32Array = PackedInt32Array()
var _mortality_daily: PackedFloat32Array = PackedFloat32Array()
var _couple_min_age: int = 0
var _couple_max_age: int = 0
var _couple_chance: float = 0.0
var _couple_social_floor: float = 0.0
var _couple_social_weight: float = 0.0
var _birth_min_age: int = 0
var _birth_max_age: int = 0
var _pregnancy_ticks: int = 0
var _birth_chance: float = 0.0
var _birth_food_scarce: float = 0.0
var _birth_food_plenty: float = 0.0
var _birth_min_food: float = 0.0
var _birth_children_free: int = 0
var _birth_children_penalty: float = 0.0
var _female_chance: float = 0.5
var _decision_period: int = 6
var _night_start: int = 21
var _night_end: int = 6
var _wake_energy: float = 0.0
var _night_bonus: float = 0.0
var _evening_start: int = 18
var _evening_bonus: float = 0.0
var _trait_weight: float = 0.0
var _eat_weight: float = 0.0
var _eat_midpoint: float = 0.0
var _eat_steepness: float = 0.0
var _sleep_weight: float = 0.0
var _sleep_midpoint: float = 0.0
var _sleep_steepness: float = 0.0
var _social_weight: float = 0.0
var _social_midpoint: float = 0.0
var _social_steepness: float = 0.0
var _collect_weight: float = 0.0
var _collect_floor: float = 0.0
var _collect_min_age: int = 0
var _collect_max_age: int = 0
var _idle_score: float = 0.0
var _distance_penalty: float = 0.0
var _child_age: int = 0
var _idle_radius: int = 0
var _stock_capacity: int = 0
var _house_min_distance: int = 0
var _house_max_distance: int = 0
var _house_build_days: int = 0
var _narrow_strip_sides: int = 2

func _init(params_path: String = DEFAULT_PARAMS_PATH, names_path: String = DEFAULT_NAMES_PATH) -> void:
	system_name = SYSTEM_NAME
	names = LifeNames.new(names_path)
	_deaths_by_cause.resize(LifePopulation.CAUSE_COUNT)
	_deaths_by_cause.fill(0)
	_load_params(params_path)

## Fonda il villaggio: sceglie la piazza, costruisce magazzino e case e crea le
## persone iniziali. Mappa e natura devono essere già pronti nel mondo.
func generate(world: World) -> void:
	_bind_world(world)
	population = LifePopulation.new()
	village = LifeVillage.new()
	_births = 0
	_couples_formed = 0
	_deaths_by_cause.resize(LifePopulation.CAUSE_COUNT)
	_deaths_by_cause.fill(0)
	_bind_params()
	population.start_health = _health_initial
	_scarcity = 0.0
	last_tick = world.clock.tick
	if _map == null:
		push_error("LifeSystem: manca il blocco «terreno» (o la sua mappa): nessun villaggio fondato")
		return
	if _nature == null:
		push_error("LifeSystem: manca il blocco «natura»: le persone non avranno piante da raccogliere")
	var site: Vector2i = _find_village_site()
	if site.x < 0:
		push_error("LifeSystem: nessun prato su cui fondare il villaggio")
		return
	village.plaza = site
	village.stock = int(section("village")["initial_food_stock"])
	_place_warehouse()
	_build_ground_field()
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	_found_village(world, stream)
	_scarcity = _compute_scarcity()
	world.events.add(world.clock.tick, EVENT_VILLAGE_FOUNDED, -1, {
		"x": site.x,
		"y": site.y,
		"population": population.alive_count(),
		"houses": village.house_count(),
		"food": village.stock,
	})

## Un tick: bisogni e salute di tutti, al massimo un passo verso l'obiettivo,
## la decisione di chi tocca (una ogni ora di gioco, scaglionata); a ogni
## cambio di giorno le faccende quotidiane (morti per età, figli, cantieri,
## coppie).
func tick(world: World) -> void:
	_ensure_bindings(world)
	last_tick = world.clock.tick
	if population.count() == 0:
		return
	var hour: int = world.clock.hour()
	var night: bool = hour >= _night_start or hour < _night_end
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	_tick_people(world, last_tick, hour, night, stream)
	if world.clock.is_new_day():
		_daily(world, last_tick)

## Poteri divini sui vivi: `life_heal` (id) salute e bisogni al massimo,
## `life_harm` (id, amount) toglie salute, `life_kill` (id) uccide. Un id
## sbagliato, una persona già morta o una quantità non positiva vengono
## rifiutati. Ogni comando accettato registra il suo evento `divine_*` con
## `data.command_id`, base del Libro degli interventi.
func apply_command(world: World, cmd: Dictionary) -> bool:
	var type: String = str(cmd.get("type", ""))
	if type != COMMAND_HEAL and type != COMMAND_HARM and type != COMMAND_KILL:
		return false
	_ensure_bindings(world)
	var args: Dictionary = cmd.get("args", {})
	var id: int = int(args.get("id", -1))
	if not population.is_alive(id):
		return false
	var command_id: int = int(cmd.get("id", -1))
	var before: float = float(population.health[id])
	var tick_now: int = world.clock.tick
	if type == COMMAND_HEAL:
		population.health[id] = 1.0
		population.hunger[id] = 1.0
		population.energy[id] = 1.0
		population.social[id] = 1.0
		world.events.add(tick_now, EVENT_DIVINE_HEAL, id, {
			"command_id": command_id,
			"health_before": before,
			"health_after": 1.0,
		})
		return true
	if type == COMMAND_HARM:
		var amount: float = float(args.get("amount", 0.0))
		if amount <= 0.0:
			return false
		var after: float = maxf(0.0, before - amount)
		population.health[id] = after
		world.events.add(tick_now, EVENT_DIVINE_HARM, id, {
			"command_id": command_id,
			"amount": amount,
			"health_before": before,
			"health_after": after,
		})
		if after <= 0.0:
			_kill(world, id, LifePopulation.CAUSE_DIVINE, tick_now)
		return true
	world.events.add(tick_now, EVENT_DIVINE_KILL, id, {
		"command_id": command_id,
		"health_before": before,
	})
	_kill(world, id, LifePopulation.CAUSE_DIVINE, tick_now)
	return true

# ---------------------------------------------------------------- API pubblica

## Id delle persone vive, in ordine crescente. Solo lettura.
func alive_ids() -> PackedInt32Array:
	return population.alive_ids()

## Quante persone sono vive.
func alive_count() -> int:
	return population.alive_count()

## Scheda completa di una persona (anche morta: la biografia resta). La chiave
## è l'id; un id che non esiste dà un dizionario vuoto.
@warning_ignore("integer_division")
func person_info(id: int) -> Dictionary:
	if not population.exists(id):
		return {}
	var tick: int = last_tick
	var cause_id: int = int(population.death_cause[id])
	var action_id: int = clampi(int(population.action[id]), 0, LifePopulation.ACTION_COUNT - 1)
	var due: int = int(population.pregnancy_due[id])
	return {
		"id": id,
		"first_name": population.first_name[id],
		"surname": population.surname[id],
		"full_name": "%s %s" % [population.first_name[id], population.surname[id]],
		"sex": int(population.sex[id]),
		"sex_key": LifePopulation.SEX_KEYS[int(population.sex[id])],
		"age_years": population.age_years(id, tick),
		"age_days": population.age_days_of_year(id, tick),
		"born_tick": int(population.birth_tick[id]),
		"mother": int(population.mother[id]),
		"father": int(population.father[id]),
		"partner": int(population.partner[id]),
		"children": Array(population.children_of(id)),
		"siblings": Array(population.siblings_of(id)),
		"house": int(population.house[id]),
		"health": float(population.health[id]),
		"hunger": float(population.hunger[id]),
		"energy": float(population.energy[id]),
		"social": float(population.social[id]),
		"carried_food": int(population.carried_food[id]),
		"action": LifePopulation.ACTION_KEYS[action_id],
		"action_id": action_id,
		"moving": int(population.target_x[id]) >= 0,
		"x": int(population.pos_x[id]),
		"y": int(population.pos_y[id]),
		"target_x": int(population.target_x[id]),
		"target_y": int(population.target_y[id]),
		"alive": population.alive[id] != 0,
		"death_cause": LifePopulation.CAUSE_KEYS[cause_id],
		"death_cause_id": cause_id,
		"death_tick": int(population.death_tick[id]),
		"pregnant": due >= 0,
		"pregnancy_days_left": 0 if due < 0 else maxi(0, due - tick) / WorldClock.TICKS_PER_DAY,
		"traits": {
			"industrious": float(population.trait_industrious[id]),
			"sociable": float(population.trait_sociable[id]),
			"cautious": float(population.trait_cautious[id]),
		},
	}

## Id della persona viva sulla casella (x, y), -1 se non c'è nessuno.
func person_at(x: int, y: int) -> int:
	return population.person_at(x, y)

## Id della persona viva più vicina entro `radius` caselle, -1 se non ce n'è.
func nearest_person(x: int, y: int, radius: int) -> int:
	return population.nearest_person(x, y, radius)

## Le case con i loro abitanti vivi: indice, posizione e id degli abitanti.
func houses() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var residents: Array[Array] = []
	for house: int in range(village.house_count()):
		var inhabitants: Array[int] = []
		residents.append(inhabitants)
	for id: int in range(population.count()):
		if population.alive[id] == 0:
			continue
		var house: int = int(population.house[id])
		if house < 0 or house >= village.house_count():
			continue
		var list: Array[int] = residents[house]
		list.append(id)
	for house: int in range(village.house_count()):
		var position: Vector2i = village.house_position(house)
		result.append({
			"index": house,
			"x": position.x,
			"y": position.y,
			"inhabitants": residents[house],
			"building": false,
		})
	for site: int in range(village.build_count()):
		var waiting: Array[int] = []
		result.append({
			"index": -1,
			"x": int(village.build_x[site]),
			"y": int(village.build_y[site]),
			"inhabitants": waiting,
			"building": true,
		})
	return result

## Il villaggio in breve: piazza, magazzino, scorta e popolazione.
func village_info() -> Dictionary:
	return {
		"plaza_x": village.plaza.x,
		"plaza_y": village.plaza.y,
		"warehouse_x": village.warehouse.x,
		"warehouse_y": village.warehouse.y,
		"stock": village.stock,
		"stock_capacity": _stock_capacity,
		"population": population.alive_count(),
		"houses": village.house_count(),
		"building": village.build_count(),
	}

## Conti della cronaca: nascite, morti per causa, coppie formate e ancora vive.
func stats() -> Dictionary:
	var deaths: Dictionary = {}
	var total: int = 0
	for cause: int in range(1, LifePopulation.CAUSE_COUNT):
		var count: int = int(_deaths_by_cause[cause])
		deaths[LifePopulation.CAUSE_KEYS[cause]] = count
		total += count
	var couples_alive: int = 0
	for id: int in range(population.count()):
		if population.alive[id] != 0 and int(population.partner[id]) > id:
			couples_alive += 1
	return {
		"births": _births,
		"deaths": deaths,
		"deaths_total": total,
		"couples": _couples_formed,
		"couples_alive": couples_alive,
		"houses": village.house_count(),
		"population": population.alive_count(),
		"food": village.stock,
	}

## Stato completo del blocco: persone, villaggio e contatori. Mappa e natura
## restano dei rispettivi blocchi e vengono riagganciate al mondo al primo tick.
func to_dict() -> Dictionary:
	return {
		"last_tick": last_tick,
		"scarcity": _scarcity,
		"births": _births,
		"couples_formed": _couples_formed,
		"deaths_by_cause": _deaths_by_cause.duplicate(),
		"population": population.to_dict(),
		"village": village.to_dict(),
	}

func from_dict(d: Dictionary) -> void:
	last_tick = int(d.get("last_tick", 0))
	_scarcity = float(d.get("scarcity", 0.0))
	_births = int(d.get("births", 0))
	_couples_formed = int(d.get("couples_formed", 0))
	_deaths_by_cause = LifePopulation._int_table(d.get("deaths_by_cause", null))
	if _deaths_by_cause.size() != LifePopulation.CAUSE_COUNT:
		_deaths_by_cause.resize(LifePopulation.CAUSE_COUNT)
	population.from_dict(d.get("population", {}))
	village.from_dict(d.get("village", {}))

# ------------------------------------------------------------ passo delle persone

## Bisogni che calano, salute, un passo verso l'obiettivo e la decisione di chi
## tocca. Un solo passaggio sulle tabelle, in ordine di id: così due mondi con
## lo stesso seme fanno esattamente le stesse scelte.
func _tick_people(world: World, tick_now: int, hour: int, night: bool,
		stream: RandomNumberGenerator) -> void:
	var pop: LifePopulation = population
	var count: int = pop.count()
	var hunger_decay: float = _hunger_decay
	var energy_decay: float = _energy_decay
	var social_decay: float = _social_decay
	var health_drop: float = _health_drop
	var health_recover: float = _health_recover
	var health_above: float = _health_above
	var period: int = _decision_period
	for id: int in range(count):
		if pop.alive[id] == 0:
			continue
		var hunger_value: float = pop.hunger[id] - hunger_decay
		if hunger_value < 0.0:
			hunger_value = 0.0
		pop.hunger[id] = hunger_value
		var energy_value: float = pop.energy[id] - energy_decay
		if energy_value < 0.0:
			energy_value = 0.0
		pop.energy[id] = energy_value
		var social_value: float = pop.social[id] - social_decay
		if social_value < 0.0:
			social_value = 0.0
		pop.social[id] = social_value
		var health_value: float = pop.health[id]
		if hunger_value <= 0.0 or energy_value <= 0.0:
			health_value -= health_drop
			if health_value <= 0.0:
				var cause: int = LifePopulation.CAUSE_HUNGER if hunger_value <= 0.0 \
						else LifePopulation.CAUSE_EXHAUSTION
				_kill(world, id, cause, tick_now)
				continue
		elif hunger_value > health_above and energy_value > health_above:
			if health_value < 1.0:
				health_value = minf(1.0, health_value + health_recover)
		pop.health[id] = health_value
		var target_x_value: int = pop.target_x[id]
		if target_x_value >= 0:
			var pos_x_value: int = pop.pos_x[id]
			var pos_y_value: int = pop.pos_y[id]
			var target_y_value: int = pop.target_y[id]
			if pos_x_value == target_x_value and pos_y_value == target_y_value:
				_act(id, hour)
			elif not _take_step(id, target_x_value, target_y_value):
				_note_blocked(id, target_x_value, target_y_value)
				_clear_goal(id)
		if (id + tick_now) % period == 0:
			_decide(id, tick_now, hour, night, stream)

## La persona è arrivata sul suo obiettivo: esegue l'azione.
func _act(id: int, hour: int) -> void:
	match int(population.action[id]):
		LifePopulation.ACTION_EAT:
			_eat_here(id)
		LifePopulation.ACTION_COLLECT:
			_collect_here(id)
		LifePopulation.ACTION_SLEEP:
			_sleep_here(id, hour)
		LifePopulation.ACTION_SOCIALIZE:
			population.social[id] = minf(1.0, population.social[id] + _social_recovery)
			if population.social[id] >= 1.0:
				_clear_goal(id)
		_:
			_clear_goal(id)

## Pasto: dal magazzino se c'è scorta, altrimenti dalla pianta su cui si trova.
func _eat_here(id: int) -> void:
	var pop: LifePopulation = population
	if village.stock >= _meal_cost and pop.pos_x[id] == village.warehouse.x \
			and pop.pos_y[id] == village.warehouse.y:
		village.stock -= _meal_cost
		pop.hunger[id] = minf(1.0, pop.hunger[id] + _meal_gain)
		_clear_goal(id)
		return
	if _nature != null:
		var plant: int = _nature.find_nearest_food(pop.pos_x[id], pop.pos_y[id], 0)
		if plant >= 0:
			var taken: int = _nature.harvest(plant, _meal_cost)
			if taken > 0:
				pop.hunger[id] = minf(1.0,
						pop.hunger[id] + _meal_gain * float(taken) / float(_meal_cost))
			_clear_goal(id)
			return
	_clear_goal(id)

## Raccolta: alla pianta prende fino alla capacità, poi porta al magazzino.
func _collect_here(id: int) -> void:
	var pop: LifePopulation = population
	if pop.pos_x[id] == village.warehouse.x and pop.pos_y[id] == village.warehouse.y:
		village.stock = mini(_stock_capacity, village.stock + int(pop.carried_food[id]))
		pop.carried_food[id] = 0
		_clear_goal(id)
		return
	if _nature != null and int(pop.carried_food[id]) < _carry_capacity:
		var plant: int = _nature.find_nearest_food(pop.pos_x[id], pop.pos_y[id], 0)
		if plant >= 0:
			var room: int = _carry_capacity - int(pop.carried_food[id])
			pop.carried_food[id] = int(pop.carried_food[id]) + _nature.harvest(plant, room)
	if int(pop.carried_food[id]) > 0:
		_set_goal(id, LifePopulation.ACTION_COLLECT, village.warehouse.x, village.warehouse.y)
	else:
		pop.food_spot[id] = -1
		_clear_goal(id)

## Sonno: a casa l'energia risale; ci si sveglia solo di giorno e con la carica
## abbastanza piena.
func _sleep_here(id: int, hour: int) -> void:
	var energy_value: float = minf(1.0, population.energy[id] + _sleep_recovery)
	population.energy[id] = energy_value
	var day_time: bool = hour >= _night_end and hour < _night_start
	if day_time and (energy_value >= _wake_energy or energy_value >= 1.0):
		_clear_goal(id)

## Sceglie l'azione col punteggio più alto fra mangiare, raccogliere, dormire,
## stare insieme e gironzolare, e ne fissa l'obiettivo.
func _decide(id: int, tick_now: int, hour: int, night: bool,
		stream: RandomNumberGenerator) -> void:
	var pop: LifePopulation = population
	var current: int = int(pop.action[id])
	if current == LifePopulation.ACTION_SLEEP and int(pop.target_x[id]) >= 0:
		if night or (hour < _night_end and float(pop.energy[id]) < _wake_energy):
			return
	var pos_x_value: int = pop.pos_x[id]
	var pos_y_value: int = pop.pos_y[id]
	var hunger_value: float = pop.hunger[id]
	var energy_value: float = pop.energy[id]
	var social_value: float = pop.social[id]
	var age: int = pop.age_years(id, tick_now)
	var penalty: float = _distance_penalty
	var best_score: float = -INF
	var best_action: int = LifePopulation.ACTION_NONE
	var best_x: int = -1
	var best_y: int = -1
	var score: float = 0.0
	var distance: int = 0

	# Mangiare: dal magazzino se c'è scorta, altrimenti dalla pianta più vicina.
	if hunger_value < 1.0:
		var source_x: int = -1
		var source_y: int = -1
		if village.stock >= _meal_cost:
			source_x = village.warehouse.x
			source_y = village.warehouse.y
		elif _nature != null:
			var plant: int = _food_spot(id, pos_x_value, pos_y_value, tick_now)
			if plant >= 0:
				var plant_position: Vector2i = _nature.plant_position(plant)
				source_x = plant_position.x
				source_y = plant_position.y
		if source_x >= 0:
			distance = absi(pos_x_value - source_x) + absi(pos_y_value - source_y)
			score = _eat_weight * _logistic(1.0 - hunger_value, _eat_midpoint, _eat_steepness) \
					- penalty * float(distance)
			if score > best_score:
				best_score = score
				best_action = LifePopulation.ACTION_EAT
				best_x = source_x
				best_y = source_y

	# Raccogliere: adulti e ragazzi dai 12 anni, meno gli anziani; pesa il
	# tratto laborioso e la scorta bassa rispetto alla popolazione.
	var carried: int = int(pop.carried_food[id])
	if age >= _collect_min_age and age <= _collect_max_age \
			and (village.stock < _stock_capacity or carried > 0):
		var job_x: int = -1
		var job_y: int = -1
		if carried > 0:
			job_x = village.warehouse.x
			job_y = village.warehouse.y
		elif _nature != null:
			var plant: int = _food_spot(id, pos_x_value, pos_y_value, tick_now)
			if plant >= 0:
				var plant_position: Vector2i = _nature.plant_position(plant)
				job_x = plant_position.x
				job_y = plant_position.y
		if job_x >= 0:
			distance = absi(pos_x_value - job_x) + absi(pos_y_value - job_y)
			score = _collect_weight \
					* (_collect_floor + (1.0 - _collect_floor) * _scarcity) \
					* ((1.0 - _trait_weight) + _trait_weight * pop.trait_industrious[id]) \
					- penalty * float(distance)
			if score > best_score:
				best_score = score
				best_action = LifePopulation.ACTION_COLLECT
				best_x = job_x
				best_y = job_y

	# Dormire: a casa, molto più appetibile di notte.
	var home_x: int = pos_x_value
	var home_y: int = pos_y_value
	var home_index: int = int(pop.house[id])
	if home_index >= 0:
		var home: Vector2i = village.house_position(home_index)
		if home.x >= 0:
			home_x = home.x
			home_y = home.y
	score = _sleep_weight * _logistic(1.0 - energy_value, _sleep_midpoint, _sleep_steepness)
	if night:
		score += _night_bonus
	distance = absi(pos_x_value - home_x) + absi(pos_y_value - home_y)
	score -= penalty * float(distance)
	if score > best_score:
		best_score = score
		best_action = LifePopulation.ACTION_SLEEP
		if _step_possible(pos_x_value, pos_y_value, home_x, home_y):
			best_x = home_x
			best_y = home_y
		else:
			# Casa irraggiungibile (per esempio oltre un braccio d'acqua):
			# meglio dormire dove si è che restare svegli per sempre.
			best_x = pos_x_value
			best_y = pos_y_value

	# Stare insieme: alla piazza, soprattutto la sera, col tratto socievole.
	if age >= _child_age and village.plaza.x >= 0:
		distance = absi(pos_x_value - village.plaza.x) + absi(pos_y_value - village.plaza.y)
		score = _social_weight * _logistic(1.0 - social_value, _social_midpoint, _social_steepness) \
				* ((1.0 - _trait_weight) + _trait_weight * pop.trait_sociable[id]) \
				- penalty * float(distance)
		if hour >= _evening_start and not night:
			score += _evening_bonus
		if score > best_score:
			best_score = score
			best_action = LifePopulation.ACTION_SOCIALIZE
			best_x = village.plaza.x
			best_y = village.plaza.y

	# Gironzolare: quello che resta da fare quando va tutto bene.
	if _idle_score > best_score:
		var spot: Vector2i = _idle_target(id, pos_x_value, pos_y_value, age, stream)
		_set_goal(id, LifePopulation.ACTION_IDLE, spot.x, spot.y)
		return
	if best_action == LifePopulation.ACTION_NONE:
		_clear_goal(id)
		return
	_set_goal(id, best_action, best_x, best_y)

## Dove gironzola chi non ha niente da fare: i bimbi piccoli vicino alla madre,
## gli altri attorno a casa.
func _idle_target(id: int, pos_x_value: int, pos_y_value: int, age: int,
		stream: RandomNumberGenerator) -> Vector2i:
	var pop: LifePopulation = population
	if age < _child_age:
		var mum: int = int(pop.mother[id])
		if pop.is_alive(mum):
			return Vector2i(int(pop.pos_x[mum]), int(pop.pos_y[mum]))
	var home: Vector2i = Vector2i(pos_x_value, pos_y_value)
	var home_index: int = int(pop.house[id])
	if home_index >= 0:
		var house_position: Vector2i = village.house_position(home_index)
		if house_position.x >= 0:
			home = house_position
	var radius: int = _idle_radius
	var spot: Vector2i = Vector2i(home.x + stream.randi_range(-radius, radius),
			home.y + stream.randi_range(-radius, radius))
	if not _walkable(spot.x, spot.y):
		spot = home if _walkable(home.x, home.y) else Vector2i(pos_x_value, pos_y_value)
	return spot

## Pianta di cibo ricordata dalla persona per la giornata: una ricerca sola al
## giorno invece di una a ogni decisione. Una pianta svuotata si cerca di nuovo.
## La ricerca è anche messa in comune per blocco di caselle, perché chi raccoglie
## sta negli stessi posti: così le ricerche davvero fatte sono pochissime.
@warning_ignore("integer_division")
func _food_spot(id: int, x: int, y: int, tick_now: int) -> int:
	if _nature == null:
		return -1
	var day: int = _day_of(tick_now)
	var cached: int = int(population.food_spot[id])
	if int(population.food_spot_day[id]) == day and cached >= 0 \
			and cached < _nature.plant_count() and int(_nature.plant_food[cached]) > 0:
		return cached
	if _food_cache_day != day:
		_food_cache.clear()
		_food_cache_day = day
	var key: int = (y / _food_block) * _map_size + (x / _food_block)
	if _food_cache.has(key):
		var shared: int = int(_food_cache[key])
		if shared >= 0 and shared < _nature.plant_count() \
				and int(_nature.plant_food[shared]) > 0:
			population.food_spot[id] = shared
			population.food_spot_day[id] = day
			return shared
	var plant: int = _search_food_from(x, y, int(population.food_reach[id]))
	_food_cache[key] = plant
	population.food_spot[id] = plant
	population.food_spot_day[id] = day
	return plant

## La strada è chiusa dall'acqua: si rinuncia all'obiettivo e, se era una
## pianta, per il resto della giornata si cercherà solo più vicino. Senza
## questo, chi non riesce ad arrivare a una pianta la sceglierebbe di nuovo a
## ogni decisione e resterebbe fermo finché non muore di fame.
func _note_blocked(id: int, target_x_value: int, target_y_value: int) -> void:
	var pop: LifePopulation = population
	pop.food_spot[id] = -1
	pop.food_spot_day[id] = -1
	var distance: int = absi(int(pop.pos_x[id]) - target_x_value) \
			+ absi(int(pop.pos_y[id]) - target_y_value)
	pop.food_reach[id] = maxi(0, distance - 1)

## La pianta con cibo più vicina che la persona può davvero raggiungere: si parte
## dalla ricerca della natura e, se la pianta trovata è oltre un braccio d'acqua
## (un'altra isola di terra), si ripete con un raggio più corto finché non se ne
## trova una sulla propria isola. Senza questo, chi è su una riva punterebbe per
## sempre una pianta irraggiungibile e morirebbe di fame.
func _search_food_from(x: int, y: int, limit: int) -> int:
	if _nature == null:
		return -1
	var max_radius: int = _search_far if limit < 0 else mini(_search_far, limit)
	if max_radius < 0:
		return -1
	var my_component: int = _component_at(x, y)
	var radius: int = mini(_search_near, max_radius)
	var searched_far: bool = false
	while radius >= 0:
		var plant: int = _nature.find_nearest_food(x, y, radius)
		if plant >= 0:
			var position: Vector2i = _nature.plant_position(plant)
			if _component_at(position.x, position.y) == my_component \
					and _ground_at(position.x, position.y) >= 0 \
					and _ground_at(position.x, position.y) <= _max_walk:
				return plant
			# altrove (oltre l'acqua o troppo lontano): si riprova escludendola
			radius = absi(position.x - x) + absi(position.y - y) - 1
			continue
		if searched_far or radius >= max_radius:
			return -1
		searched_far = true
		radius = max_radius
	return -1

func _set_goal(id: int, action_id: int, x: int, y: int) -> void:
	population.action[id] = action_id
	population.target_x[id] = x
	population.target_y[id] = y

func _clear_goal(id: int) -> void:
	population.action[id] = LifePopulation.ACTION_NONE
	population.target_x[id] = -1
	population.target_y[id] = -1

## L'acqua non si calpesta e nemmeno le lingue di terra strette (vedi
## _build_navigation); fuori mappa non si va.
func _walkable(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	if int(_map.biome[cell]) == TerrainMap.BIOME_WATER:
		return false
	return _safe[cell] != 0

## UN passo di una casella verso l'obiettivo: prima l'asse x, poi l'asse y. Se
## l'acqua chiude il passo diretto, la persona costeggia l'ostacolo tenendo la
## stessa direzione finché non ritrova il passo diretto libero: senza questo chi
## ha un lago davanti resta fermo per sempre. Se anche il costeggiamento è
## chiuso, rinuncia (il chiamante chiude l'obiettivo). Vero se si è mossa.
func _take_step(id: int, target_x_value: int, target_y_value: int) -> bool:
	var pop: LifePopulation = population
	var x: int = int(pop.pos_x[id])
	var y: int = int(pop.pos_y[id])
	var detour: int = int(pop.detour[id])
	if detour != 0:
		var next: Vector2i = _neighbour(x, y, detour)
		if next.x >= 0:
			pop.pos_x[id] = next.x
			pop.pos_y[id] = next.y
			return true
		pop.detour[id] = 0
	if x != target_x_value and _walkable(x + (1 if target_x_value > x else -1), y):
		pop.pos_x[id] = x + (1 if target_x_value > x else -1)
		pop.detour[id] = 0
		return true
	if y != target_y_value and _walkable(x, y + (1 if target_y_value > y else -1)):
		pop.pos_y[id] = y + (1 if target_y_value > y else -1)
		pop.detour[id] = 0
		return true
	# Passo diretto chiuso: si costeggia. Si prova prima l'asse che non era in
	# gioco, poi l'altro, sempre nello stesso ordine (deterministico).
	var order: Array[int] = []
	if x != target_x_value:
		order.append(2)
		order.append(-2)
		order.append(1)
		order.append(-1)
	else:
		order.append(1)
		order.append(-1)
		order.append(2)
		order.append(-2)
	for direction: int in order:
		var sideways: Vector2i = _neighbour(x, y, direction)
		if sideways.x >= 0:
			pop.detour[id] = direction
			pop.pos_x[id] = sideways.x
			pop.pos_y[id] = sideways.y
			return true
	return false

## Casella vicina nella direzione indicata (1 est, -1 ovest, 2 sud, -2 nord);
## (-1, -1) se è fuori mappa, acqua o lingua di terra stretta.
func _neighbour(x: int, y: int, direction: int) -> Vector2i:
	var next_x: int = x
	var next_y: int = y
	if direction == 1:
		next_x += 1
	elif direction == -1:
		next_x -= 1
	elif direction == 2:
		next_y += 1
	elif direction == -2:
		next_y -= 1
	else:
		return Vector2i(-1, -1)
	if not _walkable(next_x, next_y):
		return Vector2i(-1, -1)
	return Vector2i(next_x, next_y)

## Vero se da (x, y) esiste almeno un passo verso (target_x, target_y) con la
## stessa regola del movimento: prima l'asse x, poi l'asse y.
func _step_possible(x: int, y: int, target_x_value: int, target_y_value: int) -> bool:
	if x == target_x_value and y == target_y_value:
		return true
	if x != target_x_value and _walkable(x + (1 if target_x_value > x else -1), y):
		return true
	if y != target_y_value and _walkable(x, y + (1 if target_y_value > y else -1)):
		return true
	return false

## Curva logistica: ~0 sotto il centro, ~1 sopra.
static func _logistic(value: float, midpoint: float, steepness: float) -> float:
	return 1.0 / (1.0 + exp(-steepness * (value - midpoint)))

@warning_ignore("integer_division")
static func _day_of(tick: int) -> int:
	return tick / WorldClock.TICKS_PER_DAY

# ------------------------------------------------------------ faccende del giorno

func _daily(world: World, tick_now: int) -> void:
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	_daily_deaths(world, tick_now, stream)
	_daily_births(world, tick_now, stream)
	_daily_construction(world, tick_now)
	_daily_couples(world, tick_now, stream)
	for id: int in range(population.count()):
		if population.alive[id] != 0:
			population.food_reach[id] = -1
	_scarcity = _compute_scarcity()

## Vecchiaia e malattia: una volta al giorno, una probabilità per fascia d'età.
func _daily_deaths(world: World, tick_now: int, stream: RandomNumberGenerator) -> void:
	var count: int = population.count()
	for id: int in range(count):
		if population.alive[id] == 0:
			continue
		var years: int = population.age_years(id, tick_now)
		var chance: float = _death_chance(years)
		if stream.randf() >= chance:
			continue
		var cause: int = LifePopulation.CAUSE_OLD_AGE if years >= _old_age_onset \
				else LifePopulation.CAUSE_ILLNESS
		_kill(world, id, cause, tick_now)

## Figli: prima chi ha la gravidanza in scadenza, poi le nuove gravidanze delle
## donne in coppia fra 18 e 40 anni (pesano la scorta di cibo e i figli avuti).
func _daily_births(world: World, tick_now: int, stream: RandomNumberGenerator) -> void:
	var count: int = population.count()
	for id: int in range(count):
		if population.alive[id] == 0:
			continue
		if int(population.pregnancy_due[id]) == tick_now:
			_give_birth(world, id, tick_now, stream)
	var mother_children: Dictionary = {}
	count = population.count()
	for id: int in range(count):
		var mum: int = int(population.mother[id])
		if mum >= 0:
			mother_children[mum] = int(mother_children.get(mum, 0)) + 1
	var alive_today: int = population.alive_count()
	for id: int in range(count):
		if population.alive[id] == 0 or population.sex[id] != LifePopulation.SEX_FEMALE:
			continue
		if int(population.pregnancy_due[id]) >= 0 or int(population.partner[id]) < 0:
			continue
		var years: int = population.age_years(id, tick_now)
		if years < _birth_min_age or years > _birth_max_age:
			continue
		var kids: int = int(mother_children.get(id, 0))
		var chance: float = _birth_chance_now(kids, alive_today)
		if chance <= 0.0:
			continue
		if stream.randf() < chance:
			population.pregnancy_due[id] = tick_now + _pregnancy_ticks

## Cantieri: ogni giorno un giorno di lavoro in meno; a zero nasce la casa e la
## coppia che aspettava ci si trasferisce.
func _daily_construction(world: World, tick_now: int) -> void:
	var index: int = 0
	while index < village.build_count():
		village.build_days_left[index] = maxi(0, int(village.build_days_left[index]) - 1)
		if int(village.build_days_left[index]) > 0:
			index += 1
			continue
		var x: int = int(village.build_x[index])
		var y: int = int(village.build_y[index])
		var first: int = int(village.build_partner_a[index])
		var second: int = int(village.build_partner_b[index])
		var house: int = village.add_house(x, y)
		village.remove_build(index)
		for person: int in [first, second]:
			if population.is_alive(person):
				population.house[person] = house
		world.events.add(tick_now, EVENT_HOUSE_BUILT, first, {
			"x": x,
			"y": y,
			"house": house,
			"partner": second,
		})

## Coppie: una volta al giorno gli adulti liberi possono unirsi a un coetaneo
## libero di sesso diverso, mai a un parente stretto. Se non c'è una casa libera
## se ne costruisce una vicino alla piazza e, nell'attesa, la coppia resta dove
## sta (con i genitori).
func _daily_couples(world: World, tick_now: int, stream: RandomNumberGenerator) -> void:
	var count: int = population.count()
	var occupied_houses: Dictionary = _occupied_houses()
	var occupied_cells: Dictionary = _occupied_cells()
	for id: int in range(count):
		if population.alive[id] == 0 or int(population.partner[id]) >= 0:
			continue
		var years: int = population.age_years(id, tick_now)
		if years < _couple_min_age or years > _couple_max_age:
			continue
		var candidate: int = _find_partner(id, tick_now)
		if candidate < 0:
			continue
		var chance: float = _couple_chance \
				* (_couple_social_floor + _couple_social_weight * float(population.trait_sociable[id]))
		if stream.randf() >= chance:
			continue
		_couple_up(world, id, candidate, tick_now, occupied_houses, occupied_cells)

## Cerca il compagno possibile: stesso villaggio, sesso diverso, libero, in età
## da coppia, non parente stretto. A parità di età vince l'id più basso.
func _find_partner(id: int, tick_now: int) -> int:
	var count: int = population.count()
	var best: int = -1
	var best_gap: int = _couple_max_age - _couple_min_age + 1
	var my_age: int = population.age_years(id, tick_now)
	for other: int in range(count):
		if other == id or population.alive[other] == 0:
			continue
		if population.sex[other] == population.sex[id]:
			continue
		if int(population.partner[other]) >= 0:
			continue
		var other_age: int = population.age_years(other, tick_now)
		if other_age < _couple_min_age or other_age > _couple_max_age:
			continue
		var gap: int = absi(my_age - other_age)
		if gap >= best_gap:
			continue
		if population.is_close_relative(id, other):
			continue
		best = other
		best_gap = gap
	return best

## Forma la coppia: la casa libera se c'è, altrimenti un cantiere; senza posto
## per costruire resta con i genitori.
func _couple_up(world: World, first: int, second: int, tick_now: int,
		occupied_houses: Dictionary, occupied_cells: Dictionary) -> void:
	population.partner[first] = second
	population.partner[second] = first
	_couples_formed += 1
	var house: int = -1
	for index: int in range(village.house_count()):
		if not occupied_houses.has(index):
			house = index
			break
	var data: Dictionary = {"partner": second, "house": house, "building": false}
	if house >= 0:
		occupied_houses[house] = true
		population.house[first] = house
		population.house[second] = house
	else:
		var spot: Vector2i = _find_free_cell(village.plaza, _house_min_distance,
				_house_max_distance, occupied_cells)
		if spot.x >= 0:
			village.start_build(spot.x, spot.y, _house_build_days, first, second)
			occupied_cells[spot] = true
			data["building"] = true
			data["x"] = spot.x
			data["y"] = spot.y
	world.events.add(tick_now, EVENT_COUPLE, first, data)

## Porta al mondo un neonato: nasce in casa, prende il cognome del padre e
## cresce nella casa dei genitori.
func _give_birth(world: World, mother_id: int, tick_now: int,
		stream: RandomNumberGenerator) -> void:
	var pop: LifePopulation = population
	var father_id: int = int(pop.partner[mother_id])
	var female: bool = stream.randf() < _female_chance
	var child_surname: String = pop.surname[mother_id]
	if father_id >= 0:
		child_surname = pop.surname[father_id]
	var home_index: int = int(pop.house[mother_id])
	var home: Vector2i = village.house_position(home_index)
	if home.x < 0:
		home = Vector2i(int(pop.pos_x[mother_id]), int(pop.pos_y[mother_id]))
	var child: int = pop.add_person(
			names.first_name(stream, female),
			child_surname,
			LifePopulation.SEX_FEMALE if female else LifePopulation.SEX_MALE,
			tick_now,
			mother_id,
			father_id,
			home_index,
			home.x,
			home.y,
			_initial_need(stream),
			_initial_need(stream),
			_initial_need(stream),
			stream.randf(),
			stream.randf(),
			stream.randf())
	pop.pregnancy_due[mother_id] = -1
	_births += 1
	world.events.add(tick_now, EVENT_BIRTH, child, {
		"mother": mother_id,
		"father": father_id,
		"house": home_index,
		"x": home.x,
		"y": home.y,
	})

## Chi muore lascia la casa (che torna libera quando resta vuota), libera il
## partner, chiude il cantiere in cui aspettava e lascia la sua pagina di
## cronaca con la causa e l'età.
func _kill(world: World, id: int, cause: int, tick_now: int) -> void:
	if not population.is_alive(id):
		return
	var years: int = population.age_years(id, tick_now)
	var days: int = population.age_days(id, tick_now)
	var freed_partner: int = population.set_dead(id, tick_now, cause)
	_deaths_by_cause[clampi(cause, 1, LifePopulation.CAUSE_COUNT - 1)] += 1
	for index: int in range(village.build_count()):
		if int(village.build_partner_a[index]) == id:
			village.build_partner_a[index] = -1
		if int(village.build_partner_b[index]) == id:
			village.build_partner_b[index] = -1
	world.events.add(tick_now, EVENT_DEATH, id, {
		"cause": LifePopulation.CAUSE_KEYS[clampi(cause, 1, LifePopulation.CAUSE_COUNT - 1)],
		"age_years": years,
		"age_days": days,
		"partner": freed_partner,
		"x": int(population.pos_x[id]),
		"y": int(population.pos_y[id]),
	})

## Probabilità giornaliera di morte per vecchiaia o malattia, dalla tabella per
## fasce d'età del JSON.
func _death_chance(years: int) -> float:
	for index: int in range(_mortality_up_to.size()):
		if years < _mortality_up_to[index]:
			return _mortality_daily[index]
	if _mortality_daily.is_empty():
		return 0.0
	return _mortality_daily[_mortality_daily.size() - 1]

## Probabilità giornaliera di una nuova gravidanza: base per la fame (la scorta
## di cibo per persona) e per i figli già avuti.
func _birth_chance_now(kids: int, alive_today: int) -> float:
	var food_factor: float = _food_factor_now(alive_today)
	var over: float = maxf(0.0, float(kids - _birth_children_free))
	var children_factor: float = 1.0 / (1.0 + _birth_children_penalty * over)
	return _birth_chance * food_factor * children_factor

## Quanto la scorta di cibo invita a fare figli: 1 con cibo per molti giorni,
## `min_food_factor` con la scorta agli sgoccioli.
func _food_factor_now(alive_today: int) -> float:
	var needed: float = maxf(1.0, float(alive_today) * _daily_need)
	var days: float = float(village.stock) / needed
	var span: float = maxf(0.001, _birth_food_plenty - _birth_food_scarce)
	var factor: float = clampf((days - _birth_food_scarce) / span, 0.0, 1.0)
	return _birth_min_food + (1.0 - _birth_min_food) * factor

## Scarsità della scorta: 0 = c'è cibo per molti giorni, 1 = agli sgoccioli.
func _compute_scarcity() -> float:
	var needed: float = maxf(1.0, float(population.alive_count()) * _daily_need)
	var days: float = float(village.stock) / needed
	return clampf(1.0 - days / maxf(0.001, _secure_days), 0.0, 1.0)

## Case con almeno una persona viva dentro (indice -> true).
func _occupied_houses() -> Dictionary:
	var occupied: Dictionary = {}
	for id: int in range(population.count()):
		if population.alive[id] == 0:
			continue
		var house: int = int(population.house[id])
		if house >= 0:
			occupied[house] = true
	return occupied

## Caselle già prese: piazza, magazzino, case e cantieri.
func _occupied_cells() -> Dictionary:
	var occupied: Dictionary = {}
	occupied[village.plaza] = true
	occupied[village.warehouse] = true
	for index: int in range(village.house_count()):
		occupied[village.house_position(index)] = true
	for index: int in range(village.build_count()):
		occupied[Vector2i(int(village.build_x[index]), int(village.build_y[index]))] = true
	return occupied

# ------------------------------------------------------------ fondazione

## La piazza: il prato vicino all'acqua più vicino al centro della mappa. La
## scelta non usa il caso, quindi è identica a ogni rigenerazione dello stesso
## mondo. Se non c'è prato vicino all'acqua ripiega sul prato più centrale.
func _find_village_site() -> Vector2i:
	var center: int = int(float(_map_size) / 2.0)
	var near_water: PackedByteArray = _cells_near_water(int(section("village")["water_radius"]))
	var best: Vector2i = Vector2i(-1, -1)
	var best_distance: int = _map_size * _map_size + 1
	for y: int in range(_map_size):
		for x: int in range(_map_size):
			var cell: int = y * _map_size + x
			if int(_map.biome[cell]) != TerrainMap.BIOME_GRASS or _safe[cell] == 0:
				continue
			if near_water[cell] == 0:
				continue
			var distance: int = absi(x - center) + absi(y - center)
			if distance < best_distance:
				best_distance = distance
				best = Vector2i(x, y)
	if best.x >= 0:
		return best
	best_distance = _map_size * _map_size + 1
	for y: int in range(_map_size):
		for x: int in range(_map_size):
			var cell: int = y * _map_size + x
			if int(_map.biome[cell]) != TerrainMap.BIOME_GRASS or _safe[cell] == 0:
				continue
			var distance: int = absi(x - center) + absi(y - center)
			if distance < best_distance:
				best_distance = distance
				best = Vector2i(x, y)
	return best

## Caselle con acqua entro `radius` caselle (distanza di Manhattan): una visita
## in ampiezza a partire da tutta l'acqua della mappa.
@warning_ignore("integer_division")
func _cells_near_water(radius: int) -> PackedByteArray:
	var total: int = _map_size * _map_size
	var near: PackedByteArray = PackedByteArray()
	near.resize(total)
	var distances: PackedInt32Array = PackedInt32Array()
	distances.resize(total)
	distances.fill(-1)
	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0
	for cell: int in range(total):
		if int(_map.biome[cell]) == TerrainMap.BIOME_WATER:
			distances[cell] = 0
			queue[tail] = cell
			tail += 1
	while head < tail:
		var cell: int = queue[head]
		head += 1
		var next_distance: int = distances[cell] + 1
		if next_distance > radius:
			continue
		var x: int = cell % _map_size
		var y: int = (cell - x) / _map_size
		if x > 0 and distances[cell - 1] < 0:
			distances[cell - 1] = next_distance
			queue[tail] = cell - 1
			tail += 1
		if x + 1 < _map_size and distances[cell + 1] < 0:
			distances[cell + 1] = next_distance
			queue[tail] = cell + 1
			tail += 1
		if y > 0 and distances[cell - _map_size] < 0:
			distances[cell - _map_size] = next_distance
			queue[tail] = cell - _map_size
			tail += 1
		if y + 1 < _map_size and distances[cell + _map_size] < 0:
			distances[cell + _map_size] = next_distance
			queue[tail] = cell + _map_size
			tail += 1
	for cell: int in range(total):
		if distances[cell] > 0:
			near[cell] = 1
	return near

## Il magazzino sta vicino alla piazza, sulla prima casella di prato libera.
func _place_warehouse() -> void:
	var occupied: Dictionary = {}
	occupied[village.plaza] = true
	var spot: Vector2i = _find_free_cell(village.plaza,
			int(section("village")["warehouse_min_distance"]),
			int(section("village")["warehouse_max_distance"]), occupied)
	village.warehouse = spot if spot.x >= 0 else village.plaza

## Crea le coppie iniziali con i loro figli e una casa per coppia attorno alla
## piazza. Tutti i numeri vengono dal JSON.
func _found_village(world: World, stream: RandomNumberGenerator) -> void:
	var settings: Dictionary = section("village")
	var pairs: int = int(settings["adult_pairs"])
	var children_per_pair: int = int(settings["children_per_pair"])
	var adult_min: int = int(settings["adult_age_min"])
	var adult_max: int = int(settings["adult_age_max"])
	var child_min: int = int(settings["child_age_min"])
	var child_max: int = int(settings["child_age_max"])
	var min_parent_age: int = int(settings["min_parent_age"])
	var tick_now: int = world.clock.tick
	var occupied: Dictionary = _occupied_cells()
	for pair: int in range(pairs):
		var spot: Vector2i = _find_free_cell(village.plaza,
				int(settings["house_min_distance"]), int(settings["house_max_distance"]),
				occupied)
		if spot.x < 0:
			push_error("LifeSystem: niente posto per la casa della coppia %d" % pair)
			break
		occupied[spot] = true
		var house: int = village.add_house(spot.x, spot.y)
		var man_years: int = stream.randi_range(adult_min, adult_max)
		var woman_years: int = stream.randi_range(adult_min, adult_max)
		var man_birth: int = tick_now - _days_to_ticks(_age_days(stream, man_years))
		var woman_birth: int = tick_now - _days_to_ticks(_age_days(stream, woman_years))
		var man: int = population.add_person(
				names.first_name(stream, false), names.surname(stream),
				LifePopulation.SEX_MALE, man_birth, -1, -1, house,
				spot.x, spot.y,
				_initial_need(stream), _initial_need(stream), _initial_need(stream),
				stream.randf(), stream.randf(), stream.randf())
		var woman: int = population.add_person(
				names.first_name(stream, true), names.surname(stream),
				LifePopulation.SEX_FEMALE, woman_birth, -1, -1, house,
				spot.x, spot.y,
				_initial_need(stream), _initial_need(stream), _initial_need(stream),
				stream.randf(), stream.randf(), stream.randf())
		population.partner[man] = woman
		population.partner[woman] = man
		_couples_formed += 1
		for _child: int in range(children_per_pair):
			var child_top: int = mini(child_max,
					mini(man_years, woman_years) - min_parent_age)
			if child_top < child_min:
				continue
			var child_years: int = stream.randi_range(child_min, child_top)
			population.add_person(
					names.first_name(stream, true),
					population.surname[man],
					LifePopulation.SEX_FEMALE,
					tick_now - _days_to_ticks(_age_days(stream, child_years)),
					woman, man, house, spot.x, spot.y,
					_initial_need(stream), _initial_need(stream), _initial_need(stream),
					stream.randf(), stream.randf(), stream.randf())

## Anni e giorni di età in giorni (120 giorni per anno, come WorldClock).
func _age_days(stream: RandomNumberGenerator, years: int) -> int:
	return years * WorldClock.DAYS_PER_YEAR \
			+ stream.randi_range(0, WorldClock.DAYS_PER_YEAR - 1)

func _days_to_ticks(days: int) -> int:
	return days * WorldClock.TICKS_PER_DAY

## Un bisogno iniziale: mai del tutto sazio, mai disperato.
func _initial_need(stream: RandomNumberGenerator) -> float:
	return stream.randf_range(_need_min, _need_max)

## Prima casella di prato libera su un anello attorno a `center`, dal più vicino
## al più lontano; (-1, -1) se non c'è posto.
func _find_free_cell(center: Vector2i, min_distance: int, max_distance: int,
		occupied: Dictionary) -> Vector2i:
	for distance: int in range(maxi(1, min_distance), max_distance + 1):
		for offset_y: int in range(-distance, distance + 1):
			var offset_x: int = distance - absi(offset_y)
			if offset_x == 0:
				var candidate: Vector2i = Vector2i(center.x, center.y + offset_y)
				if _buildable(candidate, occupied):
					return candidate
				continue
			var left: Vector2i = Vector2i(center.x - offset_x, center.y + offset_y)
			if _buildable(left, occupied):
				return left
			var right: Vector2i = Vector2i(center.x + offset_x, center.y + offset_y)
			if _buildable(right, occupied):
				return right
	return Vector2i(-1, -1)

## Su una casa si costruisce solo su prato libero e calpestabile, dentro la mappa.
func _buildable(cell: Vector2i, occupied: Dictionary) -> bool:
	if occupied.has(cell) or _map == null:
		return false
	if not _map.in_bounds(cell.x, cell.y):
		return false
	if int(_map.get_biome(cell.x, cell.y)) != TerrainMap.BIOME_GRASS:
		return false
	return _walkable(cell.x, cell.y)

# ------------------------------------------------------------ mondo e parametri

## Ricava dal mondo i blocchi da leggere e la mappa. Chiamato quando serve, così
## dopo un caricamento il blocco si riaggancia da solo.
func _ensure_bindings(world: World) -> void:
	if _map != null:
		return
	_bind_world(world)
	_build_ground_field()

func _bind_world(world: World) -> void:
	_terrain = world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem
	_nature = world.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem
	_map = _terrain.map if _terrain != null else null
	_map_size = _map.size if _map != null else 0
	_build_navigation()

## Costruisce la mappa di navigazione leggendo i biomi: una casella è
## calpestabile se non è acqua e non è una lingua di terra stretta (acqua su due
## lati su quattro). Le lingue strette si escludono perché con il movimento
## goloso, che non ha ancora una ricerca del cammino, chi ci entra resta
## intrappolato e muore di fame. Poi divide la terra calpestabile in isole
## collegate, così nessuno cerca cibo oltre un braccio d'acqua.
@warning_ignore("integer_division")
func _build_navigation() -> void:
	var total: int = _map_size * _map_size
	_safe = PackedByteArray()
	_safe.resize(total)
	_component = PackedInt32Array()
	_component.resize(total)
	_component.fill(-1)
	if _map == null:
		return
	var water: int = TerrainMap.BIOME_WATER
	for y: int in range(_map_size):
		for x: int in range(_map_size):
			var cell: int = y * _map_size + x
			if int(_map.biome[cell]) == water:
				continue
			var closed_sides: int = 0
			if x == 0 or int(_map.biome[cell - 1]) == water:
				closed_sides += 1
			if x + 1 >= _map_size or int(_map.biome[cell + 1]) == water:
				closed_sides += 1
			if y == 0 or int(_map.biome[cell - _map_size]) == water:
				closed_sides += 1
			if y + 1 >= _map_size or int(_map.biome[cell + _map_size]) == water:
				closed_sides += 1
			if closed_sides < _narrow_strip_sides:
				_safe[cell] = 1
	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(total)
	var next_component: int = 0
	for start: int in range(total):
		if _safe[start] == 0 or _component[start] >= 0:
			continue
		var head: int = 0
		var tail: int = 0
		queue[tail] = start
		tail += 1
		_component[start] = next_component
		while head < tail:
			var cell: int = queue[head]
			head += 1
			var x: int = cell % _map_size
			var y: int = (cell - x) / _map_size
			if x > 0 and _safe[cell - 1] != 0 and _component[cell - 1] < 0:
				_component[cell - 1] = next_component
				queue[tail] = cell - 1
				tail += 1
			if x + 1 < _map_size and _safe[cell + 1] != 0 and _component[cell + 1] < 0:
				_component[cell + 1] = next_component
				queue[tail] = cell + 1
				tail += 1
			if y > 0 and _safe[cell - _map_size] != 0 and _component[cell - _map_size] < 0:
				_component[cell - _map_size] = next_component
				queue[tail] = cell - _map_size
				tail += 1
			if y + 1 < _map_size and _safe[cell + _map_size] != 0 \
					and _component[cell + _map_size] < 0:
				_component[cell + _map_size] = next_component
				queue[tail] = cell + _map_size
				tail += 1
		next_component += 1

## Isola di terra della casella; -1 se la casella non è calpestabile.
@warning_ignore("integer_division")
func _component_at(x: int, y: int) -> int:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return -1
	return int(_component[y * _map_size + x])

## Passi di cammino dal magazzino a ogni casella calpestabile (visita in
## ampiezza, una volta sola alla fondazione o al caricamento): -1 dove non si
## arriva a piedi. Serve a tenere la raccolta nel terreno attorno al villaggio.
@warning_ignore("integer_division")
func _build_ground_field() -> void:
	var total: int = _map_size * _map_size
	_ground = PackedInt32Array()
	_ground.resize(total)
	_ground.fill(-1)
	if _map == null or village.warehouse.x < 0 or village.warehouse.y < 0:
		return
	var start: int = village.warehouse.y * _map_size + village.warehouse.x
	if start < 0 or start >= total or _safe[start] == 0:
		return
	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0
	_ground[start] = 0
	queue[tail] = start
	tail += 1
	while head < tail:
		var cell: int = queue[head]
		head += 1
		var step: int = _ground[cell] + 1
		var x: int = cell % _map_size
		var y: int = (cell - x) / _map_size
		if x > 0 and _safe[cell - 1] != 0 and _ground[cell - 1] < 0:
			_ground[cell - 1] = step
			queue[tail] = cell - 1
			tail += 1
		if x + 1 < _map_size and _safe[cell + 1] != 0 and _ground[cell + 1] < 0:
			_ground[cell + 1] = step
			queue[tail] = cell + 1
			tail += 1
		if y > 0 and _safe[cell - _map_size] != 0 and _ground[cell - _map_size] < 0:
			_ground[cell - _map_size] = step
			queue[tail] = cell - _map_size
			tail += 1
		if y + 1 < _map_size and _safe[cell + _map_size] != 0 and _ground[cell + _map_size] < 0:
			_ground[cell + _map_size] = step
			queue[tail] = cell + _map_size
			tail += 1

## Passi di cammino dal magazzino alla casella; -1 se non ci si arriva.
@warning_ignore("integer_division")
func _ground_at(x: int, y: int) -> int:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return -1
	return int(_ground[y * _map_size + x])

## Sezione dei parametri (per non ripetere la ricerca nel dizionario).
func section(name: String) -> Dictionary:
	var value: Variant = params.get(name, {})
	if value is Dictionary:
		return value
	return {}

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LifeSystem: impossibile leggere %s, uso i valori predefiniti" % path)
		_bind_params()
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("LifeSystem: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		_bind_params()
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("LifeSystem: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		_bind_params()
		return
	params = merged_params(loaded as Dictionary)
	_bind_params()

## Completa i parametri caricati da JSON con i valori predefiniti: un file
## incompleto o con qualche chiave in più non ferma la generazione.
static func merged_params(loaded: Dictionary) -> Dictionary:
	var merged: Dictionary = DEFAULT_PARAMS.duplicate(true)
	for key: Variant in loaded:
		var key_name: String = str(key)
		if merged.has(key_name) and merged[key_name] is Dictionary and loaded[key] is Dictionary:
			var section_data: Dictionary = merged[key_name]
			var loaded_section: Dictionary = loaded[key]
			for sub_key: Variant in loaded_section:
				section_data[str(sub_key)] = loaded_section[sub_key]
		else:
			merged[key_name] = loaded[key]
	return merged

## Copia nei campi tipizzati i numeri che servono a ogni tick.
func _bind_params() -> void:
	var needs: Dictionary = section("needs")
	_hunger_decay = float(needs["hunger_decay_per_tick"])
	_energy_decay = float(needs["energy_decay_per_tick"])
	_social_decay = float(needs["social_decay_per_tick"])
	_sleep_recovery = float(needs["sleep_recovery_per_tick"])
	_social_recovery = float(needs["social_recovery_per_tick"])
	_need_min = float(needs["initial_min"])
	_need_max = float(needs["initial_max"])
	var food: Dictionary = section("food")
	_meal_cost = int(food["meal_cost"])
	_meal_gain = float(food["meal_gain"])
	_carry_capacity = int(food["carry_capacity"])
	_daily_need = float(food["daily_need_per_person"])
	_secure_days = float(food["secure_days"])
	_search_near = int(food["search_near_radius"])
	_search_far = int(food["search_far_radius"])
	_max_walk = int(food["max_walk_steps"])
	_food_block = maxi(1, int(food["food_block_size"]))
	var health: Dictionary = section("health")
	_health_initial = float(health["initial"])
	_health_drop = float(health["drop_per_tick"])
	_health_recover = float(health["recover_per_tick"])
	_health_above = float(health["recover_above"])
	var mortality: Dictionary = section("mortality")
	_old_age_onset = int(mortality["old_age_onset"])
	var bands: Array = mortality["bands"]
	_mortality_up_to = PackedInt32Array()
	_mortality_daily = PackedFloat32Array()
	for entry: Variant in bands:
		var band: Dictionary = entry
		_mortality_up_to.append(int(band["up_to_year"]))
		_mortality_daily.append(float(band["daily_probability"]))
	var couples: Dictionary = section("couples")
	_couple_min_age = int(couples["min_age"])
	_couple_max_age = int(couples["max_age"])
	_couple_chance = float(couples["base_daily_probability"])
	_couple_social_floor = float(couples["sociability_floor"])
	_couple_social_weight = float(couples["sociability_weight"])
	var birth: Dictionary = section("birth")
	_birth_min_age = int(birth["min_age"])
	_birth_max_age = int(birth["max_age"])
	_pregnancy_ticks = int(birth["pregnancy_days"]) * WorldClock.TICKS_PER_DAY
	_birth_chance = float(birth["base_daily_probability"])
	_birth_food_scarce = float(birth["food_scarce_days"])
	_birth_food_plenty = float(birth["food_plenty_days"])
	_birth_min_food = float(birth["min_food_factor"])
	_birth_children_free = int(birth["children_free"])
	_birth_children_penalty = float(birth["children_penalty"])
	_female_chance = float(birth["female_chance"])
	var actions: Dictionary = section("actions")
	_decision_period = maxi(1, int(actions["decision_period_ticks"]))
	_night_start = int(actions["night_start_hour"])
	_night_end = int(actions["night_end_hour"])
	_wake_energy = float(actions["wake_energy"])
	_night_bonus = float(actions["night_sleep_bonus"])
	_evening_start = int(actions["evening_start_hour"])
	_evening_bonus = float(actions["evening_social_bonus"])
	_trait_weight = float(actions["trait_weight"])
	_eat_weight = float(actions["eat_weight"])
	_eat_midpoint = float(actions["eat_midpoint"])
	_eat_steepness = float(actions["eat_steepness"])
	_sleep_weight = float(actions["sleep_weight"])
	_sleep_midpoint = float(actions["sleep_midpoint"])
	_sleep_steepness = float(actions["sleep_steepness"])
	_social_weight = float(actions["social_weight"])
	_social_midpoint = float(actions["social_midpoint"])
	_social_steepness = float(actions["social_steepness"])
	_collect_weight = float(actions["collect_weight"])
	_collect_floor = float(actions["collect_floor"])
	_collect_min_age = int(actions["collect_min_age"])
	_collect_max_age = int(actions["collect_max_age"])
	_idle_score = float(actions["idle_score"])
	_distance_penalty = float(actions["distance_penalty_per_cell"])
	_child_age = int(actions["child_age"])
	_idle_radius = int(actions["idle_radius"])
	var settings: Dictionary = section("village")
	_stock_capacity = int(settings["stock_capacity"])
	_house_min_distance = int(settings["house_min_distance"])
	_house_max_distance = int(settings["house_max_distance"])
	_house_build_days = int(settings["house_build_days"])
	_narrow_strip_sides = int(settings["narrow_strip_closed_sides"])
	population.start_health = _health_initial
