# SPDX-License-Identifier: AGPL-3.0-or-later
class_name BeliefSystem
extends SimSystem
## Blocco «credenze»: chi vede un miracolo se lo ricorda, lo racconta in piazza e
## lo dimentica quando non resta più nessuno vivo a ricordarlo.
##
## A ogni tick legge solo gli eventi NUOVI del mondo (`EventLog.since_id`, e
## ricorda l'ultimo id già visto) e guarda soltanto i tipi elencati in
## `event_kinds`: per ognuno i dati dicono se è un dono («gift») o una punizione
## («punishment»). Un potere nuovo si aggiunge con una riga nei dati, mai con
## una riga di codice.
##
## Per ogni evento divino: il luogo è la posizione del colpito (letta con
## `LifeSystem.person_info`), i testimoni sono le persone vive entro
## `witness_radius` caselle (`LifeSystem.people_within`) e il colpito, se è vivo,
## è sempre un testimone. Ogni testimone riceve un ricordo di forza
## `initial_strength` e fonte «seen»; il miracolo prende una sola riga nella
## tabella dei miracoli, con quanti l'hanno visto. Oltre
## `max_memories_per_person` ricordi si toglie il più debole e, a parità, il più
## vecchio. Ogni evento esaminato lascia nel registro un `miracle_witnessed`.
##
## Fede e paura verso il giocatore crescono con ogni ricordo nuovo (dono →
## fede, punizione → paura) di `*_gain` volte la forza del ricordo, con tetto
## 1,0, e calano di `*_decay_per_day` a ogni nuova giornata (mai sotto zero).
##
## Una volta per ora di gioco (`tick % WorldClock.TICKS_PER_HOUR == 0`) chi sta
## socializzando (`LifeSystem.socializing_ids`) racconta, con probabilità
## `tell_chance`, il suo ricordo più forte che l'ascoltatore più vicino entro
## `talk_radius` non ha, se quel ricordo vale almeno `min_strength_to_tell`:
## l'ascoltatore riceve lo stesso evento, tipo e luogo con forza ridotta da
## `story_factor` e fonte «heard». I racconti non scrivono niente nel registro.
##
## A ogni nuova giornata i ricordi sbiadiscono di `memory_decay_per_day` e
## spariscono sotto `forget_below`; i ricordi delle persone morte si tolgono
## (i morti non raccontano). Quando nessun vivo ricorda più un miracolo, il
## registro riceve un `miracle_forgotten`, una volta sola.
##
## Ogni nuova giornata, dopo l'oblio, i ricordi che restano disegnano i luoghi:
## attorno al posto di un miracolo si sommano le forze dei ricordi dei vivi
## (distanza di Manhattan entro `place_radius`). Se i doni pesano almeno
## `place_threshold` con `place_min_miracles` miracoli diversi e battono le
## punizioni, nasce un luogo sacro; lo stesso vale per le punizioni (luogo
## maledetto). Il centro è il miracolo che ha dato il peso più alto (a parità
## l'id evento minore). Un luogo svanisce quando il suo peso scende sotto
## `place_threshold * place_fade_ratio`.
##
## Un luogo maledetto manda alla vita il comando `life_avoid_area` (alla nascita
## e alla fine), così la gente lo evita un po'. I luoghi stanno in tabelle
## compatte, una riga per luogo, con id crescenti da 1.
##
## Ricordi, fede, paura, miracoli e luoghi stanno in tabelle parallele compatte
## (Packed*Array): una voce per ricordo, per persona, per miracolo o per luogo,
## mai un oggetto per voce. Il blocco «vita» è letto solo dalle sue funzioni
## pubbliche (`alive_ids`, `person_info`, `people_within`, `socializing_ids`).
## Deterministico: l'unica casualità è il flusso «belief» del mondo, sempre
## usato nello stesso ordine.

const DEFAULT_PARAMS_PATH: String = "res://data/belief.json"
## Nome del sistema, unico modo con cui gli altri blocchi lo trovano. È anche il
## nome del flusso casuale: il seme deriva dal seme del mondo e dal nome.
const SYSTEM_NAME: String = "belief"

## Evento che il registro riceve per ogni evento divino esaminato: `subject` è
## l'id dell'evento divino, `data` porta quanti l'hanno visto e di che tipo era.
const EVENT_MIRACLE_WITNESSED: String = "miracle_witnessed"
## Evento che il registro riceve quando nessun vivo ricorda più un miracolo:
## `subject` è l'id dell'evento divino, `data` porta quanti l'avevano visto e
## quanti giorni sono passati dal miracolo.
const EVENT_MIRACLE_FORGOTTEN: String = "miracle_forgotten"
## Evento che il registro riceve alla nascita di un luogo: `subject` è l'id del
## luogo, `data` porta tipo («sacred» o «cursed»), x e y.
const EVENT_PLACE_BORN: String = "place_born"
## Evento che il registro riceve quando un luogo svanisce: come `place_born` più
## i giorni di vita del luogo.
const EVENT_PLACE_FADED: String = "place_faded"

## Fonti di un ricordo: preso di persona oppure sentito raccontare.
const SOURCE_SEEN: String = "seen"
const SOURCE_HEARD: String = "heard"
## I due tipi di miracolo che i dati possono assegnare a un evento.
const KIND_GIFT: String = "gift"
const KIND_PUNISHMENT: String = "punishment"
## I due tipi di luogo: dai doni nasce un luogo sacro, dalle punizioni uno
## maledetto (che la vita impara a evitare).
const KIND_SACRED: String = "sacred"
const KIND_CURSED: String = "cursed"
## Tick di un miracolo non ancora dimenticato (nei dati salvati: «non c'è»).
const NOT_FORGOTTEN: int = -1
## Tick in cui un luogo è svanito (`-1` finché è vivo).
const NOT_FADED: int = -1

