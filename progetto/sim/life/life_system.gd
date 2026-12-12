# SPDX-License-Identifier: AGPL-3.0-or-later
# Logica dei testimoni adattata da Veloren rtsim (c) Veloren contributors, GPL-3.0-or-later (vedi COPYRIGHT.md).
class_name LifeSystem
extends SimSystem
## Blocco «vita»: il villaggio delle persone. Un prato vicino all'acqua, case
## attorno alla piazza, un magazzino del cibo e gente che mangia, raccoglie,
## dorme, sta insieme, si innamora, fa figli, invecchia e muore.
##
## Chi ha una meta ci arriva: quando fissa un obiettivo la persona ne calcola il
## cammino una volta sola (AStarGrid2D sulla mappa, caselle non calpestabili
## solide) e poi lo segue una casella per tick. Se un obiettivo non ha cammino
## viene scartato e ricordato per la giornata, così la decisione sceglie altro.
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
## Comando con cui un altro blocco (o il giocatore) fa rubare il cibo: `thief` e
## `victim` devono essere vivi, diversi, vicini e la vittima deve portare cibo.
## Come in Veloren il furto non nasce da una scelta della persona: lo chiede solo
## un comando.
const COMMAND_STEAL: String = "life_steal"
## Comando con cui un altro blocco (le credenze) fa evitare un'area: `area` è
## l'id del luogo, `x`/`y` il centro, `radius` il raggio e `active` dice se
## l'area va evitata o no.
const COMMAND_AVOID_AREA: String = "life_avoid_area"
## Valore di ripiego per un argomento numerico mancante o non valido.
const INVALID_ARG: int = -2147483648
## Sale della scelta del tipo di casa (la casella lo decide, senza caso).
const HASH_HOUSE_TYPE: int = 7311
## Quante caselle oltre il bordo del villaggio guarda la visita in ampiezza che
## controlla che una struttura nuova non chiuda il passaggio.
const CONNECTION_MARGIN: int = 4
## Le quattro caselle attorno a una casella (mai in diagonale).
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

