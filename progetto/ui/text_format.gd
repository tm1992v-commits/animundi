# SPDX-License-Identifier: AGPL-3.0-or-later
class_name UIText
extends RefCounted
## Le parole dell'interfaccia: nomi di stagioni, biomi, azioni, cause di morte,
## date di gioco e frasi della cronaca, della biografia e del Libro degli
## interventi.
##
## Tutto passa dal traduttore (`TranslationServer`, cioè le stesse traduzioni di
## `tr()`), così una frase esiste in italiano e in inglese e i test possono
## controllare che ogni chiave ci sia davvero. Solo funzioni statiche e pure:
## leggono il mondo (eventi, persone, orologio) e non lo cambiano mai.

## Chiavi delle tabelle: l'ordine è quello delle costanti di `sim/`.
const SEASON_KEYS: PackedStringArray = [
	"season_spring", "season_summer", "season_autumn", "season_winter",
]
const BIOME_KEYS: PackedStringArray = [
	"biome_water", "biome_sand", "biome_grass", "biome_forest", "biome_hill",
	"biome_rock", "biome_snow",
]
const ACTION_KEYS: PackedStringArray = [
	"action_none", "action_eat", "action_collect", "action_sleep", "action_socialize",
	"action_idle",
]
const CAUSE_KEYS: PackedStringArray = [
	"cause_none", "cause_hunger", "cause_exhaustion", "cause_old_age", "cause_illness",
	"cause_divine",
]
const SEX_KEYS: PackedStringArray = ["sex_male", "sex_female"]

## Tipi di evento che finiscono nella cronaca.
const CHRONICLE_TYPES: PackedStringArray = [
	"birth", "couple", "house_built", "death", "village_founded",
	"divine_heal", "divine_harm", "divine_kill",
]
## Tipi di evento che finiscono nel Libro degli interventi.
const BOOK_TYPES: PackedStringArray = ["divine_heal", "divine_harm", "divine_kill"]

## Lingua non pronta (per esempio un test): la frase da sola, senza traduzione.
const UNKNOWN_PREFIX: String = "?"
## Quante voci di biografia si mostrano al massimo.
const BIOGRAPHY_LIMIT: int = 40
## Quante voci di cronaca e di Libro si mostrano al massimo.
const CHRONICLE_LIMIT: int = 40
const BOOK_LIMIT: int = 40

## Tutte le chiavi che l'interfaccia usa nella propria lingua: è il manifesto
## delle traduzioni. Il test controlla che combaci con `i18n/strings.csv`
## (nessuna chiave inventata, nessuna frase dimenticata) e che ogni testo esista
## in italiano e in inglese.
const ALL_KEYS: PackedStringArray = [
	"season_spring", "season_summer", "season_autumn", "season_winter",
	"biome_water", "biome_sand", "biome_grass", "biome_forest", "biome_hill",
	"biome_rock", "biome_snow", "biome_unknown",
	"action_none", "action_eat", "action_collect", "action_sleep", "action_socialize",
	"action_idle",
	"cause_none", "cause_hunger", "cause_exhaustion", "cause_old_age", "cause_illness",
	"cause_divine",
	"sex_male", "sex_female",
	"date_format",
	"bio_born_m", "bio_born_f", "bio_born_before_m", "bio_born_before_f",
	"bio_couple_m", "bio_couple_f", "bio_child_m", "bio_child_f", "bio_house",
	"bio_died_m", "bio_died_f", "bio_heal_m", "bio_heal_f", "bio_harm_m", "bio_harm_f",
	"bio_kill_m", "bio_kill_f",
	"chron_birth", "chron_couple", "chron_house", "chron_death", "chron_founded",
	"chron_divine_heal", "chron_divine_harm", "chron_divine_kill",
	"chronicle_title", "chronicle_empty", "book_title", "book_empty",
	"book_heal_head", "book_harm_head", "book_kill_head", "book_health_change",
	"book_health_death", "book_death_consequence",
	"book_later_title", "book_coming_soon",
	"card_age", "card_alive_m", "card_alive_f", "card_dead_m", "card_dead_f",
	"card_health", "card_hunger", "card_energy", "card_social", "card_action",
	"card_house", "card_no_house", "card_pregnant", "card_family", "card_parents",
	"card_partner", "card_children", "card_siblings", "card_biography",
	"card_no_biography", "card_powers", "card_follow", "card_follow_stop", "card_close",
	"power_heal", "power_harm", "power_kill", "power_kill_question", "power_kill_yes",
	"power_cancel",
	"hud_title_date", "hud_compact_date", "hud_stats", "hud_speed_line", "hud_fps",
	"speed_paused", "speed_stopped", "hud_seed", "hud_new_world", "hud_chronicle",
	"hud_book", "hud_island", "hud_language", "language_italian", "language_english",
	"hud_outside", "hud_hover", "hud_cell", "hud_cell_detail",
	"toast_heal", "toast_harm", "toast_kill", "toast_heal_unneeded",
]

