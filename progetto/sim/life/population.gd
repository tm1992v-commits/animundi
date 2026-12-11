# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LifePopulation
extends RefCounted
## Le persone di un villaggio in tabelle parallele compatte: una voce per
## persona, nessun oggetto per persona. I morti restano nelle tabelle, con
## `alive` a zero, perché la genealogia e la biografia non si cancellano.
##
## Qui stanno solo i dati e le interrogazioni sulle persone (età, parentela,
## chi c'è su una casella); le regole del mondo sono in LifeSystem.

## Sessi.
const SEX_MALE: int = 0
const SEX_FEMALE: int = 1
const SEX_KEYS: PackedStringArray = ["male", "female"]

## Azioni correnti: sono anche le chiavi di testo lette dall'interfaccia.
const ACTION_NONE: int = 0
const ACTION_EAT: int = 1
const ACTION_COLLECT: int = 2
const ACTION_SLEEP: int = 3
const ACTION_SOCIALIZE: int = 4
const ACTION_IDLE: int = 5
## Azioni di lavoro: la legna si taglia al bosco e si porta al magazzino, la
## casa si costruisce alla porta del cantiere.
const ACTION_CHOP: int = 6
const ACTION_BUILD: int = 7
const ACTION_COUNT: int = 8
const ACTION_KEYS: PackedStringArray = [
	"none", "eat", "collect", "sleep", "socialize", "idle", "chop", "build",
]

## Cause di morte: la prima voce è «nessuna» (persona viva).
const CAUSE_NONE: int = 0
const CAUSE_HUNGER: int = 1
const CAUSE_EXHAUSTION: int = 2
const CAUSE_OLD_AGE: int = 3
const CAUSE_ILLNESS: int = 4
const CAUSE_DIVINE: int = 5
const CAUSE_COUNT: int = 6
const CAUSE_KEYS: PackedStringArray = ["none", "hunger", "exhaustion", "old_age", "illness", "divine"]

## Quante generazioni in su contano come parentela stretta: genitori Nonni
## (due passi) coprono fratelli, zii, nipoti e cugini primi.
const KIN_DEPTH: int = 2

## Una voce per persona, nello stesso ordine: l'indice della tabella è l'id.
var first_name: PackedStringArray = PackedStringArray()
var surname: PackedStringArray = PackedStringArray()
var sex: PackedByteArray = PackedByteArray()
var birth_tick: PackedInt32Array = PackedInt32Array()
var mother: PackedInt32Array = PackedInt32Array()
var father: PackedInt32Array = PackedInt32Array()
var partner: PackedInt32Array = PackedInt32Array()
var house: PackedInt32Array = PackedInt32Array()
var alive: PackedByteArray = PackedByteArray()
var death_cause: PackedByteArray = PackedByteArray()
var death_tick: PackedInt32Array = PackedInt32Array()
var pos_x: PackedInt32Array = PackedInt32Array()
var pos_y: PackedInt32Array = PackedInt32Array()
var target_x: PackedInt32Array = PackedInt32Array()
var target_y: PackedInt32Array = PackedInt32Array()
var action: PackedInt32Array = PackedInt32Array()
## Bisogni e salute in 0..1 (1 = pieno).
var hunger: PackedFloat32Array = PackedFloat32Array()
var energy: PackedFloat32Array = PackedFloat32Array()
var social: PackedFloat32Array = PackedFloat32Array()
var health: PackedFloat32Array = PackedFloat32Array()
## Cibo raccolto e non ancora depositato nel magazzino.
var carried_food: PackedInt32Array = PackedInt32Array()
## Legna tagliata e non ancora depositata (nel magazzino o al cantiere).
var carried_wood: PackedInt32Array = PackedInt32Array()
## Tick di lavoro che restano da fare sul posto (tagliare il bosco, lavorare al
## cantiere): a zero la persona cambia fase o chiude l'obiettivo.
var work_left: PackedInt32Array = PackedInt32Array()
## Casella di bosco scelta per tagliare (indice della natura), -1 = nessuna.
var wood_cell: PackedInt32Array = PackedInt32Array()
## Cantiere su cui sta lavorando (indice del villaggio), -1 = nessuno.
var job_site: PackedInt32Array = PackedInt32Array()
## Personalità: tre tratti in 0..1.
var trait_industrious: PackedFloat32Array = PackedFloat32Array()
var trait_sociable: PackedFloat32Array = PackedFloat32Array()
var trait_cautious: PackedFloat32Array = PackedFloat32Array()
## Tick in cui nascerà il figlio in grembo; -1 = nessuna gravidanza.
var pregnancy_due: PackedInt32Array = PackedInt32Array()
## Pianta di cibo ricordata dalla persona e giorno in cui l'ha scelta: sono
## una scorciatoia per non cercare ogni ora, quindi fanno parte dello stato.
var food_spot: PackedInt32Array = PackedInt32Array()
var food_spot_day: PackedInt32Array = PackedInt32Array()
## Cammino in corso verso l'obiettivo, calcolato una volta sola quando
## l'obiettivo viene fissato: indici di casella (y * lato mappa + x) dal punto di
## partenza all'obiettivo compreso. Vuoto = nessun cammino salvato.
var path: Array[PackedInt32Array] = []
## Indice del prossimo passo dentro `path`; 0 = cammino assente o esaurito.
var path_step: PackedInt32Array = PackedInt32Array()
## Obiettivi che oggi si sono rivelati irraggiungibili (indici di casella) e
## giorno a cui si riferisce la lista: a ogni nuova giornata si riparte vuoti.
var blocked: Array[PackedInt32Array] = []
var blocked_day: PackedInt32Array = PackedInt32Array()
## 1 se la persona è dentro casa (arrivata alla porta e a dormire): chi è dentro
## non si disegna per strada.
var indoors: PackedByteArray = PackedByteArray()
## Versione delle strutture a cui appartiene il cammino salvato: se il villaggio
## cambia (una casa nuova) il cammino va rifatto, altrimenti è ancora buono.
var route_version: PackedInt32Array = PackedInt32Array()

