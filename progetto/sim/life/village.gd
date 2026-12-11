# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LifeVillage
extends RefCounted
## Il villaggio come dato: la piazza, il magazzino del cibo con la sua scorta,
## le case con la loro porta, i cantieri delle case in costruzione e le caselle
## strada che collegano le porte alla piazza. Nessun nodo, nessun legame con il
## disegno: si salva e si carica come dizionario.
##
## Qui non si decide niente: chi abita dove lo dicono le tabelle delle persone
## (`LifePopulation.house`) e le regole stanno in LifeSystem. Le sole funzioni
## di conto sono quelle dell'ingombro: da tipo e direzione alla casella della
## porta e alle caselle occupate (una casa di pietra è lunga due caselle).

## Direzioni di una casa: sono anche i fotogrammi dello sprite della fabbrica
## che si vedono di fronte (la porta è sul lato verso lo spettatore).
## 0 = ingombro verso +x e porta verso +y; 3 = ingombro verso -y e porta verso +x.
const DIR_EAST: int = 0
const DIR_SOUTH: int = 3
## Le direzioni che si usano, in ordine: la porta guarda sempre lo spettatore.
const DIRECTION_COUNT: int = 2

## Le due direzioni usabili, in ordine (porta verso +x, poi porta verso +y).
static func directions() -> PackedInt32Array:
	return PackedInt32Array([DIR_SOUTH, DIR_EAST])

## Centro del villaggio: la casella della piazza.
var plaza: Vector2i = Vector2i(-1, -1)
## Casella del magazzino del cibo e casella da cui si entra (la sua porta).
var warehouse: Vector2i = Vector2i(-1, -1)
var warehouse_door: Vector2i = Vector2i(-1, -1)
## Cibo nel magazzino (0..capacità).
var stock: int = 0
## Legna nel magazzino (0..capacità): la portano i taglialegna, la prendono i
## muratori per i cantieri.
var wood_stock: int = 0

## Case finite: una voce per casa. La casella è quella d'origine dell'ingombro;
## `house_cells` dice quante caselle occupa (1 o 2) e `house_dir` da che lato
## sporge e da che lato sta la porta.
var house_x: PackedInt32Array = PackedInt32Array()
var house_y: PackedInt32Array = PackedInt32Array()
var house_type: PackedStringArray = PackedStringArray()
var house_dir: PackedByteArray = PackedByteArray()
var house_door_x: PackedInt32Array = PackedInt32Array()
var house_door_y: PackedInt32Array = PackedInt32Array()

## Cantieri aperti: posizione, giorni che mancano e la coppia che aspetta. Il
## cantiere prenota già l'ingombro della casa che diventerà. `build_wood_need` è
## la legna che serve alla casa e `build_wood` quella già portata sul cantiere;
## `build_work` conta i tick di lavoro del giorno (si azzera a ogni giornata).
var build_x: PackedInt32Array = PackedInt32Array()
var build_y: PackedInt32Array = PackedInt32Array()
var build_days_left: PackedInt32Array = PackedInt32Array()
var build_partner_a: PackedInt32Array = PackedInt32Array()
var build_partner_b: PackedInt32Array = PackedInt32Array()
var build_type: PackedStringArray = PackedStringArray()
var build_dir: PackedByteArray = PackedByteArray()
var build_door_x: PackedInt32Array = PackedInt32Array()
var build_door_y: PackedInt32Array = PackedInt32Array()
var build_wood_need: PackedInt32Array = PackedInt32Array()
var build_wood: PackedInt32Array = PackedInt32Array()
var build_work: PackedInt32Array = PackedInt32Array()
## Il vicino (non della coppia) che ha dato una mano: va nella cronaca.
var build_helper: PackedInt32Array = PackedInt32Array()
## Indice di casa già prenotato da chi aspetta il cantiere (-1 = nessuno): è la
## casa che la famiglia avrà quando i lavori finiscono, così chi aspetta sa già
## dove andrà ad abitare.
var build_house_index: PackedInt32Array = PackedInt32Array()

## Caselle strada (terra battuta) che collegano le porte alla piazza.
var road_x: PackedInt32Array = PackedInt32Array()
var road_y: PackedInt32Array = PackedInt32Array()

## Tabella dei tipi di casa: nome del foglio e caselle d'ingombro. Arriva da
## `data/life.json` (LifeSystem la copia qui prima di usare il villaggio).
var type_names: PackedStringArray = PackedStringArray()
var type_cells: PackedInt32Array = PackedInt32Array()

