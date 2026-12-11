# SPDX-License-Identifier: AGPL-3.0-or-later
# Logica dei testimoni adattata da Veloren rtsim (c) Veloren contributors, GPL-3.0-or-later (vedi COPYRIGHT.md).
# Logica adattata da Neighborly e TDRS (c) 2022-2025 Shi Johnson-Bey, licenza MIT (vedi COPYRIGHT.md).
class_name SocialSystem
extends SimSystem
## Blocco «social»: i rapporti fra le persone, a senso unico.
##
## Un rapporto va da A verso B e porta cinque valori, tutti presi da Neighborly:
## `reputation` (−100…100, è l'opinione di A su B), `romance` (−100…100),
## `compatibility`, `romantic_compatibility` e `interaction_score` (0…10).
## `compatibility` e `romantic_compatibility` sono **somme di modificatori**
## (non hanno una base propria). Il valore che si legge è sempre
## `base + somma dei modificatori`, limitato a −100…100: i modificatori non
## toccano la base, che si muove solo con i passi passivi. Della base si salvano
## `reputation` e `romance`; `interaction_score` sta nella tabella.
##
## **Tratti → regole sociali.** I tratti vengono dal blocco «persona»
## (`PersonaSystem.traits_of`). Ogni tratto di A aggiunge modificatori fissi a
## TUTTI i rapporti in uscita di A, cioè a come A vede gli altri (nell'originale
## `outgoing` vale vero di default). La tabella sta in `data/social.json`
## (`trait_rules`, valori di `traits.json` di Neighborly) e una riga in più nei
## dati è una regola in più, mai una riga di codice. `betraying` non c'è: nel
## blocco dei rapporti non si avvera mai. L'attrazione (`attracted_to_men/women`
## dell'originale) da noi vale per tutti verso l'altro sesso: `romance` e
## `romantic_compatibility` in più, solo fra adulti in età da coppia (i due
## numeri stanno nei dati e valgono quanto `couples` di `data/life.json`) e
## **mai fra parenti di sangue**: il divieto fra consanguinei è un ponte nostro,
## Neighborly non lo esclude. Il partner resta attratto (è famiglia, ma non di
## sangue), e `why()` dice «attracted» solo dove l'attrazione vale davvero.
##
## **Conoscersi** (`MeetNewPeopleSystem`, una volta per passo = `step_days`
## giorni): per ogni persona viva, con probabilità pari alla sua socievolezza
## (il tratto `sociable` della vita, già 0…1), si sceglie a caso — pesato per il
## numero di luoghi in comune — qualcuno che frequenta gli stessi luoghi e che
## non conosce ancora, e si crea il rapporto nei due sensi sommando i luoghi in
## comune a `interaction_score`. I luoghi frequentati sono i blocchi 8×8 dove la
## persona ha socializzato o raccolto nell'ultimo mese: si aggiornano una volta
## all'ora leggendo `LifeSystem.socializing_ids` e l'azione «collect» di
## `LifeSystem.person_info` per i soli vivi, e se ne tengono al massimo
## `max_places` per persona, dal più vecchio al più recente (quando serve posto
## esce il più vecchio).
##
## **Cambiamento lento** (`PassiveReputationChange` e `PassiveRomanceChange`,
## una volta per passo, come i due sistemi di Neighborly: prima tutti i rapporti
## per la reputazione, poi tutti per l'amore, ognuno col suo tiro): per ogni
## rapporto c'è la probabilità
## `passive_chance · (1 + max(1, interaction_score / interaction_max))` che
## `reputation.base` cresca di `compatibility`; con un secondo tiro indipendente
## `romance.base` cresce di `romantic_compatibility`. Così chi è compatibile
## diventa amico col tempo, chi non lo è diventa rivale. Il numero di passi
## passivi davvero applicati resta scritto nella riga del rapporto (serve alle
## cause).
##
## **Famiglia.** All'evento `birth` (figlio con madre e padre) e all'evento
## `couple` (i due partner), e per i fondatori al primo tick, nasce il rapporto
## nei due sensi con `reputation.base = family_start` e
## `interaction_score = family_interaction`; fra partner anche
## `romance.base = partner_romance`.
##
## **Etichette** (soglie della demo di TDRS `RelationshipStatusSystem.cs`, su
## `reputation`): da 10 amico, da 30 buon amico, da 40 migliore amico; sotto
## −10 antipatia, sotto −30 rivale, da −40 in giù nemico; in mezzo conoscente.
## Chi è parente stretto (genitori, figli, fratelli, nonni, nipoti, zii, cugini,
## partner — gli stessi legami di `LifePopulation.kin_set`, letti da
## `person_info`) ha sempre l'etichetta «family».
##
## **Eventi con causa.** Quando l'etichetta di A→B cambia (solo allora: la
## nascita di un rapporto non scrive niente, il «Perché?» lo dà `why()` a
## richiesta) il registro riceve un `relation_changed` con `subject` = A e dati
## `{other, label, reputation, cause}`: `cause` è l'elenco delle regole sociali
## attive su quel rapporto col loro valore, più la compatibilità totale e il
## numero di passi passivi applicati. È il «Perché?» che si legge nell'interfaccia.
##
## Al massimo `max_relations` rapporti in uscita per persona: se serve spazio
## esce quello con |reputation| più bassa (a parità il più vecchio).
##
## **Furti, testimoni e ricordo** (Veloren, `rtsim/src/rule/report.rs`
## `on_theft`, `rtsim/src/data/report.rs`, `rtsim/src/rule/npc_ai/mod.rs`
## `check_inbox` ramo `ReportKind::Theft`, `rtsim/src/data/sentiment.rs`). Il
## furto nasce solo da un comando (`life_steal` del blocco «vita») e il registro
## riceve un evento `theft` con la casella del furto. Il blocco «social» ne fa
## un **rapporto** (id, ladro, vittima, tick, x, y) che ricevono TUTTI i vivi
## entro `witness_radius` caselle in linea d'aria dal punto del furto, tranne il
## ladro (in Veloren il ladro riceve il suo rapporto: non ha senso, ponte
## nostro); la vittima, che è lì accanto, c'è sempre. Come in Veloren non c'è
## linea di vista e non c'è tiro di dadi. Se non c'è nessun testimone il rapporto
## non nasce, esattamente come nell'originale.
##
## Chi riceve un rapporto che non conosceva lo annota fra i suoi
## `known_reports` (così rielaborare gli stessi eventi non conta due volte) e,
## se il furto è avvenuto nel suo villaggio (`_same_home`), la sua opinione sul
## ladro scende: `change_by(-0.2, ENEMY)` di Veloren, cioè `theft_reputation`
## sulla **base** della reputazione del rapporto testimone→ladro, col tetto
## `theft_cap` (`ENEMY`, −0,6 nell'originale). La scala è la nostra: −100…100,
## quindi −20 e −60. Se il rapporto testimone→ladro non c'è, si crea — solo in
## quel senso, con `interaction_score` 0. **Ponte nostro:** in Veloren il `max`
## riporterebbe dentro una base già sotto il tetto (cioè la alzerebbe, un
## effetto non voluto); qui una base già oltre il tetto resta dov'è. Ogni
## rapporto testimone→ladro porta il contatore `thefts_seen`, che entra nelle
## cause («theft_seen xN -20»). Il registro riceve un `theft_witnessed` con
## `subject` = ladro e i dati del rapporto e dei testimoni. Un rapporto si
## ricorda `theft_memory_days` giorni di gioco (1,5), poi `cleanup` lo cancella
## del tutto.
##
## I rapporti stanno in tabelle parallele compatte (Packed*Array), una riga per
## rapporto, e l'indice persona → righe si ricostruisce al caricamento. Il passo
## passivo gira solo sui rapporti esistenti. Deterministico: l'unica casualità è
## il flusso «social» del mondo, sempre usato nello stesso ordine (persone per
## id crescente, righe per persona poi per altro id), mai l'ordine di un
## Dictionary.

const DEFAULT_PARAMS_PATH: String = "res://data/social.json"
## Nome del sistema, unico modo con cui gli altri blocchi lo trovano. È anche il
## nome del flusso casuale: il seme deriva dal seme del mondo e dal nome.
const SYSTEM_NAME: String = "social"

## Evento che il registro riceve quando l'etichetta di A→B cambia (solo allora,
## mai alla nascita del rapporto): `subject` = A, dati `other`, `label`,
## `reputation`, `cause`.
const EVENT_RELATION_CHANGED: String = "relation_changed"
## Evento che il registro riceve quando un rapporto di furto trova i suoi
## testimoni: `subject` = ladro, dati `report`, `victim` e `witnesses` (gli id,
## crescenti, di chi lo ha ricevuto adesso).
const EVENT_THEFT_WITNESSED: String = "theft_witnessed"