const EVENT_BIRTH: String = "birth"
const EVENT_COUPLE: String = "couple"
const EVENT_HOUSE_BUILT: String = "house_built"
const EVENT_DEATH: String = "death"
const EVENT_VILLAGE_FOUNDED: String = "village_founded"
const EVENT_DIVINE_HEAL: String = "divine_heal"
const EVENT_DIVINE_HARM: String = "divine_harm"
const EVENT_DIVINE_KILL: String = "divine_kill"
## Evento del furto riuscito: `subject` è il ladro, i dati sono `command_id`,
## `victim`, `amount` e la casella `x`/`y` del furto. Lo legge il blocco
## «social», che ne fa un rapporto per i testimoni (Veloren, `on_theft`).
const EVENT_THEFT: String = "theft"
## Comando con cui un altro blocco (o, un giorno, il giocatore) assegna un lavoro
## a una persona al posto della scelta automatica: argomenti `id` e `action`
## («chop» o «build»), più `x`/`y` per il bosco e `site` per il cantiere.
const COMMAND_ASSIGN: String = "life_assign"
## Nomi delle azioni di lavoro accettate da `life_assign`, nell'ordine di
## `LifePopulation.ACTION_*`: la scelta passa da `choose_work` con l'azione come
## dato, mai da un ramo speciale.
const WORK_ACTIONS: Dictionary = {
	"chop": LifePopulation.ACTION_CHOP,
	"build": LifePopulation.ACTION_BUILD,
}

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
		"house_max_distance": 10,
		"warehouse_min_distance": 2,
		"warehouse_max_distance": 7,
		"initial_food_stock": 600,
		"initial_wood_stock": 30,
		"stock_capacity": 2600,
		"stock_capacity_per_house": 250,
		"house_build_days": 20,
		"narrow_strip_closed_sides": 2,
		"plaza_radius": 1,
		"house_gap": 1,
		"road_weight": 1.0,
		"ground_weight": 1.0,
		"house_types": [
			{"name": "casa_legno", "cells": 1},
			{"name": "casa_pietra", "cells": 2},
			{"name": "casa_intonaco", "cells": 1},
		],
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
		"meal_cost": 3,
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
	"work": {
		"min_age": 12,
		"max_age": 68,
		"chop_weight": 0.85,
		"build_weight": 1.5,
		"build_neighbour_factor": 0.4,
		"build_well_scarcity": 0.35,
		"chop_floor": 0.35,
		"wood_carry": 8,
		"chop_per_tick": 1,
		"chop_ticks": 6,
		"build_carry": 6,
		"build_ticks": 8,
		"wood_stock_capacity": 400,
		"wood_per_house": 12,
		"build_work_per_day": 24,
		"search_near_radius": 6,
		"search_far_radius": 16,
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
## di terra stretta), isola di terra di ogni casella, distanza a piedi dal
## magazzino e griglia di ricerca del cammino. Non si salva: si ricostruisce
## dalla mappa quando il blocco si aggancia al mondo o quando il terreno cambia.
var _safe: PackedByteArray = PackedByteArray()
var _component: PackedInt32Array = PackedInt32Array()
var _ground: PackedInt32Array = PackedInt32Array()
## Caselle solide perché ci sta una struttura (casa, cantiere, magazzino), le
## caselle che sono una porta e le caselle strada. Non si salvano: si ricavano
## dal villaggio (che invece si salva) a ogni legame col mondo.
var _solid: PackedByteArray = PackedByteArray()
var _door: PackedByteArray = PackedByteArray()
var _road: PackedByteArray = PackedByteArray()
## Caselle occupate da una struttura O da una porta: servono a lasciare almeno
## una casella libera fra una casa e l'altra (vedi `_house_gap`).
var _taken: PackedByteArray = PackedByteArray()
## Visita in ampiezza di servizio per i controlli di passaggio: si riusa senza
## riallocare, con un segno di generazione per non doverla azzerare.
var _visit: PackedInt32Array = PackedInt32Array()
var _visit_mark: int = 0
## Griglia di ricerca del cammino (classe nativa del motore, niente nodi): la
## regione è la mappa, le caselle non calpestabili sono solide.
var _astar: AStarGrid2D = AStarGrid2D.new()
## Ultimo evento del mondo già esaminato per accorgersi che il terreno è
## cambiato (gli id degli eventi crescono di uno, vedi EventLog.add).
var _nav_event_id: int = 0

## Quante ricerche del cammino ha fatto il blocco: solo una misura per il banco
## di prova, non entra nello stato salvato.
var path_searches: int = 0
## Quante volte una coppia non ha trovato posto per una casa nuova: solo una
## misura per il banco di prova, non entra nello stato salvato.
var house_spot_failures: int = 0
## Tick di lavoro passati davvero sui cantieri: solo una misura per il banco di
## prova, non entra nello stato salvato.
var build_work_done: int = 0
## Versione delle strutture del villaggio: sale a ogni struttura nuova (o quando
## la navigazione viene rifatta). I cammini più vecchi vanno ricalcolati.
var structures_version: int = 0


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
## Lo stesso per i boschi: casella di legna più vicina per blocco e isola.
var _wood_cache: Dictionary = {}
var _wood_cache_day: int = -1
## Pianta «lontana» conosciuta per blocco e isola (il ripiego quando vicino non
## c'è più cibo). Come la memoria delle persone, fa parte dello stato: si salva,
## così una ricarica non cambia la scelta.
var _far_food_cache: Dictionary = {}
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
## Capienza di cibo che si aggiunge per ogni casa: un villaggio più grande ha un
## magazzino più grande e passa l'inverno senza restare a secco.
var _stock_capacity_per_house: int = 0
## Lavoro: età minima e massima di chi lavora, pesi della scelta, quanta legna
## sta in spalla, quanta ne porta un muratore, quanti tick dura un turno di
## lavoro, legna per casa, tick di lavoro al giorno perché il cantiere avanzi.
var _work_min_age: int = 12
var _work_max_age: int = 68
var _chop_weight: float = 0.0
var _build_weight: float = 0.0
var _build_neighbour_factor: float = 0.0
var _build_well_scarcity: float = 0.0
var _chop_floor: float = 0.0
var _wood_carry: int = 0
var _chop_per_tick: int = 1
var _chop_ticks: int = 1
var _build_carry: int = 0
var _build_ticks: int = 1
var _wood_capacity: int = 0
var _wood_per_house: int = 0
var _build_work_per_day: int = 0
var _wood_search_near: int = 0
var _wood_search_far: int = 0
var _house_min_distance: int = 0
var _house_max_distance: int = 0
var _house_build_days: int = 0
var _narrow_strip_sides: int = 2
## Piazza: raggio del lastricato (nessuna struttura ci sta sopra).
var _plaza_radius: int = 1
## Caselle libere minime fra una struttura e l'altra.
var _house_gap: int = 1
## Peso delle caselle nella ricerca del cammino: le strade costano meno della
## terra, così la gente le preferisce e si formano vie riconoscibili. Nessun peso
## sotto uno: l'euristica Manhattan resta ammissibile e i percorsi minimi.
var _road_weight: float = 1.0
var _ground_weight: float = 1.6
## Tipi di casa e loro ingombro, copiati da `data/life.json`.
var _type_names: PackedStringArray = PackedStringArray()
var _type_cells: PackedInt32Array = PackedInt32Array()

## Aree da evitare (i luoghi maledetti), una voce per area in ordine di id: il
## centro, il raggio e se è ancora attiva. Sono stato del blocco e si salvano.
var _avoid_id: PackedInt32Array = PackedInt32Array()
var _avoid_x: PackedInt32Array = PackedInt32Array()
var _avoid_y: PackedInt32Array = PackedInt32Array()
var _avoid_radius: PackedInt32Array = PackedInt32Array()
var _avoid_active: PackedByteArray = PackedByteArray()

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
	path_searches = 0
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
	village.wood_stock = int(section("village")["initial_wood_stock"])
	_place_warehouse()
	_build_ground_field()
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	_found_village(world, stream)
	_trace_all_roads()
	_scarcity = _compute_scarcity()
	world.events.add(world.clock.tick, EVENT_VILLAGE_FOUNDED, -1, {
		"x": site.x,
		"y": site.y,
		"population": population.alive_count(),
		"houses": village.house_count(),
		"food": village.stock,
		"wood": village.wood_stock,
	})

## Un tick: bisogni e salute di tutti, al massimo un passo verso l'obiettivo,
## la decisione di chi tocca (una ogni ora di gioco, scaglionata); a ogni
## cambio di giorno le faccende quotidiane (morti per età, figli, cantieri,
## coppie).
func tick(world: World) -> void:
	_ensure_bindings(world)
	last_tick = world.clock.tick
	_follow_terrain_changes(world)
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
##
## Accetta anche `life_avoid_area` (area, x, y, radius, active): aggiorna
## l'elenco delle aree da evitare, che la scelta dei posti legge. Argomenti
## mancanti, fuori mappa o del tipo sbagliato vengono rifiutati.
##
## E `life_steal` (thief, victim): il furto del cibo di Veloren, che nasce solo
## da un comando (il «giocatore» che ruba) e registra l'evento `theft` che il
## blocco «social» trasforma in un rapporto per i testimoni.
func apply_command(world: World, cmd: Dictionary) -> bool:
	var type: String = str(cmd.get("type", ""))
	if type == COMMAND_AVOID_AREA:
		_ensure_bindings(world)
		return _apply_avoid_area(cmd)
	if type == COMMAND_ASSIGN:
		_ensure_bindings(world)
		return _apply_assign(cmd)
	if type == COMMAND_STEAL:
		_ensure_bindings(world)
		return _apply_steal(world, cmd)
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

## Applica `life_assign` (id, action, x/y oppure site): assegna un lavoro a una
## persona al posto della scelta automatica. La scelta passa comunque da
## `choose_work` (che dà il piano di ripiego quando x/y non sono indicati), con
## l'azione come dato. Falso se la persona non è viva, se l'azione non è un
## lavoro o se la casella/il cantiere chiesti non ci sono.
func _apply_assign(cmd: Dictionary) -> bool:
	var args: Dictionary = cmd.get("args", {})
	var id: int = int(args.get("id", -1))
	if not population.is_alive(id):
		return false
	var action_name: String = str(args.get("action", ""))
	if not WORK_ACTIONS.has(action_name):
		return false
	var action: int = int(WORK_ACTIONS[action_name])
	var x: int = _int_arg(args, "x")
	var y: int = _int_arg(args, "y")
	var site: int = _int_arg(args, "site")
	if site == INVALID_ARG:
		site = -1
	if action == LifePopulation.ACTION_CHOP:
		site = -1
		if x != INVALID_ARG and y != INVALID_ARG:
			var cell: int = _nature.wood_index_at(x, y) if _nature != null else -1
			if not _wood_cell_usable(cell):
				return false
			return _start_work(id, action, Vector2i(x, y), cell, -1)
	else:
		if site < 0 or site >= village.build_count():
			return false
		var door: Vector2i = village.build_door(site)
		if door.x < 0:
			return false
		return _start_work(id, action, door, -1, site)
	var plan: Dictionary = choose_work(id, last_tick)
	if plan.is_empty() or int(plan["action"]) != action:
		return false
	return _start_work(id, action, Vector2i(int(plan["x"]), int(plan["y"])),
			int(plan.get("cell", -1)), int(plan.get("site", -1)))

## Applica `life_steal` (thief, victim): il ladro prende il cibo della vittima,
## al massimo quanto ne sta nel suo posto libero (`carry_capacity` meno il cibo
## che già porta). Falso se uno dei due non è vivo, se sono la stessa persona, se
## sono a più di una casella di distanza (anche in diagonale), se la vittima non
## porta cibo o se il ladro non ha posto. Il comando registra l'evento `theft`
## con il ladro come soggetto e la sua casella.
func _apply_steal(world: World, cmd: Dictionary) -> bool:
	var args: Dictionary = cmd.get("args", {})
	var thief: int = int(args.get("thief", -1))
	var victim: int = int(args.get("victim", -1))
	if thief == victim or not population.is_alive(thief) or not population.is_alive(victim):
		return false
	if absi(int(population.pos_x[thief]) - int(population.pos_x[victim])) > 1:
		return false
	if absi(int(population.pos_y[thief]) - int(population.pos_y[victim])) > 1:
		return false
	var food: int = int(population.carried_food[victim])
	if food <= 0:
		return false
	var room: int = _carry_capacity - int(population.carried_food[thief])
	if room <= 0:
		return false
	var amount: int = mini(food, room)
	population.carried_food[victim] = food - amount
	population.carried_food[thief] = int(population.carried_food[thief]) + amount
	world.events.add(world.clock.tick, EVENT_THEFT, thief, {
		"command_id": int(cmd.get("id", -1)),
		"victim": victim,
		"amount": amount,
		"x": int(population.pos_x[thief]),
		"y": int(population.pos_y[thief]),
	})
	return true

## Fissa l'obiettivo di un lavoro scelto (dalla decisione automatica o da un
## comando) e i dati del lavoro; falso se non c'è cammino.
func _start_work(id: int, action: int, goal: Vector2i, cell: int, site: int) -> bool:
	if not _set_goal(id, action, goal.x, goal.y):
		return false
	population.wood_cell[id] = cell
	population.job_site[id] = site
	if action == LifePopulation.ACTION_CHOP:
		population.work_left[id] = _chop_ticks
	else:
		population.work_left[id] = _build_ticks
	return true

## Applica `life_avoid_area`: aggiorna l'elenco delle aree da evitare (o ne
## aggiunge una nuova, tenendo l'ordine di id). Falso se un argomento manca, non
## è un numero intero, è fuori mappa o se `active` non è un booleano.
func _apply_avoid_area(cmd: Dictionary) -> bool:
	var args: Dictionary = cmd.get("args", {})
	if not (args.get("active") is bool):
		return false
	var area: int = _int_arg(args, "area")
	var x: int = _int_arg(args, "x")
	var y: int = _int_arg(args, "y")
	var radius: int = _int_arg(args, "radius")
	if area == INVALID_ARG or x == INVALID_ARG or y == INVALID_ARG or radius == INVALID_ARG:
		return false
	if area < 0 or radius < 0 or not _in_map(x, y):
		return false
	var active: bool = bool(args["active"])
	var index: int = _avoid_index(area)
	if index >= 0:
		_avoid_x[index] = x
		_avoid_y[index] = y
		_avoid_radius[index] = radius
		_avoid_active[index] = 1 if active else 0
		return true
	var at: int = _avoid_insert_at(area)
	_avoid_id.insert(at, area)
	_avoid_x.insert(at, x)
	_avoid_y.insert(at, y)
	_avoid_radius.insert(at, radius)
	_avoid_active.insert(at, 1 if active else 0)
	return true

## Un argomento intero letto dal dizionario; `INVALID_ARG` se manca o non è un
## numero intero (i salvataggi JSON possono portare `3.0` al posto di `3`).
static func _int_arg(args: Dictionary, key: String) -> int:
	var value: Variant = args.get(key)
	if value is int:
		return int(value)
	if value is float and is_equal_approx(value, roundf(value)):
		return int(value)
	return INVALID_ARG

## Posizione dell'area con quell'id, -1 se non c'è.
func _avoid_index(area: int) -> int:
	for index: int in range(_avoid_id.size()):
		if int(_avoid_id[index]) == area:
			return index
	return -1

## Posizione in cui inserire un id nuovo mantenendo l'ordine crescente.
func _avoid_insert_at(area: int) -> int:
	var at: int = 0
	while at < _avoid_id.size() and int(_avoid_id[at]) < area:
		at += 1
	return at

## Vero se la casella sta dentro un'area da evitare attiva.
func _inside_active_area(x: int, y: int) -> bool:
	for index: int in range(_avoid_id.size()):
		if _avoid_active[index] == 0:
			continue
		if absi(x - int(_avoid_x[index])) + absi(y - int(_avoid_y[index])) \
				<= int(_avoid_radius[index]):
			return true
	return false

# ---------------------------------------------------------------- API pubblica

## Id delle persone vive, in ordine crescente. Solo lettura.
func alive_ids() -> PackedInt32Array:
	return population.alive_ids()

## Quante persone sono vive.
func alive_count() -> int:
	return population.alive_count()

## Le aree da evitare, in ordine di id: `area`, `x`, `y`, `radius` e `active`.
## Restano nell'elenco anche quando sono disattivate (`active` falso), così l'id
## del luogo non si perde.
func avoid_areas() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in range(_avoid_id.size()):
		result.append({
			"area": int(_avoid_id[index]),
			"x": int(_avoid_x[index]),
			"y": int(_avoid_y[index]),
			"radius": int(_avoid_radius[index]),
			"active": _avoid_active[index] != 0,
		})
	return result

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
	var detail: Dictionary = action_detail(id)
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
		"carried_wood": int(population.carried_wood[id]),
		"action": LifePopulation.ACTION_KEYS[action_id],
		"action_id": action_id,
		"action_key": str(detail["key"]),
		"action_args": detail["args"],
		"indoors": int(population.indoors[id]) != 0,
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

## Come si racconta quello che la persona sta facendo: la chiave di testo (da
## tradurre nell'interfaccia) e i suoi argomenti. Chi porta la legna al
## magazzino lo dice, e chi costruisce dice di chi sarà la casa.
func action_detail(id: int) -> Dictionary:
	var action_id: int = clampi(int(population.action[id]), 0, LifePopulation.ACTION_COUNT - 1)
	var key: String = "action_" + LifePopulation.ACTION_KEYS[action_id]
	var args: Array = []
	if action_id == LifePopulation.ACTION_CHOP and int(population.carried_wood[id]) > 0:
		key = "action_carry_wood"
	elif action_id == LifePopulation.ACTION_BUILD:
		var site: int = int(population.job_site[id])
		if site >= 0 and site < village.build_count():
			var owner: int = int(village.build_partner_a[site])
			if population.exists(owner):
				args = ["%s %s" % [population.first_name[owner], population.surname[owner]]]
	return {"key": key, "args": args}

## Vero se la persona è dentro casa (arrivata alla porta e a dormire).
func indoors(id: int) -> bool:
	return population.exists(id) and int(population.indoors[id]) != 0

## Id della persona viva sulla casella (x, y), -1 se non c'è nessuno.
func person_at(x: int, y: int) -> int:
	return population.person_at(x, y)

## Id della persona viva più vicina entro `radius` caselle, -1 se non ce n'è.
func nearest_person(x: int, y: int, radius: int) -> int:
	return population.nearest_person(x, y, radius)

## Id delle persone VIVE entro `radius` caselle da (x, y), in ordine crescente
## di id. La distanza è quella di `nearest_person` (Manhattan), quindi chi sta
## sulla casella stessa è sempre compreso. Raggio negativo: nessuno.
func people_within(x: int, y: int, radius: int) -> PackedInt32Array:
	return population.people_within(x, y, radius)

## Id delle persone VIVE che stanno socializzando e sono già arrivate sul loro
## obiettivo (in piazza), in ordine crescente: chi è ancora in cammino non c'è.
## È la funzione con cui il blocco delle credenze fa raccontare i miracoli.
func socializing_ids() -> PackedInt32Array:
	return population.socializing_ids()

## Le case con i loro abitanti vivi, i cantieri aperti e, per ognuno, il tipo, la
## direzione, l'ingombro e la porta: indice, posizione, abitanti, `type`,
## `direction`, `cells` (quante caselle occupa), `door_x`/`door_y`.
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
		var door: Vector2i = village.house_door(house)
		result.append({
			"index": house,
			"x": position.x,
			"y": position.y,
			"type": village.house_type_of(house),
			"direction": village.house_direction(house),
			"cells": village.house_footprint(house),
			"door_x": door.x,
			"door_y": door.y,
			"inhabitants": residents[house],
			"building": false,
		})
	for site: int in range(village.build_count()):
		var waiting: Array[int] = []
		var reserved: int = int(village.build_house_index[site])
		if reserved >= 0:
			for id: int in range(population.count()):
				if population.alive[id] != 0 and int(population.house[id]) == reserved:
					waiting.append(id)
		var site_door: Vector2i = village.build_door(site)
		var site_type: String = village.build_type[site]
		result.append({
			"index": reserved,
			"x": int(village.build_x[site]),
			"y": int(village.build_y[site]),
			"type": site_type,
			"direction": int(village.build_dir[site]),
			"cells": village.type_cells_of(site_type),
			"door_x": site_door.x,
			"door_y": site_door.y,
			"inhabitants": waiting,
			"building": true,
			"progress": village.build_progress(site, _house_build_days),
			"wood": int(village.build_wood[site]),
			"wood_need": int(village.build_wood_need[site]),
		})
	return result

## Quanta scorta di cibo sta nel magazzino adesso: la capienza base dei dati più
## `stock_capacity_per_house` per ogni casa. Un villaggio grande ha un magazzino
## più grande, se no d'inverno resta a secco (`data/life.json`).
func stock_capacity() -> int:
	return _stock_capacity + _stock_capacity_per_house * village.house_count()

## Il villaggio in breve: piazza, magazzino con la sua porta, scorta e
## popolazione.
func village_info() -> Dictionary:
	return {
		"plaza_x": village.plaza.x,
		"plaza_y": village.plaza.y,
		"warehouse_x": village.warehouse.x,
		"warehouse_y": village.warehouse.y,
		"warehouse_door_x": village.warehouse_door.x,
		"warehouse_door_y": village.warehouse_door.y,
		"stock": village.stock,
		"stock_capacity": stock_capacity(),
		"wood_stock": village.wood_stock,
		"wood_capacity": _wood_capacity,
		"population": population.alive_count(),
		"houses": village.house_count(),
		"building": village.build_count(),
		"roads": village.road_count(),
	}

## Le caselle strada del villaggio, in ordine di creazione (solo lettura).
func road_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for index: int in range(village.road_count()):
		cells.append(village.road_at(index))
	return cells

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
		"wood": village.wood_stock,
	}

## Stato completo del blocco: persone, villaggio e contatori. Mappa e natura
## restano dei rispettivi blocchi e vengono riagganciate al mondo al primo tick.
func to_dict() -> Dictionary:
	return {
		"last_tick": last_tick,
		"scarcity": _scarcity,
		"structures_version": structures_version,
		"far_food": _far_food_cache.duplicate(),
		"births": _births,
		"couples_formed": _couples_formed,
		"deaths_by_cause": _deaths_by_cause.duplicate(),
		"population": population.to_dict(),
		"village": village.to_dict(),
		"avoid_areas": {
			"id": _avoid_id.duplicate(),
			"x": _avoid_x.duplicate(),
			"y": _avoid_y.duplicate(),
			"radius": _avoid_radius.duplicate(),
			"active": _avoid_active.duplicate(),
		},
	}