## Testo tradotto di una chiave (stringa vuota se la chiave non c'è).
static func text(key: String) -> String:
	return TranslationServer.translate(key)

## Nome tradotto della stagione `season` (0 = primavera).
static func season_name(season: int) -> String:
	return _keyed(SEASON_KEYS, season)

## Nome tradotto del bioma `biome_id` (`TerrainMap.BIOME_*`).
static func biome_name(biome_id: int) -> String:
	if biome_id < 0 or biome_id >= BIOME_KEYS.size():
		return text("biome_unknown")
	return text(BIOME_KEYS[biome_id])

## Nome tradotto dell'azione (`LifePopulation.ACTION_*`).
static func action_name(action_id: int) -> String:
	return _keyed(ACTION_KEYS, action_id)

## Nome tradotto della causa di morte (`LifePopulation.CAUSE_*`).
static func cause_name(cause_id: int) -> String:
	return _keyed(CAUSE_KEYS, cause_id)

## Nome tradotto del sesso (`LifePopulation.SEX_*`).
static func sex_name(sex: int) -> String:
	return _keyed(SEX_KEYS, sex)

## Chiave con desinenza del sesso: `bio_born` + `_f` per le femmine, `_m` per i
## maschi.
static func gendered(base: String, female: bool) -> String:
	return base + ("_f" if female else "_m")

## Stagione (0-3) di un tick dell'orologio del mondo.
@warning_ignore("integer_division")
static func season_of(tick: int) -> int:
	return (tick / WorldClock.TICKS_PER_SEASON) % WorldClock.SEASONS_PER_YEAR

## Anno (0 = primo anno) di un tick dell'orologio del mondo.
@warning_ignore("integer_division")
static func year_of(tick: int) -> int:
	return tick / WorldClock.TICKS_PER_YEAR

## Giorno dentro la stagione (0-29) di un tick.
@warning_ignore("integer_division")
static func day_of(tick: int) -> int:
	return (tick / WorldClock.TICKS_PER_DAY) % WorldClock.DAYS_PER_SEASON

## Stagione in minuscolo, per le frasi («in primavera dell'anno 1»).
static func season_in_sentence(tick: int) -> String:
	return season_name(season_of(tick)).to_lower()

## Anno come lo legge il giocatore: il primo anno è l'anno 1.
static func year_in_sentence(tick: int) -> int:
	return year_of(tick) + 1

## Data di gioco in parole: «Primavera · anno 1 · giorno 3».
static func date_text(tick: int) -> String:
	return text("date_format") % [season_name(season_of(tick)), year_in_sentence(tick),
			day_of(tick) + 1]

## Percentuale intera (0-100) di un valore 0.0-1.0.
static func percent(value: float) -> int:
	return clampi(roundi(value * 100.0), 0, 100)

## Nome completo di una persona, con la cache della schermata; stringa vuota se
## l'id non esiste.
static func person_name_cached(life: LifeSystem, id: int, cache: Dictionary) -> String:
	if id < 0 or life == null:
		return ""
	if cache.has(id):
		return str(cache[id])
	var info: Dictionary = life.person_info(id)
	var name: String = str(info.get("full_name", ""))
	cache[id] = name
	return name

## Nome completo di una persona, senza cache (una chiamata sola).
static func person_name(life: LifeSystem, id: int) -> String:
	return person_name_cached(life, id, {})

## Vero se l'evento è di un tipo che la cronaca mostra.
static func is_chronicle_event(event: Dictionary) -> bool:
	return CHRONICLE_TYPES.has(str(event.get("type", "")))

# --- cronaca e Libro degli interventi ---------------------------------------