## Etichetta di un rapporto che non c'è.
const LABEL_UNKNOWN: String = "unknown"
## Etichetta dei parenti stretti (sempre, qualunque sia la reputazione).
const LABEL_FAMILY: String = "family"
## Etichette delle soglie di TDRS, dalla più bassa alla più alta.
const LABEL_ACQUAINTANCE: String = "acquaintance"
const LABEL_FRIEND: String = "friend"
const LABEL_GOOD_FRIEND: String = "good_friend"
const LABEL_BEST_FRIEND: String = "best_friend"
const LABEL_DISLIKE: String = "dislike"
const LABEL_RIVAL: String = "rival"
const LABEL_ENEMY: String = "enemy"
## Tutte le etichette, nell'ordine con cui compaiono nelle statistiche.
const LABELS: PackedStringArray = [
	LABEL_ENEMY, LABEL_RIVAL, LABEL_DISLIKE, LABEL_ACQUAINTANCE,
	LABEL_FRIEND, LABEL_GOOD_FRIEND, LABEL_BEST_FRIEND, LABEL_FAMILY,
]

## L'azione «collect» della vita (`LifePopulation.ACTION_KEYS`): chi raccoglie
## frequenta il luogo dove sta raccogliendo.
const ACTION_COLLECT: String = "collect"
## Riga che non c'è (indice, posto di luogo, persona).
const EMPTY: int = -1
## Passo dell'indice di blocco: `x_blocco * BLOCK_STRIDE + y_blocco`. Con 8
## caselle per blocco, 65536 blocchi per lato sono più della mappa intera.
const BLOCK_STRIDE: int = 65536
## Estremi di `reputation` e `romance`, come nell'originale.
const VALUE_MIN: int = -100
const VALUE_MAX: int = 100
## Quante estrazioni a peso si provano prima di ripiegare sul giro completo dei
## candidati (succede solo quando quasi tutti quelli che si frequentano si
## conoscono già).
const CANDIDATE_DRAWS: int = 8

## Valori predefiniti, identici a `data/social.json`: servono se il file manca,
## è rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"step_days": 30,
	"max_relations": 24,
	"max_places": 4,
	"block_size": 8,
	"interaction_max": 10,
	"family_start": 20,
	"family_interaction": 5,
	"partner_romance": 30,
	"passive_chance": 0.05,
	"witness_radius": 24,
	"theft_reputation": -20,
	"theft_cap": -60,
	"theft_memory_days": 1.5,
	"attraction": {
		"romance": 10,
		"romantic_compatibility": 5,
	},
	"adult_age_min": 16,
	"adult_age_max": 55,
	"labels": {
		"friend": 10,
		"good_friend": 30,
		"best_friend": 40,
		"dislike": -10,
		"rival": -30,
		"enemy": -40,
	},
	"trait_rules": [
		{"trait": "gullible", "reputation": 5, "compatibility": 3},
		{"trait": "flirtatious", "romance": 30, "romantic_compatibility": 4},
		{"trait": "loyal", "compatibility": 3},
		{"trait": "traitorous", "reputation": -5, "compatibility": -5,
				"romantic_compatibility": -3},
		{"trait": "introverted", "reputation": -2},
		{"trait": "extroverted", "reputation": 4, "compatibility": 3},
		{"trait": "compassionate", "reputation": 5, "compatibility": 4},
		{"trait": "callous", "reputation": -10, "compatibility": -3},
		{"trait": "adventurous", "compatibility": 2},
		{"trait": "cautious", "compatibility": -2},
		{"trait": "charismatic", "reputation": 15},
		{"trait": "awkward", "reputation": -2},
		{"trait": "friendly", "reputation": 20},
	],
}

## Parametri del blocco (da JSON, completati con i predefiniti).
var params: Dictionary = {}

## Rapporti in tabelle parallele: una voce per rapporto, nello stesso ordine.
## `_rel_since` è il tick di nascita del rapporto, `_rel_passive` quanti passi
## passivi gli sono stati applicati, `_rel_seen` quanti furti del suo «altro» la
## persona ha visto (dai rapporti di furto: `thefts_seen`).
var _rel_owner: PackedInt32Array = PackedInt32Array()
var _rel_other: PackedInt32Array = PackedInt32Array()
var _rel_reputation: PackedInt32Array = PackedInt32Array()
var _rel_romance: PackedInt32Array = PackedInt32Array()
var _rel_interaction: PackedInt32Array = PackedInt32Array()
var _rel_since: PackedInt32Array = PackedInt32Array()
var _rel_passive: PackedInt32Array = PackedInt32Array()
var _rel_seen: PackedInt32Array = PackedInt32Array()

## Rapporti di furto ancora ricordati, una voce per rapporto: `_theft_id` è
## l'id dell'evento `theft` che l'ha fatto nascere, poi il ladro, la vittima, il
## tick e la casella del furto. Si cancellano dopo `theft_memory_days`.
var _theft_id: PackedInt32Array = PackedInt32Array()
var _theft_thief: PackedInt32Array = PackedInt32Array()
var _theft_victim: PackedInt32Array = PackedInt32Array()
var _theft_tick: PackedInt32Array = PackedInt32Array()
var _theft_x: PackedInt32Array = PackedInt32Array()
var _theft_y: PackedInt32Array = PackedInt32Array()

## `known_reports` di Veloren: le coppie persona → rapporto già ricevuto, una
## voce per coppia (si cerca in linea, i rapporti vivi sono pochi).
var _known_person: PackedInt32Array = PackedInt32Array()
var _known_report: PackedInt32Array = PackedInt32Array()

## Indice persona → righe dei suoi rapporti in uscita, in ordine di altro id, e
## gli owner che ne hanno almeno uno in ordine crescente: tutto ricostruito al
## caricamento e a ogni cambio strutturale, mai un giro su tutte le coppie.
var _rows_of: Dictionary = {}
var _owners: PackedInt32Array = PackedInt32Array()

## Luoghi frequentati: `max_places` posti per persona (blocco 8×8, `EMPTY` se il
## posto è vuoto), dal più vecchio al più recente.
var _places: PackedInt32Array = PackedInt32Array()

## Ultimo id di evento del mondo già esaminato (0 = nessuno): è lo stato che
## permette di leggere a ogni tick i soli eventi nuovi.
var _last_event_id: int = 0
## Vero quando il primo giro sui legami di famiglia è stato fatto (non si salva:
## dopo una ricarica si rifà una volta sola, e non costa niente se i rapporti ci
## sono già).
var _swept: bool = false
## Conti della cronaca: incontri riusciti, passi passivi applicati ed eventi
## `relation_changed` scritti.
var _meetings: int = 0
var _passive_steps: int = 0
var _changes: int = 0

## Parametri caldi, copiati dal dizionario per non cercarli a ogni riga.
var _step_days: int = 0
var _max_relations: int = 0
var _max_places: int = 0
var _block_size: int = 0
var _interaction_max: int = 0
var _family_start: int = 0
var _family_interaction: int = 0
var _partner_romance: int = 0
var _passive_chance: float = 0.0
var _witness_radius: int = 0
var _theft_reputation: int = 0
var _theft_cap: int = 0
var _theft_memory_ticks: int = 0
var _attraction_romance: int = 0
var _attraction_romantic: int = 0
var _adult_age_min: int = 0
var _adult_age_max: int = 0
var _label_friend: int = 0
var _label_good_friend: int = 0
var _label_best_friend: int = 0
var _label_dislike: int = 0
var _label_rival: int = 0
var _label_enemy: int = 0

## Regole dei tratti, una riga per tratto (tabella compatta) e indice per id.
var _rule_trait: PackedStringArray = PackedStringArray()
var _rule_reputation: PackedInt32Array = PackedInt32Array()
var _rule_romance: PackedInt32Array = PackedInt32Array()
var _rule_compatibility: PackedInt32Array = PackedInt32Array()
var _rule_romantic: PackedInt32Array = PackedInt32Array()
var _rule_index: Dictionary = {}

## Blocchi «vita» e «persona»: gli unici che sanno chi esiste, che tratti ha e
## dove si trova. Agganciati a ogni tick, non si salvano.
var _life: LifeSystem = null
var _persona: PersonaSystem = null

## Memorie di lavoro del singolo tick (svuotate a ogni tick, non si salvano):
## modificatori per persona, legami di parentela, schede delle persone.
var _mods_cache: Dictionary = {}
var _kin_cache: Dictionary = {}
var _info_cache: Dictionary = {}

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	system_name = SYSTEM_NAME
	_load_params(params_path)