## Valori predefiniti, identici a `data/belief.json`: servono se il file manca, è
## rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"witness_radius": 6,
	"initial_strength": 1.0,
	"max_memories_per_person": 8,
	"faith_gain": 0.3,
	"fear_gain": 0.3,
	"faith_decay_per_day": 0.002,
	"fear_decay_per_day": 0.003,
	"talk_radius": 2,
	"tell_chance": 0.5,
	"min_strength_to_tell": 0.2,
	"story_factor": 0.6,
	"memory_decay_per_day": 0.004,
	"forget_below": 0.1,
	"place_radius": 4,
	"place_threshold": 12.0,
	"place_min_miracles": 2,
	"place_fade_ratio": 0.4,
	"event_kinds": {
		"divine_heal": KIND_GIFT,
		"divine_harm": KIND_PUNISHMENT,
		"divine_kill": KIND_PUNISHMENT,
	},
}

## Parametri del blocco (da JSON, completati con i predefiniti).
var params: Dictionary = {}

## Ricordi in tabelle parallele: una voce per ricordo, nello stesso ordine.
var _memory_person: PackedInt32Array = PackedInt32Array()
var _memory_event: PackedInt32Array = PackedInt32Array()
var _memory_kind: PackedStringArray = PackedStringArray()
var _memory_tick: PackedInt32Array = PackedInt32Array()
var _memory_x: PackedInt32Array = PackedInt32Array()
var _memory_y: PackedInt32Array = PackedInt32Array()
var _memory_strength: PackedFloat32Array = PackedFloat32Array()
var _memory_source: PackedStringArray = PackedStringArray()
## Fede e paura verso il giocatore: una voce per id persona, allungate quando
## una persona riceve il primo ricordo (chi non ha mai visto niente vale zero).
var _faith: PackedFloat32Array = PackedFloat32Array()
var _fear: PackedFloat32Array = PackedFloat32Array()
## Miracoli incontrati: una riga per evento divino, mai una per testimone. La
## riga resta anche quando il miracolo è dimenticato, con il tick dell'oblio.
var _miracle_event: PackedInt32Array = PackedInt32Array()
var _miracle_kind: PackedStringArray = PackedStringArray()
var _miracle_tick: PackedInt32Array = PackedInt32Array()
var _miracle_x: PackedInt32Array = PackedInt32Array()
var _miracle_y: PackedInt32Array = PackedInt32Array()
var _miracle_witnesses: PackedInt32Array = PackedInt32Array()
var _miracle_forgotten_tick: PackedInt32Array = PackedInt32Array()
## Luoghi nati dai ricordi: una riga per luogo (anche svanito, così l'id non si
## riusa e l'evento di fine si annota una volta sola).
var _place_id: PackedInt32Array = PackedInt32Array()
var _place_kind: PackedStringArray = PackedStringArray()
var _place_x: PackedInt32Array = PackedInt32Array()
var _place_y: PackedInt32Array = PackedInt32Array()
var _place_born_tick: PackedInt32Array = PackedInt32Array()
var _place_faded_tick: PackedInt32Array = PackedInt32Array()
## Ultimo id di evento del mondo già esaminato (0 = nessuno): è lo stato che
## permette di leggere a ogni tick i soli eventi nuovi.
var _last_event_id: int = 0

## Parametri caldi, copiati dal dizionario per non cercarli a ogni evento.
var _witness_radius: int = 0
var _initial_strength: float = 0.0
var _max_memories: int = 0
var _faith_gain: float = 0.0
var _fear_gain: float = 0.0
var _faith_decay: float = 0.0
var _fear_decay: float = 0.0
var _talk_radius: int = 0
var _tell_chance: float = 0.0
var _min_strength_to_tell: float = 0.0
var _story_factor: float = 0.0
var _memory_decay: float = 0.0
var _forget_below: float = 0.0
var _place_radius: int = 0
var _place_threshold: float = 0.0
var _place_min_miracles: int = 0
var _place_fade_ratio: float = 0.0
## Tipo di evento del mondo -> «gift» / «punishment».
var _kinds: Dictionary = {}

## Blocco «vita» lettore dei vivi (agganciato a ogni tick, non si salva).
var _life: LifeSystem = null

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Un tick: legge i soli eventi nuovi, poi (una volta per ora di gioco) fa
## raccontare chi sta socializzando e, a ogni nuova giornata, fa sbiadire i
## ricordi e registra i miracoli dimenticati. Gli eventi che questo blocco
## scrive (`miracle_witnessed`, `miracle_forgotten`) non rientrano nella
## lettura, così non si rileggono all'infinito.
func tick(world: World) -> void:
	_life = world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem
	if _life == null:
		# Senza il blocco «vita» non c'è nessuno da far testimone né da far
		# parlare: si scavalca il registro, invece di riesaminarlo a ogni tick.
		_last_event_id = world.events.last_id()
		return
	_read_new_events(world)
	if world.clock.tick % WorldClock.TICKS_PER_HOUR == 0:
		_tell_stories(world)
	if world.clock.is_new_day():
		_daily_pass(world)

# ---------------------------------------------------------------- API pubblica