func from_dict(d: Dictionary) -> void:
	last_tick = int(d.get("last_tick", 0))
	_scarcity = float(d.get("scarcity", 0.0))
	structures_version = int(d.get("structures_version", 0))
	_far_food_cache = {}
	_wood_cache = {}
	_wood_cache_day = -1
	var far_food: Variant = d.get("far_food", {})
	if far_food is Dictionary:
		_far_food_cache = far_food
	_births = int(d.get("births", 0))
	_couples_formed = int(d.get("couples_formed", 0))
	_deaths_by_cause = LifePopulation._int_table(d.get("deaths_by_cause", null))
	if _deaths_by_cause.size() != LifePopulation.CAUSE_COUNT:
		_deaths_by_cause.resize(LifePopulation.CAUSE_COUNT)
	population.from_dict(d.get("population", {}))
	village.from_dict(d.get("village", {}))
	var avoid: Dictionary = {}
	var avoid_value: Variant = d.get("avoid_areas", {})
	if avoid_value is Dictionary:
		avoid = avoid_value
	_avoid_id = LifePopulation._int_table(avoid.get("id", null))
	var total: int = _avoid_id.size()
	_avoid_x = LifePopulation._fit_int_table(avoid.get("x", null), total, 0)
	_avoid_y = LifePopulation._fit_int_table(avoid.get("y", null), total, 0)
	_avoid_radius = LifePopulation._fit_int_table(avoid.get("radius", null), total, 0)
	_avoid_active = LifePopulation._byte_table(avoid.get("active", null))
	if _avoid_active.size() != total:
		var active: PackedByteArray = PackedByteArray()
		active.resize(total)
		active.fill(0)
		var shared: int = mini(total, _avoid_active.size())
		for index: int in range(shared):
			active[index] = _avoid_active[index]
		_avoid_active = active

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
			if pos_x_value == target_x_value and pos_y_value == pop.target_y[id]:
				_act(id, hour)
			elif not _follow_path(id):
				# Percorso esaurito o non più valido (terreno cambiato): un solo
				# nuovo calcolo, e se non esiste cammino si rinuncia all'obiettivo.
				if not _plot_route(id, int(pop.target_x[id]), int(pop.target_y[id])):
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
		LifePopulation.ACTION_CHOP:
			_chop_here(id)
		LifePopulation.ACTION_BUILD:
			_build_here(id)
		LifePopulation.ACTION_SLEEP:
			_sleep_here(id, hour)
		LifePopulation.ACTION_SOCIALIZE:
			population.social[id] = minf(1.0, population.social[id] + _social_recovery)
			if population.social[id] >= 1.0:
				_clear_goal(id)
		_:
			_clear_goal(id)

## Pasto: dal magazzino se c'è scorta (alla sua porta), altrimenti dalla pianta
## su cui si trova.
func _eat_here(id: int) -> void:
	var pop: LifePopulation = population
	if village.stock >= _meal_cost and pop.pos_x[id] == village.warehouse_door.x \
			and pop.pos_y[id] == village.warehouse_door.y:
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

## Raccolta: alla pianta prende fino alla capacità, poi porta al magazzino (alla
## sua porta).
func _collect_here(id: int) -> void:
	var pop: LifePopulation = population
	if pop.pos_x[id] == village.warehouse_door.x and pop.pos_y[id] == village.warehouse_door.y:
		village.stock = mini(stock_capacity(), village.stock + int(pop.carried_food[id]))
		pop.carried_food[id] = 0
		_clear_goal(id)
		return
	if _nature != null and int(pop.carried_food[id]) < _carry_capacity:
		var plant: int = _nature.find_nearest_food(pop.pos_x[id], pop.pos_y[id], 0)
		if plant >= 0:
			var room: int = _carry_capacity - int(pop.carried_food[id])
			var taken: int = _nature.harvest(plant, room)
			pop.carried_food[id] = int(pop.carried_food[id]) + taken
	if int(pop.carried_food[id]) > 0:
		if not _set_goal(id, LifePopulation.ACTION_COLLECT,
				village.warehouse_door.x, village.warehouse_door.y):
			_clear_goal(id)
	else:
		pop.food_spot[id] = -1
		_clear_goal(id)

## Taglio: al bosco prende legna per qualche tick, poi la porta al magazzino
## (alla sua porta). Chi ha la legna in spalla pensa solo a consegnarla.
func _chop_here(id: int) -> void:
	var pop: LifePopulation = population
	if _at_warehouse_door(pop.pos_x[id], pop.pos_y[id]):
		village.wood_stock = mini(_wood_capacity,
				village.wood_stock + int(pop.carried_wood[id]))
		pop.carried_wood[id] = 0
		pop.work_left[id] = 0
		_clear_goal(id)
		return
	if int(pop.carried_wood[id]) >= _wood_carry or int(pop.work_left[id]) <= 0:
		_go_deliver_wood(id)
		return
	var cell: int = int(pop.wood_cell[id])
	if not _wood_cell_usable(cell) or _nature.wood_position(cell) != Vector2i(
			pop.pos_x[id], pop.pos_y[id]):
		# Il bosco scelto non ha più legna (o la casella non è più quella): la
		# prossima decisione ne cerca un altro.
		pop.wood_cell[id] = -1
		if int(pop.carried_wood[id]) > 0:
			_go_deliver_wood(id)
		else:
			_clear_goal(id)
		return
	var taken: int = _nature.chop(cell, _chop_per_tick)
	pop.carried_wood[id] = int(pop.carried_wood[id]) + taken
	pop.work_left[id] = int(pop.work_left[id]) - 1
	if int(pop.carried_wood[id]) >= _wood_carry or int(pop.work_left[id]) <= 0:
		_go_deliver_wood(id)

## Manda chi ha la legna in spalla al magazzino; se non c'è cammino chiude
## l'obiettivo (la legna resta in spalla e la consegna al prossimo tentativo).
func _go_deliver_wood(id: int) -> void:
	population.work_left[id] = 0
	if not _set_goal(id, LifePopulation.ACTION_CHOP, village.warehouse_door.x,
			village.warehouse_door.y):
		_clear_goal(id)

## Cantiere: alla porta del cantiere porta la legna che ha in spalla e lavora un
## tick; alla porta del magazzino prende la legna che serve al cantiere. Senza
## legna da portare e senza lavoro da fare chiude l'obiettivo e torna domani.
func _build_here(id: int) -> void:
	var pop: LifePopulation = population
	var site: int = int(pop.job_site[id])
	if site < 0 or site >= village.build_count():
		pop.job_site[id] = -1
		_clear_goal(id)
		return
	if _at_warehouse_door(pop.pos_x[id], pop.pos_y[id]):
		var missing: int = village.build_wood_missing(site)
		var take: int = mini(mini(_build_carry, village.wood_stock), missing)
		if take > 0:
			village.wood_stock -= take
			pop.carried_wood[id] = int(pop.carried_wood[id]) + take
		var door: Vector2i = village.build_door(site)
		if not _set_goal(id, LifePopulation.ACTION_BUILD, door.x, door.y):
			_clear_goal(id)
		return
	var carried: int = int(pop.carried_wood[id])
	if carried > 0:
		var give: int = mini(carried, village.build_wood_missing(site))
		if give > 0:
			village.build_wood[site] = int(village.build_wood[site]) + give
			pop.carried_wood[id] = carried - give
	var worked: bool = false
	if int(village.build_work[site]) < _build_work_per_day:
		village.build_work[site] = int(village.build_work[site]) + 1
		build_work_done += 1
		worked = true
		if int(village.build_helper[site]) < 0 or int(village.build_helper[site]) == id:
			if id != int(village.build_partner_a[site]) \
					and id != int(village.build_partner_b[site]):
				village.build_helper[site] = id
	pop.work_left[id] = maxi(0, int(pop.work_left[id]) - 1)
	if int(pop.carried_wood[id]) > 0:
		var site_door: Vector2i = village.build_door(site)
		if not _set_goal(id, LifePopulation.ACTION_BUILD, site_door.x, site_door.y):
			_clear_goal(id)
		return
	if not worked or int(pop.work_left[id]) <= 0:
		# Turno finito (o giornata di lavoro già compiuta): si chiude qui.
		_clear_goal(id)

## Vero se la casella è quella da cui si entra nel magazzino.
func _at_warehouse_door(x: int, y: int) -> bool:
	return x == village.warehouse_door.x and y == village.warehouse_door.y

## Sonno: alla porta di casa l'energia risale e la persona risulta «dentro»
## (non si disegna per strada); ci si sveglia solo di giorno e con la carica
## abbastanza piena, e allora si esce.
func _sleep_here(id: int, hour: int) -> void:
	var energy_value: float = minf(1.0, population.energy[id] + _sleep_recovery)
	population.energy[id] = energy_value
	population.indoors[id] = 1
	var day_time: bool = hour >= _night_end and hour < _night_start
	if day_time and (energy_value >= _wake_energy or energy_value >= 1.0):
		_clear_goal(id)

## Sceglie l'azione col punteggio più alto fra mangiare, raccogliere, dormire,
## stare insieme e gironzolare, e ne fissa l'obiettivo col suo percorso. Gli
## obiettivi già rivelatisi irraggiungibili oggi non si considerano; se il
## percorso scelto risulta comunque impossibile si riprova con la scelta
## successiva (`attempts_left` tiene il numero dei tentativi sotto controllo).
func _decide(id: int, tick_now: int, hour: int, night: bool,
		stream: RandomNumberGenerator, attempts_left: int = 3) -> void:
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
	var blocked_cells: PackedInt32Array = _blocked_today(id, tick_now)
	var penalty: float = _distance_penalty
	var best_score: float = -INF
	var best_action: int = LifePopulation.ACTION_NONE
	var best_x: int = -1
	var best_y: int = -1
	var best_work: Dictionary = {}
	var score: float = 0.0
	var distance: int = 0

	# Mangiare: dal magazzino se c'è scorta, altrimenti dalla pianta più vicina.
	if hunger_value < 1.0:
		var source_x: int = -1
		var source_y: int = -1
		if village.stock >= _meal_cost:
			source_x = village.warehouse_door.x
			source_y = village.warehouse_door.y
		elif _nature != null:
			var plant: int = _food_spot(id, pos_x_value, pos_y_value, tick_now)
			if plant >= 0:
				var plant_position: Vector2i = _nature.plant_position(plant)
				source_x = plant_position.x
				source_y = plant_position.y
		if source_x >= 0 and not _blocked_in(blocked_cells, source_x, source_y):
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
			and (village.stock < stock_capacity() or carried > 0):
		var job_x: int = -1
		var job_y: int = -1
		if carried > 0:
			job_x = village.warehouse_door.x
			job_y = village.warehouse_door.y
		elif _nature != null:
			var plant: int = _food_spot(id, pos_x_value, pos_y_value, tick_now)
			if plant >= 0:
				var plant_position: Vector2i = _nature.plant_position(plant)
				job_x = plant_position.x
				job_y = plant_position.y
		if job_x >= 0 and not _blocked_in(blocked_cells, job_x, job_y):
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

	# Lavorare: tagliare legna e costruire. Solo di giorno, mai per i bambini e
	# per gli anziani (età minima e massima nei dati). La scelta passa tutta da
	# `choose_work`, che può ricevere l'azione anche da un comando esterno.
	if not night:
		var work: Dictionary = choose_work(id, tick_now)
		if not work.is_empty():
			var work_score: float = float(work["score"])
			if work_score > best_score:
				best_score = work_score
				best_action = int(work["action"])
				best_x = int(work["x"])
				best_y = int(work["y"])
				best_work = work

	# Dormire: alla porta di casa, molto più appetibile di notte.
	var home_x: int = pos_x_value
	var home_y: int = pos_y_value
	var home_index: int = int(pop.house[id])
	if home_index >= 0:
		var home: Vector2i = village.house_door(home_index)
		if home.x >= 0 and _walkable(home.x, home.y):
			home_x = home.x
			home_y = home.y
	score = _sleep_weight * _logistic(1.0 - energy_value, _sleep_midpoint, _sleep_steepness)
	if night:
		score += _night_bonus
	distance = absi(pos_x_value - home_x) + absi(pos_y_value - home_y)
	score -= penalty * float(distance)
	if score > best_score and not _blocked_in(blocked_cells, home_x, home_y):
		best_score = score
		best_action = LifePopulation.ACTION_SLEEP
		best_x = home_x
		best_y = home_y

	# Stare insieme: alla piazza, soprattutto la sera, col tratto socievole.
	if age >= _child_age and village.plaza.x >= 0 \
			and not _blocked_in(blocked_cells, village.plaza.x, village.plaza.y):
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

	# Gironzolare: quello che resta da fare quando va tutto bene. Chi sta già
	# andando a zonzo continua per la sua strada invece di scegliere un posto
	# nuovo a ogni decisione.
	if _idle_score > best_score:
		if current == LifePopulation.ACTION_IDLE and int(pop.target_x[id]) >= 0:
			return
		var spot: Vector2i = _idle_target(id, pos_x_value, pos_y_value, age, stream)
		if not _blocked_in(blocked_cells, spot.x, spot.y):
			best_action = LifePopulation.ACTION_IDLE
			best_x = spot.x
			best_y = spot.y
	if best_action == LifePopulation.ACTION_NONE:
		_clear_goal(id)
		return
	if _set_goal(id, best_action, best_x, best_y):
		_begin_work(id, best_action, best_work)
		return
	_clear_goal(id)
	if attempts_left > 0:
		_decide(id, tick_now, hour, night, stream, attempts_left - 1)