## Ultime voci della cronaca, dalla più recente. Ogni voce ha `key`, `text`,
## `person` (id da aprire, -1 se nessuno), `tick` e `date`.
static func chronicle_entries(world: World, life: LifeSystem, limit: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if world == null:
		return entries
	var cache: Dictionary = {}
	var id: int = world.events.count()
	while id >= 1 and entries.size() < limit:
		var event: Dictionary = world.events.get_event(id)
		id -= 1
		if event.is_empty() or not is_chronicle_event(event):
			continue
		var entry: Dictionary = event_entry(event, life, cache)
		if not entry.is_empty():
			entries.append(entry)
	return entries

## Voci del Libro degli interventi (gli eventi `divine_*`, cioè i comandi
## divini accettati), dalla più recente: cosa, quando, su chi e la conseguenza
## diretta.
static func book_entries(world: World, life: LifeSystem, limit: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if world == null:
		return entries
	var cache: Dictionary = {}
	var id: int = world.events.count()
	while id >= 1 and entries.size() < limit:
		var event: Dictionary = world.events.get_event(id)
		id -= 1
		if event.is_empty() or not BOOK_TYPES.has(str(event.get("type", ""))):
			continue
		var entry: Dictionary = book_entry(event, life, cache)
		if not entry.is_empty():
			entries.append(entry)
	return entries

## Una voce di cronaca da un evento; {} se l'evento non si sa raccontare.
static func event_entry(event: Dictionary, life: LifeSystem, cache: Dictionary) -> Dictionary:
	var type: String = str(event.get("type", ""))
	var tick: int = int(event.get("tick", 0))
	var subject: int = int(event.get("subject", -1))
	var data: Dictionary = event.get("data", {})
	var date: String = date_text(tick)
	var key: String = ""
	var args: Array = []
	var person: int = subject
	match type:
		"birth":
			key = "chron_birth"
			args = [person_name_cached(life, subject, cache), date]
		"couple":
			var partner: int = int(data.get("partner", -1))
			key = "chron_couple"
			args = [person_name_cached(life, subject, cache),
					person_name_cached(life, partner, cache), date]
		"house_built":
			key = "chron_house"
			args = [person_name_cached(life, subject, cache), date]
		"death":
			key = "chron_death"
			args = [person_name_cached(life, subject, cache),
					cause_name(_cause_index(str(data.get("cause", "")))),
					int(data.get("age_years", 0)), date]
		"village_founded":
			key = "chron_founded"
			args = [int(data.get("population", 0)), date]
			person = -1
		"divine_heal":
			key = "chron_divine_heal"
			args = [person_name_cached(life, subject, cache), date]
		"divine_harm":
			key = "chron_divine_harm"
			args = [person_name_cached(life, subject, cache), date]
		"divine_kill":
			key = "chron_divine_kill"
			args = [person_name_cached(life, subject, cache), date]
		_:
			return {}
	return {
		"key": key,
		"text": text(key) % args,
		"person": person,
		"tick": tick,
		"date": date,
	}

## Una voce del Libro degli interventi da un evento `divine_*`; {} se l'evento
## non è un intervento.
static func book_entry(event: Dictionary, life: LifeSystem, cache: Dictionary) -> Dictionary:
	var type: String = str(event.get("type", ""))
	if not BOOK_TYPES.has(type):
		return {}
	var tick: int = int(event.get("tick", 0))
	var subject: int = int(event.get("subject", -1))
	var data: Dictionary = event.get("data", {})
	var name: String = person_name_cached(life, subject, cache)
	var date: String = date_text(tick)
	var head: String = ""
	var consequence: String = ""
	var before: int = percent(float(data.get("health_before", 0.0)))
	match type:
		"divine_heal":
			head = text("book_heal_head") % [name, date]
			consequence = text("book_health_change") % [before,
					percent(float(data.get("health_after", 1.0)))]
		"divine_harm":
			var after: int = percent(float(data.get("health_after", 0.0)))
			head = text("book_harm_head") % [name, date]
			if after <= 0:
				consequence = text("book_health_death") % before
			else:
				consequence = text("book_health_change") % [before, after]
		"divine_kill":
			head = text("book_kill_head") % [name, date]
			consequence = text("book_death_consequence") % name
		_:
			return {}
	return {
		"key": type,
		"text": head + "\n" + consequence,
		"person": subject,
		"tick": tick,
		"date": date,
	}

# --- riga dei poteri ---------------------------------------------------------

## Frase della riga che racconta un potere andato a segno, da un evento del
## registro; stringa vuota se l'evento non è un potere divino. Racconta la
## salute prima e dopo (o dice che la persona stava già bene, quando la
## guarigione non cambia la salute).
static func power_toast(event: Dictionary, life: LifeSystem) -> String:
	var type: String = str(event.get("type", ""))
	if not BOOK_TYPES.has(type):
		return ""
	var subject: int = int(event.get("subject", -1))
	var name: String = person_name(life, subject)
	if name.is_empty():
		name = str(subject)
	var data: Dictionary = event.get("data", {})
	var before: float = float(data.get("health_before", 0.0))
	var before_percent: int = percent(before)
	match type:
		"divine_heal":
			var after: int = percent(float(data.get("health_after", 1.0)))
			if before_percent >= 100:
				return text("toast_heal_unneeded") % name
			return text("toast_heal") % [name, before_percent, after]
		"divine_harm":
			var after_harm: int = percent(float(data.get("health_after", 0.0)))
			return text("toast_harm") % [name, before_percent, after_harm]
		"divine_kill":
			return text("toast_kill") % name
	return ""

# --- biografia ---------------------------------------------------------------

## Biografia di una persona, dalla più vecchia: nascita, unioni, figli, case,
## interventi divini e morte. Ogni voce ha `key`, `text`, `person` (chi si apre
## toccandola), `tick`. Anche per i morti la storia resta.
static func biography(world: World, life: LifeSystem, id: int,
		limit: int = BIOGRAPHY_LIMIT) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if world == null or life == null or id < 0:
		return entries
	var info: Dictionary = life.person_info(id)
	if info.is_empty():
		return entries
	var cache: Dictionary = {}
	var female: bool = int(info.get("sex", LifePopulation.SEX_MALE)) == LifePopulation.SEX_FEMALE
	var born_tick: int = int(info.get("born_tick", 0))
	cache[id] = str(info.get("full_name", ""))
	var born_key: String = gendered("bio_born", female)
	var born_text: String = ""
	if born_tick < 0:
		# Gli adulti del primo giorno sono nati prima che il mondo cominciasse.
		born_key = gendered("bio_born_before", female)
		born_text = text(born_key)
	else:
		born_text = text(born_key) % [season_in_sentence(born_tick),
				year_in_sentence(born_tick)]
	entries.append({
		"key": born_key,
		"text": born_text,
		"person": id,
		"tick": born_tick,
	})
	for event: Dictionary in world.events.by_subject(id):
		var entry: Dictionary = biography_event(event, life, cache, female)
		if not entry.is_empty():
			entries.append(entry)
	for child: int in Array(info.get("children", [])):
		var child_info: Dictionary = life.person_info(child)
		var child_female: bool = int(child_info.get("sex", 0)) == LifePopulation.SEX_FEMALE
		var birth: Dictionary = first_event_of_type(world, child, "birth")
		var born: int = int(info.get("born_tick", 0))
		var child_tick: int = born if birth.is_empty() else int(birth.get("tick", born))
		var key: String = gendered("bio_child", child_female)
		entries.append({
			"key": key,
			"text": text(key) % person_name_cached(life, child, cache),
			"person": child,
			"tick": child_tick,
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("tick", 0)) < int(b.get("tick", 0)))
	if entries.size() > limit:
		var trimmed: Array[Dictionary] = []
		trimmed.append(entries[0])
		for index: int in range(entries.size() - (limit - 1), entries.size()):
			trimmed.append(entries[index])
		return trimmed
	return entries

## Una voce di biografia da un evento del registro; {} se l'evento non si
## racconta nella storia di quella persona (la nascita si aggiunge a parte).
static func biography_event(event: Dictionary, life: LifeSystem, cache: Dictionary,
		female: bool) -> Dictionary:
	var type: String = str(event.get("type", ""))
	var tick: int = int(event.get("tick", 0))
	var data: Dictionary = event.get("data", {})
	var key: String = ""
	var args: Array = []
	var person: int = int(event.get("subject", -1))
	match type:
		"couple":
			key = gendered("bio_couple", female)
			args = [person_name_cached(life, int(data.get("partner", -1)), cache),
					season_in_sentence(tick), year_in_sentence(tick)]
			person = int(data.get("partner", -1))
		"house_built":
			key = "bio_house"
		"death":
			key = gendered("bio_died", female)
			args = [cause_name(_cause_index(str(data.get("cause", "")))),
					int(data.get("age_years", 0))]
		"divine_heal":
			key = gendered("bio_heal", female)
		"divine_harm":
			key = gendered("bio_harm", female)
		"divine_kill":
			key = gendered("bio_kill", female)
		_:
			return {}
	return {
		"key": key,
		"text": text(key) % args,
		"person": person,
		"tick": tick,
	}

## Primo evento di quel tipo registrato per una persona ({} se non c'è).
static func first_event_of_type(world: World, id: int, type: String) -> Dictionary:
	if world == null:
		return {}
	for event: Dictionary in world.events.by_subject(id):
		if str(event.get("type", "")) == type:
			return event
	return {}

## Indice della causa a partire dal suo nome (`LifePopulation.CAUSE_KEYS`).
static func _cause_index(key: String) -> int:
	return maxi(0, LifePopulation.CAUSE_KEYS.find(key))

## Nome tradotto della chiave numero `index`, con l'ultima come ripiego.
static func _keyed(keys: PackedStringArray, index: int) -> String:
	if keys.is_empty():
		return ""
	return text(keys[clampi(index, 0, keys.size() - 1)])