## Un tick: legge i soli eventi nuovi (nascite e coppie, che portano i rapporti
## di famiglia, e furti, che portano i rapporti dei testimoni), dimentica i
## rapporti di furto troppo vecchi, una volta all'ora aggiorna i luoghi
## frequentati e, nel primo tick di ogni `step_days` giorni, fa il passo sociale
## (incontri e cambiamento lento). Il passo non gira su tutte le coppie: solo sui
## rapporti che esistono.
func tick(world: World) -> void:
	_life = world.get_system(LifeSystem.SYSTEM_NAME) as LifeSystem
	_persona = world.get_system(PersonaSystem.SYSTEM_NAME) as PersonaSystem
	if _life == null:
		# Senza il blocco «vita» non c'è nessuno da far incontrare: si scavalca
		# il registro, invece di riesaminarlo a ogni tick.
		_last_event_id = world.events.last_id()
		return
	_mods_cache.clear()
	_kin_cache.clear()
	_info_cache.clear()
	_read_new_events(world)
	_cleanup_thefts(world.clock.tick)
	if not _swept:
		# Primo tick (o salvataggio senza questo blocco): i legami di famiglia che
		# la vita conosce già diventano rapporti. Una volta sola.
		_swept = true
		_family_sweep(world)
	if world.clock.tick % WorldClock.TICKS_PER_HOUR == 0:
		_update_places(world.clock.tick)
	if world.clock.is_new_day() and _step_days > 0 \
			and world.clock.total_days() % _step_days == 0:
		_social_step(world)

# ---------------------------------------------------------------- API pubblica

## L'opinione di A su B: `reputation` del rapporto A→B (base più modificatori,
## limitata a −100…100). Un rapporto che non c'è vale 0. L'attrazione non entra
## nella reputazione, quindi basta la somma dei tratti di A.
func opinion(first: int, second: int) -> int:
	var row: int = _row_of(first, second)
	if row == EMPTY:
		return 0
	return _reputation_at(row)

## Il sentimento amoroso di A verso B: `romance` del rapporto A→B (base più
## modificatori dei tratti e attrazione, limitata a −100…100). Un rapporto che
## non c'è vale 0.
func romance(first: int, second: int) -> int:
	var row: int = _row_of(first, second)
	if row == EMPTY:
		return 0
	var owner: int = int(_rel_owner[row])
	var other: int = int(_rel_other[row])
	return clampi(int(_rel_romance[row]) + int(_mods_of(owner)["romance"])
			+ _attraction_romance_now(owner, other), VALUE_MIN, VALUE_MAX)

## L'etichetta di A verso B: «family» se sono parenti stretti, «unknown» se il
## rapporto non c'è, altrimenti la soglia di TDRS su `reputation`.
func label(first: int, second: int) -> String:
	if first < 0 or second < 0 or first == second:
		return LABEL_UNKNOWN
	if _row_of(first, second) == EMPTY:
		return LABEL_UNKNOWN
	if is_family(first, second):
		return LABEL_FAMILY
	var row: int = _row_of(first, second)
	if row == EMPTY:
		return LABEL_UNKNOWN
	return _label_of(_reputation_at(row))

## Vero se i due sono parenti stretti: partner, genitori, figli, fratelli,
## nonni, nipoti, zii e cugini primi — gli stessi legami di
## `LifePopulation.kin_set`, letti però dalle sole schede di `person_info`.
func is_family(first: int, second: int) -> bool:
	if first < 0 or second < 0 or first == second:
		return false
	var info: Dictionary = _info_of(first)
	if info.is_empty():
		return false
	if int(info.get("partner", -1)) == second:
		return true
	var mine: Dictionary = _kin_of(first)
	var theirs: Dictionary = _kin_of(second)
	for person: Variant in theirs:
		if mine.has(int(person)):
			return true
	return false