## Ricordi di una persona, dal più vecchio al più recente (copie staccate). Ogni
## voce ha `event_id`, `kind`, `tick`, `x`, `y`, `strength` e `source` («seen» o
## «heard»); un id che non esiste dà un elenco vuoto.
func memories_of(person_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in range(_memory_person.size()):
		if _memory_person[index] != person_id:
			continue
		result.append({
			"event_id": int(_memory_event[index]),
			"kind": _memory_kind[index],
			"tick": int(_memory_tick[index]),
			"x": int(_memory_x[index]),
			"y": int(_memory_y[index]),
			"strength": float(_memory_strength[index]),
			"source": _memory_source[index],
		})
	return result

## Quante persone hanno VISTO un evento divino: i racconti non contano, e il
## numero resta anche quando i ricordi sono stati buttati fuori dal tetto o
## dimenticati. 0 se il miracolo non è mai stato incontrato.
func witness_count(event_id: int) -> int:
	var index: int = _miracle_index(event_id)
	if index < 0:
		return 0
	return int(_miracle_witnesses[index])

## Quante persone VIVE ricordano ancora un evento divino, visto o sentito dire:
## un morto, o chi ha perso il ricordo, non conta. Se il blocco «vita» non è
## ancora agganciato (nessun tick fatto) i morti non si distinguono e si contano
## tutti quelli che hanno il ricordo: erano vivi quando l'hanno preso.
func remembering_count(event_id: int) -> int:
	var holders: Dictionary = {}
	for index: int in range(_memory_person.size()):
		if _memory_event[index] != event_id:
			continue
		var person: int = int(_memory_person[index])
		if holders.has(person):
			continue
		if not _is_alive(person):
			continue
		holders[person] = true
	return holders.size()

## Scheda di un miracolo: `event_id` (dell'evento divino), `kind`, `tick`, `x`,
## `y`, `witnesses` (quanti l'hanno visto), `remembering` (quanti vivi lo
## ricordano oggi), `forgotten` e `forgotten_tick` (-1 finché è ricordato).
## Un evento mai incontrato dà un dizionario vuoto.
func miracle_info(event_id: int) -> Dictionary:
	var index: int = _miracle_index(event_id)
	if index < 0:
		return {}
	return _miracle_row(index)

## Tutti i miracoli incontrati, in ordine di tick (a parità, in ordine di
## annotazione). Ogni voce è quella di `miracle_info`.
func miracles() -> Array[Dictionary]:
	var order: Array[int] = []
	for index: int in range(_miracle_event.size()):
		order.append(index)
	order.sort_custom(_miracle_before)
	var result: Array[Dictionary] = []
	for index: int in order:
		result.append(_miracle_row(index))
	return result

## I luoghi vivi, in ordine di id. Ogni voce ha `id`, `kind` («sacred» o
## «cursed»), `x`, `y`, `weight` (il peso dei ricordi vivi attorno al centro
## oggi) e `born_tick`.
func places() -> Array[Dictionary]:
	var alive: Dictionary = _alive_set()
	var order: Array[int] = []
	for index: int in range(_place_id.size()):
		if int(_place_faded_tick[index]) == NOT_FADED:
			order.append(index)
	order.sort_custom(_place_before)
	var result: Array[Dictionary] = []
	for index: int in order:
		result.append(_place_row(index, alive))
	return result

## Il luogo vivo che copre la casella (distanza di Manhattan entro
## `place_radius`), in ordine di id; {} se non ce n'è nessuno.
func place_at(x: int, y: int) -> Dictionary:
	var alive: Dictionary = _alive_set()
	for index: int in range(_place_id.size()):
		if int(_place_faded_tick[index]) != NOT_FADED:
			continue
		if absi(x - int(_place_x[index])) + absi(y - int(_place_y[index])) <= _place_radius:
			return _place_row(index, alive)
	return {}

## Fede di una persona verso il giocatore, 0..1. Un id mai incontrato vale 0.
func faith_of(person_id: int) -> float:
	if person_id < 0 or person_id >= _faith.size():
		return 0.0
	return float(_faith[person_id])

## Paura di una persona verso il giocatore, 0..1. Un id mai incontrato vale 0.
func fear_of(person_id: int) -> float:
	if person_id < 0 or person_id >= _fear.size():
		return 0.0
	return float(_fear[person_id])

## L'umore del villaggio: `faith` e `fear` medi fra i vivi, `believers` = quanti
## vivi hanno almeno un ricordo. Senza vivi (o senza il blocco «vita») tutto a
## zero.
func village_mood() -> Dictionary:
	if _life == null:
		return {"faith": 0.0, "fear": 0.0, "believers": 0}
	var alive: PackedInt32Array = _life.alive_ids()
	if alive.is_empty():
		return {"faith": 0.0, "fear": 0.0, "believers": 0}
	var holders: Dictionary = {}
	for index: int in range(_memory_person.size()):
		holders[int(_memory_person[index])] = true
	var faith_total: float = 0.0
	var fear_total: float = 0.0
	var believers: int = 0
	for person: int in alive:
		faith_total += faith_of(person)
		fear_total += fear_of(person)
		if holders.has(person):
			believers += 1
	var total: float = float(alive.size())
	return {"faith": faith_total / total, "fear": fear_total / total, "believers": believers}

## Stato completo del blocco: ultimo id di evento visto, ricordi, fede, paura e
## miracoli (una riga per miracolo).
func to_dict() -> Dictionary:
	return {
		"last_event_id": _last_event_id,
		"memories": {
			"person": _memory_person.duplicate(),
			"event": _memory_event.duplicate(),
			"kind": _memory_kind.duplicate(),
			"tick": _memory_tick.duplicate(),
			"x": _memory_x.duplicate(),
			"y": _memory_y.duplicate(),
			"strength": _memory_strength.duplicate(),
			"source": _memory_source.duplicate(),
		},
		"faith": _faith.duplicate(),
		"fear": _fear.duplicate(),
		"miracles": {
			"event": _miracle_event.duplicate(),
			"kind": _miracle_kind.duplicate(),
			"tick": _miracle_tick.duplicate(),
			"x": _miracle_x.duplicate(),
			"y": _miracle_y.duplicate(),
			"witnesses": _miracle_witnesses.duplicate(),
			"forgotten_tick": _miracle_forgotten_tick.duplicate(),
		},
		"places": {
			"id": _place_id.duplicate(),
			"kind": _place_kind.duplicate(),
			"x": _place_x.duplicate(),
			"y": _place_y.duplicate(),
			"born_tick": _place_born_tick.duplicate(),
			"faded_tick": _place_faded_tick.duplicate(),
		},
	}

## Ripristina lo stato. Un salvataggio vecchio (senza fede, paura e miracoli)
## si carica lo stesso: quelle tabelle restano vuote e si riempiono strada
## facendo.
func from_dict(d: Dictionary) -> void:
	_last_event_id = int(d.get("last_event_id", 0))
	var memories: Dictionary = _section(d, "memories")
	_memory_person = _int_table(memories.get("person", null))
	_memory_event = _int_table(memories.get("event", null))
	_memory_kind = _text_table(memories.get("kind", null))
	_memory_tick = _int_table(memories.get("tick", null))
	_memory_x = _int_table(memories.get("x", null))
	_memory_y = _int_table(memories.get("y", null))
	_memory_strength = _float_table(memories.get("strength", null))
	_memory_source = _text_table(memories.get("source", null))
	_align_memories()
	_faith = _float_table(d.get("faith", null))
	_fear = _float_table(d.get("fear", null))
	var miracles: Dictionary = _section(d, "miracles")
	_miracle_event = _int_table(miracles.get("event", null))
	var total: int = _miracle_event.size()
	_miracle_kind = _fit_text(_text_table(miracles.get("kind", null)), total, "")
	_miracle_tick = _fit_int(_int_table(miracles.get("tick", null)), total, 0)
	_miracle_x = _fit_int(_int_table(miracles.get("x", null)), total, 0)
	_miracle_y = _fit_int(_int_table(miracles.get("y", null)), total, 0)
	_miracle_witnesses = _fit_int(_int_table(miracles.get("witnesses", null)), total, 0)
	_miracle_forgotten_tick = _fit_int(
			_int_table(miracles.get("forgotten_tick", null)), total, NOT_FORGOTTEN)
	var places: Dictionary = _section(d, "places")
	_place_id = _int_table(places.get("id", null))
	var place_total: int = _place_id.size()
	_place_kind = _fit_text(_text_table(places.get("kind", null)), place_total, "")
	_place_x = _fit_int(_int_table(places.get("x", null)), place_total, 0)
	_place_y = _fit_int(_int_table(places.get("y", null)), place_total, 0)
	_place_born_tick = _fit_int(_int_table(places.get("born_tick", null)), place_total, 0)
	_place_faded_tick = _fit_int(
			_int_table(places.get("faded_tick", null)), place_total, NOT_FADED)

# ------------------------------------------------------------ eventi e ricordi

## Legge i soli eventi nuovi del registro e li esamina. Gli eventi che questo
## blocco scrive restano fuori dal conteggio, così non si rileggono all'infinito.
func _read_new_events(world: World) -> void:
	var fresh: Array[Dictionary] = world.events.since_id(_last_event_id)
	if fresh.is_empty():
		return
	for event: Dictionary in fresh:
		_process_event(world, event)
	_last_event_id = world.events.last_id()

## Esamina un evento del mondo: se il suo tipo è nei dati, i vivi attorno al
## colpito ricevono un ricordo e il registro prende un `miracle_witnessed`.
func _process_event(world: World, event: Dictionary) -> void:
	var type: String = str(event.get("type", ""))
	if not _kinds.has(type):
		return
	var kind: String = str(_kinds[type])
	var subject: int = int(event.get("subject", -1))
	var info: Dictionary = _life.person_info(subject)
	if info.is_empty():
		return
	var x: int = int(info["x"])
	var y: int = int(info["y"])
	var witnesses: PackedInt32Array = _life.people_within(x, y, _witness_radius)
	if bool(info["alive"]) and not witnesses.has(subject):
		witnesses.append(subject)
		witnesses.sort()
	var event_id: int = int(event.get("id", 0))
	var event_tick: int = int(event.get("tick", 0))
	_add_miracle(event_id, kind, event_tick, x, y, witnesses.size())
	for person: int in witnesses:
		_add_memory(person, event_id, kind, event_tick, x, y, _initial_strength, SOURCE_SEEN)
	world.events.add(event_tick, EVENT_MIRACLE_WITNESSED, event_id, {
		"witnesses": witnesses.size(),
		"kind": kind,
	})

## Aggiunge il miracolo alla sua tabella (una riga per evento divino), se non
## c'è già.
func _add_miracle(event_id: int, kind: String, tick: int, x: int, y: int, witnesses: int) -> void:
	if _miracle_index(event_id) >= 0:
		return
	_miracle_event.append(event_id)
	_miracle_kind.append(kind)
	_miracle_tick.append(tick)
	_miracle_x.append(x)
	_miracle_y.append(y)
	_miracle_witnesses.append(witnesses)
	_miracle_forgotten_tick.append(NOT_FORGOTTEN)

## Indice della riga di un miracolo, -1 se non c'è.
func _miracle_index(event_id: int) -> int:
	for index: int in range(_miracle_event.size()):
		if _miracle_event[index] == event_id:
			return index
	return -1

## Riga di un miracolo pronta da leggere (quella di `miracle_info`).
func _miracle_row(index: int) -> Dictionary:
	var event_id: int = int(_miracle_event[index])
	return {
		"event_id": event_id,
		"kind": _miracle_kind[index],
		"tick": int(_miracle_tick[index]),
		"x": int(_miracle_x[index]),
		"y": int(_miracle_y[index]),
		"witnesses": int(_miracle_witnesses[index]),
		"remembering": remembering_count(event_id),
		"forgotten": int(_miracle_forgotten_tick[index]) != NOT_FORGOTTEN,
		"forgotten_tick": int(_miracle_forgotten_tick[index]),
	}

## Ordine di `miracles`: prima il tick minore, a parità l'ordine di
## annotazione.
func _miracle_before(a: int, b: int) -> bool:
	if int(_miracle_tick[a]) != int(_miracle_tick[b]):
		return int(_miracle_tick[a]) < int(_miracle_tick[b])
	return a < b

## Aggiunge un ricordo di forza e fonte date, tenendo il tetto per persona:
## prima si fa spazio togliendo il ricordo più debole (a parità il più vecchio).
## Con tetto zero non si ricorda niente e non si muovono fede e paura. Un
## ricordo nuovo muove anche la fede (dono) o la paura (punizione) di
## `*_gain` volte la sua forza.
func _add_memory(person: int, event_id: int, kind: String, tick: int, x: int, y: int,
		strength: float, source: String) -> void:
	if _max_memories <= 0:
		return
	while _count_memories(person) >= _max_memories:
		var weakest: int = _weakest_memory(person)
		if weakest < 0:
			break
		_remove_memory_at(weakest)
	_memory_person.append(person)
	_memory_event.append(event_id)
	_memory_kind.append(kind)
	_memory_tick.append(tick)
	_memory_x.append(x)
	_memory_y.append(y)
	_memory_strength.append(strength)
	_memory_source.append(source)
	_add_feeling(person, kind, strength)

## Fede e paura crescono col ricordo nuovo, con tetto 1,0.
func _add_feeling(person: int, kind: String, strength: float) -> void:
	_ensure_feeling_room(person)
	if kind == KIND_GIFT:
		_faith[person] = minf(1.0, _faith[person] + _faith_gain * strength)
	elif kind == KIND_PUNISHMENT:
		_fear[person] = minf(1.0, _fear[person] + _fear_gain * strength)

## Porta le tabelle di fede e paura fino all'id della persona (le voci nuove
## valgono zero).
func _ensure_feeling_room(person: int) -> void:
	if person < 0:
		return
	var needed: int = person + 1
	if _faith.size() < needed:
		_faith.resize(needed)
	if _fear.size() < needed:
		_fear.resize(needed)

## Quanti ricordi ha una persona.
func _count_memories(person: int) -> int:
	var total: int = 0
	for index: int in range(_memory_person.size()):
		if _memory_person[index] == person:
			total += 1
	return total

## Indice del ricordo più debole di una persona; a parità di forza il più vecchio
## (tick minore) e, se anche il tick è lo stesso, il primo in tabella.
func _weakest_memory(person: int) -> int:
	var found: int = -1
	for index: int in range(_memory_person.size()):
		if _memory_person[index] != person:
			continue
		if found < 0:
			found = index
			continue
		var strength: float = _memory_strength[index]
		var best: float = _memory_strength[found]
		if strength < best:
			found = index
		elif strength == best and int(_memory_tick[index]) < int(_memory_tick[found]):
			found = index
	return found

## Toglie un ricordo da tutte le tabelle.
func _remove_memory_at(index: int) -> void:
	_memory_person.remove_at(index)
	_memory_event.remove_at(index)
	_memory_kind.remove_at(index)
	_memory_tick.remove_at(index)
	_memory_x.remove_at(index)
	_memory_y.remove_at(index)
	_memory_strength.remove_at(index)
	_memory_source.remove_at(index)

## Vero se la persona è viva. Senza il blocco «vita» agganciato i morti non si
## distinguono: chi ha un ricordo era vivo quando l'ha preso.
func _is_alive(person: int) -> bool:
	if _life == null:
		return true
	return bool(_life.person_info(person).get("alive", false))

# ------------------------------------------------------------------- racconti

## Una volta per ora: chi sta socializzando racconta a chi gli sta vicino. Per
## ogni narratore, in ordine di id, si cerca l'ascoltatore (l'altra persona
## della lista entro `talk_radius`, la più vicina, a parità l'id minore), poi si
## tira il dado di `tell_chance`; se va bene l'ascoltatore riceve il ricordo più
## forte del narratore che non ha ancora, con forza ridotta da `story_factor`.
## Chi ha appena ascoltato può a sua volta raccontare nella stessa ora (il
## racconto corre di bocca in bocca), sempre nello stesso ordine di id: quello
## che succede dipende solo dallo stato e dal seme, mai dal caso di sistema.
func _tell_stories(world: World) -> void:
	var talkers: PackedInt32Array = _life.socializing_ids()
	if talkers.size() < 2:
		return
	var position_of: Dictionary = {}
	for person: int in talkers:
		var info: Dictionary = _life.person_info(person)
		if info.is_empty():
			continue
		position_of[person] = Vector2i(int(info["x"]), int(info["y"]))
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	var tick_now: int = world.clock.tick
	for narrator: int in talkers:
		if not position_of.has(narrator):
			continue
		var listener: int = _listener_of(talkers, narrator, position_of)
		if listener < 0:
			continue
		if stream.randf() >= _tell_chance:
			continue
		var index: int = _strongest_memory_not_held(narrator, listener)
		if index < 0:
			continue
		var strength: float = float(_memory_strength[index])
		if strength < _min_strength_to_tell:
			continue
		_add_memory(listener, int(_memory_event[index]), _memory_kind[index], tick_now,
				int(_memory_x[index]), int(_memory_y[index]), strength * _story_factor,
				SOURCE_HEARD)

## L'ascoltatore di un narratore: l'altra persona della lista entro
## `talk_radius` caselle (Manhattan), la più vicina, a parità l'id minore. -1 se
## non c'è nessuno.
func _listener_of(talkers: PackedInt32Array, narrator: int,
		position_of: Dictionary) -> int:
	var here: Vector2i = position_of[narrator]
	var best: int = -1
	var best_distance: int = _talk_radius + 1
	for other: int in talkers:
		if other == narrator or not position_of.has(other):
			continue
		var there: Vector2i = position_of[other]
		var distance: int = absi(there.x - here.x) + absi(there.y - here.y)
		if distance <= _talk_radius and distance < best_distance:
			best = other
			best_distance = distance
	return best

## Indice del ricordo più forte del narratore che l'ascoltatore non ha; a parità
## di forza il primo in tabella (il più vecchio). -1 se non ce n'è nessuno.
func _strongest_memory_not_held(narrator: int, listener: int) -> int:
	var held: Dictionary = {}
	for index: int in range(_memory_person.size()):
		if _memory_person[index] == listener:
			held[int(_memory_event[index])] = true
	var found: int = -1
	for index: int in range(_memory_person.size()):
		if _memory_person[index] != narrator:
			continue
		if held.has(int(_memory_event[index])):
			continue
		if found < 0 or _memory_strength[index] > _memory_strength[found]:
			found = index
	return found

# ---------------------------------------------------------------------- oblio

## A ogni nuova giornata: i ricordi sbiadiscono e i morti non ricordano più,
## fede e paura calano, e i miracoli che nessun vivo ricorda vengono annotati
## nel registro una volta sola. Chi è vivo si chiede una volta sola al blocco
## «vita» (`LifeSystem.alive_ids`), non una volta per ricordo.
func _daily_pass(world: World) -> void:
	var alive: Dictionary = _alive_set()
	_decay_memories(alive)
	_decay_feelings()
	_register_forgotten(world, alive)
	_daily_places(world, alive)

## Insieme degli id vivi visti dal blocco «vita»: le persone morte non
## ricordano e non raccontano.
func _alive_set() -> Dictionary:
	var alive: Dictionary = {}
	if _life == null:
		return alive
	for person: int in _life.alive_ids():
		alive[person] = true
	return alive

## Sbiadisce i ricordi di `memory_decay_per_day`, toglie quelli dei morti e
## quelli scesi sotto `forget_below`.
func _decay_memories(alive: Dictionary) -> void:
	for index: int in range(_memory_person.size() - 1, -1, -1):
		if not alive.has(int(_memory_person[index])):
			_remove_memory_at(index)
			continue
		var strength: float = float(_memory_strength[index]) - _memory_decay
		if strength < _forget_below:
			_remove_memory_at(index)
			continue
		_memory_strength[index] = strength

## Calo giornaliero di fede e paura, mai sotto zero.
func _decay_feelings() -> void:
	for index: int in range(_faith.size()):
		_faith[index] = maxf(0.0, float(_faith[index]) - _faith_decay)
	for index: int in range(_fear.size()):
		_fear[index] = maxf(0.0, float(_fear[index]) - _fear_decay)

## Registra `miracle_forgotten` per ogni miracolo che nessun vivo ricorda più,
## una volta sola (poi la riga porta il tick dell'oblio). `days` sono i giorni di
## calendario passati dal miracolo.
@warning_ignore("integer_division")
func _register_forgotten(world: World, alive: Dictionary) -> void:
	for index: int in range(_miracle_event.size()):
		if int(_miracle_forgotten_tick[index]) != NOT_FORGOTTEN:
			continue
		var event_id: int = int(_miracle_event[index])
		if _remembered_by_alive(event_id, alive):
			continue
		var tick_now: int = world.clock.tick
		_miracle_forgotten_tick[index] = tick_now
		var day_now: int = tick_now / WorldClock.TICKS_PER_DAY
		var day_miracle: int = int(_miracle_tick[index]) / WorldClock.TICKS_PER_DAY
		world.events.add(tick_now, EVENT_MIRACLE_FORGOTTEN, event_id, {
			"witnesses": int(_miracle_witnesses[index]),
			"days": day_now - day_miracle,
		})

## Vero se almeno una persona viva (fra quelle dell'insieme dato) ha ancora il
## ricordo di quell'evento.
func _remembered_by_alive(event_id: int, alive: Dictionary) -> bool:
	for index: int in range(_memory_person.size()):
		if _memory_event[index] != event_id:
			continue
		if alive.has(int(_memory_person[index])):
			return true
	return false

# -------------------------------------------------------------------- luoghi

## A ogni nuova giornata, dopo l'oblio: prima i luoghi il cui peso è sceso sotto
## la soglia di fine svaniscono, poi i ricordi rimasti possono farne nascere di
## nuovi.
func _daily_places(world: World, alive: Dictionary) -> void:
	_fade_places(world, alive)
	_birth_places(world, alive)

## Fa svanire i luoghi vivi il cui peso è sceso sotto
## `place_threshold * place_fade_ratio`. L'evento `place_faded` si annota una
## volta sola (la riga porta il tick di fine) e un luogo maledetto manda alla
## vita il comando che toglie l'area da evitare.
@warning_ignore("integer_division")
func _fade_places(world: World, alive: Dictionary) -> void:
	for index: int in range(_place_id.size()):
		if int(_place_faded_tick[index]) != NOT_FADED:
			continue
		var place_kind: String = _place_kind[index]
		var memory_kind: String = _memory_kind_of_place(place_kind)
		var x: int = int(_place_x[index])
		var y: int = int(_place_y[index])
		var weight: float = float(_weight_around(memory_kind, x, y, alive)["weight"])
		if weight >= _place_threshold * _place_fade_ratio:
			continue
		var tick_now: int = world.clock.tick
		_place_faded_tick[index] = tick_now
		var days: int = (tick_now - int(_place_born_tick[index])) / WorldClock.TICKS_PER_DAY
		world.events.add(tick_now, EVENT_PLACE_FADED, int(_place_id[index]), {
			"kind": place_kind,
			"x": x,
			"y": y,
			"days": days,
		})
		if place_kind == KIND_CURSED:
			_push_avoid(world, int(_place_id[index]), x, y, false)

## Cerca i luoghi nuovi: per ogni miracolo non dimenticato pesa i doni e le
## punizioni attorno al suo posto e, se il suo tipo vince con abbastanza forza e
## abbastanza miracoli diversi, fa nascere un luogo nel centro che ha dato il
## peso più alto. Un luogo vivo entro `place_radius` dal centro ferma la nascita.
func _birth_places(world: World, alive: Dictionary) -> void:
	for index: int in range(_miracle_event.size()):
		if int(_miracle_forgotten_tick[index]) != NOT_FORGOTTEN:
			continue
		var miracle_kind: String = _miracle_kind[index]
		var place_kind: String = _place_kind_of_miracle(miracle_kind)
		if place_kind.is_empty():
			continue
		var x: int = int(_miracle_x[index])
		var y: int = int(_miracle_y[index])
		var mine: Dictionary = _weight_around(miracle_kind, x, y, alive)
		if float(mine["weight"]) < _place_threshold:
			continue
		if int(mine["miracles"]) < _place_min_miracles:
			continue
		var other_kind: String = KIND_PUNISHMENT if miracle_kind == KIND_GIFT else KIND_GIFT
		var theirs: Dictionary = _weight_around(other_kind, x, y, alive)
		if float(mine["weight"]) <= float(theirs["weight"]):
			continue
		var by_event: Dictionary = mine["by_event"]
		var center: Vector2i = _best_center(x, y, miracle_kind, by_event)
		if center.x < 0:
			continue
		if _live_place_within(center.x, center.y):
			continue
		_add_place(world, place_kind, center.x, center.y, world.clock.tick)

## Il centro del luogo: fra i miracoli non dimenticati dello stesso tipo entro
## `place_radius`, quello con il peso più alto (a parità l'id evento minore).
## (-1, -1) se non ce n'è nessuno.
func _best_center(x: int, y: int, kind: String, by_event: Dictionary) -> Vector2i:
	var best_event: int = -1
	var best_weight: float = 0.0
	var best_x: int = -1
	var best_y: int = -1
	for index: int in range(_miracle_event.size()):
		if _miracle_kind[index] != kind:
			continue
		if int(_miracle_forgotten_tick[index]) != NOT_FORGOTTEN:
			continue
		if absi(int(_miracle_x[index]) - x) + absi(int(_miracle_y[index]) - y) > _place_radius:
			continue
		var event_id: int = int(_miracle_event[index])
		var weight: float = float(by_event.get(event_id, 0.0))
		if best_event < 0 or weight > best_weight \
				or (weight == best_weight and event_id < best_event):
			best_event = event_id
			best_weight = weight
			best_x = int(_miracle_x[index])
			best_y = int(_miracle_y[index])
	return Vector2i(best_x, best_y)

## Somma le forze dei ricordi dei vivi di un tipo attorno a una casella
## (Manhattan entro `place_radius`): restituisce `weight`, quanti miracoli
## diversi (`miracles`) e il peso per evento (`by_event`).
func _weight_around(kind: String, center_x: int, center_y: int,
		alive: Dictionary) -> Dictionary:
	var weight: float = 0.0
	var by_event: Dictionary = {}
	for index: int in range(_memory_person.size()):
		if _memory_kind[index] != kind:
			continue
		if not alive.has(int(_memory_person[index])):
			continue
		if absi(int(_memory_x[index]) - center_x) + absi(int(_memory_y[index]) - center_y) \
				> _place_radius:
			continue
		var event_id: int = int(_memory_event[index])
		var strength: float = float(_memory_strength[index])
		weight += strength
		by_event[event_id] = float(by_event.get(event_id, 0.0)) + strength
	return {"weight": weight, "miracles": by_event.size(), "by_event": by_event}

## Vero se c'è già un luogo vivo entro `place_radius` dal punto.
func _live_place_within(x: int, y: int) -> bool:
	for index: int in range(_place_id.size()):
		if int(_place_faded_tick[index]) != NOT_FADED:
			continue
		if absi(x - int(_place_x[index])) + absi(y - int(_place_y[index])) <= _place_radius:
			return true
	return false

## Aggiunge il luogo alle tabelle, annota `place_born` e, se è maledetto, manda
## alla vita il comando che fa evitare l'area.
func _add_place(world: World, kind: String, x: int, y: int, tick_now: int) -> void:
	var id: int = _next_place_id()
	_place_id.append(id)
	_place_kind.append(kind)
	_place_x.append(x)
	_place_y.append(y)
	_place_born_tick.append(tick_now)
	_place_faded_tick.append(NOT_FADED)
	world.events.add(tick_now, EVENT_PLACE_BORN, id, {"kind": kind, "x": x, "y": y})
	if kind == KIND_CURSED:
		_push_avoid(world, id, x, y, true)

## Manda alla vita l'area da evitare (o la sua disattivazione): il comando si
## applica al passo successivo, come tutti i comandi.
func _push_avoid(world: World, area: int, x: int, y: int, active: bool) -> void:
	world.commands.push(LifeSystem.COMMAND_AVOID_AREA, {
		"area": area,
		"x": x,
		"y": y,
		"radius": _place_radius,
		"active": active,
	}, world.clock.tick)

## Id del prossimo luogo: uno più del massimo già usato, così non si riusa mai.
func _next_place_id() -> int:
	var highest: int = 0
	for index: int in range(_place_id.size()):
		highest = maxi(highest, int(_place_id[index]))
	return highest + 1

## Riga di un luogo pronta da leggere (quella di `places`).
func _place_row(index: int, alive: Dictionary) -> Dictionary:
	var kind: String = _place_kind[index]
	var x: int = int(_place_x[index])
	var y: int = int(_place_y[index])
	var weight: float = float(_weight_around(_memory_kind_of_place(kind), x, y, alive)["weight"])
	return {
		"id": int(_place_id[index]),
		"kind": kind,
		"x": x,
		"y": y,
		"weight": weight,
		"born_tick": int(_place_born_tick[index]),
	}

## Ordine di `places`: prima l'id minore.
func _place_before(a: int, b: int) -> bool:
	return int(_place_id[a]) < int(_place_id[b])

## Tipo di luogo che nasce da un tipo di miracolo; vuoto se il tipo non ne fa
## nascere nessuno.
static func _place_kind_of_miracle(miracle_kind: String) -> String:
	if miracle_kind == KIND_GIFT:
		return KIND_SACRED
	if miracle_kind == KIND_PUNISHMENT:
		return KIND_CURSED
	return ""

## Tipo di ricordo che tiene in vita un tipo di luogo.
static func _memory_kind_of_place(place_kind: String) -> String:
	if place_kind == KIND_SACRED:
		return KIND_GIFT
	if place_kind == KIND_CURSED:
		return KIND_PUNISHMENT
	return ""

# ------------------------------------------------------------------- parametri

## Sezione dei parametri (per non ripetere la ricerca nel dizionario).
func section(name: String) -> Dictionary:
	return _section(params, name)

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("BeliefSystem: impossibile leggere %s, uso i valori predefiniti" % path)
		_bind_params()
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("BeliefSystem: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		_bind_params()
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("BeliefSystem: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		_bind_params()
		return
	params = merged_params(loaded as Dictionary)
	_bind_params()

## Completa i parametri caricati da JSON con i valori predefiniti: un file
## incompleto o con qualche chiave in più non ferma il mondo. Nel dizionario
## `event_kinds` le righe nuove si aggiungono a quelle predefinite.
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

## Copia nei campi tipizzati i numeri e la tabella dei tipi che servono a ogni
## tick: niente ricerche nel dizionario dentro i cicli.
func _bind_params() -> void:
	_witness_radius = maxi(0, int(params.get("witness_radius", 0)))
	_initial_strength = maxf(0.0, float(params.get("initial_strength", 1.0)))
	_max_memories = maxi(0, int(params.get("max_memories_per_person", 0)))
	_faith_gain = maxf(0.0, float(params.get("faith_gain", 0.0)))
	_fear_gain = maxf(0.0, float(params.get("fear_gain", 0.0)))
	_faith_decay = maxf(0.0, float(params.get("faith_decay_per_day", 0.0)))
	_fear_decay = maxf(0.0, float(params.get("fear_decay_per_day", 0.0)))
	_talk_radius = maxi(0, int(params.get("talk_radius", 0)))
	_tell_chance = clampf(float(params.get("tell_chance", 0.0)), 0.0, 1.0)
	_min_strength_to_tell = maxf(0.0, float(params.get("min_strength_to_tell", 0.0)))
	_story_factor = maxf(0.0, float(params.get("story_factor", 0.0)))
	_memory_decay = maxf(0.0, float(params.get("memory_decay_per_day", 0.0)))
	_forget_below = maxf(0.0, float(params.get("forget_below", 0.0)))
	_place_radius = maxi(0, int(params.get("place_radius", 0)))
	_place_threshold = maxf(0.0, float(params.get("place_threshold", 0.0)))
	_place_min_miracles = maxi(1, int(params.get("place_min_miracles", 1)))
	_place_fade_ratio = clampf(float(params.get("place_fade_ratio", 0.0)), 0.0, 1.0)
	_kinds = {}
	var kinds: Dictionary = section("event_kinds")
	for key: Variant in kinds:
		_kinds[str(key)] = str(kinds[key])

# -------------------------------------------------------- tabelle salvate

## Sezione di un dizionario salvato; {} se manca o non è un dizionario.
static func _section(d: Dictionary, name: String) -> Dictionary:
	var value: Variant = d.get(name, {})
	if value is Dictionary:
		return value
	return {}

## Tiene allineate le tabelle dei ricordi: un salvataggio storto non deve far
## leggere fuori posto.
func _align_memories() -> void:
	var total: int = _memory_person.size()
	_memory_event = _fit_int(_memory_event, total, 0)
	_memory_kind = _fit_text(_memory_kind, total, "")
	_memory_tick = _fit_int(_memory_tick, total, 0)
	_memory_x = _fit_int(_memory_x, total, 0)
	_memory_y = _fit_int(_memory_y, total, 0)
	_memory_strength = _fit_float(_memory_strength, total, _initial_strength)
	_memory_source = _fit_text(_memory_source, total, SOURCE_SEEN)

## Tabella PackedInt32Array salvata; accetta anche un Array semplice e, se il
## valore manca o è del tipo sbagliato, restituisce una tabella vuota.
static func _int_table(saved: Variant) -> PackedInt32Array:
	if saved is PackedInt32Array:
		return (saved as PackedInt32Array).duplicate()
	var result: PackedInt32Array = PackedInt32Array()
	if not (saved is Array):
		return result
	var list: Array = saved
	result.resize(list.size())
	for index: int in range(list.size()):
		result[index] = int(list[index])
	return result

## Tabella PackedFloat32Array salvata, con la stessa indulgenza di _int_table.
static func _float_table(saved: Variant) -> PackedFloat32Array:
	if saved is PackedFloat32Array:
		return (saved as PackedFloat32Array).duplicate()
	var result: PackedFloat32Array = PackedFloat32Array()
	if not (saved is Array):
		return result
	var list: Array = saved
	result.resize(list.size())
	for index: int in range(list.size()):
		result[index] = float(list[index])
	return result

## Tabella PackedStringArray salvata, con la stessa indulgenza di _int_table.
static func _text_table(saved: Variant) -> PackedStringArray:
	if saved is PackedStringArray:
		return (saved as PackedStringArray).duplicate()
	var result: PackedStringArray = PackedStringArray()
	if not (saved is Array):
		return result
	var list: Array = saved
	result.resize(list.size())
	for index: int in range(list.size()):
		result[index] = str(list[index])
	return result

## Tabella intera portata alla lunghezza voluta: tagliata se troppo lunga,
## completata col valore di riempimento se troppo corta.
static func _fit_int(table: PackedInt32Array, total: int, filler: int) -> PackedInt32Array:
	var fitted: PackedInt32Array = table
	var before: int = fitted.size()
	fitted.resize(total)
	for index: int in range(before, total):
		fitted[index] = filler
	return fitted

## Come _fit_int, per i numeri con la virgola.
static func _fit_float(table: PackedFloat32Array, total: int, filler: float) -> PackedFloat32Array:
	var fitted: PackedFloat32Array = table
	var before: int = fitted.size()
	fitted.resize(total)
	for index: int in range(before, total):
		fitted[index] = filler
	return fitted

## Come _fit_int, per il testo.
static func _fit_text(table: PackedStringArray, total: int, filler: String) -> PackedStringArray:
	var fitted: PackedStringArray = table
	var before: int = fitted.size()
	fitted.resize(total)
	for index: int in range(before, total):
		fitted[index] = filler
	return fitted