func house_count() -> int:
	return house_x.size()

## Posizione d'origine della casa `index`; (-1, -1) se l'indice non esiste.
func house_position(index: int) -> Vector2i:
	if index < 0 or index >= house_count():
		return Vector2i(-1, -1)
	return Vector2i(house_x[index], house_y[index])

## Casella della porta della casa `index`; (-1, -1) se l'indice non esiste.
func house_door(index: int) -> Vector2i:
	if index < 0 or index >= house_count():
		return Vector2i(-1, -1)
	return Vector2i(house_door_x[index], house_door_y[index])

func house_type_of(index: int) -> String:
	if index < 0 or index >= house_count():
		return ""
	return house_type[index]

func house_direction(index: int) -> int:
	if index < 0 or index >= house_count():
		return DIR_EAST
	return int(house_dir[index])

## Quante caselle occupa la casa `index`.
func house_footprint(index: int) -> int:
	return type_cells_of(house_type_of(index))

## Caselle occupate dalla casa `index`.
func house_cells(index: int) -> Array[Vector2i]:
	if index < 0 or index >= house_count():
		return []
	return footprint(house_position(index), house_footprint(index), house_direction(index))

## Aggiunge una casa finita e restituisce il suo indice.
func add_house(x: int, y: int, type_name: String, direction: int,
		door_x: int, door_y: int) -> int:
	var index: int = house_count()
	house_x.append(x)
	house_y.append(y)
	house_type.append(type_name)
	house_dir.append(direction)
	house_door_x.append(door_x)
	house_door_y.append(door_y)
	return index

## Apre un cantiere per la coppia (a, b) che costruirà una casa di quel tipo e
## restituisce il suo indice. `wood_need` è la legna che la casa richiede e
## `house_index` la casa già prenotata da chi aspetta (-1 = nessuna).
func start_build(x: int, y: int, days: int, a: int, b: int, type_name: String,
		direction: int, door_x: int, door_y: int, wood_need: int = 0,
		house_index: int = -1) -> int:
	var index: int = build_x.size()
	build_x.append(x)
	build_y.append(y)
	build_days_left.append(maxi(0, days))
	build_partner_a.append(a)
	build_partner_b.append(b)
	build_type.append(type_name)
	build_dir.append(direction)
	build_door_x.append(door_x)
	build_door_y.append(door_y)
	build_wood_need.append(maxi(0, wood_need))
	build_wood.append(0)
	build_work.append(0)
	build_helper.append(-1)
	build_house_index.append(house_index)
	return index

func build_count() -> int:
	return build_x.size()

## Legna che manca ancora al cantiere `index` (0 = tutta consegnata).
func build_wood_missing(index: int) -> int:
	if index < 0 or index >= build_count():
		return 0
	return maxi(0, int(build_wood_need[index]) - int(build_wood[index]))

## Quanto è cresciuta la casa del cantiere `index`, da 0 (solo fondamenta) a 1
## (pronta): metà legna consegnata, metà giornate di lavoro fatte. Serve al
## disegno del cantiere che cresce.
func build_progress(index: int, total_days: int) -> float:
	if index < 0 or index >= build_count():
		return 0.0
	var wood_part: float = 1.0
	if int(build_wood_need[index]) > 0:
		wood_part = clampf(float(build_wood[index]) / float(build_wood_need[index]),
				0.0, 1.0)
	var days_part: float = 1.0
	if total_days > 0:
		days_part = clampf(1.0 - float(build_days_left[index]) / float(total_days),
				0.0, 1.0)
	return clampf(0.5 * wood_part + 0.5 * days_part, 0.0, 1.0)

## Casella della porta del cantiere `index`; (-1, -1) se l'indice non esiste.
func build_door(index: int) -> Vector2i:
	if index < 0 or index >= build_count():
		return Vector2i(-1, -1)
	return Vector2i(build_door_x[index], build_door_y[index])

## Caselle prenotate dal cantiere `index` (l'ingombro della casa che diventerà).
func build_cells(index: int) -> Array[Vector2i]:
	if index < 0 or index >= build_count():
		return []
	var type_name: String = build_type[index]
	return footprint(Vector2i(build_x[index], build_y[index]),
			type_cells_of(type_name), int(build_dir[index]))

