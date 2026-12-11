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
	"action_idle", "action_chop", "action_build",
]
const CAUSE_KEYS: PackedStringArray = [
	"cause_none", "cause_hunger", "cause_exhaustion", "cause_old_age", "cause_illness",
	"cause_divine",
]
const SEX_KEYS: PackedStringArray = ["sex_male", "sex_female"]

## Tipi di evento che finiscono nella cronaca. `miracle_witnessed` resta fuori
## di proposito: sarebbe un doppione della voce del potere.
const CHRONICLE_TYPES: PackedStringArray = [
	"birth", "couple", "house_built", "death", "village_founded",
	"divine_heal", "divine_harm", "divine_kill",
	"miracle_forgotten", "place_born", "place_faded",
]
## Tipi di evento che finiscono nel Libro degli interventi.
const BOOK_TYPES: PackedStringArray = ["divine_heal", "divine_harm", "divine_kill"]
## Quanti ricordi mostra la scheda di una persona, dal più forte.
const MEMORY_LIMIT: int = 8
## Pallini dell'indicatore di forza di un ricordo («●●●○○»).
const MEMORY_DOTS: int = 5
const MEMORY_DOT_FULL: String = "●"
const MEMORY_DOT_EMPTY: String = "○"
## Soglie dell'umore del villaggio, su fede e paura medi (0-1):
## - con nessun credente e tutte e due sotto `MOOD_SPARK` (5 %) il villaggio
##   «non ti conosce»;
## - con tutte e due da `MOOD_STRONG` (35 %) in su «ti venera e ti teme»;
## - altrimenti vince la sensazione più forte (a pari merito, la fede).
const MOOD_SPARK: float = 0.05
const MOOD_STRONG: float = 0.35
## Chiavi brevi dell'umore per la barra compatta, per chiave lunga.
const MOOD_SHORT_KEYS: Dictionary = {
	"hud_mood_love": "hud_mood_short_love",
	"hud_mood_fear": "hud_mood_short_fear",
	"hud_mood_both": "hud_mood_short_both",
	"hud_mood_none": "hud_mood_short_none",
}
## Quante caselle di distanza dalla piazza fanno dire «vicino alla piazza».
const PLACE_NEAR_PLAZA: int = 10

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
	"action_idle", "action_chop", "action_build", "action_carry_wood",
	"cause_none", "cause_hunger", "cause_exhaustion", "cause_old_age", "cause_illness",
	"cause_divine",
	"sex_male", "sex_female",
	"date_format",
	"bio_born_m", "bio_born_f", "bio_born_before_m", "bio_born_before_f",
	"bio_couple_m", "bio_couple_f", "bio_child_m", "bio_child_f", "bio_house",
	"bio_died_m", "bio_died_f", "bio_heal_m", "bio_heal_f", "bio_harm_m", "bio_harm_f",
	"bio_kill_m", "bio_kill_f",
	"chron_birth", "chron_couple", "chron_house", "chron_house_help", "chron_death",
	"chron_founded",
	"chron_divine_heal", "chron_divine_harm", "chron_divine_kill",
	"chron_forgotten_heal", "chron_forgotten_harm",
	"chron_place_born_sacred_near", "chron_place_born_sacred_far",
	"chron_place_born_cursed_near", "chron_place_born_cursed_far",
	"chron_place_faded_sacred", "chron_place_faded_cursed",
	"chronicle_title", "chronicle_empty", "book_title", "book_empty",
	"book_heal_head", "book_harm_head", "book_kill_head", "book_health_change",
	"book_health_death", "book_death_consequence", "book_seen_by", "book_forgotten",
	"book_later_title", "book_coming_soon",
	"memory_seen_gift", "memory_heard_gift", "memory_seen_punishment",
	"memory_heard_punishment",
	"card_age", "card_alive_m", "card_alive_f", "card_dead_m", "card_dead_f",
	"card_health", "card_hunger", "card_energy", "card_social", "card_action",
	"card_house", "card_no_house", "card_at_home", "card_pregnant", "card_family", "card_parents",
	"card_partner", "card_children", "card_siblings", "card_biography",
	"card_no_biography", "card_powers", "card_follow", "card_follow_stop", "card_close",
	"card_belief", "card_faith", "card_fear", "card_no_memory",
	"power_heal", "power_harm", "power_kill", "power_kill_question", "power_kill_yes",
	"power_cancel",
	"hud_title_date", "hud_compact_date", "hud_stats", "hud_speed_line", "hud_fps",
	"speed_paused", "speed_stopped", "hud_seed", "hud_new_world", "hud_chronicle",
	"hud_book", "hud_island", "hud_language", "language_italian", "language_english",
	"hud_mood_love", "hud_mood_fear", "hud_mood_both", "hud_mood_none",
	"hud_mood_short_love", "hud_mood_short_fear", "hud_mood_short_both",
	"hud_mood_short_none",
	"hud_outside", "hud_hover", "hud_cell", "hud_cell_detail",
	"hud_cell_place_sacred", "hud_cell_place_cursed",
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
		var entry: Dictionary = event_entry(event, life, cache, world)
		if not entry.is_empty():
			entries.append(entry)
	return entries