## Salute con cui nasce una persona nuova (dal JSON della vita).
var start_health: float = 1.0

## Numero di persone nelle tabelle, vivi compresi i morti.
func count() -> int:
	return first_name.size()

## Aggiunge una persona in coda alle tabelle e restituisce il suo id.
## I bisogni e la salute partono pieni; la posizione è quella indicata.
func add_person(p_first_name: String, p_surname: String, p_sex: int, p_birth_tick: int,
		p_mother: int, p_father: int, p_house: int, p_x: int, p_y: int,
		p_hunger: float, p_energy: float, p_social: float,
		p_industrious: float, p_sociable: float, p_cautious: float) -> int:
	var id: int = count()
	first_name.append(p_first_name)
	surname.append(p_surname)
	sex.append(p_sex)
	birth_tick.append(p_birth_tick)
	mother.append(p_mother)
	father.append(p_father)
	partner.append(-1)
	house.append(p_house)
	alive.append(1)
	death_cause.append(CAUSE_NONE)
	death_tick.append(-1)
	pos_x.append(p_x)
	pos_y.append(p_y)
	target_x.append(-1)
	target_y.append(-1)
	action.append(ACTION_NONE)
	hunger.append(p_hunger)
	energy.append(p_energy)
	social.append(p_social)
	health.append(clampf(start_health, 0.0, 1.0))
	carried_food.append(0)
	carried_wood.append(0)
	work_left.append(0)
	wood_cell.append(-1)
	job_site.append(-1)
	trait_industrious.append(p_industrious)
	trait_sociable.append(p_sociable)
	trait_cautious.append(p_cautious)
	pregnancy_due.append(-1)
	food_spot.append(-1)
	food_spot_day.append(-1)
	path.append(PackedInt32Array())
	path_step.append(0)
	blocked.append(PackedInt32Array())
	blocked_day.append(-1)
	indoors.append(0)
	route_version.append(0)
	return id

## Vero se l'id esiste ed è di una persona viva.
func is_alive(id: int) -> bool:
	return id >= 0 and id < count() and alive[id] != 0

## Vero se l'id esiste nelle tabelle (vivo o morto).
func exists(id: int) -> bool:
	return id >= 0 and id < count()

func is_female(id: int) -> bool:
	return exists(id) and sex[id] == SEX_FEMALE

## Id delle persone vive, in ordine crescente.
func alive_ids() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for id: int in range(count()):
		if alive[id] != 0:
			ids.append(id)
	return ids

