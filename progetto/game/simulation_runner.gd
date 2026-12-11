# SPDX-License-Identifier: AGPL-3.0-or-later
class_name SimulationRunner
extends Node
## Fa girare il mondo: crea `World` col seme scelto, aggiunge il terreno e
## genera la mappa; poi in `_process` esegue i tick dovuti alla velocità
## scelta, con un tetto di lavoro per fotogramma.
##
## 1x = un tick al secondo reale. Se una velocità alta non sta nel budget, i
## tick in più vengono scartati (niente valanga: il ritardo non si accumula) e
## la velocità davvero ottenuta si mostra nella media mobile `real_speed`.
##
## Sta fuori da `sim/`: è il «motore» della scena, non una regola del mondo.

signal world_replaced

## Seme del mondo predefinito (quello delle prove e delle foto).
const DEFAULT_SEED: int = 12345
## Ora in cui comincia un mondo: 08:00 del primo giorno, così chi apre il gioco
## vede subito l'isola in pieno giorno (e la notte si guarda con --hour).
const START_HOUR: int = 8
## Velocità ammesse, in tick al secondo reale (0 = pausa).
const SPEEDS: PackedInt32Array = [0, 1, 10, 100, 1000]
## Velocità con cui il mondo comincia e riparte premendo «▶»: 1x, mai in pausa.
const START_SPEED: int = 1
## Velocità della pausa.
const SPEED_PAUSED: int = 0
## Quanto tempo al massimo si passa a far girare il mondo in un fotogramma.
const FRAME_BUDGET_USEC: int = 8000
## Peso della media mobile della velocità reale (0 = ferma, 1 = salta subito).
const REAL_SPEED_SMOOTHING: float = 0.2

## Seme con cui è costruito il mondo attuale.
var world_seed: int = DEFAULT_SEED
## Velocità scelta: tick al secondo reale.
var speed: int = START_SPEED
## Limite di lavoro per fotogramma, in microsecondi (i test lo abbassano).
var frame_budget_usec: int = FRAME_BUDGET_USEC
## Il mondo in corso e i suoi blocchi terreno, natura, vita, persona, social e
## credenze.
var world: World = null
var terrain: TerrainSystem = null
var nature: NatureSystem = null
var life: LifeSystem = null
var persona: PersonaSystem = null
var social: SocialSystem = null
var belief: BeliefSystem = null
## Tick eseguiti e tick scartati nell'ultimo fotogramma.
var ticks_last_frame: int = 0
var discarded_ticks_last_frame: int = 0
## Velocità davvero ottenuta (tick al secondo, media mobile).
var real_speed: float = 0.0

## Frazione di tick non ancora eseguita (meno di uno).
var _tick_remainder: float = 0.0

func _ready() -> void:
	new_world(world_seed)

## Rifà il mondo da capo col seme dato: mondo nuovo, terreno rigenerato e
## segnale per chi disegna. L'orologio riparte dalle 08:00 del primo giorno.
func new_world(seed_value: int) -> void:
	world_seed = seed_value
	world = World.new(seed_value)
	world.clock.tick = START_HOUR * WorldClock.TICKS_PER_HOUR
	terrain = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	nature = NatureSystem.new()
	world.add_system(nature)
	nature.generate(world)
	life = LifeSystem.new()
	world.add_system(life)
	life.generate(world)
	# Dopo la vita: legge gli eventi delle nascite e guarda le persone già create.
	persona = PersonaSystem.new()
	world.add_system(persona)
	# Dopo vita e persona: legge nascite, coppie e tratti per i rapporti.
	social = SocialSystem.new()
	world.add_system(social)
	# Dopo la vita: legge gli eventi dei poteri e guarda le persone già create.
	belief = BeliefSystem.new()
	world.add_system(belief)
	_tick_remainder = 0.0
	ticks_last_frame = 0
	discarded_ticks_last_frame = 0
	real_speed = 0.0
	world_replaced.emit()

## Vero se `value` è una delle velocità ammesse.
static func is_valid_speed(value: int) -> bool:
	return SPEEDS.has(value)

## Cambia velocità; un valore non ammesso viene ignorato.
func set_speed(value: int) -> void:
	if is_valid_speed(value):
		speed = value

## Esegue **un solo** tick se il mondo è fermo (in pausa) e lascia tutto com'è se
## sta già girando. Serve ai poteri divini: un comando messo in coda col mondo
## fermo aspetterebbe la ripresa, e chi preme «Ferisci» non vedrebbe niente. Un
## tick è esattamente quello che sarebbe successo col tempo che va avanti di
## dieci minuti di gioco: stessa regola, nessun caso speciale nella simulazione.
## Restituisce vero se il tick è stato eseguito.
func step_once_if_stopped() -> bool:
	if world == null or speed > 0:
		return false
	world.step()
	return true

## Esegue i tick dovuti a `delta` secondi di gioco reale. Restituisce quanti ne
## ha eseguiti davvero (gli altri sono stati scartati per il budget).
func run_frame(delta: float) -> int:
	ticks_last_frame = 0
	discarded_ticks_last_frame = 0
	if world == null:
		return 0
	if speed <= 0:
		_tick_remainder = 0.0
		_update_real_speed(0, delta)
		return 0
	_tick_remainder += maxf(delta, 0.0) * float(speed)
	var wanted: int = int(floor(_tick_remainder))
	_tick_remainder -= float(wanted)
	if wanted <= 0:
		_update_real_speed(0, delta)
		return 0
	var started: int = Time.get_ticks_usec()
	var executed: int = 0
	while executed < wanted:
		world.step()
		executed += 1
		if Time.get_ticks_usec() - started >= frame_budget_usec:
			break
	ticks_last_frame = executed
	discarded_ticks_last_frame = wanted - executed
	_update_real_speed(executed, delta)
	return executed

func _process(delta: float) -> void:
	run_frame(delta)

func _update_real_speed(executed: int, delta: float) -> void:
	var instant: float = 0.0
	if delta > 0.0:
		instant = float(executed) / delta
	real_speed += (instant - real_speed) * REAL_SPEED_SMOOTHING