## Voci del Libro degli interventi (gli eventi `divine_*`, cioè i comandi
## divini accettati), dalla più recente: cosa, quando, su chi, la conseguenza
## diretta e cosa ne resta oggi (quanti l'hanno visto, quanti lo ricordano o in
## che anno è stato dimenticato).
static func book_entries(world: World, life: LifeSystem, limit: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if world == null:
		return entries
	var cache: Dictionary = {}
	var belief: BeliefSystem = belief_of(world)
	var id: int = world.events.count()
	while id >= 1 and entries.size() < limit:
		var event: Dictionary = world.events.get_event(id)
		id -= 1
		if event.is_empty() or not BOOK_TYPES.has(str(event.get("type", ""))):
			continue
		var entry: Dictionary = book_entry(event, life, cache, belief)
		if not entry.is_empty():
			entries.append(entry)
	return entries

## Il blocco «credenze» del mondo (null se non c'è): da lì si legge cosa pensa
## la gente e cosa è rimasto dei miracoli.
static func belief_of(world: World) -> BeliefSystem:
	if world == null:
		return null
	return world.get_system(BeliefSystem.SYSTEM_NAME) as BeliefSystem

## Una voce di cronaca da un evento; {} se l'evento non si sa raccontare.
## `world` serve a leggere l'evento a cui rimandano i racconti dei miracoli
## (`miracle_forgotten`) e a sapere dov'è la piazza per i luoghi sacri.
static func event_entry(event: Dictionary, life: LifeSystem, cache: Dictionary,
		world: World = null) -> Dictionary:
	var type: String = str(event.get("type", ""))
	var tick: int = int(event.get("tick", 0))
	var subject: int = int(event.get("subject", -1))
	var data: Dictionary = event.get("data", {})
	var date: String = date_text(tick)
	var key: String = ""
	var args: Array = []
	var person: int = subject
	## Casella del luogo (per la voce che si tocca e sposta la camera).
	var place_x: int = -1
	var place_y: int = -1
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
			var helper: int = int(data.get("helper", -1))
			var helper_name: String = ""
			if helper >= 0:
				helper_name = person_name_cached(life, helper, cache)
			if helper_name.is_empty():
				key = "chron_house"
				args = [person_name_cached(life, subject, cache), date]
			else:
				key = "chron_house_help"
				args = [person_name_cached(life, subject, cache), helper_name, date]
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
		"miracle_forgotten":
			# `subject` è l'id dell'evento divino dimenticato: da lì si sa chi
			# era e se era un dono o una punizione.
			var divine: Dictionary = {} if world == null else world.events.get_event(subject)
			if divine.is_empty():
				return {}
			var divine_subject: int = int(divine.get("subject", -1))
			var divine_name: String = person_name_cached(life, divine_subject, cache)
			if divine_name.is_empty():
				return {}
			key = "chron_forgotten_heal" if str(divine.get("type", "")) == "divine_heal" \
					else "chron_forgotten_harm"
			args = [divine_name, date]
			person = divine_subject
		"place_born":
			var born_kind: String = str(data.get("kind", BeliefSystem.KIND_SACRED))
			place_x = int(data.get("x", -1))
			place_y = int(data.get("y", -1))
			person = -1
			if _near_plaza(world, life, place_x, place_y):
				key = "chron_place_born_cursed_near" \
						if born_kind == BeliefSystem.KIND_CURSED \
						else "chron_place_born_sacred_near"
				args = [date]
			else:
				key = "chron_place_born_cursed_far" \
						if born_kind == BeliefSystem.KIND_CURSED \
						else "chron_place_born_sacred_far"
				args = [place_x, place_y, date]
		"place_faded":
			var faded_kind: String = str(data.get("kind", BeliefSystem.KIND_SACRED))
			place_x = int(data.get("x", -1))
			place_y = int(data.get("y", -1))
			person = -1
			key = "chron_place_faded_cursed" if faded_kind == BeliefSystem.KIND_CURSED \
					else "chron_place_faded_sacred"
			args = [place_x, place_y, date]
		_:
			return {}
	return {
		"key": key,
		"text": text(key) % args,
		"person": person,
		"tick": tick,
		"date": date,
		"x": place_x,
		"y": place_y,
	}

## Una voce del Libro degli interventi da un evento `divine_*`; {} se l'evento
## non è un intervento. Con il blocco «credenze» (`belief`) la voce dice anche
## cosa ne resta oggi: «visto da N · lo ricordano oggi M» o «dimenticato (anno
## X)»; senza quel blocco (o se il miracolo non è ancora passato di lì) la riga
## in più non compare, invece di inventare numeri.
static func book_entry(event: Dictionary, life: LifeSystem, cache: Dictionary,
		belief: BeliefSystem = null) -> Dictionary:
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
	var info: Dictionary = {} if belief == null else belief.miracle_info(int(event.get("id", 0)))
	var leftover: String = miracle_line(info)
	var body: String = head + "\n" + consequence
	if not leftover.is_empty():
		body += "\n" + leftover
	return {
		"key": type,
		"text": body,
		"person": subject,
		"tick": tick,
		"date": date,
		"witnesses": int(info.get("witnesses", 0)),
		"remembering": int(info.get("remembering", 0)),
		"forgotten": bool(info.get("forgotten", false)),
		"forgotten_tick": int(info.get("forgotten_tick", -1)),
	}

## Cosa è rimasto di un miracolo, da `BeliefSystem.miracle_info`: «visto da N ·
## lo ricordano oggi M» oppure «dimenticato (anno X)». Stringa vuota se il
## miracolo non è conosciuto (dizionario vuoto).
static func miracle_line(info: Dictionary) -> String:
	if info.is_empty():
		return ""
	if bool(info.get("forgotten", false)):
		return text("book_forgotten") % year_in_sentence(int(info.get("forgotten_tick", 0)))
	return text("book_seen_by") % [int(info.get("witnesses", 0)),
			int(info.get("remembering", 0))]

# --- ricordi, umore e luoghi -------------------------------------------------

## Ricordi di una persona dal più forte (a parità il più recente), al massimo
## `limit`. Ogni voce ha `key`, `text` tradotto, `strength` (0-1), `dots`
## («●●●○○»), `tick`, `source` («seen»/«heard»), `kind` («gift»/«punishment»),
## `event_id` e `person` (chi è stato toccato dal miracolo). I ricordi che
## rimandano a un evento che il registro non ha più si saltano.
static func memory_entries(world: World, life: LifeSystem, person: int,
		belief: BeliefSystem, limit: int = MEMORY_LIMIT) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if world == null or life == null or belief == null or person < 0:
		return entries
	var cache: Dictionary = {}
	for memory: Dictionary in belief.memories_of(person):
		var event_id: int = int(memory.get("event_id", -1))
		var divine: Dictionary = world.events.get_event(event_id)
		if divine.is_empty():
			continue
		var subject: int = int(divine.get("subject", -1))
		var name: String = person_name_cached(life, subject, cache)
		if name.is_empty():
			continue
		var kind: String = str(memory.get("kind", BeliefSystem.KIND_GIFT))
		var source: String = str(memory.get("source", BeliefSystem.SOURCE_SEEN))
		var strength: float = clampf(float(memory.get("strength", 0.0)), 0.0, 1.0)
		var tick: int = int(memory.get("tick", 0))
		var key: String = _memory_key(source, kind)
		entries.append({
			"key": key,
			"text": text(key) % [name, year_in_sentence(tick)],
			"person": subject,
			"event_id": event_id,
			"tick": tick,
			"strength": strength,
			"dots": dots_for(strength),
			"source": source,
			"kind": kind,
		})
	entries.sort_custom(_memory_before)
	while entries.size() > limit:
		entries.pop_back()
	return entries

## Chiave della frase di un ricordo: vista o sentita dire, dono o punizione.
static func _memory_key(source: String, kind: String) -> String:
	var seen: bool = source != BeliefSystem.SOURCE_HEARD
	if kind == BeliefSystem.KIND_PUNISHMENT:
		return "memory_seen_punishment" if seen else "memory_heard_punishment"
	return "memory_seen_gift" if seen else "memory_heard_gift"

## Ordine dei ricordi: prima il più forte, a parità il più recente.
static func _memory_before(a: Dictionary, b: Dictionary) -> bool:
	var first: float = float(a.get("strength", 0.0))
	var second: float = float(b.get("strength", 0.0))
	if not is_equal_approx(first, second):
		return first > second
	return int(a.get("tick", 0)) > int(b.get("tick", 0))

## Indicatore di forza di un ricordo: `MEMORY_DOTS` pallini, almeno uno pieno.
static func dots_for(strength: float) -> String:
	var filled: int = clampi(roundi(clampf(strength, 0.0, 1.0) * float(MEMORY_DOTS)),
			1, MEMORY_DOTS)
	return MEMORY_DOT_FULL.repeat(filled) + MEMORY_DOT_EMPTY.repeat(MEMORY_DOTS - filled)

## Chiave dell'umore del villaggio, con le soglie di `MOOD_SPARK`/`MOOD_STRONG`.
static func mood_key(mood: Dictionary) -> String:
	var faith: float = clampf(float(mood.get("faith", 0.0)), 0.0, 1.0)
	var fear: float = clampf(float(mood.get("fear", 0.0)), 0.0, 1.0)
	var believers: int = int(mood.get("believers", 0))
	if believers <= 0 and faith < MOOD_SPARK and fear < MOOD_SPARK:
		return "hud_mood_none"
	if faith >= MOOD_STRONG and fear >= MOOD_STRONG:
		return "hud_mood_both"
	if faith >= fear:
		return "hud_mood_love"
	return "hud_mood_fear"

## Frase dell'umore del villaggio: «Il villaggio ti ama (fede 72 %, paura
## 10 %)». In `compact` (schermo stretto) solo l'icona con una parola.
static func mood_text(mood: Dictionary, compact: bool = false) -> String:
	var key: String = mood_key(mood)
	if compact:
		return text(str(MOOD_SHORT_KEYS.get(key, key)))
	if key == "hud_mood_none":
		return text(key)
	return text(key) % [percent(float(mood.get("faith", 0.0))),
			percent(float(mood.get("fear", 0.0)))]

## Riga in più del pannello della casella quando lì c'è un luogo: «Luogo sacro,
## nato nell'anno 1: qui si ricordano 3 doni». Vuota se la casella non è un
## luogo.
static func place_line(belief: BeliefSystem, place: Dictionary) -> String:
	if belief == null or place.is_empty():
		return ""
	var key: String = "hud_cell_place_cursed" \
			if str(place.get("kind", "")) == BeliefSystem.KIND_CURSED \
			else "hud_cell_place_sacred"
	return text(key) % [year_in_sentence(int(place.get("born_tick", 0))),
			place_miracle_count(belief, place)]

## Quanti miracoli di quel tipo (doni per un luogo sacro, punizioni per uno
## maledetto) non sono ancora dimenticati e cadono nell'area del luogo.
static func place_miracle_count(belief: BeliefSystem, place: Dictionary) -> int:
	if belief == null or place.is_empty():
		return 0
	var kind: String = BeliefSystem.KIND_GIFT \
			if str(place.get("kind", "")) == BeliefSystem.KIND_SACRED \
			else BeliefSystem.KIND_PUNISHMENT
	var place_id: int = int(place.get("id", -1))
	var count: int = 0
	for miracle: Dictionary in belief.miracles():
		if str(miracle.get("kind", "")) != kind or bool(miracle.get("forgotten", false)):
			continue
		var found: Dictionary = belief.place_at(int(miracle.get("x", -1)),
				int(miracle.get("y", -1)))
		if int(found.get("id", -2)) == place_id:
			count += 1
	return count

## Vero se la casella è abbastanza vicina alla piazza da dire «vicino alla
## piazza» invece delle coordinate.
static func _near_plaza(world: World, life: LifeSystem, x: int, y: int) -> bool:
	if world == null or life == null or x < 0 or y < 0:
		return false
	var plaza: Dictionary = life.village_info()
	var plaza_x: int = int(plaza.get("plaza_x", -1))
	var plaza_y: int = int(plaza.get("plaza_y", -1))
	if plaza_x < 0 or plaza_y < 0:
		return false
	return absi(x - plaza_x) + absi(y - plaza_y) <= PLACE_NEAR_PLAZA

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