func alive_count() -> int:
	var total: int = 0
	for id: int in range(count()):
		if alive[id] != 0:
			total += 1
	return total

## Giorni vissuti (mai negativi: chi nasce dopo il tick chiesto ha zero anni).
func age_days(id: int, tick: int) -> int:
	if not exists(id):
		return 0
	return maxi(0, tick - birth_tick[id])

@warning_ignore("integer_division")
func age_years(id: int, tick: int) -> int:
	return age_days(id, tick) / WorldClock.TICKS_PER_YEAR

@warning_ignore("integer_division")
func age_days_of_year(id: int, tick: int) -> int:
	return age_days(id, tick) % WorldClock.TICKS_PER_YEAR / WorldClock.TICKS_PER_DAY

## Segna la persona come morta: libera il partner, chiude l'azione in corso e
## annulla la gravidanza. Restituisce l'id del partner rimasto vivo (-1 se non
## c'era), così il chiamante può registrare l'evento e aggiornare le case.
func set_dead(id: int, tick: int, cause: int) -> int:
	if not is_alive(id):
		return -1
	var freed_partner: int = partner[id]
	alive[id] = 0
	death_cause[id] = clampi(cause, 1, CAUSE_COUNT - 1)
	death_tick[id] = tick
	target_x[id] = -1
	target_y[id] = -1
	action[id] = ACTION_NONE
	carried_food[id] = 0
	carried_wood[id] = 0
	work_left[id] = 0
	wood_cell[id] = -1
	job_site[id] = -1
	pregnancy_due[id] = -1
	food_spot[id] = -1
	food_spot_day[id] = -1
	path[id] = PackedInt32Array()
	path_step[id] = 0
	blocked[id] = PackedInt32Array()
	blocked_day[id] = -1
	indoors[id] = 0
	partner[id] = -1
	if freed_partner >= 0:
		partner[freed_partner] = -1
	return freed_partner