## Dove gironzola chi non ha niente da fare: i bimbi piccoli vicino alla madre,
## gli altri attorno a casa. Un punto dentro un'area da evitare attiva non viene
## mai scelto: si prova la casa (se è fuori) e, in mancanza, si resta dove si è.
func _idle_target(id: int, pos_x_value: int, pos_y_value: int, age: int,
		stream: RandomNumberGenerator) -> Vector2i:
	var pop: LifePopulation = population
	var home: Vector2i = Vector2i(pos_x_value, pos_y_value)
	var home_index: int = int(pop.house[id])
	if home_index >= 0:
		var house_door: Vector2i = village.house_door(home_index)
		if house_door.x >= 0 and _walkable(house_door.x, house_door.y):
			home = house_door
	var spot: Vector2i = home
	if age < _child_age:
		var mum: int = int(pop.mother[id])
		if pop.is_alive(mum):
			spot = Vector2i(int(pop.pos_x[mum]), int(pop.pos_y[mum]))
		else:
			spot = _random_idle_spot(home, stream)
	else:
		spot = _random_idle_spot(home, stream)
	if not _walkable(spot.x, spot.y):
		spot = home if _walkable(home.x, home.y) else Vector2i(pos_x_value, pos_y_value)
	if _inside_active_area(spot.x, spot.y):
		spot = _idle_outside_areas(home, Vector2i(pos_x_value, pos_y_value))
	return spot

## Punto di ripiego del gironzolio quando il sorteggio cade dentro un'area da
## evitare: la casa (o la porta) se è fuori, altrimenti la prima vicina
## calpestabile fuori, e solo se non c'è niente si resta dove si è.
func _idle_outside_areas(home: Vector2i, here: Vector2i) -> Vector2i:
	if _walkable(home.x, home.y) and not _inside_active_area(home.x, home.y):
		return home
	for offset: Vector2i in NEIGHBOURS:
		var near: Vector2i = home + offset
		if _walkable(near.x, near.y) and not _inside_active_area(near.x, near.y):
			return near
	if _walkable(here.x, here.y) and not _inside_active_area(here.x, here.y):
		return here
	return here

## Un punto a caso attorno alla casa, entro `idle_radius` caselle.
func _random_idle_spot(home: Vector2i, stream: RandomNumberGenerator) -> Vector2i:
	var radius: int = _idle_radius
	return Vector2i(home.x + stream.randi_range(-radius, radius),
			home.y + stream.randi_range(-radius, radius))

# --- lavoro ------------------------------------------------------------------

## L'unico punto in cui si sceglie un lavoro: tagliare legna o costruire. Ci
## passano la scelta automatica (`_decide`) e il comando esterno `life_assign`,
## con l'azione come dato: nessun ramo speciale altrove.
##
## Restituisce {} se non c'è niente da fare per questa persona; altrimenti
## `action` (ACTION_CHOP o ACTION_BUILD), `x`/`y` (la casella dove andare),
## `score` (per il confronto con le altre azioni), `cell` (la casella di bosco)
## e `site` (il cantiere). Chi ha la legna in spalla ha sempre un piano a
## priorità infinita: prima si consegna.
func choose_work(id: int, tick_now: int) -> Dictionary:
	if _nature == null or not population.is_alive(id):
		return {}
	var age: int = population.age_years(id, tick_now)
	if age < _work_min_age or age > _work_max_age:
		return {}
	var x: int = int(population.pos_x[id])
	var y: int = int(population.pos_y[id])
	if int(population.carried_wood[id]) > 0:
		var site: int = int(population.job_site[id])
		if int(population.action[id]) == LifePopulation.ACTION_BUILD \
				and site >= 0 and site < village.build_count():
			var door: Vector2i = village.build_door(site)
			if door.x >= 0:
				return _work_plan(LifePopulation.ACTION_BUILD, door, INF, -1, site)
		return _work_plan(LifePopulation.ACTION_CHOP, village.warehouse_door, INF, -1, -1)
	var best: Dictionary = {}
	var best_score: float = -INF
	var penalty: float = _distance_penalty
	var industry: float = (1.0 - _trait_weight) \
			+ _trait_weight * float(population.trait_industrious[id])
	var pending: int = _wood_missing_for_sites()
	var ratio: float = clampf(float(village.wood_stock) / float(_wood_capacity), 0.0, 1.0)
	# Si taglia solo finché il magazzino non basta ai cantieri che aspettano: la
	# legna non si accumula per il gusto di farlo e chi raccoglie cibo resta al
	# suo lavoro. Con la scorta abbondante il taglio non è nemmeno una scelta.
	if _nature.wood_count() > 0 and (village.wood_stock < pending
			or village.wood_stock < _wood_per_house * 2):
		var cell: int = _wood_spot(x, y, tick_now)
		if cell >= 0:
			var position: Vector2i = _nature.wood_position(cell)
			var distance: int = absi(x - position.x) + absi(y - position.y)
			var score: float = _chop_weight \
					* (_chop_floor + (1.0 - _chop_floor) * (1.0 - ratio)) * industry \
					- penalty * float(distance)
			best = _work_plan(LifePopulation.ACTION_CHOP, position, score, cell, -1)
			best_score = score
	for site: int in range(village.build_count()):
		if int(village.build_days_left[site]) <= 0:
			continue
		var factor: float = _build_factor(id, site)
		if factor <= 0.0:
			continue
		var missing: int = village.build_wood_missing(site)
		if missing > 0 and village.wood_stock <= 0:
			continue
		var goal: Vector2i = village.build_door(site)
		if missing > 0:
			goal = village.warehouse_door
		if goal.x < 0 or not _walkable(goal.x, goal.y):
			continue
		var distance: int = absi(x - goal.x) + absi(y - goal.y)
		var score: float = _build_weight * factor * industry - penalty * float(distance)
		if score > best_score:
			best_score = score
			best = _work_plan(LifePopulation.ACTION_BUILD, goal, score, -1, site)
	return best

## Un piano di lavoro, con la stessa forma per tutte le azioni.
func _work_plan(action: int, goal: Vector2i, score: float, cell: int,
		site: int) -> Dictionary:
	return {"action": action, "x": goal.x, "y": goal.y, "score": score,
			"cell": cell, "site": site}

## Quanto vale per questa persona lavorare al cantiere `site`: 1 per i due futuri
## abitanti, un po' meno per un vicino, e solo se il villaggio sta bene (cibo non
## scarso). 0 = questa persona non ci lavora.
func _build_factor(id: int, site: int) -> float:
	if id == int(village.build_partner_a[site]) or id == int(village.build_partner_b[site]):
		return 1.0
	if _scarcity > _build_well_scarcity:
		return 0.0
	return _build_neighbour_factor

## Legna che manca a tutti i cantieri aperti.
func _wood_missing_for_sites() -> int:
	var total: int = 0
	for site: int in range(village.build_count()):
		total += village.build_wood_missing(site)
	return total

## Fissa, dopo aver scelto l'obiettivo, i dati del lavoro: la casella di bosco o
## il cantiere e quanti tick di lavoro restano da fare sul posto.
func _begin_work(id: int, action: int, plan: Dictionary) -> void:
	if plan.is_empty():
		return
	population.wood_cell[id] = int(plan.get("cell", -1))
	population.job_site[id] = int(plan.get("site", -1))
	if action == LifePopulation.ACTION_CHOP:
		population.work_left[id] = _chop_ticks
	elif action == LifePopulation.ACTION_BUILD:
		population.work_left[id] = _build_ticks

## Casella di bosco da tagliare per questa persona, ricordata per la giornata e
## messa in comune per blocco di caselle (come la pianta del cibo): una ricerca
## sola al giorno, e sempre la stessa per chi parte dallo stesso blocco.
@warning_ignore("integer_division")
func _wood_spot(x: int, y: int, tick_now: int) -> int:
	if _nature == null:
		return -1
	var day: int = _day_of(tick_now)
	if _wood_cache_day != day:
		_wood_cache.clear()
		_wood_cache_day = day
	var component: int = _component_at(x, y)
	var key: Vector2i = Vector2i((y / _food_block) * _map_size + (x / _food_block), component)
	if _wood_cache.has(key):
		var shared: int = int(_wood_cache[key])
		if _wood_cell_usable(shared):
			return shared
	var anchor: Vector2i = _block_anchor(x, y, component)
	var cell: int = _search_wood_from(anchor.x, anchor.y, component)
	_wood_cache[key] = cell
	return cell

## Vero se la casella di bosco ha legna e si può raggiungere a piedi (una casa
## costruita sopra un bosco lo nasconde, e lì non si taglia più).
func _wood_cell_usable(cell: int) -> bool:
	if _nature == null or cell < 0 or cell >= _nature.wood_count():
		return false
	if int(_nature.wood_amount[cell]) <= 0:
		return false
	var position: Vector2i = _nature.wood_position(cell)
	return _walkable(position.x, position.y)

## La casella di bosco con legna più vicina sulla stessa isola di terra: si parte
## dalla ricerca della natura e, se la casella trovata è oltre un braccio d'acqua
## o dentro un'area da evitare, si ripete con un raggio più corto.
func _search_wood_from(x: int, y: int, component: int) -> int:
	if _nature == null:
		return -1
	var radius: int = mini(_wood_search_near, _wood_search_far)
	var searched_far: bool = false
	while radius >= 0:
		var cell: int = _nature.find_nearest_wood(x, y, radius)
		if cell >= 0:
			var position: Vector2i = _nature.wood_position(cell)
			if _wood_cell_usable(cell) and _component_at(position.x, position.y) == component \
					and not _inside_active_area(position.x, position.y):
				return cell
			radius = absi(position.x - x) + absi(position.y - y) - 1
			continue
		if searched_far or radius >= _wood_search_far:
			return -1
		searched_far = true
		radius = _wood_search_far
	return -1

## Pianta di cibo ricordata dalla persona per la giornata: una ricerca sola al
## giorno invece di una a ogni decisione. Una pianta svuotata si cerca di nuovo.
## La ricerca è anche messa in comune per blocco di caselle, perché chi raccoglie
## sta negli stessi posti: così le ricerche davvero fatte sono pochissime. Si
## cerca sempre dall'ancora del blocco (la stessa per tutti quelli che ci stanno),
## così il risultato non dipende da chi chiede per primo: una scorciatoia, mai
## una scelta diversa.
@warning_ignore("integer_division")
func _food_spot(id: int, x: int, y: int, tick_now: int) -> int:
	if _nature == null:
		return -1
	var day: int = _day_of(tick_now)
	var cached: int = int(population.food_spot[id])
	if int(population.food_spot_day[id]) == day and cached >= 0 \
			and cached < _nature.plant_count() and int(_nature.plant_food[cached]) > 0 \
			and _plant_usable(cached):
		return cached
	if _food_cache_day != day:
		_food_cache.clear()
		_food_cache_day = day
	var component: int = _component_at(x, y)
	var key: Vector2i = Vector2i((y / _food_block) * _map_size + (x / _food_block), component)
	if _food_cache.has(key):
		var shared: int = int(_food_cache[key])
		if shared >= 0 and shared < _nature.plant_count() \
				and int(_nature.plant_food[shared]) > 0 \
				and _plant_usable(shared):
			population.food_spot[id] = shared
			population.food_spot_day[id] = day
			return shared
	var anchor: Vector2i = _block_anchor(x, y, component)
	var plant: int = _search_food_from(anchor.x, anchor.y, -1)
	if plant < 0:
		plant = _far_food_spot(anchor.x, anchor.y, component)
	_food_cache[key] = plant
	population.food_spot[id] = plant
	population.food_spot_day[id] = day
	return plant