## I rapporti in uscita di A, dal più alto al più basso di `reputation` (a
## parità, per id dell'altro). Ogni voce ha `other`, `reputation`, `romance`,
## `label`, `compatibility`, `romantic_compatibility`, `interaction`,
## `reciprocal_opinion` (l'opinione dell'altro su A), `family`, `since` e
## `passive`. Un id senza rapporti dà un elenco vuoto.
func relations_of(person: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rows: Array = _rows_of.get(person, [])
	if rows.is_empty():
		return result
	var order: Array[int] = []
	for row: Variant in rows:
		order.append(int(row))
	order.sort_custom(_relation_before)
	for row: int in order:
		var other: int = int(_rel_other[row])
		var mods: Dictionary = _pair_mods(person, other)
		result.append({
			"other": other,
			"reputation": opinion(person, other),
			"romance": romance(person, other),
			"label": label(person, other),
			"compatibility": int(mods["compatibility"]),
			"romantic_compatibility": int(mods["romantic_compatibility"]),
			"interaction": int(_rel_interaction[row]),
			"reciprocal_opinion": opinion(other, person),
			"family": is_family(person, other),
			"since": int(_rel_since[row]),
			"passive": int(_rel_passive[row]),
		})
	return result

## Gli id di chi A considera amico o meglio (etichetta da «friend» in su), dal
## più alto al più basso di reputazione.
func friends_of(person: int) -> PackedInt32Array:
	var wanted: PackedStringArray = [LABEL_FRIEND, LABEL_GOOD_FRIEND, LABEL_BEST_FRIEND]
	return _ids_with_labels(person, wanted)

## Gli id di chi A considera dall'antipatia in giù (etichetta «dislike»,
## «rival» o «enemy»: la parte negativa delle soglie), dal più basso al più alto
## di reputazione.
func rivals_of(person: int) -> PackedInt32Array:
	var wanted: PackedStringArray = [LABEL_DISLIKE, LABEL_RIVAL, LABEL_ENEMY]
	return _ids_with_labels(person, wanted)

## I tratti di carattere di A, a parole: gli stessi id del blocco «persona»
## (le parole che compaiono nelle cause, es. «callous»). Un id senza tratti dà
## un elenco vuoto.
func traits_of(person: int) -> PackedStringArray:
	if _persona == null:
		return PackedStringArray()
	return _persona.traits_of(person)

## Le cause del rapporto A→B: una voce per ogni regola sociale attiva col suo
## valore (es. «callous -10», «friendly +20»), il numero di furti visti
## («theft_seen xN -20»), più «family» se sono parenti stretti, la compatibilità
## totale e i passi passivi applicati. Funziona anche per due persone che non si
## conoscono ancora (passi 0).
func why(first: int, second: int) -> Array[String]:
	var result: Array[String] = []
	if is_family(first, second):
		result.append(LABEL_FAMILY)
	var mods: Dictionary = _pair_mods(first, second)
	var rules: Array[String] = mods["rules"]
	for rule: String in rules:
		result.append(rule)
	var row: int = _row_of(first, second)
	var seen: int = 0 if row == EMPTY else int(_rel_seen[row])
	if seen > 0:
		result.append("theft_seen x%d %s" % [seen, _signed(_theft_reputation)])
	result.append("compatibility " + _signed(int(mods["compatibility"])))
	var passive: int = 0 if row == EMPTY else int(_rel_passive[row])
	result.append("passi %d" % passive)
	return result

## I rapporti di furto che la persona conosce e che il blocco ricorda ancora,
## dal più vecchio al più recente: ogni voce ha `report` (l'id dell'evento
## `theft`), `thief`, `victim` e `tick`. Un id senza rapporti dà un elenco vuoto.
func thefts_known_by(person: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: int in range(_theft_id.size()):
		var report: int = int(_theft_id[row])
		if not _knows(person, report):
			continue
		result.append({
			"report": report,
			"thief": int(_theft_thief[row]),
			"victim": int(_theft_victim[row]),
			"tick": int(_theft_tick[row]),
		})
	return result

## Quanti furti del «ladro» ha visto il testimone: il contatore del rapporto
## testimone→ladro (0 se il rapporto non c'è).
func thefts_seen(witness: int, thief: int) -> int:
	var row: int = _row_of(witness, thief)
	if row == EMPTY:
		return 0
	return int(_rel_seen[row])

## Conti del blocco: rapporti esistenti, persone con rapporti, quanti per
## etichetta (parenti compresi), incontri riusciti, passi passivi applicati,
## eventi scritti, opinione media (sui rapporti) e luoghi conosciuti.
func stats() -> Dictionary:
	var labels: Dictionary = {}
	for name: String in LABELS:
		labels[name] = 0
	var total_opinion: int = 0
	for row: int in range(_rel_owner.size()):
		var first: int = int(_rel_owner[row])
		var second: int = int(_rel_other[row])
		var name: String = label(first, second)
		labels[name] = int(labels.get(name, 0)) + 1
		total_opinion += opinion(first, second)
	var places: int = 0
	for slot: int in range(_places.size()):
		if int(_places[slot]) != EMPTY:
			places += 1
	var count: int = _rel_owner.size()
	return {
		"relations": count,
		"people": _owners.size(),
		"families": int(labels.get(LABEL_FAMILY, 0)),
		"labels": labels,
		"meetings": _meetings,
		"passive_steps": _passive_steps,
		"changes": _changes,
		"average_opinion": 0.0 if count <= 0 else float(total_opinion) / float(count),
		"places": places,
	}

## Stato completo del blocco: ultimo id di evento visto, rapporti (una riga per
## rapporto, tabelle parallele), rapporti di furto e loro conoscenti, luoghi
## frequentati e conti della cronaca.
func to_dict() -> Dictionary:
	return {
		"last_event_id": _last_event_id,
		"relations": {
			"owner": _rel_owner.duplicate(),
			"other": _rel_other.duplicate(),
			"reputation": _rel_reputation.duplicate(),
			"romance": _rel_romance.duplicate(),
			"interaction": _rel_interaction.duplicate(),
			"since": _rel_since.duplicate(),
			"passive": _rel_passive.duplicate(),
			"seen": _rel_seen.duplicate(),
		},
		"thefts": {
			"id": _theft_id.duplicate(),
			"thief": _theft_thief.duplicate(),
			"victim": _theft_victim.duplicate(),
			"tick": _theft_tick.duplicate(),
			"x": _theft_x.duplicate(),
			"y": _theft_y.duplicate(),
		},
		"known_reports": {
			"person": _known_person.duplicate(),
			"report": _known_report.duplicate(),
		},
		"places": _places.duplicate(),
		"place_slots": _max_places,
		"counters": {
			"meetings": _meetings,
			"passive_steps": _passive_steps,
			"changes": _changes,
		},
	}

## Ripristina lo stato e ricostruisce l'indice persona → righe. Un salvataggio
## senza questo blocco (o con tabelle storte) si carica lo stesso: i rapporti si
## rifanno strada facendo, a partire dai legami di famiglia dei vivi. Un
## salvataggio vecchio, senza i rapporti di furto e senza il contatore dei
## testimoni, si carica con quelle tabelle vuote.
func from_dict(d: Dictionary) -> void:
	_last_event_id = int(d.get("last_event_id", 0))
	var relations: Dictionary = _section(d, "relations")
	_rel_owner = _int_table(relations.get("owner", null))
	var total: int = _rel_owner.size()
	_rel_other = _fit_int(_int_table(relations.get("other", null)), total, EMPTY)
	_rel_reputation = _fit_int(_int_table(relations.get("reputation", null)), total, 0)
	_rel_romance = _fit_int(_int_table(relations.get("romance", null)), total, 0)
	_rel_interaction = _fit_int(_int_table(relations.get("interaction", null)), total, 0)
	_rel_since = _fit_int(_int_table(relations.get("since", null)), total, 0)
	_rel_passive = _fit_int(_int_table(relations.get("passive", null)), total, 0)
	_rel_seen = _fit_int(_int_table(relations.get("seen", null)), total, 0)
	_align_relations()
	var thefts: Dictionary = _section(d, "thefts")
	_theft_id = _int_table(thefts.get("id", null))
	var report_total: int = _theft_id.size()
	_theft_thief = _fit_int(_int_table(thefts.get("thief", null)), report_total, EMPTY)
	_theft_victim = _fit_int(_int_table(thefts.get("victim", null)), report_total, EMPTY)
	_theft_tick = _fit_int(_int_table(thefts.get("tick", null)), report_total, 0)
	_theft_x = _fit_int(_int_table(thefts.get("x", null)), report_total, 0)
	_theft_y = _fit_int(_int_table(thefts.get("y", null)), report_total, 0)
	var known: Dictionary = _section(d, "known_reports")
	_known_person = _int_table(known.get("person", null))
	_known_report = _fit_int(_int_table(known.get("report", null)), _known_person.size(), EMPTY)
	var places: PackedInt32Array = _int_table(d.get("places", null))
	var saved_slots: int = maxi(0, int(d.get("place_slots", _max_places)))
	_places = _fit_places(places, saved_slots)
	var counters: Dictionary = _section(d, "counters")
	_meetings = int(counters.get("meetings", 0))
	_passive_steps = int(counters.get("passive_steps", 0))
	_changes = int(counters.get("changes", 0))
	_swept = not _rel_owner.is_empty()
	_rebuild_index()

# ------------------------------------------- eventi, famiglia e furti

## Legge i soli eventi nuovi del registro e ne usa le nascite e le coppie (i
## momenti in cui Neighborly crea i rapporti di famiglia) e i furti (che Veloren
## trasforma in rapporti per i testimoni).
func _read_new_events(world: World) -> void:
	var fresh: Array[Dictionary] = world.events.since_id(_last_event_id)
	if fresh.is_empty():
		return
	for event: Dictionary in fresh:
		var type: String = str(event.get("type", ""))
		if type == LifeSystem.EVENT_BIRTH:
			_birth_family(world, event)
		elif type == LifeSystem.EVENT_COUPLE:
			_couple_family(world, event)
		elif type == LifeSystem.EVENT_THEFT:
			_theft_report(world, event)
	_last_event_id = world.events.last_id()

## Rapporto di famiglia fra il neonato e i suoi genitori.
func _birth_family(world: World, event: Dictionary) -> void:
	var child: int = int(event.get("subject", EMPTY))
	if child < 0:
		return
	var data: Dictionary = event.get("data", {})
	var mother: int = int(data.get("mother", EMPTY))
	var father: int = int(data.get("father", EMPTY))
	if mother >= 0:
		_add_family(world, child, mother, false)
	if father >= 0:
		_add_family(world, child, father, false)

## Rapporto di famiglia (con l'amore di partenza) fra i due partner.
func _couple_family(world: World, event: Dictionary) -> void:
	var first: int = int(event.get("subject", EMPTY))
	var data: Dictionary = event.get("data", {})
	var second: int = int(data.get("partner", EMPTY))
	if first < 0 or second < 0:
		return
	_add_family(world, first, second, true)

## Primo giro sui vivi (fondatori e salvataggi senza questo blocco): i legami
## che la vita conosce già — genitori e partner — diventano rapporti. Gira una
## volta sola, quando non c'è ancora nessun rapporto.
func _family_sweep(world: World) -> void:
	if not _rel_owner.is_empty():
		return
	for person: int in _life.alive_ids():
		var info: Dictionary = _info_of(person)
		if info.is_empty():
			continue
		var mother: int = int(info["mother"])
		var father: int = int(info["father"])
		if mother >= 0:
			_add_family(world, person, mother, false)
		if father >= 0:
			_add_family(world, person, father, false)
		var partner: int = int(info["partner"])
		if partner > person:
			_add_family(world, person, partner, true)

## Crea il rapporto di famiglia nei due sensi; fra partner anche l'amore di
## partenza. Se il rapporto c'è già non si tocca niente.
func _add_family(world: World, first: int, second: int, partners: bool) -> void:
	if first < 0 or second < 0 or first == second:
		return
	var romance_base: int = _partner_romance if partners else 0
	_add_relation(world, first, second, _family_start, romance_base, _family_interaction)
	_add_relation(world, second, first, _family_start, romance_base, _family_interaction)

# ------------------------------------------------------- furti e testimoni

## `on_theft` di Veloren: dal furto nasce un rapporto (id dell'evento, ladro,
## vittima, tick e casella) e lo ricevono tutti i vivi entro `witness_radius`
## caselle in linea d'aria dal punto del furto. Se non c'è nessun testimone il
## rapporto non nasce. Chi non lo conosceva lo annota fra i suoi `known_reports`
## (un rapporto già conosciuto si ignora: così rielaborare gli stessi eventi non
## conta due volte) e, se il furto è avvenuto nel suo villaggio, la sua opinione
## sul ladro scende. Alla fine il registro riceve un `theft_witnessed`.
func _theft_report(world: World, event: Dictionary) -> void:
	var report: int = int(event.get("id", 0))
	var thief: int = int(event.get("subject", EMPTY))
	if report <= 0 or thief < 0 or _theft_index(report) >= 0:
		return
	var data: Dictionary = event.get("data", {})
	var victim: int = int(data.get("victim", EMPTY))
	var tick: int = int(event.get("tick", 0))
	var x: int = int(data.get("x", 0))
	var y: int = int(data.get("y", 0))
	var witnesses: PackedInt32Array = _theft_witnesses(thief, x, y)
	if witnesses.is_empty():
		return
	_theft_id.append(report)
	_theft_thief.append(thief)
	_theft_victim.append(victim)
	_theft_tick.append(tick)
	_theft_x.append(x)
	_theft_y.append(y)
	var reached: Array[int] = []
	for person: int in witnesses:
		if _knows(person, report):
			continue
		_remember_report(person, report)
		reached.append(person)
		if _same_home(person, report):
			_theft_opinion(world, person, thief)
	world.events.add(tick, EVENT_THEFT_WITNESSED, thief, {
		"report": report,
		"victim": victim,
		"witnesses": reached,
	})

## I testimoni di un furto: tutti i vivi entro `witness_radius` caselle in linea
## d'aria dal punto del furto, in ordine crescente di id, tranne il ladro (in
## Veloren il ladro riceve il suo rapporto: ponte nostro escluderlo). Nessuna
## linea di vista e nessun tiro di dadi, come nell'originale.
func _theft_witnesses(thief: int, x: int, y: int) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var limit: int = _witness_radius * _witness_radius
	for person: int in _life.alive_ids():
		if person == thief:
			continue
		var info: Dictionary = _info_of(person)
		if info.is_empty():
			continue
		var dx: int = int(info["x"]) - x
		var dy: int = int(info["y"]) - y
		if dx * dx + dy * dy <= limit:
			result.append(person)
	return result

## Vero se il furto è avvenuto nel villaggio dove il testimone abita
## (`ctx.actor.home == site` di Veloren). Oggi Animundi ha un solo villaggio,
## quindi ogni punto della mappa è nel villaggio di chiunque: la funzione dà
## sempre vero per un rapporto che esiste e un testimone che c'è. Il giorno in
## cui i villaggi saranno più di uno sarà questa funzione a confrontare il
## villaggio del rapporto con quello del testimone.
func _same_home(witness: int, report: int) -> bool:
	if _theft_index(report) < 0:
		return false
	return not _info_of(witness).is_empty()

## `check_inbox`, ramo `ReportKind::Theft`: l'opinione del testimone sul ladro
## scende di `theft_reputation`, con il tetto `theft_cap`, sulla BASE del
## rapporto testimone→ladro (che nasce qui, solo in quel senso, se non c'è). Il
## contatore `thefts_seen` sale di uno; se l'etichetta cambia il registro lo
## annota con le cause, furto compreso.
func _theft_opinion(world: World, witness: int, thief: int) -> void:
	if witness < 0 or thief < 0 or witness == thief:
		return
	var row: int = _row_of(witness, thief)
	if row == EMPTY:
		row = _add_relation(world, witness, thief, 0, 0, 0)
		if row == EMPTY:
			return
	var before: String = label(witness, thief)
	_rel_reputation[row] = _change_by(
			int(_rel_reputation[row]), _theft_reputation, _theft_cap)
	_rel_seen[row] = int(_rel_seen[row]) + 1
	var after: String = label(witness, thief)
	if after != before:
		_emit_change(world, witness, thief, after)

## `change_by(change, cap)` di Veloren su una base: la base si muove di `change`
## ma non oltre ±|cap| (per un cambio negativo: non sotto −|cap|). Ponte nostro:
## una base già oltre il tetto non viene riportata dentro (in Veloren il `max`,
## per un cambio negativo, la alzerebbe: è un effetto non voluto, e per un cambio
## positivo il `min` la abbasserebbe allo stesso modo).
static func _change_by(base: int, change: int, cap: int) -> int:
	var limit: int = absi(cap)
	if change < 0:
		return mini(maxi(base + change, -limit), base)
	return maxi(mini(base + change, limit), base)

## Vero se la persona ha già ricevuto quel rapporto (`known_reports`).
func _knows(person: int, report: int) -> bool:
	for index: int in range(_known_person.size()):
		if int(_known_person[index]) == person and int(_known_report[index]) == report:
			return true
	return false

## Annota che la persona ha ricevuto il rapporto.
func _remember_report(person: int, report: int) -> void:
	_known_person.append(person)
	_known_report.append(report)

## `cleanup` di Veloren: un rapporto più vecchio di `theft_memory_days` giorni di
## gioco si dimentica del tutto — la riga e i conoscenti che lo avevano.
func _cleanup_thefts(now: int) -> void:
	for row: int in range(_theft_id.size() - 1, -1, -1):
		if now - int(_theft_tick[row]) < _theft_memory_ticks:
			continue
		_remove_theft(row)

## Toglie una riga dai rapporti di furto e dagli elenchi dei conoscenti.
func _remove_theft(row: int) -> void:
	if row < 0 or row >= _theft_id.size():
		return
	var report: int = int(_theft_id[row])
	_theft_id.remove_at(row)
	_theft_thief.remove_at(row)
	_theft_victim.remove_at(row)
	_theft_tick.remove_at(row)
	_theft_x.remove_at(row)
	_theft_y.remove_at(row)
	for index: int in range(_known_report.size() - 1, -1, -1):
		if int(_known_report[index]) == report:
			_known_person.remove_at(index)
			_known_report.remove_at(index)

## La riga del rapporto di furto con quell'id, `EMPTY` se non c'è.
func _theft_index(report: int) -> int:
	for row: int in range(_theft_id.size()):
		if int(_theft_id[row]) == report:
			return row
	return EMPTY

# ------------------------------------------------------------------- il passo

## Il passo sociale, una volta ogni `step_days` giorni: chi conosce gente nuova,
## poi il cambiamento lento dei rapporti.
func _social_step(world: World) -> void:
	_meet_new_people(world)
	_passive_change(world)
## `MeetNewPeopleSystem`: per ogni persona viva, con probabilità pari alla sua
## socievolezza, si sceglie a caso — pesato per i luoghi in comune — qualcuno
## che frequenta gli stessi luoghi e che non conosce ancora, e si crea il
## rapporto nei due sensi.
func _meet_new_people(world: World) -> void:
	var alive: PackedInt32Array = _life.alive_ids()
	if alive.size() < 2:
		return
	var by_block: Dictionary = _people_by_block(alive)
	if by_block.is_empty():
		return
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	var known: Dictionary = _known_sets()
	for person: int in alive:
		var info: Dictionary = _info_of(person)
		if info.is_empty():
			continue
		var traits: Dictionary = info.get("traits", {})
		var chance: float = clampf(float(traits.get("sociable", 0.0)), 0.0, 1.0)
		if chance <= 0.0:
			continue
		if stream.randf() >= chance:
			continue
		var candidate: int = _pick_candidate(person, by_block, known, stream)
		if candidate < 0:
			continue
		var common: int = _common_places(person, candidate)
		if _add_relation(world, person, candidate, 0, 0, common) == EMPTY:
			continue
		_add_relation(world, candidate, person, 0, 0, common)
		_meetings += 1

## Le persone vive raggruppate per blocco frequentato (id crescenti dentro ogni
## gruppo), così la ricerca dei candidati non gira su tutte le coppie.
func _people_by_block(alive: PackedInt32Array) -> Dictionary:
	var by_block: Dictionary = {}
	if _max_places <= 0:
		return by_block
	for person: int in alive:
		for slot: int in range(_max_places):
			var block: int = _place_at(person, slot)
			if block == EMPTY:
				continue
			if not by_block.has(block):
				by_block[block] = []
			var list: Array = by_block[block]
			list.append(person)
	return by_block

## Chi conosce già chi, una volta per passo: la ricerca dei candidati costa così
## una ricerca in un insieme invece di un giro sui rapporti per ogni coppia.
func _known_sets() -> Dictionary:
	var known: Dictionary = {}
	for owner: int in _owners:
		var rows: Array = _rows_of.get(owner, [])
		var met: Dictionary = {}
		for value: Variant in rows:
			met[int(_rel_other[int(value)])] = true
		known[owner] = met
	return known

## Il candidato di un incontro: chi frequenta almeno uno dei suoi luoghi e non
## conosce ancora, scelto a caso con peso pari ai luoghi in comune. Il peso è la
## quante volte una persona compare nei blocchi in comune: si sceglie una
## posizione nella lista dei blocchi messi in fila (chi è in due blocchi compare
## due volte) e si scarta chi si conosce già, che è lo stesso di pesare i
## candidati. -1 se non c'è nessuno.
func _pick_candidate(person: int, by_block: Dictionary, known: Dictionary,
		stream: RandomNumberGenerator) -> int:
	var met: Dictionary = known.get(person, {})
	var total: int = 0
	for slot: int in range(_max_places):
		var block: int = _place_at(person, slot)
		if block == EMPTY or not by_block.has(block):
			continue
		var list: Array = by_block[block]
		total += list.size()
	if total <= 0:
		return EMPTY
	for _attempt: int in range(CANDIDATE_DRAWS):
		var other: int = _person_at_weight(person, by_block, stream.randi_range(1, total))
		if other == EMPTY or other == person:
			continue
		if met.has(other):
			continue
		return other
	return _pick_candidate_scan(person, by_block, met, stream)

## La persona che cade nella posizione `roll` delle liste dei blocchi messe in
## fila (1 = la prima). `EMPTY` se la posizione non esiste.
func _person_at_weight(person: int, by_block: Dictionary, roll: int) -> int:
	var left: int = roll
	for slot: int in range(_max_places):
		var block: int = _place_at(person, slot)
		if block == EMPTY or not by_block.has(block):
			continue
		var list: Array = by_block[block]
		if left <= list.size():
			return int(list[left - 1])
		left -= list.size()
	return EMPTY

## Il candidato scelto guardando tutti i possibili (serve solo se le estrazioni
## a peso cadono sempre su chi si conosce già): qui il peso è contato per
## persona, così ognuna vale i luoghi in comune che ha.
func _pick_candidate_scan(person: int, by_block: Dictionary, met: Dictionary,
		stream: RandomNumberGenerator) -> int:
	var weights: Dictionary = {}
	for slot: int in range(_max_places):
		var block: int = _place_at(person, slot)
		if block == EMPTY or not by_block.has(block):
			continue
		var list: Array = by_block[block]
		for candidate: Variant in list:
			var other: int = int(candidate)
			if other == person or met.has(other):
				continue
			weights[other] = int(weights.get(other, 0)) + 1
	if weights.is_empty():
		return EMPTY
	var order: Array[int] = []
	for key: Variant in weights:
		order.append(int(key))
	order.sort()
	var total: int = 0
	for other: int in order:
		total += int(weights[other])
	if total <= 0:
		return EMPTY
	var roll: int = stream.randi_range(1, total)
	var running: int = 0
	for other: int in order:
		running += int(weights[other])
		if roll <= running:
			return other
	return order[order.size() - 1]

## Cambiamento lento, come i due sistemi di Neighborly (`systems.py`, righe
## 621-675) uno dopo l'altro: prima `PassiveReputationChange` su TUTTI i
## rapporti, poi `PassiveRomanceChange` su tutti, ognuno col suo tiro
## indipendente e la stessa probabilità
## `passive_chance · (1 + max(1, interaction_score / interaction_max))`. Il
## primo muove `reputation.base` di `compatibility`, il secondo `romance.base`
## di `romantic_compatibility`. Se l'etichetta cambia, il registro lo annota
## (la cambia solo la reputazione).
func _passive_change(world: World) -> void:
	var stream: RandomNumberGenerator = world.rng.stream(SYSTEM_NAME)
	# PassiveReputationChange: tutti i rapporti per la reputazione.
	for owner: int in _owners:
		var rows: Array = _rows_of.get(owner, [])
		for value: Variant in rows:
			var row: int = int(value)
			var other: int = int(_rel_other[row])
			var before: String = label(owner, other)
			if stream.randf() >= _passive_chance_of(row):
				continue
			var mods: Dictionary = _mods_of(owner)
			_rel_reputation[row] = clampi(
					int(_rel_reputation[row]) + int(mods["compatibility"]), VALUE_MIN, VALUE_MAX)
			_rel_passive[row] = int(_rel_passive[row]) + 1
			_passive_steps += 1
			var after: String = label(owner, other)
			if after != before:
				_emit_change(world, owner, other, after)
	# PassiveRomanceChange: poi tutti i rapporti per l'amore, con un secondo tiro.
	for owner: int in _owners:
		var rows: Array = _rows_of.get(owner, [])
		for value: Variant in rows:
			var row: int = int(value)
			if stream.randf() >= _passive_chance_of(row):
				continue
			var other: int = int(_rel_other[row])
			var mods: Dictionary = _mods_of(owner)
			_rel_romance[row] = clampi(
					int(_rel_romance[row]) + int(mods["romantic_compatibility"])
					+ _attraction_romantic_now(owner, other), VALUE_MIN, VALUE_MAX)
			_rel_passive[row] = int(_rel_passive[row]) + 1
			_passive_steps += 1

## La probabilità di un tiro passivo (uguale per i due sistemi): 0,05 · (1 +
## max(1, interaction_score / interaction_max)). Con interaction_score dentro
## 0…interaction_max il massimo vale sempre 1, come nell'originale.
func _passive_chance_of(row: int) -> float:
	return _passive_chance \
			* (1.0 + maxf(1.0, float(_rel_interaction[row]) / float(_interaction_max)))

# -------------------------------------------------------------------- luoghi

## Una volta per ora di gioco: chi sta socializzando o raccogliendo lascia il
## blocco 8×8 dove si trova fra i suoi luoghi frequentati.
##
## La scheda di una persona (`person_info`) costa ~15 µs: chiamarla per tutti i
## vivi a ogni ora faceva crescere il costo del villaggio di oltre il 50% (un
## test del banco lo misura). Si esamina quindi un'ora dopo l'altra una fetta
## dei vivi — `ceil(vivi / 24)` persone — così ognuno viene guardato una volta
## al giorno, sempre nello stesso ordine (id crescenti, fette fisse): il
## risultato non dipende dal caso.
@warning_ignore("integer_division")
func _update_places(tick_now: int) -> void:
	if _max_places <= 0:
		return
	var alive: PackedInt32Array = _life.alive_ids()
	var total: int = alive.size()
	if total <= 0:
		return
	var per_hour: int = maxi(1, ceili(float(total) / float(WorldClock.HOURS_PER_DAY)))
	var hour_slot: int = tick_now / WorldClock.TICKS_PER_HOUR % WorldClock.HOURS_PER_DAY
	var first: int = hour_slot * per_hour
	if first >= total:
		return
	var last: int = mini(total, first + per_hour)
	var socializing: Dictionary = {}
	for person: int in _life.socializing_ids():
		socializing[person] = true
	for index: int in range(first, last):
		var person: int = int(alive[index])
		var info: Dictionary = _info_of(person)
		if info.is_empty():
			continue
		if not socializing.has(person) and str(info.get("action", "")) != ACTION_COLLECT:
			continue
		_remember_place(person, _block_of(int(info["x"]), int(info["y"])))

## Ricorda il blocco frequentato: se è già in elenco non cambia niente;
## altrimenti entra come il più recente e, se i posti sono finiti, esce il più
## vecchio.
func _remember_place(person: int, block: int) -> void:
	_ensure_place_room(person)
	var base: int = person * _max_places
	for slot: int in range(_max_places):
		if int(_places[base + slot]) == block:
			return
	for slot: int in range(_max_places - 1):
		_places[base + slot] = _places[base + slot + 1]
	_places[base + _max_places - 1] = block

## Il blocco in un posto dei luoghi di una persona, `EMPTY` se il posto è vuoto.
func _place_at(person: int, slot: int) -> int:
	if person < 0 or slot < 0 or slot >= _max_places:
		return EMPTY
	var index: int = person * _max_places + slot
	if index < 0 or index >= _places.size():
		return EMPTY
	return int(_places[index])

## Quanti luoghi hanno in comune le due persone.
func _common_places(first: int, second: int) -> int:
	var total: int = 0
	for slot: int in range(_max_places):
		var block: int = _place_at(first, slot)
		if block == EMPTY:
			continue
		for other_slot: int in range(_max_places):
			if _place_at(second, other_slot) == block:
				total += 1
				break
	return total

## Il blocco 8×8 di una casella, come un solo intero.
func _block_of(x: int, y: int) -> int:
	var size: int = maxi(1, _block_size)
	return _floor_div(x, size) * BLOCK_STRIDE + _floor_div(y, size)

## Divisione intera che scende anche con i numeri negativi.
@warning_ignore("integer_division")
static func _floor_div(value: int, size: int) -> int:
	if size <= 1:
		return value
	var quotient: int = value / size
	if value < 0 and quotient * size != value:
		quotient -= 1
	return quotient

## Porta la tabella dei luoghi fino all'id della persona, con i posti nuovi
## vuoti.
func _ensure_place_room(person: int) -> void:
	if person < 0 or _max_places <= 0:
		return
	var wanted: int = (person + 1) * _max_places
	if _places.size() >= wanted:
		return
	var before: int = _places.size()
	_places.resize(wanted)
	for index: int in range(before, wanted):
		_places[index] = EMPTY

# ------------------------------------------------------------------ rapporti

## Il modificatore sociale di A verso chiunque, dai tratti di A: somma i valori
## della tabella dei dati e prepara le voci che finiscono nelle cause. Il
## risultato si ricorda per il tick in corso.
func _mods_of(person: int) -> Dictionary:
	if _mods_cache.has(person):
		return _mods_cache[person]
	var reputation: int = 0
	var romance_value: int = 0
	var compatibility: int = 0
	var romantic: int = 0
	var rules: Array[String] = []
	if _persona != null:
		var held: Dictionary = {}
		for trait_id: String in _persona.traits_of(person):
			held[trait_id] = true
		for index: int in range(_rule_trait.size()):
			var trait_id: String = _rule_trait[index]
			if not held.has(trait_id):
				continue
			var reputation_rule: int = int(_rule_reputation[index])
			var romance_rule: int = int(_rule_romance[index])
			var compatibility_rule: int = int(_rule_compatibility[index])
			var romantic_rule: int = int(_rule_romantic[index])
			reputation += reputation_rule
			romance_value += romance_rule
			compatibility += compatibility_rule
			romantic += romantic_rule
			if reputation_rule != 0:
				rules.append(trait_id + " " + _signed(reputation_rule))
			if compatibility_rule != 0:
				rules.append(trait_id + " compatibility " + _signed(compatibility_rule))
			if romance_rule != 0:
				rules.append(trait_id + " romance " + _signed(romance_rule))
			if romantic_rule != 0:
				rules.append(trait_id + " romantic " + _signed(romantic_rule))
	var mods: Dictionary = {
		"reputation": reputation,
		"romance": romance_value,
		"compatibility": compatibility,
		"romantic_compatibility": romantic,
		"rules": rules,
	}
	_mods_cache[person] = mods
	return mods

## I modificatori di A verso QUESTA persona: quelli dei tratti di A più
## l'attrazione, che guarda il sesso e l'età dei due.
func _pair_mods(first: int, second: int) -> Dictionary:
	var base: Dictionary = _mods_of(first)
	var rules: Array[String] = []
	var source: Array = base["rules"]
	for rule: Variant in source:
		rules.append(str(rule))
	var romance_value: int = int(base["romance"])
	var romantic: int = int(base["romantic_compatibility"])
	if _attracted(first, second):
		romance_value += _attraction_romance
		romantic += _attraction_romantic
		rules.append("attracted romance " + _signed(_attraction_romance))
		rules.append("attracted romantic " + _signed(_attraction_romantic))
	return {
		"reputation": int(base["reputation"]),
		"romance": romance_value,
		"compatibility": int(base["compatibility"]),
		"romantic_compatibility": romantic,
		"rules": rules,
	}

## La reputazione della riga `row`: base più la somma dei tratti di chi guarda,
## limitata a −100…100 (l'attrazione non la muove).
func _reputation_at(row: int) -> int:
	var owner: int = int(_rel_owner[row])
	return clampi(int(_rel_reputation[row]) + int(_mods_of(owner)["reputation"]),
			VALUE_MIN, VALUE_MAX)

## Quanto l'attrazione aggiunge all'amore di A verso B (0 se non c'è).
func _attraction_romance_now(first: int, second: int) -> int:
	return _attraction_romance if _attracted(first, second) else 0

## Quanto l'attrazione aggiunge alla compatibilità romantica di A verso B.
func _attraction_romantic_now(first: int, second: int) -> int:
	return _attraction_romantic if _attracted(first, second) else 0

## Vero se A è attratto da B: sesso diverso, tutti e due in età da coppia (l'età
## si legge da `person_info`) e **non parenti di sangue**. Il divieto fra
## consanguinei è un ponte nostro, non di Neighborly: la parentela è la stessa
## di `LifePopulation.kin_set` (genitori, figli, fratelli, nonni, nipoti, zii e
## cugini primi). Il partner non è un legame di sangue e resta attratto.
func _attracted(first: int, second: int) -> bool:
	if first == second:
		return false
	var mine: Dictionary = _info_of(first)
	var theirs: Dictionary = _info_of(second)
	if mine.is_empty() or theirs.is_empty():
		return false
	if int(mine["sex"]) == int(theirs["sex"]):
		return false
	var age: int = int(mine["age_years"])
	var other_age: int = int(theirs["age_years"])
	if age < _adult_age_min or age > _adult_age_max:
		return false
	if other_age < _adult_age_min or other_age > _adult_age_max:
		return false
	return not _blood_relative(first, second)

## Vero se i due sono parenti di sangue: gli insiemi dei legami stretti
## (sé, genitori e nonni) si toccano, come in `LifePopulation.kin_set`. Il
## partner non c'entra: non è nella parentela di sangue.
func _blood_relative(first: int, second: int) -> bool:
	if first == second:
		return true
	var mine: Dictionary = _kin_of(first)
	var theirs: Dictionary = _kin_of(second)
	for person: Variant in theirs:
		if mine.has(int(person)):
			return true
	return false

## Crea il rapporto A→B, se non c'è già e c'è posto: fa spazio togliendo il
## rapporto più debole e scrive la riga. Non scrive eventi: `relation_changed`
## arriva solo quando l'etichetta cambia davvero. Restituisce la riga, `EMPTY`
## se non è stato creato.
func _add_relation(world: World, first: int, second: int, reputation_base: int,
		romance_base: int, interaction: int) -> int:
	if first < 0 or second < 0 or first == second or _max_relations <= 0:
		return EMPTY
	if _row_of(first, second) != EMPTY:
		return EMPTY
	_make_room(first)
	_rel_owner.append(first)
	_rel_other.append(second)
	_rel_reputation.append(clampi(reputation_base, VALUE_MIN, VALUE_MAX))
	_rel_romance.append(clampi(romance_base, VALUE_MIN, VALUE_MAX))
	_rel_interaction.append(clampi(interaction, 0, _interaction_max))
	_rel_since.append(world.clock.tick)
	_rel_passive.append(0)
	_rel_seen.append(0)
	_index_insert(_rel_owner.size() - 1)
	return _row_of(first, second)

## Fa spazio fra i rapporti in uscita di una persona: esce quello con |reputation|
## più bassa, a parità il più vecchio, a parità l'id più basso dell'altro.
func _make_room(owner: int) -> void:
	if _max_relations <= 0:
		return
	var rows: Array = _rows_of.get(owner, [])
	while rows.size() >= _max_relations:
		var weakest: int = EMPTY
		for value: Variant in rows:
			var row: int = int(value)
			if weakest == EMPTY:
				weakest = row
				continue
			var strength: int = absi(opinion(owner, int(_rel_other[row])))
			var weakest_strength: int = absi(opinion(owner, int(_rel_other[weakest])))
			if strength < weakest_strength:
				weakest = row
			elif strength == weakest_strength and int(_rel_since[row]) < int(_rel_since[weakest]):
				weakest = row
		if weakest == EMPTY:
			return
		_remove_row(weakest)
		rows = _rows_of.get(owner, [])

## Toglie una riga da tutte le tabelle e ricostruisce l'indice.
func _remove_row(row: int) -> void:
	if row < 0 or row >= _rel_owner.size():
		return
	_rel_owner.remove_at(row)
	_rel_other.remove_at(row)
	_rel_reputation.remove_at(row)
	_rel_romance.remove_at(row)
	_rel_interaction.remove_at(row)
	_rel_since.remove_at(row)
	_rel_passive.remove_at(row)
	_rel_seen.remove_at(row)
	_rebuild_index()

## Ricostruisce l'indice persona → righe (in ordine di altro id) e l'elenco
## ordinato di chi ha rapporti. È anche ciò che si fa al caricamento di un
## salvataggio, così l'ordine di lettura non dipende da come erano scritte le
## righe nel file. Aggiungere un rapporto costa una sola inserzione
## (`_index_insert`), non un giro su tutti i rapporti: al primo tick del mondo i
## legami di famiglia sono decine e si sentirebbe.
func _rebuild_index() -> void:
	_rows_of = {}
	_owners = PackedInt32Array()
	for row: int in range(_rel_owner.size()):
		_index_insert(row)

## Mette una riga appena aggiunta nell'indice, al suo posto: l'elenco delle
## persone con rapporti e quello dei rapporti di ognuna restano in ordine di id.
func _index_insert(row: int) -> void:
	var owner: int = int(_rel_owner[row])
	var other: int = int(_rel_other[row])
	if not _rows_of.has(owner):
		var fresh: Array[int] = []
		_rows_of[owner] = fresh
		var owner_at: int = _owners.size()
		for index: int in range(_owners.size()):
			if int(_owners[index]) > owner:
				owner_at = index
				break
		_owners.insert(owner_at, owner)
	var rows: Array[int] = _rows_of[owner]
	var at: int = rows.size()
	for index: int in range(rows.size()):
		if int(_rel_other[int(rows[index])]) > other:
			at = index
			break
	rows.insert(at, row)

## La riga del rapporto A→B, `EMPTY` se non c'è. Si guardano solo i rapporti in
## uscita di A (al massimo `max_relations`).
func _row_of(first: int, second: int) -> int:
	if first < 0 or second < 0:
		return EMPTY
	var rows: Array = _rows_of.get(first, [])
	for value: Variant in rows:
		var row: int = int(value)
		if int(_rel_other[row]) == second:
			return row
	return EMPTY

## L'etichetta di una reputazione, con le soglie dei dati.
func _label_of(reputation: int) -> String:
	if reputation >= _label_best_friend:
		return LABEL_BEST_FRIEND
	if reputation >= _label_good_friend:
		return LABEL_GOOD_FRIEND
	if reputation >= _label_friend:
		return LABEL_FRIEND
	if reputation > _label_dislike:
		return LABEL_ACQUAINTANCE
	if reputation > _label_rival:
		return LABEL_DISLIKE
	if reputation > _label_enemy:
		return LABEL_RIVAL
	return LABEL_ENEMY

## Ordine di `relations_of`: prima la reputazione più alta, a parità l'id minore
## dell'altro.
func _relation_before(first: int, second: int) -> bool:
	var first_value: int = opinion(int(_rel_owner[first]), int(_rel_other[first]))
	var second_value: int = opinion(int(_rel_owner[second]), int(_rel_other[second]))
	if first_value != second_value:
		return first_value > second_value
	return int(_rel_other[first]) < int(_rel_other[second])

## Gli id delle persone con una delle etichette date, nell'ordine di
## `relations_of`.
func _ids_with_labels(person: int, wanted: PackedStringArray) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var rows: Array = _rows_of.get(person, [])
	if rows.is_empty():
		return result
	var order: Array[int] = []
	for value: Variant in rows:
		order.append(int(value))
	order.sort_custom(_relation_before)
	for row: int in order:
		var other: int = int(_rel_other[row])
		if wanted.has(label(person, other)):
			result.append(other)
	return result

## Annota nel registro il cambio di etichetta di A→B, con le cause che lo
## spiegano.
func _emit_change(world: World, first: int, second: int, label_now: String) -> void:
	_changes += 1
	world.events.add(world.clock.tick, EVENT_RELATION_CHANGED, first, {
		"other": second,
		"label": label_now,
		"reputation": opinion(first, second),
		"cause": why(first, second),
	})

## Un numero intero col segno davanti quando è positivo («+20», «-10»).
static func _signed(value: int) -> String:
	return ("+" if value > 0 else "") + str(value)

# ---------------------------------------------------------------- schede e legami

## La scheda di una persona, ricordata per il tick in corso: il blocco «vita» ha
## già fatto il suo passo, quindi i valori non cambiano più dentro il tick.
func _info_of(person: int) -> Dictionary:
	if person < 0 or _life == null:
		return {}
	if _info_cache.has(person):
		return _info_cache[person]
	var info: Dictionary = _life.person_info(person)
	_info_cache[person] = info
	return info

## I legami stretti di una persona (sé, genitori e nonni), gli stessi di
## `LifePopulation.kin_set` ma letti dalle schede di `person_info`.
func _kin_of(person: int) -> Dictionary:
	if _kin_cache.has(person):
		return _kin_cache[person]
	var kin: Dictionary = {}
	var info: Dictionary = _info_of(person)
	if not info.is_empty():
		kin[person] = true
		for parent: int in [int(info["mother"]), int(info["father"])]:
			if parent < 0:
				continue
			kin[parent] = true
			var parent_info: Dictionary = _info_of(parent)
			if parent_info.is_empty():
				continue
			for grandparent: int in [int(parent_info["mother"]), int(parent_info["father"])]:
				if grandparent >= 0:
					kin[grandparent] = true
	_kin_cache[person] = kin
	return kin

# --------------------------------------------------- tabelle salvate e parametri

## Tiene allineate le tabelle dei rapporti: un salvataggio storto non deve far
## leggere fuori posto.
func _align_relations() -> void:
	var total: int = _rel_owner.size()
	_rel_other = _fit_int(_rel_other, total, EMPTY)
	_rel_reputation = _fit_int(_rel_reputation, total, 0)
	_rel_romance = _fit_int(_rel_romance, total, 0)
	_rel_interaction = _fit_int(_rel_interaction, total, 0)
	_rel_since = _fit_int(_rel_since, total, 0)
	_rel_passive = _fit_int(_rel_passive, total, 0)
	_rel_seen = _fit_int(_rel_seen, total, 0)
	for row: int in range(total - 1, -1, -1):
		var first: int = int(_rel_owner[row])
		var second: int = int(_rel_other[row])
		if first < 0 or second < 0 or first == second:
			_remove_row(row)

## Porta la tabella dei luoghi alla forma di questo blocco: se il salvataggio
## aveva un numero diverso di posti per persona si tengono i primi.
@warning_ignore("integer_division")
func _fit_places(saved: PackedInt32Array, saved_slots: int) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	if _max_places <= 0 or saved.is_empty() or saved_slots <= 0:
		return result
	var people: int = saved.size() / saved_slots
	var keep: int = mini(saved_slots, _max_places)
	result.resize(people * _max_places)
	result.fill(EMPTY)
	for person: int in range(people):
		for slot: int in range(keep):
			var value: int = int(saved[person * saved_slots + slot])
			if value != EMPTY:
				result[person * _max_places + slot] = value
	return result

## Sezione di un dizionario salvato; {} se manca o non è un dizionario.
static func _section(d: Dictionary, name: String) -> Dictionary:
	var value: Variant = d.get(name, {})
	if value is Dictionary:
		return value
	return {}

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

## Tabella intera portata alla lunghezza voluta: tagliata se troppo lunga,
## completata col valore di riempimento se troppo corta.
static func _fit_int(table: PackedInt32Array, total: int, filler: int) -> PackedInt32Array:
	var fitted: PackedInt32Array = table
	var before: int = fitted.size()
	fitted.resize(total)
	for index: int in range(before, total):
		fitted[index] = filler
	return fitted

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SocialSystem: impossibile leggere %s, uso i valori predefiniti" % path)
		_bind_params()
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("SocialSystem: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		_bind_params()
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("SocialSystem: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		_bind_params()
		return
	params = merged_params(loaded as Dictionary)
	_bind_params()

## Completa i parametri caricati da JSON con i valori predefiniti: un file
## incompleto o con qualche chiave in più non ferma il mondo. Nelle sezioni
## `attraction` e `labels` le righe nuove si aggiungono a quelle predefinite;
## `trait_rules` è una tabella e quella dei dati vince per intero.
static func merged_params(loaded: Dictionary) -> Dictionary:
	var merged: Dictionary = DEFAULT_PARAMS.duplicate(true)
	for key: Variant in loaded:
		var key_name: String = str(key)
		if key_name == "trait_rules":
			merged[key_name] = loaded[key]
			continue
		if merged.has(key_name) and merged[key_name] is Dictionary and loaded[key] is Dictionary:
			var section_data: Dictionary = merged[key_name]
			var loaded_section: Dictionary = loaded[key]
			for sub_key: Variant in loaded_section:
				section_data[str(sub_key)] = loaded_section[sub_key]
		else:
			merged[key_name] = loaded[key]
	return merged

## Copia nei campi tipizzati i numeri e la tabella delle regole che servono a
## ogni passo: niente ricerche nel dizionario dentro i cicli.
func _bind_params() -> void:
	_step_days = maxi(0, int(params.get("step_days", 0)))
	_max_relations = maxi(0, int(params.get("max_relations", 0)))
	_max_places = maxi(0, int(params.get("max_places", 0)))
	_block_size = maxi(1, int(params.get("block_size", 1)))
	_interaction_max = maxi(1, int(params.get("interaction_max", 1)))
	_family_start = clampi(int(params.get("family_start", 0)), VALUE_MIN, VALUE_MAX)
	_family_interaction = maxi(0, int(params.get("family_interaction", 0)))
	_partner_romance = clampi(int(params.get("partner_romance", 0)), VALUE_MIN, VALUE_MAX)
	_passive_chance = clampf(float(params.get("passive_chance", 0.0)), 0.0, 1.0)
	_witness_radius = maxi(0, int(params.get("witness_radius", 0)))
	_theft_reputation = clampi(int(params.get("theft_reputation", 0)), VALUE_MIN, VALUE_MAX)
	_theft_cap = clampi(int(params.get("theft_cap", 0)), VALUE_MIN, VALUE_MAX)
	_theft_memory_ticks = maxi(0,
			int(round(float(params.get("theft_memory_days", 0.0)) * WorldClock.TICKS_PER_DAY)))
	var attraction: Dictionary = _section(params, "attraction")
	_attraction_romance = int(attraction.get("romance", 0))
	_attraction_romantic = int(attraction.get("romantic_compatibility", 0))
	_adult_age_min = maxi(0, int(params.get("adult_age_min", 0)))
	_adult_age_max = maxi(_adult_age_min, int(params.get("adult_age_max", _adult_age_min)))
	var labels: Dictionary = _section(params, "labels")
	_label_friend = int(labels.get("friend", 10))
	_label_good_friend = maxi(_label_friend, int(labels.get("good_friend", 30)))
	_label_best_friend = maxi(_label_good_friend, int(labels.get("best_friend", 40)))
	_label_dislike = int(labels.get("dislike", -10))
	_label_rival = mini(_label_dislike, int(labels.get("rival", -30)))
	_label_enemy = mini(_label_rival, int(labels.get("enemy", -40)))
	_bind_rules()

## Costruisce la tabella compatta delle regole dei tratti nell'ordine dei dati
## (è anche l'ordine con cui le regole compaiono nelle cause).
func _bind_rules() -> void:
	_rule_trait = PackedStringArray()
	_rule_reputation = PackedInt32Array()
	_rule_romance = PackedInt32Array()
	_rule_compatibility = PackedInt32Array()
	_rule_romantic = PackedInt32Array()
	_rule_index = {}
	var saved_rules: Variant = params.get("trait_rules", [])
	if not (saved_rules is Array):
		return
	for entry: Variant in saved_rules:
		if not (entry is Dictionary):
			continue
		var rule: Dictionary = entry
		var trait_id: String = str(rule.get("trait", ""))
		if trait_id.is_empty() or _rule_index.has(trait_id):
			push_error("SocialSystem: regola senza tratto o ripetuta (%s), la salto" % trait_id)
			continue
		_rule_index[trait_id] = _rule_trait.size()
		_rule_trait.append(trait_id)
		_rule_reputation.append(int(rule.get("reputation", 0)))
		_rule_romance.append(int(rule.get("romance", 0)))
		_rule_compatibility.append(int(rule.get("compatibility", 0)))
		_rule_romantic.append(int(rule.get("romantic_compatibility", 0)))