## Toglie il cantiere `index` spostando in fondo l'ultimo (l'ordine dei cantieri
## non conta per le regole, ma resta deterministico perché chiamato in ordine).
func remove_build(index: int) -> void:
	var last: int = build_count() - 1
	if index < 0 or index > last:
		return
	if index != last:
		build_x[index] = build_x[last]
		build_y[index] = build_y[last]
		build_days_left[index] = build_days_left[last]
		build_partner_a[index] = build_partner_a[last]
		build_partner_b[index] = build_partner_b[last]
		build_type[index] = build_type[last]
		build_dir[index] = build_dir[last]
		build_door_x[index] = build_door_x[last]
		build_door_y[index] = build_door_y[last]
		build_wood_need[index] = build_wood_need[last]
		build_wood[index] = build_wood[last]
		build_work[index] = build_work[last]
		build_helper[index] = build_helper[last]
		build_house_index[index] = build_house_index[last]
	build_x.resize(last)
	build_y.resize(last)
	build_days_left.resize(last)
	build_partner_a.resize(last)
	build_partner_b.resize(last)
	build_type.resize(last)
	build_dir.resize(last)
	build_door_x.resize(last)
	build_door_y.resize(last)
	build_wood_need.resize(last)
	build_wood.resize(last)
	build_work.resize(last)
	build_helper.resize(last)
	build_house_index.resize(last)

# --- strade ------------------------------------------------------------------

func road_count() -> int:
	return road_x.size()

## Posizione della strada `index`; (-1, -1) se l'indice non esiste.
func road_at(index: int) -> Vector2i:
	if index < 0 or index >= road_count():
		return Vector2i(-1, -1)
	return Vector2i(road_x[index], road_y[index])

## Segna una casella come strada; falso se c'era già.
func add_road(x: int, y: int) -> bool:
	for index: int in range(road_count()):
		if road_x[index] == x and road_y[index] == y:
			return false
	road_x.append(x)
	road_y.append(y)
	return true

# --- ingombro e porta --------------------------------------------------------

## Quante caselle occupa un tipo di casa (1 se il tipo non è in tabella).
func type_cells_of(type_name: String) -> int:
	for index: int in range(type_names.size()):
		if type_names[index] == type_name:
			return maxi(1, int(type_cells[index]))
	return 1

## Il primo tipo della tabella con quell'ingombro ("" se non ce n'è): serve al
## ripiego quando una casa lunga non entra.
func type_with_cells(cells: int) -> String:
	for index: int in range(type_names.size()):
		if int(type_cells[index]) == cells:
			return type_names[index]
	return ""

## Passo dell'ingombro: la seconda casella di una casa lunga sta qui rispetto
## alla prima.
static func footprint_step(direction: int) -> Vector2i:
	if direction == DIR_EAST:
		return Vector2i(1, 0)
	return Vector2i(0, -1)

## Lato su cui si apre la porta, rispetto alla casella su cui sta.
static func door_side(direction: int) -> Vector2i:
	if direction == DIR_EAST:
		return Vector2i(0, 1)
	return Vector2i(1, 0)

## Le caselle occupate da una struttura di `cells` caselle con origine
## `position` e direzione `direction`.
static func footprint(position: Vector2i, cells: int, direction: int) -> Array[Vector2i]:
	var step: Vector2i = footprint_step(direction)
	var result: Array[Vector2i] = []
	for index: int in range(maxi(1, cells)):
		result.append(position + step * index)
	return result

## La casella della porta: accanto all'ultima casella dell'ingombro, dal lato in
## cui lo sprite mostra la porta.
static func door_of(position: Vector2i, cells: int, direction: int) -> Vector2i:
	var step: Vector2i = footprint_step(direction)
	return position + step * (maxi(1, cells) - 1) + door_side(direction)

## Centro dell'ingombro in coordinate di casella (per disegnare lo sprite).
static func footprint_center(position: Vector2i, cells: int, direction: int) -> Vector2:
	var step: Vector2 = Vector2(footprint_step(direction))
	return Vector2(position) + Vector2(0.5, 0.5) + step * (float(maxi(1, cells) - 1) * 0.5)

## Numero stabile (0..) ricavato da una casella e da un sale: la stessa casella
## dà sempre lo stesso numero, senza caso e senza rimescolamenti. Serve a
## scegliere tipo e direzione di una casa e a ritrovarli dopo un caricamento.
static func cell_hash(x: int, y: int, salt: int) -> int:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h)