## Ripiego quando vicino non c'è più cibo: la pianta con cibo più vicina che si
## può davvero raggiungere a piedi sull'isola. La ricerca costa (guarda tutte le
## piante), quindi si mette da parte per blocco e isola; se la pianta ricordata è
## stata raccolta si cerca di nuovo.
@warning_ignore("integer_division")
func _far_food_spot(x: int, y: int, component: int) -> int:
	if _nature == null:
		return -1
	var key: Vector2i = Vector2i((y / _food_block) * _map_size + (x / _food_block), component)
	if _far_food_cache.has(key):
		var far: int = int(_far_food_cache[key])
		if far < 0 or _plant_usable(far):
			return far
	var plant: int = _nearest_food_outside(x, y, _max_walk, component)
	_far_food_cache[key] = plant
	return plant

## Vero se la pianta ha ancora cibo e non sta dentro una struttura: una casa
## costruita sopra una pianta la nasconde, e quella pianta non si raccoglie più.
func _plant_usable(index: int) -> bool:
	if _nature == null or index < 0 or index >= _nature.plant_count():
		return false
	if int(_nature.plant_food[index]) <= 0:
		return false
	return _walkable(int(_nature.plant_x[index]), int(_nature.plant_y[index]))

## La prima casella calpestabile del blocco di `_food_block` caselle su cui sta
## (x, y), nella stessa isola della persona: l'ancora della ricerca del cibo,
## uguale per tutti quelli del blocco (nessun ordine di dizionario, nessun caso).
@warning_ignore("integer_division")
func _block_anchor(x: int, y: int, component: int) -> Vector2i:
	var base_x: int = (x / _food_block) * _food_block
	var base_y: int = (y / _food_block) * _food_block
	var max_x: int = mini(base_x + _food_block, _map_size)
	var max_y: int = mini(base_y + _food_block, _map_size)
	for cell_y: int in range(base_y, max_y):
		for cell_x: int in range(base_x, max_x):
			if _walkable(cell_x, cell_y) and _component_at(cell_x, cell_y) == component:
				return Vector2i(cell_x, cell_y)
	return Vector2i(x, y)

## La pianta con cibo più vicina che la persona può davvero raggiungere: si parte
## dalla ricerca della natura e, se la pianta trovata è oltre un braccio d'acqua
## (un'altra isola di terra), si ripete con un raggio più corto finché non se ne
## trova una sulla propria isola. `limit` è il raggio massimo considerato (un
## valore negativo vuol dire «quello dei dati»).
##
## Una pianta dentro un'area da evitare si prende solo se non ce n'è un'altra
## raggiungibile dentro la ricerca normale: prima si cerca la più vicina fuori
## dalle aree, e solo in mancanza si ripiega su quella dentro.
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
					and _walkable(position.x, position.y) \
					and _ground_at(position.x, position.y) >= 0 \
					and _ground_at(position.x, position.y) <= _max_walk:
				if not _inside_active_area(position.x, position.y):
					return plant
				var outside: int = _nearest_food_outside(x, y, max_radius, my_component)
				return outside if outside >= 0 else plant
			# altrove (oltre l'acqua o troppo lontano): si riprova escludendola
			radius = absi(position.x - x) + absi(position.y - y) - 1
			continue
		if searched_far or radius >= max_radius:
			return -1
		searched_far = true
		radius = max_radius
	return -1

## La pianta con cibo più vicina fuori da ogni area da evitare, entro
## `max_radius` caselle, sulla stessa isola e a portata di cammino. -1 se non ce
## n'è nessuna. A parità di distanza vince l'indice più basso, come nella
## ricerca della natura.
func _nearest_food_outside(x: int, y: int, max_radius: int, component: int) -> int:
	if _nature == null or max_radius < 0:
		return -1
	var best: int = -1
	var best_distance: int = max_radius + 1
	for plant: int in range(_nature.plant_count()):
		if int(_nature.plant_food[plant]) <= 0:
			continue
		var position: Vector2i = _nature.plant_position(plant)
		var distance: int = absi(position.x - x) + absi(position.y - y)
		if distance > max_radius or distance > best_distance:
			continue
		if best >= 0 and distance == best_distance and plant > best:
			continue
		if _component_at(position.x, position.y) != component:
			continue
		if not _walkable(position.x, position.y):
			continue
		var ground: int = _ground_at(position.x, position.y)
		if ground < 0 or ground > _max_walk:
			continue
		if _inside_active_area(position.x, position.y):
			continue
		best = plant
		best_distance = distance
	return best

## Chiude l'obiettivo: nessuna azione, nessuna destinazione, nessun cammino.
## Chi era dentro casa esce (la porta è la casella su cui sta).
func _clear_goal(id: int) -> void:
	population.action[id] = LifePopulation.ACTION_NONE
	population.target_x[id] = -1
	population.target_y[id] = -1
	population.path[id] = PackedInt32Array()
	population.path_step[id] = 0
	population.work_left[id] = 0
	population.indoors[id] = 0

