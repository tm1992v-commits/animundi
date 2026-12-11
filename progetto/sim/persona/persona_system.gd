# SPDX-License-Identifier: AGPL-3.0-or-later
# Logica adattata da Neighborly (c) 2022-2024 Shi Johnson-Bey, licenza MIT (vedi COPYRIGHT.md).
class_name PersonaSystem
extends SimSystem
## Blocco «persona»: i tratti di carattere di chi vive nel villaggio.
##
## La tabella dei tratti è quella di Neighborly (`traits.json`, licenza MIT),
## ridotta ai soli tratti di carattere e riscritta in `data/persona.json`: ogni
## tratto ha un `id`, un nome mostrato in italiano e in inglese, una
## `spawn_frequency` (peso di estrazione: 0 = mai estratto a caso) e i tratti con
## cui è in conflitto. Una persona non può avere due tratti in conflitto: chi ne
## ha già uno rifiuta l'altro.
##
## Alla creazione di un personaggio, per ognuno dei `trait_slots` posti della
## persona (dato, oggi 3) si estrae UN tratto a caso fra quelli con
## `spawn_frequency` almeno 1, pesato con `spawn_frequency` (`rng.choices` di
## Neighborly), e lo si prova ad aggiungere: se è già presente o è in conflitto
## con uno già preso, quel posto resta vuoto. Come nell'originale non c'è
## ereditarietà dai genitori.
##
## Ogni tick il blocco legge i soli eventi nuovi del registro (`EventLog.since_id`),
## da cui prende i nati, e legge gli id vivi di `LifeSystem.alive_ids()` al primo
## tick e a ogni nuova giornata: ogni persona senza tratti li riceve una volta
## sola, in ordine crescente di id. Così i fondatori (che nascono prima del primo
## tick del blocco), i nati e i salvataggi vecchi (senza questo blocco) ricevono i
## tratti allo stesso modo. I morti tengono i tratti che hanno.
##
## L'unico ponte con il blocco «vita» è in lettura: `person_info().traits` dà i
## tre tratti numerici che la vita già usa (`industrious`, `sociable`, `cautious`)
## e le regole di `exclusions` nei dati tolgono dal sorteggio i tratti che li
## contraddicono in modo evidente (es. chi è molto socievole non è «introverso»).
## I tratti della vita non vengono mai toccati.
##
## Dati compatti: una voce per tratto (id, frequenza, maschera dei conflitti) e,
## per persona, `trait_slots` indici di tratto (`-1` = posto vuoto) più un byte
## «già assegnati». Deterministico: l'unica casualità è il flusso «persona» del
## mondo, sempre usato nello stesso ordine (id crescenti, posti in ordine).

const DEFAULT_PARAMS_PATH: String = "res://data/persona.json"
## Nome del sistema, unico modo con cui gli altri blocchi lo trovano. È anche il
## nome del flusso casuale: il seme deriva dal seme del mondo e dal nome.
const SYSTEM_NAME: String = "persona"
## Prefisso della chiave di traduzione del nome di un tratto:
## `trait_energetic`. I nomi mostrati (IT/EN) stanno nei dati e sono le righe che
## l'interfaccia userà come traduzione di questa chiave.
const NAME_KEY_PREFIX: String = "trait_"
## Valore di un posto senza tratto nelle tabelle.
const EMPTY_SLOT: int = -1

## Parametri del blocco (dal JSON): `trait_slots`, `traits` ed `exclusions`.
var params: Dictionary = {}

## Posti di ogni persona, uno dietro l'altro: la persona `id` occupa le voci da
## `id * trait_slots` a `id * trait_slots + trait_slots - 1`, con l'indice del
## tratto nella tabella oppure `EMPTY_SLOT`.
var _slots: PackedInt32Array = PackedInt32Array()
## 1 per le persone a cui i tratti sono già stati assegnati (una volta sola).
var _has: PackedByteArray = PackedByteArray()
## Ultimo id di evento del mondo già esaminato (0 = nessuno): è lo stato che
## permette di leggere a ogni tick i soli eventi nuovi.
var _last_event_id: int = 0

## Quanti posti ha una persona (dai dati).
var _trait_slots: int = 0
## Tabella dei tratti, una voce per tratto: id, peso di estrazione e, per ogni
## tratto, la riga della maschera dei conflitti (`_conflict_mask[i * total + j]`).
var _trait_id: PackedStringArray = PackedStringArray()
var _trait_frequency: PackedInt32Array = PackedInt32Array()
var _conflict_mask: PackedByteArray = PackedByteArray()
## id del tratto -> indice nella tabella (ricerche senza scandire).
var _trait_index: Dictionary = {}
## Regole di esclusione lette dai tratti della vita, una voce per regola.
var _exclusions: Array[Dictionary] = []

