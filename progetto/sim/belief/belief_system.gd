# SPDX-License-Identifier: AGPL-3.0-or-later
class_name BeliefSystem
extends SimSystem
## Blocco «credenze»: chi vede un miracolo se lo ricorda.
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
## è sempre un testimone. Ogni testimone riceve un ricordo: id dell'evento, tipo,
## tick, luogo, forza (`initial_strength`) e fonte («seen»). Oltre
## `max_memories_per_person` ricordi si toglie il più debole e, a parità, il più
## vecchio. Ogni evento esaminato lascia nel registro un `miracle_witnessed`.
##
## Ricordi e testimoni stanno in tabelle parallele compatte (Packed*Array), una
## voce per ricordo: nessun oggetto per ricordo. Fede, paura, racconti e oblio
## non sono di questo blocco.
##
## Legge il blocco «vita» solo dalle sue funzioni pubbliche. Deterministico: qui
## non si usa nessuna casualità né l'orologio di sistema.

const DEFAULT_PARAMS_PATH: String = "res://data/belief.json"
## Nome del sistema, unico modo con cui gli altri blocchi lo trovano.
const SYSTEM_NAME: String = "belief"

## Evento che il registro riceve per ogni evento divino esaminato: `subject` è
## l'id dell'evento divino, `data` porta quanti l'hanno visto e di che tipo era.
const EVENT_MIRACLE_WITNESSED: String = "miracle_witnessed"
## Fonte di un ricordo preso di persona (i racconti saranno un'altra fonte).
const SOURCE_SEEN: String = "seen"
## I due tipi di miracolo che i dati possono assegnare a un evento.
const KIND_GIFT: String = "gift"
const KIND_PUNISHMENT: String = "punishment"

## Valori predefiniti, identici a `data/belief.json`: servono se il file manca, è
## rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"witness_radius": 6,
	"initial_strength": 1.0,
	"max_memories_per_person": 8,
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
## Testimoni in tabelle parallele: una voce per (evento, persona). Restano anche
## quando il ricordo viene poi buttato fuori dal tetto: chi ha visto ha visto.
var _witness_event: PackedInt32Array = PackedInt32Array()
var _witness_person: PackedInt32Array = PackedInt32Array()
## Ultimo id di evento del mondo già esaminato (0 = nessuno): è lo stato che
## permette di leggere a ogni tick i soli eventi nuovi.
var _last_event_id: int = 0

## Parametri caldi, copiati dal dizionario per non cercarli a ogni evento.
var _witness_radius: int = 0
var _initial_strength: float = 0.0
var _max_memories: int = 0
## Tipo di evento del mondo -> «gift» / «punishment».
var _kinds: Dictionary = {}

## Blocco «vita» lettore dei vivi (agganciato al primo tick, non si salva).
var _life: LifeSystem = null

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Un tick: legge i soli eventi nuovi e li esamina. Gli eventi che questo blocco
## scrive (`miracle_witnessed`) restano fuori dal conteggio, così non si
## rileggono all'infinito.
func tick(world: World) -> void:
	var fresh: Array[Dictionary] = world.events.since_id(_last_event_id)
	if fresh.is_empty():
		return
	_life = world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem
	if _life == null:
		# Senza il blocco «vita» non c'è nessuno da far testimone: si scavalca il
		# registro, invece di riesaminare gli stessi eventi a ogni tick.
		_last_event_id = world.events.last_id()
		return
	for event: Dictionary in fresh:
		_process_event(world, _life, event)
	_last_event_id = world.events.last_id()

# ---------------------------------------------------------------- API pubblica

## Ricordi di una persona, dal più vecchio al più recente (copie staccate). Ogni
## voce ha `event_id`, `kind`, `tick`, `x`, `y`, `strength` e `source`; un id che
## non esiste dà un elenco vuoto.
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

## Id delle persone che hanno visto un evento divino, in ordine crescente. Resta
## anche chi ha poi perso il ricordo per il tetto: qui si dice chi ha visto, non
## chi ricorda oggi (per quello c'è `remembering_count`).
func witnesses_of(event_id: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for index: int in range(_witness_event.size()):
		if _witness_event[index] != event_id:
			continue
		var person: int = int(_witness_person[index])
		if ids.has(person):
			continue
		ids.append(person)
	ids.sort()
	return ids

## Quante persone VIVE ricordano ancora un evento divino: un testimone morto,
## o che ha perso il ricordo, non conta. Se il blocco «vita» non è ancora
## agganciato (nessun tick fatto) i morti non si distinguono e si contano i
## testimoni che hanno ancora il ricordo: erano vivi quando hanno visto.
func remembering_count(event_id: int) -> int:
	var total: int = 0
	for person: int in witnesses_of(event_id):
		if not _holds_memory(person, event_id):
			continue
		if _life != null and not bool(_life.person_info(person).get("alive", false)):
			continue
		total += 1
	return total

## Stato completo del blocco: ricordi, testimoni e ultimo id di evento visto.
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
		"witnesses": {
			"event": _witness_event.duplicate(),
			"person": _witness_person.duplicate(),
		},
	}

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
	var witnesses: Dictionary = _section(d, "witnesses")
	_witness_event = _int_table(witnesses.get("event", null))
	_witness_person = _fit_int(_int_table(witnesses.get("person", null)),
			_witness_event.size(), -1)

# ------------------------------------------------------------ eventi e ricordi

## Esamina un evento del mondo: se il suo tipo è nei dati, i vivi attorno al
## colpito ricevono un ricordo e il registro prende un `miracle_witnessed`.
func _process_event(world: World, life: LifeSystem, event: Dictionary) -> void:
	var type: String = str(event.get("type", ""))
	if not _kinds.has(type):
		return
	var kind: String = str(_kinds[type])
	var subject: int = int(event.get("subject", -1))
	var info: Dictionary = life.person_info(subject)
	if info.is_empty():
		return
	var x: int = int(info["x"])
	var y: int = int(info["y"])
	var witnesses: PackedInt32Array = life.people_within(x, y, _witness_radius)
	if bool(info["alive"]) and not witnesses.has(subject):
		witnesses.append(subject)
		witnesses.sort()
	var event_id: int = int(event.get("id", 0))
	var event_tick: int = int(event.get("tick", 0))
	for person: int in witnesses:
		_add_witness(event_id, person)
		_add_memory(person, event_id, kind, event_tick, x, y)
	world.events.add(event_tick, EVENT_MIRACLE_WITNESSED, event_id, {
		"witnesses": witnesses.size(),
		"kind": kind,
	})

## Segna che una persona ha visto un evento.
func _add_witness(event_id: int, person: int) -> void:
	_witness_event.append(event_id)
	_witness_person.append(person)

## Aggiunge un ricordo, tenendo il tetto per persona: prima si fa spazio togliendo
## il ricordo più debole (a parità il più vecchio). Con tetto zero non si ricorda
## niente (i testimoni restano segnati).
func _add_memory(person: int, event_id: int, kind: String, tick: int, x: int, y: int) -> void:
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
	_memory_strength.append(_initial_strength)
	_memory_source.append(SOURCE_SEEN)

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

## Vero se la persona ha ancora il ricordo di quell'evento.
func _holds_memory(person: int, event_id: int) -> bool:
	for index: int in range(_memory_person.size()):
		if _memory_person[index] == person and _memory_event[index] == event_id:
			return true
	return false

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
## evento.
func _bind_params() -> void:
	_witness_radius = maxi(0, int(params.get("witness_radius", 0)))
	_initial_strength = float(params.get("initial_strength", 1.0))
	_max_memories = maxi(0, int(params.get("max_memories_per_person", 0)))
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