## Id dei figli (vivi e morti) di una persona, in ordine di nascita.
func children_of(id: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	if not exists(id):
		return ids
	for other: int in range(count()):
		if mother[other] == id or father[other] == id:
			ids.append(other)
	return ids

## Id dei fratelli (vivi e morti), fratellastri compresi: basta un genitore in
## comune.
func siblings_of(id: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	if not exists(id):
		return ids
	var mum: int = mother[id]
	var dad: int = father[id]
	if mum < 0 and dad < 0:
		return ids
	for other: int in range(count()):
		if other == id:
			continue
		if (mum >= 0 and (mother[other] == mum or father[other] == mum)) \
				or (dad >= 0 and (mother[other] == dad or father[other] == dad)):
			ids.append(other)
	return ids

## Insieme di parenti di sangue entro KIN_DEPTH generazioni in su, sé compresi:
## genitori e nonni (con le loro voci anche ripetute, il dizionario le unisce).
func kin_set(id: int) -> Dictionary:
	var result: Dictionary = {}
	if not exists(id):
		return result
	result[id] = true
	for parent: int in [father[id], mother[id]]:
		if parent < 0 or parent >= count():
			continue
		result[parent] = true
		for grandparent: int in [father[parent], mother[parent]]:
			if grandparent >= 0 and grandparent < count():
				result[grandparent] = true
	return result

## Vero se due persone sono parenti stretti: genitori, figli, fratelli e
## fratellastri, nonni, nipoti, zii e cugini primi. Due persone con un nonno in
## comune (o un genitore in comune) hanno gli insiemi che si toccano.
func is_close_relative(a: int, b: int) -> bool:
	if not exists(a) or not exists(b):
		return false
	if a == b:
		return true
	var set_a: Dictionary = kin_set(a)
	var set_b: Dictionary = kin_set(b)
	for key: Variant in set_b:
		if set_a.has(key):
			return true
	return false

## Id della persona viva che sta sulla casella (x, y), -1 se non c'è nessuno.
## Se ce n'è più di una vince l'id più basso.
func person_at(x: int, y: int) -> int:
	for id: int in range(count()):
		if alive[id] != 0 and pos_x[id] == x and pos_y[id] == y:
			return id
	return -1

## Id della persona viva più vicina a (x, y) entro `radius` caselle (distanza
## di Manhattan), -1 se non ce n'è nessuna. A parità vince l'id più basso.
func nearest_person(x: int, y: int, radius: int) -> int:
	if radius < 0:
		return -1
	var best: int = -1
	var best_distance: int = radius + 1
	for id: int in range(count()):
		if alive[id] == 0:
			continue
		var distance: int = absi(pos_x[id] - x) + absi(pos_y[id] - y)
		if distance <= radius and distance < best_distance:
			best = id
			best_distance = distance
	return best

## Id delle persone VIVE entro `radius` caselle da (x, y) (distanza di
## Manhattan, la stessa di nearest_person), in ordine crescente di id. Raggio
## negativo: nessuno. Chi sta sulla casella stessa (distanza 0) c'è sempre.
func people_within(x: int, y: int, radius: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	if radius < 0:
		return ids
	for id: int in range(count()):
		if alive[id] == 0:
			continue
		if absi(pos_x[id] - x) + absi(pos_y[id] - y) <= radius:
			ids.append(id)
	return ids

## Id delle persone VIVE che stanno socializzando e sono già arrivate sul loro
## obiettivo (azione SOCIALIZE, destinazione fissata e raggiunta): chi è ancora
## in cammino non c'è, e nemmeno chi ha già chiuso l'obiettivo. Ordine crescente
## di id.
func socializing_ids() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for id: int in range(count()):
		if alive[id] == 0 or action[id] != ACTION_SOCIALIZE:
			continue
		var goal_x: int = target_x[id]
		var goal_y: int = target_y[id]
		if goal_x < 0 or goal_y < 0:
			continue
		if pos_x[id] != goal_x or pos_y[id] != goal_y:
			continue
		ids.append(id)
	return ids

## Stato completo delle persone; è anche il formato di salvataggio.
func to_dict() -> Dictionary:
	return {
		"first_name": first_name.duplicate(),
		"surname": surname.duplicate(),
		"sex": sex.duplicate(),
		"birth_tick": birth_tick.duplicate(),
		"mother": mother.duplicate(),
		"father": father.duplicate(),
		"partner": partner.duplicate(),
		"house": house.duplicate(),
		"alive": alive.duplicate(),
		"death_cause": death_cause.duplicate(),
		"death_tick": death_tick.duplicate(),
		"pos_x": pos_x.duplicate(),
		"pos_y": pos_y.duplicate(),
		"target_x": target_x.duplicate(),
		"target_y": target_y.duplicate(),
		"action": action.duplicate(),
		"hunger": hunger.duplicate(),
		"energy": energy.duplicate(),
		"social": social.duplicate(),
		"health": health.duplicate(),
		"carried_food": carried_food.duplicate(),
		"carried_wood": carried_wood.duplicate(),
		"work_left": work_left.duplicate(),
		"wood_cell": wood_cell.duplicate(),
		"job_site": job_site.duplicate(),
		"trait_industrious": trait_industrious.duplicate(),
		"trait_sociable": trait_sociable.duplicate(),
		"trait_cautious": trait_cautious.duplicate(),
		"pregnancy_due": pregnancy_due.duplicate(),
		"food_spot": food_spot.duplicate(),
		"food_spot_day": food_spot_day.duplicate(),
		"path": _lists_table(path),
		"path_step": path_step.duplicate(),
		"blocked": _lists_table(blocked),
		"blocked_day": blocked_day.duplicate(),
		"indoors": indoors.duplicate(),
		"route_version": route_version.duplicate(),
	}

func from_dict(d: Dictionary) -> void:
	first_name = PackedStringArray(d.get("first_name", PackedStringArray()))
	surname = PackedStringArray(d.get("surname", PackedStringArray()))
	sex = _byte_table(d.get("sex", null))
	birth_tick = _int_table(d.get("birth_tick", null))
	mother = _int_table(d.get("mother", null))
	father = _int_table(d.get("father", null))
	partner = _int_table(d.get("partner", null))
	house = _int_table(d.get("house", null))
	alive = _byte_table(d.get("alive", null))
	death_cause = _byte_table(d.get("death_cause", null))
	death_tick = _int_table(d.get("death_tick", null))
	pos_x = _int_table(d.get("pos_x", null))
	pos_y = _int_table(d.get("pos_y", null))
	target_x = _int_table(d.get("target_x", null))
	target_y = _int_table(d.get("target_y", null))
	action = _int_table(d.get("action", null))
	hunger = _float_table(d.get("hunger", null))
	energy = _float_table(d.get("energy", null))
	social = _float_table(d.get("social", null))
	health = _float_table(d.get("health", null))
	carried_food = _int_table(d.get("carried_food", null))
	var total: int = count()
	carried_wood = _fit_int_table(d.get("carried_wood", null), total, 0)
	work_left = _fit_int_table(d.get("work_left", null), total, 0)
	wood_cell = _fit_int_table(d.get("wood_cell", null), total, -1)
	job_site = _fit_int_table(d.get("job_site", null), total, -1)
	trait_industrious = _float_table(d.get("trait_industrious", null))
	trait_sociable = _float_table(d.get("trait_sociable", null))
	trait_cautious = _float_table(d.get("trait_cautious", null))
	pregnancy_due = _int_table(d.get("pregnancy_due", null))
	food_spot = _int_table(d.get("food_spot", null))
	food_spot_day = _int_table(d.get("food_spot_day", null))
	path = _lists_from(d.get("path", null), count())
	path_step = _fit_int_table(d.get("path_step", null), count(), 0)
	blocked = _lists_from(d.get("blocked", null), count())
	blocked_day = _fit_int_table(d.get("blocked_day", null), count(), -1)
	indoors = _fit_byte_table(d.get("indoors", null), count(), 0)
	route_version = _fit_int_table(d.get("route_version", null), count(), 0)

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
	for i: int in range(list.size()):
		result[i] = int(list[i])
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
	for i: int in range(list.size()):
		result[i] = int(list[i])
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
	for i: int in range(list.size()):
		result[i] = float(list[i])
	return result

## Tabella per persona allineata al numero di persone: un salvataggio corto o
## lungo viene completato col valore di riempimento, così l'id resta l'indice.
static func _fit_int_table(saved: Variant, total: int, filler: int) -> PackedInt32Array:
	var table: PackedInt32Array = _int_table(saved)
	if table.size() == total:
		return table
	var fitted: PackedInt32Array = PackedInt32Array()
	fitted.resize(total)
	fitted.fill(filler)
	var shared: int = mini(total, table.size())
	for index: int in range(shared):
		fitted[index] = table[index]
	return fitted

## Tabella di stringhe salvata e allineata a `total` voci: quelle che mancano
## restano vuote, così l'indice resta la casa (o il cantiere).
static func _string_table(saved: Variant, total: int) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if saved is PackedStringArray:
		result = (saved as PackedStringArray).duplicate()
	elif saved is Array:
		for value: Variant in saved:
			result.append(str(value))
	if result.size() == total:
		return result
	var fitted: PackedStringArray = PackedStringArray()
	fitted.resize(total)
	fitted.fill("")
	var shared: int = mini(total, result.size())
	for index: int in range(shared):
		fitted[index] = result[index]
	return fitted

## Tabella di byte allineata a `total` voci, con lo stesso riempimento delle
## altre tabelle.
static func _fit_byte_table(saved: Variant, total: int, filler: int) -> PackedByteArray:
	var table: PackedByteArray = _byte_table(saved)
	if table.size() == total:
		return table
	var fitted: PackedByteArray = PackedByteArray()
	fitted.resize(total)
	fitted.fill(filler)
	var shared: int = mini(total, table.size())
	for index: int in range(shared):
		fitted[index] = table[index]
	return fitted

## Liste per persona (cammini, obiettivi bloccati) in forma salvabile: un Array
## semplice con una PackedInt32Array per persona, in ordine di id.
static func _lists_table(lists: Array[PackedInt32Array]) -> Array:
	var saved: Array = []
	for list: PackedInt32Array in lists:
		saved.append(list.duplicate())
	return saved

## Ricostruisce le liste per persona da un salvataggio, una per persona viva o
## morta: quelle che mancano restano vuote.
static func _lists_from(saved: Variant, total: int) -> Array[PackedInt32Array]:
	var lists: Array[PackedInt32Array] = []
	var source: Array = []
	if saved is Array:
		source = saved
	for index: int in range(total):
		if index < source.size():
			lists.append(_int_table(source[index]))
		else:
			lists.append(PackedInt32Array())
	return lists