## Blocco «vita»: l'unico che sa chi esiste e che tratti numerici ha.
var _life: LifeSystem = null
## Vero appena fatto il primo giro completo sui vivi (non si salva: dopo
## un'accensione o una ricarica si rifà una volta sola, e non costa niente
## perché chi ha già i tratti non consuma casualità).
var _swept: bool = false

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Un tick: legge i soli eventi nuovi (le nascite, così chi nasce riceve i tratti
## nello stesso tick e non si perde chi nasce e muore dentro lo stesso giorno di
## gioco) e, al primo tick dopo l'accensione e a ogni nuova giornata, gli id vivi
## del blocco «vita». Chi non ha ancora i tratti li riceve, in ordine crescente di
## id: è così che li ricevono i fondatori, i nati e i salvataggi vecchi.
##
## Il giro completo sui vivi costa un passaggio su tutta la popolazione, quindi si
## fa una volta al giorno invece che a ogni tick (144 volte meno): i nati arrivano
## comunque subito dagli eventi, e il giro è la rete di sicurezza per chiunque
## resti senza tratti (un salvataggio senza questo blocco, per esempio).
func tick(world: World) -> void:
	_life = world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem
	if _life == null:
		# Senza il blocco «vita» non c'è nessuno da vestire: si scavalca il
		# registro, invece di riesaminarlo a ogni tick.
		_last_event_id = world.events.last_id()
		return
	var new_events: bool = world.events.last_id() != _last_event_id
	if not new_events and _swept and not world.clock.is_new_day():
		# Niente nascite nuove e nessun giro dovuto: il tick finisce qui, senza
		# toccare niente (è il caso di quasi tutti i tick).
		return
	var targets: Dictionary = {}
	if new_events:
		for event: Dictionary in world.events.since_id(_last_event_id):
			if str(event.get("type", "")) != LifeSystem.EVENT_BIRTH:
				continue
			var born: int = int(event.get("subject", -1))
			if born >= 0:
				targets[born] = true
		_last_event_id = world.events.last_id()
	if not _swept or world.clock.is_new_day():
		_swept = true
		for person: int in _life.alive_ids():
			if not has_persona(person):
				targets[person] = true
	if targets.is_empty():
		return
	var order: Array[int] = []
	for id: Variant in targets:
		if not has_persona(int(id)):
			order.append(int(id))
	order.sort()
	for person: int in order:
		_assign(world, person)

# ---------------------------------------------------------------- API pubblica

## Vero se a quella persona i tratti sono già stati dati (anche se poi tutti i
## posti sono rimasti vuoti per i conflitti). Un id che non esiste dà falso.
func has_persona(person: int) -> bool:
	return person >= 0 and person < _has.size() and _has[person] != 0

## Gli id dei tratti di una persona, nell'ordine dei posti; un id che non esiste
## o una persona senza tratti danno un elenco vuoto.
func traits_of(person: int) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if not has_persona(person):
		return result
	var base: int = person * _trait_slots
	if base + _trait_slots > _slots.size():
		return result
	for slot: int in range(_trait_slots):
		var index: int = int(_slots[base + slot])
		if index < 0 or index >= _trait_id.size():
			continue
		result.append(_trait_id[index])
	return result

## Vero se la persona ha quel tratto. Un tratto che non esiste dà falso.
func has_trait(person: int, trait_id: String) -> bool:
	if not has_persona(person):
		return false
	var index: int = _index_of(trait_id)
	if index < 0:
		return false
	var base: int = person * _trait_slots
	if base + _trait_slots > _slots.size():
		return false
	for slot: int in range(_trait_slots):
		if int(_slots[base + slot]) == index:
			return true
	return false

## Chiave di traduzione del nome di un tratto (`trait_compassionate`); stringa
## vuota se il tratto non esiste.
func trait_name(trait_id: String) -> String:
	if _index_of(trait_id) < 0:
		return ""
	return NAME_KEY_PREFIX + trait_id

## Gli id di tutti i tratti, nell'ordine dei dati (copie staccate).
func all_traits() -> PackedStringArray:
	return _trait_id.duplicate()

## Stato del blocco: ultimo id di evento visto, posti dei tratti e byte «già
## assegnati», uno per persona.
func to_dict() -> Dictionary:
	return {
		"last_event_id": _last_event_id,
		"slots": _slots.duplicate(),
		"has": _has.duplicate(),
	}

## Ripristina lo stato. Un salvataggio senza questo blocco si carica lo stesso:
## le tabelle restano vuote e i tratti si danno al primo tick.
func from_dict(d: Dictionary) -> void:
	_last_event_id = int(d.get("last_event_id", 0))
	_slots = _int_table(d.get("slots", null))
	_has = _byte_table(d.get("has", null))
	_align_tables()

# ------------------------------------------------------------- assegnazione

## Dà i tratti a una persona, una volta sola: un tratto per posto, estratto a
## peso fra quelli ammessi, rifiutato se è già preso o in conflitto con uno già
## preso (quel posto resta vuoto, come nell'originale).
func _assign(world: World, person: int) -> void:
	_ensure_room(person)
	_has[person] = 1
	if _trait_slots <= 0:
		return
	var allowed: PackedInt32Array = _allowed_traits(person)
	if allowed.is_empty():
		return
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	var base: int = person * _trait_slots
	for slot: int in range(_trait_slots):
		var index: int = _pick_index(stream, allowed)
		if index < 0:
			continue
		if not _can_add(base, index):
			continue
		_slots[base + slot] = index

## Estrazione a peso (`rng.choices` di Neighborly): ogni tratto ammesso pesa la
## sua `spawn_frequency`; quelli a frequenza 0 non escono mai. Restituisce
## l'indice nella tabella, `EMPTY_SLOT` se non c'è niente da estrarre.
func _pick_index(stream: RandomNumberGenerator, allowed: PackedInt32Array) -> int:
	var total: int = 0
	for index: int in allowed:
		total += maxi(0, int(_trait_frequency[index]))
	if total <= 0:
		return EMPTY_SLOT
	var roll: int = stream.randi_range(1, total)
	var running: int = 0
	for index: int in allowed:
		running += maxi(0, int(_trait_frequency[index]))
		if roll <= running:
			return index
	return allowed[allowed.size() - 1]

## Vero se il tratto può stare nei posti di quella persona: non c'è già e non è
## in conflitto con nessuno di quelli che ha.
func _can_add(base: int, index: int) -> bool:
	for slot: int in range(_trait_slots):
		var held: int = int(_slots[base + slot])
		if held == EMPTY_SLOT:
			continue
		if held == index:
			return false
		if _conflicts(held, index):
			return false
	return true

## Vero se i due tratti sono incompatibili (la maschera è simmetrica).
func _conflicts(first: int, second: int) -> bool:
	if first < 0 or second < 0 or first >= _trait_id.size() or second >= _trait_id.size():
		return false
	return _conflict_mask[first * _trait_id.size() + second] != 0

## I tratti che si possono estrarre per quella persona: quelli con frequenza
## almeno 1, meno quelli che le regole di esclusione tolgono guardando i tratti
## numerici della vita.
func _allowed_traits(person: int) -> PackedInt32Array:
	var forbidden: Dictionary = _forbidden_traits(person)
	var allowed: PackedInt32Array = PackedInt32Array()
	for index: int in range(_trait_id.size()):
		if _trait_frequency[index] < 1:
			continue
		if forbidden.has(index):
			continue
		allowed.append(index)
	return allowed

## Gli indici dei tratti vietati a quella persona dalle regole dei dati, lette
## sui tratti numerici della vita (`sociable`, `cautious`, ...).
func _forbidden_traits(person: int) -> Dictionary:
	var forbidden: Dictionary = {}
	if _life == null or _exclusions.is_empty():
		return forbidden
	var info: Dictionary = _life.person_info(person)
	if info.is_empty():
		return forbidden
	var traits: Dictionary = info.get("traits", {})
	for rule: Dictionary in _exclusions:
		var source: String = str(rule.get("life_trait", ""))
		if not traits.has(source):
			continue
		var value: float = float(traits[source])
		var hit: bool = false
		if rule.has("at_least") and value >= float(rule["at_least"]):
			hit = true
		if rule.has("at_most") and value <= float(rule["at_most"]):
			hit = true
		if not hit:
			continue
		var index: int = _index_of(str(rule.get("forbids", "")))
		if index >= 0:
			forbidden[index] = true
	return forbidden

# --------------------------------------------------------------- tabelle

## Indice nella tabella del tratto con quell'id, -1 se non c'è.
func _index_of(trait_id: String) -> int:
	return int(_trait_index.get(trait_id, EMPTY_SLOT))

## Porta le tabelle per persona fino all'id dato (posti nuovi vuoti, persona non
## ancora assegnata).
func _ensure_room(person: int) -> void:
	if person < 0:
		return
	var people: int = person + 1
	if _has.size() < people:
		var before: int = _has.size()
		_has.resize(people)
		for index: int in range(before, people):
			_has[index] = 0
	var wanted: int = people * _trait_slots
	if _slots.size() < wanted:
		var before_slots: int = _slots.size()
		_slots.resize(wanted)
		for index: int in range(before_slots, wanted):
			_slots[index] = EMPTY_SLOT

## Tiene allineate le tabelle caricate: i posti sono `trait_slots` per persona,
## gli indici fuori tabella (dati cambiati) diventano posti vuoti e chi ha un
## tratto ma non il byte «già assegnati» resta assegnato.
func _align_tables() -> void:
	var people: int = _has.size()
	var slots: int = maxi(0, _trait_slots)
	var wanted: int = people * slots
	var before_slots: int = _slots.size()
	_slots.resize(wanted)
	for index: int in range(before_slots, wanted):
		_slots[index] = EMPTY_SLOT
	for person: int in range(people):
		var filled: bool = false
		var base: int = person * slots
		for slot: int in range(slots):
			var index: int = int(_slots[base + slot])
			if index < 0 or index >= _trait_id.size():
				_slots[base + slot] = EMPTY_SLOT
				continue
			filled = true
		if _has[person] == 0 and filled:
			_has[person] = 1

# ------------------------------------------------------------------ parametri

## I parametri arrivano dal file dei dati, che è l'unica copia della tabella dei
## tratti (una riga in più nei dati è un tratto in più, mai una riga di codice).
## Se il file manca o è rotto il blocco resta senza tratti e lo segnala nei log.
func _load_params(path: String) -> void:
	params = {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("PersonaSystem: impossibile leggere %s, nessun tratto disponibile" % path)
		_bind_params()
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("PersonaSystem: JSON non valido in %s alla riga %d, nessun tratto disponibile"
				% [path, json.get_error_line()])
		_bind_params()
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("PersonaSystem: %s non contiene un oggetto JSON, nessun tratto disponibile" % path)
		_bind_params()
		return
	params = loaded as Dictionary
	_bind_params()
	if _trait_id.is_empty():
		push_error("PersonaSystem: nessun tratto in %s, le persone restano senza tratti" % path)

## Costruisce le tabelle comode dai parametri: id, pesi, maschera dei conflitti
## (simmetrica, anche se i dati elencassero il conflitto da una parte sola) e
## regole di esclusione.
func _bind_params() -> void:
	_trait_slots = maxi(0, int(params.get("trait_slots", 0)))
	_trait_id = PackedStringArray()
	_trait_frequency = PackedInt32Array()
	_trait_index = {}
	var entries: Array[Dictionary] = []
	var saved_traits: Variant = params.get("traits", [])
	if saved_traits is Array:
		for entry: Variant in saved_traits:
			if entry is Dictionary:
				entries.append(entry as Dictionary)
	for entry: Dictionary in entries:
		var id: String = str(entry.get("id", ""))
		if id.is_empty() or _trait_index.has(id):
			push_error("PersonaSystem: tratto senza id o ripetuto (%s), lo salto" % id)
			continue
		_trait_index[id] = _trait_id.size()
		_trait_id.append(id)
		_trait_frequency.append(maxi(0, int(entry.get("spawn_frequency", 0))))
	var total: int = _trait_id.size()
	_conflict_mask = PackedByteArray()
	_conflict_mask.resize(total * total)
	_conflict_mask.fill(0)
	for entry: Dictionary in entries:
		var id: String = str(entry.get("id", ""))
		if not _trait_index.has(id):
			continue
		var first: int = int(_trait_index[id])
		var listed: Variant = entry.get("conflicts_with", [])
		if not (listed is Array):
			continue
		for other: Variant in listed:
			var other_id: String = str(other)
			if not _trait_index.has(other_id):
				push_error("PersonaSystem: il tratto %s è in conflitto con %s che non esiste"
						% [id, other_id])
				continue
			_link_conflict(first, int(_trait_index[other_id]))
	_exclusions = []
	var rules: Variant = params.get("exclusions", [])
	if rules is Array:
		for rule: Variant in rules:
			if not (rule is Dictionary):
				continue
			var entry: Dictionary = rule as Dictionary
			var forbidden: String = str(entry.get("forbids", ""))
			if not _trait_index.has(forbidden):
				push_error("PersonaSystem: la regola su %s vieta il tratto %s che non esiste"
						% [str(entry.get("life_trait", "")), forbidden])
				continue
			_exclusions.append(entry)

## Segna il conflitto fra due tratti in entrambe le direzioni.
func _link_conflict(first: int, second: int) -> void:
	if first == second:
		push_error("PersonaSystem: il tratto %s è in conflitto con se stesso"
				% _trait_id[first])
		return
	var total: int = _trait_id.size()
	_conflict_mask[first * total + second] = 1
	_conflict_mask[second * total + first] = 1

# -------------------------------------------------------- tabelle salvate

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

## Tabella PackedByteArray salvata, con la stessa indulgenza di _int_table.
static func _byte_table(saved: Variant) -> PackedByteArray:
	if saved is PackedByteArray:
		return (saved as PackedByteArray).duplicate()
	var result: PackedByteArray = PackedByteArray()
	if not (saved is Array):
		return result
	var list: Array = saved
	result.resize(list.size())
	for index: int in range(list.size()):
		result[index] = int(list[index])
	return result