# --- salvataggio -------------------------------------------------------------

## Stato del villaggio per il salvataggio.
func to_dict() -> Dictionary:
	return {
		"plaza_x": plaza.x,
		"plaza_y": plaza.y,
		"warehouse_x": warehouse.x,
		"warehouse_y": warehouse.y,
		"warehouse_door_x": warehouse_door.x,
		"warehouse_door_y": warehouse_door.y,
		"stock": stock,
		"wood_stock": wood_stock,
		"house_x": house_x.duplicate(),
		"house_y": house_y.duplicate(),
		"house_type": house_type.duplicate(),
		"house_dir": house_dir.duplicate(),
		"house_door_x": house_door_x.duplicate(),
		"house_door_y": house_door_y.duplicate(),
		"build_x": build_x.duplicate(),
		"build_y": build_y.duplicate(),
		"build_days_left": build_days_left.duplicate(),
		"build_partner_a": build_partner_a.duplicate(),
		"build_partner_b": build_partner_b.duplicate(),
		"build_type": build_type.duplicate(),
		"build_dir": build_dir.duplicate(),
		"build_door_x": build_door_x.duplicate(),
		"build_door_y": build_door_y.duplicate(),
		"build_wood_need": build_wood_need.duplicate(),
		"build_wood": build_wood.duplicate(),
		"build_work": build_work.duplicate(),
		"build_helper": build_helper.duplicate(),
		"build_house_index": build_house_index.duplicate(),
		"road_x": road_x.duplicate(),
		"road_y": road_y.duplicate(),
	}

## Rilegge il villaggio. Un salvataggio vecchio (senza porte, tipi e strade)
## lascia le tabelle nuove vuote: LifeSystem le ricalcola al primo legame col
## mondo, in modo deterministico.
func from_dict(d: Dictionary) -> void:
	plaza = Vector2i(int(d.get("plaza_x", -1)), int(d.get("plaza_y", -1)))
	warehouse = Vector2i(int(d.get("warehouse_x", -1)), int(d.get("warehouse_y", -1)))
	warehouse_door = Vector2i(int(d.get("warehouse_door_x", -1)),
			int(d.get("warehouse_door_y", -1)))
	stock = int(d.get("stock", 0))
	wood_stock = int(d.get("wood_stock", 0))
	house_x = LifePopulation._int_table(d.get("house_x", null))
	house_y = LifePopulation._int_table(d.get("house_y", null))
	house_type = LifePopulation._string_table(d.get("house_type", null), house_x.size())
	house_dir = LifePopulation._fit_byte_table(d.get("house_dir", null), house_x.size(), DIR_EAST)
	house_door_x = LifePopulation._fit_int_table(d.get("house_door_x", null), house_x.size(), -1)
	house_door_y = LifePopulation._fit_int_table(d.get("house_door_y", null), house_x.size(), -1)
	build_x = LifePopulation._int_table(d.get("build_x", null))
	build_y = LifePopulation._int_table(d.get("build_y", null))
	build_days_left = LifePopulation._int_table(d.get("build_days_left", null))
	build_partner_a = LifePopulation._int_table(d.get("build_partner_a", null))
	build_partner_b = LifePopulation._int_table(d.get("build_partner_b", null))
	build_type = LifePopulation._string_table(d.get("build_type", null), build_x.size())
	build_dir = LifePopulation._fit_byte_table(d.get("build_dir", null), build_x.size(), DIR_EAST)
	build_door_x = LifePopulation._fit_int_table(d.get("build_door_x", null), build_x.size(), -1)
	build_door_y = LifePopulation._fit_int_table(d.get("build_door_y", null), build_x.size(), -1)
	build_wood_need = LifePopulation._fit_int_table(d.get("build_wood_need", null),
			build_x.size(), 0)
	build_house_index = LifePopulation._fit_int_table(d.get("build_house_index", null),
			build_x.size(), -1)
	build_wood = LifePopulation._fit_int_table(d.get("build_wood", null), build_x.size(), 0)
	build_work = LifePopulation._fit_int_table(d.get("build_work", null), build_x.size(), 0)
	build_helper = LifePopulation._fit_int_table(d.get("build_helper", null),
			build_x.size(), -1)
	road_x = LifePopulation._int_table(d.get("road_x", null))
	road_y = LifePopulation._fit_int_table(d.get("road_y", null), road_x.size(), 0)