## L'acqua non si calpesta, nemmeno le lingue di terra strette (vedi
## _build_navigation) e nemmeno una casella occupata da una struttura; fuori
## mappa non si va. È la funzione più chiamata del blocco: qui il controllo del
## terreno è scritto per esteso invece di passare da `_terrain_walkable`.
func _walkable(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	if int(_map.biome[cell]) == TerrainMap.BIOME_WATER:
		return false
	if _safe[cell] == 0:
		return false
	if cell < _solid.size() and _solid[cell] != 0:
		return false
	return true

## Calpestabile per il solo terreno: né acqua né lingua di terra stretta.
func _terrain_walkable(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	if int(_map.biome[cell]) == TerrainMap.BIOME_WATER:
		return false
	return _safe[cell] != 0

## Vero se la casella porta a un edificio (casa, cantiere, magazzino).
func is_structure(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	return cell < _solid.size() and _solid[cell] != 0

## Vero se la casella è una porta.
func is_door(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	return cell < _door.size() and _door[cell] != 0

## Vero se la casella è strada.
func is_road(x: int, y: int) -> bool:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	var cell: int = y * _map_size + x
	return cell < _road.size() and _road[cell] != 0

## UN passo lungo il percorso calcolato quando è stato fissato l'obiettivo: la
## persona avanza di una casella per tick e non ricalcola mai il cammino. Falso
## se il percorso è esaurito o non porta più da dove la persona sta (per esempio
## perché il terreno è cambiato sotto i suoi piedi).
@warning_ignore("integer_division")
func _follow_path(id: int) -> bool:
	var pop: LifePopulation = population
	var route: PackedInt32Array = pop.path[id]
	var step: int = int(pop.path_step[id])
	if step <= 0 or step >= route.size():
		return false
	var pos_x_value: int = int(pop.pos_x[id])
	var pos_y_value: int = int(pop.pos_y[id])
	if route[step - 1] != pos_y_value * _map_size + pos_x_value:
		return false
	var cell: int = route[step]
	var x: int = cell % _map_size
	var y: int = (cell - x) / _map_size
	var dx: int = x - pos_x_value
	var dy: int = y - pos_y_value
	if dx * dx + dy * dy != 1 or not _walkable(x, y):
		return false
	pop.pos_x[id] = x
	pop.pos_y[id] = y
	pop.path_step[id] = step + 1
	pop.indoors[id] = 0
	return true

## Fissa l'obiettivo della persona e, se serve, ne calcola il percorso una volta
## sola con AStarGrid2D. Se la destinazione è la stessa di prima e il cammino è
## ancora buono non si ricalcola niente. Falso se l'obiettivo non è raggiungibile
## a piedi: in quel caso viene ricordato per oggi, così la decisione successiva
## sceglie altro.
func _set_goal(id: int, action_id: int, x: int, y: int) -> bool:
	var pop: LifePopulation = population
	var same_place: bool = int(pop.target_x[id]) == x and int(pop.target_y[id]) == y
	pop.action[id] = action_id
	pop.target_x[id] = x
	pop.target_y[id] = y
	if same_place and _route_usable(id, x, y):
		return true
	return _plot_route(id, x, y)

## Vero se il cammino salvato porta ancora all'obiettivo passando per la casella
## dove la persona si trova adesso e il villaggio non è cambiato da quando è stato
## calcolato (una casa nuova lo invalida): allora un altro A* sarebbe sprecato.
func _route_usable(id: int, x: int, y: int) -> bool:
	var pop: LifePopulation = population
	if int(pop.route_version[id]) != structures_version:
		return false
	var route: PackedInt32Array = pop.path[id]
	var step: int = int(pop.path_step[id])
	if step <= 0 or step >= route.size():
		return false
	if route[route.size() - 1] != y * _map_size + x:
		return false
	return route[step - 1] == int(pop.pos_y[id]) * _map_size + int(pop.pos_x[id])

## Calcola il cammino dalla casella attuale all'obiettivo e lo salva per la
## persona (indici di casella, più l'indice del primo passo). Falso, con
## l'obiettivo ricordato come irraggiungibile, se non esiste un cammino.
func _plot_route(id: int, x: int, y: int) -> bool:
	var pop: LifePopulation = population
	pop.path[id] = PackedInt32Array()
	pop.path_step[id] = 0
	var from_x: int = int(pop.pos_x[id])
	var from_y: int = int(pop.pos_y[id])
	if not _in_map(from_x, from_y) or not _in_map(x, y) or _astar == null:
		_note_unreachable(id, x, y)
		return false
	if from_x == x and from_y == y:
		# Già sul posto (succede alla porta di casa o del magazzino): il cammino è
		# la casella stessa, e non serve nessuna ricerca. Senza questo caso la
		# persona si segnava l'obiettivo come irraggiungibile per tutta la giornata.
		var here: PackedInt32Array = PackedInt32Array([from_y * _map_size + from_x])
		pop.path[id] = here
		pop.path_step[id] = 1
		pop.route_version[id] = structures_version
		return true
	var points: Array[Vector2i] = _astar.get_id_path(Vector2i(from_x, from_y), Vector2i(x, y))
	path_searches += 1
	if points.is_empty():
		_note_unreachable(id, x, y)
		return false
	var route: PackedInt32Array = PackedInt32Array()
	route.resize(points.size())
	for index: int in range(points.size()):
		var point: Vector2i = points[index]
		route[index] = point.y * _map_size + point.x
	pop.path[id] = route
	pop.path_step[id] = 1
	pop.route_version[id] = structures_version
	return true

## Obiettivo irraggiungibile: si rinuncia e lo si ricorda per oggi, così la
## persona non lo sceglie di nuovo a ogni decisione (vale per magazzino, piazza,
## casa e piante). Al primo obiettivo fallito di una nuova giornata la lista
## vecchia si svuota.
func _note_unreachable(id: int, x: int, y: int) -> void:
	var pop: LifePopulation = population
	var day: int = _day_of(last_tick)
	if int(pop.blocked_day[id]) != day:
		pop.blocked[id].clear()
		pop.blocked_day[id] = day
	if not _in_map(x, y):
		return
	var cell: int = y * _map_size + x
	if not pop.blocked[id].has(cell):
		pop.blocked[id].append(cell)

## Gli obiettivi già rivelatisi irraggiungibili oggi da questa persona; vuota se
## non ne ha. Si legge una volta per decisione, così il controllo costa quasi
## niente quando non c'è niente di bloccato.
func _blocked_today(id: int, tick_now: int) -> PackedInt32Array:
	var pop: LifePopulation = population
	if int(pop.blocked_day[id]) != _day_of(tick_now):
		return PackedInt32Array()
	return pop.blocked[id]

## Vero se la casella è fra gli obiettivi già falliti oggi.
func _blocked_in(blocked_cells: PackedInt32Array, x: int, y: int) -> bool:
	if blocked_cells.is_empty():
		return false
	if x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return false
	return blocked_cells.has(y * _map_size + x)

## Vero se la casella sta dentro la mappa.
func _in_map(x: int, y: int) -> bool:
	return _map != null and x >= 0 and y >= 0 and x < _map_size and y < _map_size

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

## Cantieri: il cantiere avanza di un giorno di lavoro solo se la legna che gli
## serve è arrivata e qualcuno ci ha lavorato oggi (`build_work` conta i tick di
## lavoro del giorno). A zero nasce la casa (con il tipo, la direzione e la porta
## già scelti al cantiere) e la coppia che aspettava ci si trasferisce. La strada
## dalla porta alla piazza si traccia qui.
func _daily_construction(world: World, tick_now: int) -> void:
	var index: int = 0
	while index < village.build_count():
		var stocked: bool = village.build_wood_missing(index) <= 0
		var worked: bool = int(village.build_work[index]) >= _build_work_per_day
		village.build_work[index] = 0
		if stocked and worked:
			village.build_days_left[index] = maxi(0,
					int(village.build_days_left[index]) - 1)
		if int(village.build_days_left[index]) > 0:
			index += 1
			continue
		var x: int = int(village.build_x[index])
		var y: int = int(village.build_y[index])
		var first: int = int(village.build_partner_a[index])
		var second: int = int(village.build_partner_b[index])
		var helper: int = int(village.build_helper[index])
		var reserved: int = int(village.build_house_index[index])
		var door: Vector2i = village.build_door(index)
		var house: int = village.add_house(x, y, village.build_type[index],
				int(village.build_dir[index]), door.x, door.y)
		village.remove_build(index)
		_trace_road(door)
		for person: int in range(population.count()):
			if population.alive[person] == 0:
				continue
			if int(population.house[person]) == reserved or person == first or person == second:
				population.house[person] = house
		world.events.add(tick_now, EVENT_HOUSE_BUILT, first, {
			"x": x,
			"y": y,
			"house": house,
			"partner": second,
			"helper": helper,
		})

## Coppie: una volta al giorno gli adulti liberi possono unirsi a un coetaneo
## libero di sesso diverso, mai a un parente stretto. Se non c'è una casa libera
## se ne costruisce una vicino alla piazza e, nell'attesa, la coppia resta dove
## sta (con i genitori).
func _daily_couples(world: World, tick_now: int, stream: RandomNumberGenerator) -> void:
	var count: int = population.count()
	var occupied_houses: Dictionary = _occupied_houses()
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
		_couple_up(world, id, candidate, tick_now, occupied_houses)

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
		occupied_houses: Dictionary) -> void:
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
		# Il villaggio cresce: se l'anello vicino alla piazza è pieno si cerca più
		# lontano (10, 20, 40 caselle), sempre senza caso. Così le coppie trovano
		# terra anche dopo l'anno 30 e le case nuove seguono le strade.
		var place: Dictionary = _find_house_spot(village.plaza, _house_min_distance,
				_house_max_distance)
		var reach: int = _house_max_distance
		while place.is_empty() and reach < _house_max_distance * 4:
			reach *= 2
			place = _find_house_spot(village.plaza, reach >> 1, reach)
		if not place.is_empty():
			var spot: Vector2i = Vector2i(int(place["x"]), int(place["y"]))
			var door: Vector2i = Vector2i(int(place["door_x"]), int(place["door_y"]))
			var site: int = village.start_build(spot.x, spot.y, _house_build_days,
					first, second, str(place["type"]), int(place["direction"]),
					door.x, door.y, _wood_per_house)
			# Il cantiere prenota subito l'ingombro della casa: nessuno ci passa
			# sopra mentre i muratori lavorano.
			_apply_structure(village.build_cells(site), door)
			data["building"] = true
			data["x"] = spot.x
			data["y"] = spot.y
		else:
			house_spot_failures += 1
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
	var home: Vector2i = village.house_door(home_index)
	if home.x < 0 or not _walkable(home.x, home.y):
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
	# Per le nascite conta la scorta «normale», quella della capienza base: il
	# magazzino più grande serve a passare l'inverno, ma non deve far esplodere
	# le nascite (era il modo in cui il villaggio moriva di fame dopo il boom).
	var stock: int = mini(village.stock, _stock_capacity)
	var needed: float = maxf(1.0, float(alive_today) * _daily_need)
	var days: float = float(stock) / needed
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

## Il magazzino sta vicino alla piazza, sulla prima casella di prato libera con
## una porta libera accanto. La sua porta esiste come quella delle case: si entra
## da lì, non dalla casella del magazzino.
func _place_warehouse() -> void:
	var settings: Dictionary = section("village")
	var place: Dictionary = _find_structure_spot(village.plaza,
			int(settings["warehouse_min_distance"]),
			int(settings["warehouse_max_distance"]), 1)
	if place.is_empty():
		village.warehouse = village.plaza
		village.warehouse_door = village.plaza
		return
	village.warehouse = Vector2i(int(place["x"]), int(place["y"]))
	village.warehouse_door = Vector2i(int(place["door_x"]), int(place["door_y"]))
	var cells: Array[Vector2i] = [village.warehouse]
	_apply_structure(cells, village.warehouse_door)

## Crea le coppie iniziali con i loro figli e una casa per coppia attorno alla
## piazza. Ogni casa ha il suo tipo, la sua direzione e la sua porta; tutti
## nascono sulla porta di casa. I numeri vengono dal JSON.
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
	for pair: int in range(pairs):
		var place: Dictionary = _find_house_spot(village.plaza,
				int(settings["house_min_distance"]), int(settings["house_max_distance"]))
		if place.is_empty():
			push_error("LifeSystem: niente posto per la casa della coppia %d" % pair)
			break
		var spot: Vector2i = Vector2i(int(place["x"]), int(place["y"]))
		var door: Vector2i = Vector2i(int(place["door_x"]), int(place["door_y"]))
		# L'ultima coppia è la più giovane: la sua casa è ancora un cantiere. Così
		# il villaggio nasce con del lavoro da fare (si vede subito chi costruisce)
		# e la casa arriva quando la legna e le giornate di lavoro sono finite.
		var waiting: bool = pair == pairs - 1
		var house: int = -1
		var site: int = -1
		if waiting:
			site = village.start_build(spot.x, spot.y, _house_build_days, -1, -1,
					str(place["type"]), int(place["direction"]), door.x, door.y,
					_wood_per_house, village.house_count())
			_apply_structure(village.build_cells(site), door)
			# La coppia aspetta la sua casa: la casa è già «sua» (la prenota il
			# cantiere) e quando sarà finita prende il suo indice vero.
			house = village.house_count()
		else:
			house = village.add_house(spot.x, spot.y, str(place["type"]),
					int(place["direction"]), door.x, door.y)
			_apply_structure(village.house_cells(house), door)
		var man_years: int = stream.randi_range(adult_min, adult_max)
		var woman_years: int = stream.randi_range(adult_min, adult_max)
		var man_birth: int = tick_now - _days_to_ticks(_age_days(stream, man_years))
		var woman_birth: int = tick_now - _days_to_ticks(_age_days(stream, woman_years))
		var man: int = population.add_person(
				names.first_name(stream, false), names.surname(stream),
				LifePopulation.SEX_MALE, man_birth, -1, -1, house,
				door.x, door.y,
				_initial_need(stream), _initial_need(stream), _initial_need(stream),
				stream.randf(), stream.randf(), stream.randf())
		var woman: int = population.add_person(
				names.first_name(stream, true), names.surname(stream),
				LifePopulation.SEX_FEMALE, woman_birth, -1, -1, house,
				door.x, door.y,
				_initial_need(stream), _initial_need(stream), _initial_need(stream),
				stream.randf(), stream.randf(), stream.randf())
		population.partner[man] = woman
		population.partner[woman] = man
		_couples_formed += 1
		if site >= 0:
			# Il cantiere sa chi lo aspetta: quando è finito ci entrano loro.
			village.build_partner_a[site] = man
			village.build_partner_b[site] = woman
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
					woman, man, house, door.x, door.y,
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

# ------------------------------------------------------------ posto e ingombro

## Il tipo di casa di una casella: sempre lo stesso per la stessa casella, senza
## caso (così un caricamento ritrova la stessa casa).
func _house_type_for(x: int, y: int) -> String:
	if _type_names.is_empty():
		return ""
	return _type_names[LifeVillage.cell_hash(x, y, HASH_HOUSE_TYPE) % _type_names.size()]

## Cerca il posto per una casa del tipo che tocca alla casella: anelli attorno
## alla piazza dal più vicino al più lontano, e per ogni casella prima la
## direzione con la porta rivolta alla piazza. {} se non c'è posto.
func _find_house_spot(center: Vector2i, min_distance: int, max_distance: int) -> Dictionary:
	var spot: Dictionary = {}
	for distance: int in range(maxi(1, min_distance), max_distance + 1):
		for offset_y: int in range(-distance, distance + 1):
			var offset_x: int = distance - absi(offset_y)
			if offset_x == 0:
				spot = _house_spot_at(Vector2i(center.x, center.y + offset_y))
				if not spot.is_empty():
					return spot
				continue
			spot = _house_spot_at(Vector2i(center.x - offset_x, center.y + offset_y))
			if not spot.is_empty():
				return spot
			spot = _house_spot_at(Vector2i(center.x + offset_x, center.y + offset_y))
			if not spot.is_empty():
				return spot
	return {}

## La casa che può stare con origine in `cell`: prova il tipo della casella e,
## se è lunga e non entra, un tipo di una casella. {} se non ci sta.
func _house_spot_at(cell: Vector2i) -> Dictionary:
	var type_name: String = _house_type_for(cell.x, cell.y)
	var fallback: String = village.type_with_cells(1)
	var tries: PackedStringArray = PackedStringArray([type_name])
	if village.type_cells_of(type_name) > 1 and not fallback.is_empty() and fallback != type_name:
		tries.append(fallback)
	for attempt: String in tries:
		var spot: Dictionary = _structure_spot_at(cell, village.type_cells_of(attempt),
				attempt)
		if not spot.is_empty():
			return spot
	return {}

## Cerca il posto per una struttura di `cells` caselle (senza tipo: il magazzino)
## attorno alla piazza.
func _find_structure_spot(center: Vector2i, min_distance: int, max_distance: int,
		cells: int) -> Dictionary:
	var spot: Dictionary = {}
	for distance: int in range(maxi(1, min_distance), max_distance + 1):
		for offset_y: int in range(-distance, distance + 1):
			var offset_x: int = distance - absi(offset_y)
			if offset_x == 0:
				spot = _structure_spot_at(
						Vector2i(center.x, center.y + offset_y), cells, "")
				if not spot.is_empty():
					return spot
				continue
			spot = _structure_spot_at(Vector2i(center.x - offset_x, center.y + offset_y),
					cells, "")
			if not spot.is_empty():
				return spot
			spot = _structure_spot_at(Vector2i(center.x + offset_x, center.y + offset_y),
					cells, "")
			if not spot.is_empty():
				return spot
	return {}

## La struttura con origine in `cell`, se ci sta: prima con la porta verso +x,
## poi verso +y (o viceversa, secondo il lato da cui arriva la piazza).
func _structure_spot_at(cell: Vector2i, cells: int, type_name: String) -> Dictionary:
	for direction: int in _door_order(cell):
		var footprint: Array[Vector2i] = LifeVillage.footprint(cell, cells, direction)
		var door: Vector2i = LifeVillage.door_of(cell, cells, direction)
		if _spot_ok(footprint, door):
			return {
				"x": cell.x,
				"y": cell.y,
				"type": type_name,
				"direction": direction,
				"door_x": door.x,
				"door_y": door.y,
			}
	return {}

## Le due direzioni in cui provare una struttura: prima quella che gira la porta
## verso la piazza. Deterministico (nessun ordine di dizionario, nessun caso).
func _door_order(cell: Vector2i) -> PackedInt32Array:
	var to_plaza: Vector2i = village.plaza - cell
	if to_plaza.x >= to_plaza.y:
		return PackedInt32Array([LifeVillage.DIR_SOUTH, LifeVillage.DIR_EAST])
	return PackedInt32Array([LifeVillage.DIR_EAST, LifeVillage.DIR_SOUTH])

## Vero se la struttura può stare lì: ingombro su prato libero, porta libera e
## calpestabile, una casella di rispetto dalle altre strutture e il passaggio
## del villaggio non chiuso.
func _spot_ok(cells: Array[Vector2i], door: Vector2i) -> bool:
	if _map == null or cells.is_empty():
		return false
	if not _in_map(door.x, door.y) or not _terrain_walkable(door.x, door.y):
		return false
	if _taken_at(door.x, door.y) != 0:
		return false
	for cell: Vector2i in cells:
		if not _in_map(cell.x, cell.y):
			return false
		if int(_map.get_biome(cell.x, cell.y)) != TerrainMap.BIOME_GRASS:
			return false
		if not _terrain_walkable(cell.x, cell.y):
			return false
		if _is_plaza(cell.x, cell.y):
			return false
		if _taken_at(cell.x, cell.y) != 0:
			return false
		if int(_road_at(cell.x, cell.y)) != 0:
			return false
		if _neighbour_structure(cell.x, cell.y):
			return false
	# La porta deve restare libera: nessuna struttura a ridosso, così fra una casa
	# e l'altra resta una casella di passaggio sul lato della porta (due porte
	# possono invece dare sullo stesso vicolo).
	for offset: Vector2i in NEIGHBOURS:
		var near: Vector2i = door + offset
		if cells.has(near):
			continue
		if _solid_at(near.x, near.y) != 0:
			return false
	return _connections_ok(cells, door)

## Vero se una casella o una delle sue vicine entro `_house_gap` è già occupata
## da una struttura (le porte no: due case possono affacciarsi sullo stesso
## passaggio).
func _neighbour_structure(x: int, y: int) -> bool:
	for distance: int in range(1, _house_gap + 1):
		for offset_y: int in range(-distance, distance + 1):
			var offset_x: int = distance - absi(offset_y)
			if _solid_at(x + offset_x, y + offset_y) != 0:
				return true
			if offset_x != 0 and _solid_at(x - offset_x, y + offset_y) != 0:
				return true
	return false

func _taken_at(x: int, y: int) -> int:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return 0
	var cell: int = y * _map_size + x
	if cell >= _taken.size():
		return 0
	return int(_taken[cell])

func _road_at(x: int, y: int) -> int:
	if _map == null or x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return 0
	var cell: int = y * _map_size + x
	if cell >= _road.size():
		return 0
	return int(_road[cell])

## Vero se la casella sta sul lastricato della piazza.
func _is_plaza(x: int, y: int) -> bool:
	return absi(x - village.plaza.x) <= _plaza_radius \
			and absi(y - village.plaza.y) <= _plaza_radius

## Vero se, messa la struttura lì, tutte le porte e la piazza restano
## raggiungibili a piedi: una visita in ampiezza locale attorno al villaggio
## (non su tutta la mappa), con le caselle della struttura nuova già solide.
func _connections_ok(cells: Array[Vector2i], door: Vector2i) -> bool:
	var plaza: Vector2i = village.plaza
	if not _terrain_walkable(plaza.x, plaza.y):
		return false
	var min_x: int = mini(plaza.x, door.x)
	var min_y: int = mini(plaza.y, door.y)
	var max_x: int = maxi(plaza.x, door.x)
	var max_y: int = maxi(plaza.y, door.y)
	for cell: Vector2i in cells:
		min_x = mini(min_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_x = maxi(max_x, cell.x)
		max_y = maxi(max_y, cell.y)
	for index: int in range(village.house_count()):
		var house_door: Vector2i = village.house_door(index)
		min_x = mini(min_x, house_door.x)
		min_y = mini(min_y, house_door.y)
		max_x = maxi(max_x, house_door.x)
		max_y = maxi(max_y, house_door.y)
	for index: int in range(village.build_count()):
		var site_door: Vector2i = village.build_door(index)
		min_x = mini(min_x, site_door.x)
		min_y = mini(min_y, site_door.y)
		max_x = maxi(max_x, site_door.x)
		max_y = maxi(max_y, site_door.y)
	if village.warehouse_door.x >= 0:
		min_x = mini(min_x, village.warehouse_door.x)
		min_y = mini(min_y, village.warehouse_door.y)
		max_x = maxi(max_x, village.warehouse_door.x)
		max_y = maxi(max_y, village.warehouse_door.y)
	min_x = maxi(0, min_x - CONNECTION_MARGIN)
	min_y = maxi(0, min_y - CONNECTION_MARGIN)
	max_x = mini(_map_size - 1, max_x + CONNECTION_MARGIN)
	max_y = mini(_map_size - 1, max_y + CONNECTION_MARGIN)
	var width: int = max_x - min_x + 1
	var height: int = max_y - min_y + 1
	if width <= 0 or height <= 0:
		return false
	_visit_mark += 1
	if _visit_mark >= 0x3fffffff:
		_visit.fill(0)
		_visit_mark = 1
	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(width * height)
	var head: int = 0
	var tail: int = 0
	var start: int = (plaza.y - min_y) * width + (plaza.x - min_x)
	_visit[start] = _visit_mark
	queue[tail] = start
	tail += 1
	while head < tail:
		var index: int = queue[head]
		head += 1
		var x: int = index % width + min_x
		var y: int = (index - (index % width)) / width + min_y
		for offset: Vector2i in NEIGHBOURS:
			var next_x: int = x + offset.x
			var next_y: int = y + offset.y
			if next_x < min_x or next_y < min_y or next_x > max_x or next_y > max_y:
				continue
			var next_x_rel: int = next_x - min_x
			var next: int = (next_y - min_y) * width + next_x_rel
			if _visit[next] == _visit_mark:
				continue
			if not _terrain_walkable(next_x, next_y):
				continue
			if _solid_at(next_x, next_y) != 0:
				continue
			if cells.has(Vector2i(next_x, next_y)):
				continue
			_visit[next] = _visit_mark
			queue[tail] = next
			tail += 1
	if _visit[_visit_index(plaza.x, plaza.y, min_x, min_y, width)] != _visit_mark:
		return false
	if _visit[_visit_index(door.x, door.y, min_x, min_y, width)] != _visit_mark:
		return false
	for index: int in range(village.house_count()):
		var house_door: Vector2i = village.house_door(index)
		if not _reachable_in_visit(house_door, min_x, min_y, width, max_x, max_y):
			return false
	for index: int in range(village.build_count()):
		var site_door: Vector2i = village.build_door(index)
		if not _reachable_in_visit(site_door, min_x, min_y, width, max_x, max_y):
			return false
	if village.warehouse_door.x >= 0 \
			and not _reachable_in_visit(village.warehouse_door, min_x, min_y, width,
					max_x, max_y):
		return false
	# Il villaggio non si chiude: dalla piazza si deve ancora uscire verso la
	# campagna (una casella calpestabile sul bordo della visita). Senza questo
	# controllo una casa nuova sull'ultimo passaggio affamerebbe il villaggio.
	var border_cells: int = 0
	var exit: bool = false
	for x: int in range(min_x, max_x + 1):
		for y: int in range(min_y, max_y + 1):
			if x != min_x and x != max_x and y != min_y and y != max_y:
				continue
			if not _terrain_walkable(x, y):
				continue
			border_cells += 1
			if _visit[_visit_index(x, y, min_x, min_y, width)] == _visit_mark:
				exit = true
	if border_cells > 0 and not exit:
		return false
	return true

func _reachable_in_visit(cell: Vector2i, min_x: int, min_y: int, width: int,
		max_x: int, max_y: int) -> bool:
	if cell.x < min_x or cell.y < min_y or cell.x > max_x or cell.y > max_y:
		return false
	return _visit[_visit_index(cell.x, cell.y, min_x, min_y, width)] == _visit_mark

## Indice della casella nella tabella di visita della visita in ampiezza.
static func _visit_index(x: int, y: int, min_x: int, min_y: int, width: int) -> int:
	return (y - min_y) * width + (x - min_x)

func _solid_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= _map_size or y >= _map_size:
		return 0
	var cell: int = y * _map_size + x
	if cell >= _solid.size():
		return 0
	return int(_solid[cell])

## Segna subito solida una struttura nuova (e la sua porta) nella navigazione e
## sposta sulla porta chi si trovasse sulle sue caselle.
func _apply_structure(cells: Array[Vector2i], door: Vector2i) -> void:
	for cell: Vector2i in cells:
		if not _in_map(cell.x, cell.y):
			continue
		var index: int = cell.y * _map_size + cell.x
		if index < _solid.size():
			_solid[index] = 1
		if index < _taken.size():
			_taken[index] = 1
		if _astar != null:
			_astar.set_point_solid(cell, true)
	if _in_map(door.x, door.y):
		var door_index: int = door.y * _map_size + door.x
		if door_index < _door.size():
			_door[door_index] = 1
		if door_index < _taken.size():
			_taken[door_index] = 1
	structures_version += 1
	_displace_people(cells, door)

## Chi sta su una casella diventata solida va sulla porta della struttura.
func _displace_people(cells: Array[Vector2i], door: Vector2i) -> void:
	if cells.is_empty():
		return
	for id: int in range(population.count()):
		if population.alive[id] == 0:
			continue
		if not cells.has(Vector2i(int(population.pos_x[id]), int(population.pos_y[id]))):
			continue
		population.pos_x[id] = door.x
		population.pos_y[id] = door.y
		_clear_goal(id)

# --- strade ------------------------------------------------------------------

## Traccia (una volta sola con l'A*) la strada dalla porta alla piazza e la segna
## come strada: le caselle strada costano meno, così la gente le preferisce.
func _trace_road(door: Vector2i) -> void:
	if _astar == null or not _in_map(door.x, door.y):
		return
	if not _walkable(door.x, door.y):
		return
	var points: Array[Vector2i] = _astar.get_id_path(door, village.plaza)
	path_searches += 1
	if points.is_empty():
		return
	for point: Vector2i in points:
		if point == door or _is_plaza(point.x, point.y):
			continue
		_add_road_cell(point)

## Segna una casella come strada (una volta sola).
func _add_road_cell(cell: Vector2i) -> void:
	if not _in_map(cell.x, cell.y):
		return
	var index: int = cell.y * _map_size + cell.x
	if index >= _road.size() or _road[index] != 0:
		return
	if _solid[index] != 0:
		return
	_road[index] = 1
	village.add_road(cell.x, cell.y)
	if _astar != null:
		_astar.set_point_weight_scale(cell, _road_weight)

## Le strade di tutto il villaggio: una per ogni porta, nell'ordine delle case
## (poi il magazzino). Le strade già tracciate attirano quelle nuove, quindi le
## vie si uniscono invece di moltiplicarsi.
func _trace_all_roads() -> void:
	for index: int in range(village.house_count()):
		_trace_road(village.house_door(index))
	for index: int in range(village.build_count()):
		_trace_road(village.build_door(index))
	if village.warehouse_door.x >= 0:
		_trace_road(village.warehouse_door)

# ------------------------------------------------------------ mondo e parametri

## Ricava dal mondo i blocchi da leggere e la mappa. Chiamato quando serve, così
## dopo un caricamento il blocco si riaggancia da solo.
func _ensure_bindings(world: World) -> void:
	if _map != null:
		return
	_bind_world(world)
	_build_ground_field()
	_ensure_village()

func _bind_world(world: World) -> void:
	_terrain = world.get_system(TerrainSystem.SYSTEM_NAME) as TerrainSystem
	_nature = world.get_system(NatureSystem.SYSTEM_NAME) as NatureSystem
	_map = _terrain.map if _terrain != null else null
	_map_size = _map.size if _map != null else 0
	_build_navigation()
	# La mappa appena letta è già quella buona: gli eventi passati non contano.
	_nav_event_id = world.events.count()

## Dopo un caricamento: un salvataggio vecchio (senza porte, tipi e strade) le
## ritrova qui, in modo deterministico (tipo dalla casella, porta libera,
## strade una volta sola). Con il dato già nel salvataggio non tocca niente.
func _ensure_village() -> void:
	if _map == null:
		return
	# Cantieri di un salvataggio vecchio: la legna che serve la decidono i dati.
	for index: int in range(village.build_count()):
		if int(village.build_wood_need[index]) <= 0 and _wood_per_house > 0:
			village.build_wood_need[index] = _wood_per_house
	# Prima i tipi e le direzioni (che decidono l'ingombro), poi le porte: una
	# casa lunga ritrovata non deve coprire la porta di un'altra.
	var claimed: Dictionary = {}
	var changed: bool = false
	for index: int in range(village.house_count()):
		if _ensure_house_type(index, claimed):
			changed = true
	for index: int in range(village.build_count()):
		if _ensure_build_type(index, claimed):
			changed = true
	if changed:
		_build_structure_field()
	var doors_changed: bool = false
	if village.warehouse.x >= 0 and not _door_usable(village.warehouse_door):
		village.warehouse_door = _fallback_door(village.warehouse, 1)
		_mark_door(village.warehouse_door)
		doors_changed = true
	for index: int in range(village.house_count()):
		var door: Vector2i = village.house_door(index)
		if not _door_usable(door):
			door = _fallback_door(village.house_position(index),
					village.type_cells_of(village.house_type[index]))
			village.house_door_x[index] = door.x
			village.house_door_y[index] = door.y
			_mark_door(door)
			doors_changed = true
	for index: int in range(village.build_count()):
		var site_door: Vector2i = village.build_door(index)
		if not _door_usable(site_door):
			site_door = _fallback_door(Vector2i(int(village.build_x[index]),
					int(village.build_y[index])),
					village.type_cells_of(village.build_type[index]))
			village.build_door_x[index] = site_door.x
			village.build_door_y[index] = site_door.y
			_mark_door(site_door)
			doors_changed = true
	if doors_changed:
		_build_structure_field()
		_build_astar()
		structures_version += 1
	var has_structures: bool = village.house_count() > 0 or village.build_count() > 0 \
			or village.warehouse.x >= 0
	if has_structures and village.road_count() == 0:
		_trace_all_roads()

## Segna una porta nelle tabelle di navigazione (per non assegnarla due volte).
func _mark_door(door: Vector2i) -> void:
	if not _in_map(door.x, door.y):
		return
	var index: int = door.y * _map_size + door.x
	if index < _door.size():
		_door[index] = 1
	if index < _taken.size():
		_taken[index] = 1

## Vero se la porta è dentro la mappa e calpestabile.
func _door_usable(door: Vector2i) -> bool:
	if not _in_map(door.x, door.y):
		return false
	if _solid_at(door.x, door.y) != 0:
		return false
	return _terrain_walkable(door.x, door.y)

## Ritrova tipo e direzione della casa `index` di un salvataggio vecchio (la
## porta arriva dopo, quando tutti gli ingombri sono noti).
func _ensure_house_type(index: int, claimed: Dictionary) -> bool:
	if not village.house_type[index].is_empty():
		return false
	var position: Vector2i = village.house_position(index)
	var type_name: String = _house_type_for(position.x, position.y)
	var direction: int = LifeVillage.DIR_EAST
	if village.type_cells_of(type_name) > 1:
		var usable: int = _long_direction(position, village.type_cells_of(type_name), claimed)
		if usable >= 0:
			direction = usable
		else:
			type_name = village.type_with_cells(1)
			direction = LifeVillage.DIR_EAST
	village.house_type[index] = type_name
	village.house_dir[index] = direction
	for cell: Vector2i in LifeVillage.footprint(position,
			village.type_cells_of(type_name), direction):
		claimed[cell] = true
	return true

## Lo stesso per il cantiere `index`.
func _ensure_build_type(index: int, claimed: Dictionary) -> bool:
	if not village.build_type[index].is_empty():
		return false
	var position: Vector2i = Vector2i(int(village.build_x[index]), int(village.build_y[index]))
	var type_name: String = _house_type_for(position.x, position.y)
	var direction: int = LifeVillage.DIR_EAST
	if village.type_cells_of(type_name) > 1:
		var usable: int = _long_direction(position, village.type_cells_of(type_name), claimed)
		if usable >= 0:
			direction = usable
		else:
			type_name = village.type_with_cells(1)
			direction = LifeVillage.DIR_EAST
	village.build_type[index] = type_name
	village.build_dir[index] = direction
	for cell: Vector2i in LifeVillage.footprint(position,
			village.type_cells_of(type_name), direction):
		claimed[cell] = true
	return true

## La direzione in cui una casa lunga `cells` caselle entra davvero (la coda
## dell'ingombro è libera e non l'ha già presa un'altra casa ritrovata); -1 se
## non entra da nessuno dei due lati.
func _long_direction(position: Vector2i, cells: int, claimed: Dictionary) -> int:
	for direction: int in _door_order(position):
		var footprint: Array[Vector2i] = LifeVillage.footprint(position, cells, direction)
		var ok: bool = true
		for index: int in range(1, footprint.size()):
			var cell: Vector2i = footprint[index]
			if claimed.has(cell):
				ok = false
				break
			if not _in_map(cell.x, cell.y) or not _terrain_walkable(cell.x, cell.y):
				ok = false
				break
			if int(_map.get_biome(cell.x, cell.y)) != TerrainMap.BIOME_GRASS:
				ok = false
				break
			if _solid_at(cell.x, cell.y) != 0:
				ok = false
				break
		if ok:
			return direction
	return -1

## La porta di ripiego di una struttura già piantata: la prima casella libera e
## calpestabile fra le due direzioni usabili (prima quella verso la piazza).
func _fallback_door(cell: Vector2i, cells: int) -> Vector2i:
	var first: Vector2i = Vector2i(-1, -1)
	for direction: int in _door_order(cell):
		var door: Vector2i = LifeVillage.door_of(cell, cells, direction)
		if not _door_usable(door):
			continue
		if first.x < 0:
			first = door
		if _taken_at(door.x, door.y) == 0:
			return door
	if first.x >= 0:
		return first
	# Ripiego: qualunque casella libera accanto all'ingombro (un salvataggio
	# vecchio può avere le case così strette che il lato della porta è occupato).
	for footprint_cell: Vector2i in LifeVillage.footprint(cell, cells, LifeVillage.DIR_EAST):
		for offset: Vector2i in NEIGHBOURS:
			var near: Vector2i = footprint_cell + offset
			if not _door_usable(near):
				continue
			if _taken_at(near.x, near.y) == 0:
				return near
			if first.x < 0:
				first = near
	return first

## Il terreno cambia solo se un comando lo tocca: gli eventi lo dicono. Si
## leggono solo i nuovi (gli id crescono di uno, vedi EventLog.add), così il
## controllo costa una ricerca nel registro per tick e non una scansione intera.
func _follow_terrain_changes(world: World) -> void:
	var changed: bool = false
	var seen: int = _nav_event_id
	while true:
		var event: Dictionary = world.events.get_event(seen + 1)
		if event.is_empty():
			break
		seen += 1
		var type: String = str(event["type"])
		if type == TerrainSystem.EVENT_CHANGED or type == TerrainSystem.EVENT_GENERATED:
			changed = true
	_nav_event_id = seen
	if not changed:
		return
	_build_navigation()
	_build_ground_field()

## Costruisce la mappa di navigazione leggendo i biomi: una casella è
## calpestabile se non è acqua e non è una lingua di terra stretta (acqua su due
## lati su quattro). Le lingue strette restano escluse perché sono passerelle di
## una casella che il villaggio non usa: così resta una sola isola di terra
## compatta e il cammino non passa mai su un istmo. Poi divide la terra
## calpestabile in isole collegate, così nessuno cerca cibo oltre un braccio
## d'acqua, segna solide le caselle delle strutture e prepara la griglia A* con
## cui si calcolano i percorsi (le strade costano meno).
@warning_ignore("integer_division")
func _build_navigation() -> void:
	var total: int = _map_size * _map_size
	_safe = PackedByteArray()
	_safe.resize(total)
	_component = PackedInt32Array()
	_component.resize(total)
	_component.fill(-1)
	_visit = PackedInt32Array()
	_visit.resize(total)
	_visit.fill(0)
	_visit_mark = 0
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
	_build_structure_field()
	_build_astar()

## Rilegge dal villaggio le caselle solide (strutture), le porte e le strade.
## Si ricava sempre dal dato salvato, quindi è idempotente: la chiama la
## navigazione e la chiama chi mette una struttura nuova.
func _build_structure_field() -> void:
	var total: int = _map_size * _map_size
	_solid = PackedByteArray()
	_solid.resize(total)
	_door = PackedByteArray()
	_door.resize(total)
	_road = PackedByteArray()
	_road.resize(total)
	_taken = PackedByteArray()
	_taken.resize(total)
	if _map == null:
		return
	if village.warehouse.x >= 0:
		var warehouse_cells: Array[Vector2i] = [village.warehouse]
		_mark_structure(warehouse_cells, village.warehouse_door)
	for index: int in range(village.house_count()):
		_mark_structure(village.house_cells(index), village.house_door(index))
	for index: int in range(village.build_count()):
		_mark_structure(village.build_cells(index), village.build_door(index))
	for index: int in range(village.road_count()):
		var cell: Vector2i = village.road_at(index)
		if _in_map(cell.x, cell.y):
			_road[cell.y * _map_size + cell.x] = 1

## Segna dentro le tabelle di navigazione (senza toccare il villaggio) le
## caselle di una struttura e la sua porta.
func _mark_structure(cells: Array[Vector2i], door: Vector2i) -> void:
	for cell: Vector2i in cells:
		if not _in_map(cell.x, cell.y):
			continue
		var index: int = cell.y * _map_size + cell.x
		_solid[index] = 1
		_taken[index] = 1
	if _in_map(door.x, door.y):
		var door_index: int = door.y * _map_size + door.x
		_door[door_index] = 1
		_taken[door_index] = 1

## Prepara la griglia di ricerca del cammino: la regione è la mappa intera, il
## movimento è a quattro direzioni (mai in diagonale, che taglierebbe gli angoli
## dell'acqua) e ogni casella non calpestabile o occupata da una struttura è
## solida; le caselle strada costano meno, così il cammino le sceglie.
## `update()` va chiamata una volta sola, prima di marcare le caselle solide.
func _build_astar() -> void:
	_astar = AStarGrid2D.new()
	if _map == null or _map_size <= 0:
		return
	_astar.region = Rect2i(0, 0, _map_size, _map_size)
	_astar.cell_size = Vector2(1.0, 1.0)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.update()
	for y: int in range(_map_size):
		for x: int in range(_map_size):
			var cell: int = y * _map_size + x
			if not _walkable(x, y):
				_astar.set_point_solid(Vector2i(x, y), true)
			elif _road[cell] != 0:
				_astar.set_point_weight_scale(Vector2i(x, y), _road_weight)
			else:
				_astar.set_point_weight_scale(Vector2i(x, y), _ground_weight)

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
	var work: Dictionary = section("work")
	_work_min_age = int(work["min_age"])
	_work_max_age = int(work["max_age"])
	_chop_weight = float(work["chop_weight"])
	_build_weight = float(work["build_weight"])
	_build_neighbour_factor = float(work["build_neighbour_factor"])
	_build_well_scarcity = float(work["build_well_scarcity"])
	_chop_floor = clampf(float(work["chop_floor"]), 0.0, 1.0)
	_wood_carry = maxi(1, int(work["wood_carry"]))
	_chop_per_tick = maxi(1, int(work["chop_per_tick"]))
	_chop_ticks = maxi(1, int(work["chop_ticks"]))
	_build_carry = maxi(1, int(work["build_carry"]))
	_build_ticks = maxi(1, int(work["build_ticks"]))
	_wood_capacity = maxi(1, int(work["wood_stock_capacity"]))
	_wood_per_house = maxi(0, int(work["wood_per_house"]))
	_build_work_per_day = maxi(1, int(work["build_work_per_day"]))
	_wood_search_near = maxi(0, int(work["search_near_radius"]))
	_wood_search_far = maxi(_wood_search_near, int(work["search_far_radius"]))
	var settings: Dictionary = section("village")
	_stock_capacity = int(settings["stock_capacity"])
	_stock_capacity_per_house = maxi(0, int(settings.get("stock_capacity_per_house", 0)))
	_house_min_distance = int(settings["house_min_distance"])
	_house_max_distance = int(settings["house_max_distance"])
	_house_build_days = int(settings["house_build_days"])
	_narrow_strip_sides = int(settings["narrow_strip_closed_sides"])
	_plaza_radius = maxi(0, int(settings["plaza_radius"]))
	_house_gap = maxi(1, int(settings["house_gap"]))
	_road_weight = clampf(float(settings["road_weight"]), 1.0, 8.0)
	_ground_weight = maxf(_road_weight, float(settings.get("ground_weight", 1.6)))
	_bind_house_types(settings)
	population.start_health = _health_initial

## Copia la tabella dei tipi di casa nei campi caldi e nel villaggio (che ne ha
## bisogno per calcolare ingombro e porta di ogni casa).
func _bind_house_types(settings: Dictionary) -> void:
	_type_names = PackedStringArray()
	_type_cells = PackedInt32Array()
	var types: Variant = settings.get("house_types", [])
	if types is Array:
		for entry: Variant in types:
			if not (entry is Dictionary):
				continue
			var data: Dictionary = entry
			var type_name: String = str(data.get("name", ""))
			if type_name.is_empty():
				continue
			_type_names.append(type_name)
			_type_cells.append(maxi(1, int(data.get("cells", 1))))
	village.type_names = _type_names.duplicate()
	village.type_cells = _type_cells.duplicate()
