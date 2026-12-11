# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LifeVillage
extends RefCounted
## Il villaggio come dato: la piazza, il magazzino del cibo con la sua scorta,
## le case e i cantieri delle case in costruzione. Nessun nodo, nessun legame
## con il disegno: si salva e si carica come dizionario.
##
## Qui non si decide niente: chi abita dove lo dicono le tabelle delle persone
## (`LifePopulation.house`) e le regole stanno in LifeSystem.

## Centro del villaggio: la casella della piazza.
var plaza: Vector2i = Vector2i(-1, -1)
## Casella del magazzino del cibo.
var warehouse: Vector2i = Vector2i(-1, -1)
## Cibo nel magazzino (0..capacità).
var stock: int = 0

## Case finite: una voce per casa.
var house_x: PackedInt32Array = PackedInt32Array()
var house_y: PackedInt32Array = PackedInt32Array()

## Cantieri aperti: posizione, giorni che mancano e la coppia che aspetta.
var build_x: PackedInt32Array = PackedInt32Array()
var build_y: PackedInt32Array = PackedInt32Array()
var build_days_left: PackedInt32Array = PackedInt32Array()
var build_partner_a: PackedInt32Array = PackedInt32Array()
var build_partner_b: PackedInt32Array = PackedInt32Array()

func house_count() -> int:
	return house_x.size()

## Posizione della casa `index`; (-1, -1) se l'indice non esiste.
func house_position(index: int) -> Vector2i:
	if index < 0 or index >= house_count():
		return Vector2i(-1, -1)
	return Vector2i(house_x[index], house_y[index])

## Aggiunge una casa finita e restituisce il suo indice.
func add_house(x: int, y: int) -> int:
	var index: int = house_count()
	house_x.append(x)
	house_y.append(y)
	return index

## Apre un cantiere per la coppia (a, b) e restituisce il suo indice.
func start_build(x: int, y: int, days: int, a: int, b: int) -> int:
	var index: int = build_x.size()
	build_x.append(x)
	build_y.append(y)
	build_days_left.append(maxi(0, days))
	build_partner_a.append(a)
	build_partner_b.append(b)
	return index

func build_count() -> int:
	return build_x.size()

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
	build_x.resize(last)
	build_y.resize(last)
	build_days_left.resize(last)
	build_partner_a.resize(last)
	build_partner_b.resize(last)

## Stato del villaggio per il salvataggio.
func to_dict() -> Dictionary:
	return {
		"plaza_x": plaza.x,
		"plaza_y": plaza.y,
		"warehouse_x": warehouse.x,
		"warehouse_y": warehouse.y,
		"stock": stock,
		"house_x": house_x.duplicate(),
		"house_y": house_y.duplicate(),
		"build_x": build_x.duplicate(),
		"build_y": build_y.duplicate(),
		"build_days_left": build_days_left.duplicate(),
		"build_partner_a": build_partner_a.duplicate(),
		"build_partner_b": build_partner_b.duplicate(),
	}

func from_dict(d: Dictionary) -> void:
	plaza = Vector2i(int(d.get("plaza_x", -1)), int(d.get("plaza_y", -1)))
	warehouse = Vector2i(int(d.get("warehouse_x", -1)), int(d.get("warehouse_y", -1)))
	stock = int(d.get("stock", 0))
	house_x = LifePopulation._int_table(d.get("house_x", null))
	house_y = LifePopulation._int_table(d.get("house_y", null))
	build_x = LifePopulation._int_table(d.get("build_x", null))
	build_y = LifePopulation._int_table(d.get("build_y", null))
	build_days_left = LifePopulation._int_table(d.get("build_days_left", null))
	build_partner_a = LifePopulation._int_table(d.get("build_partner_a", null))
	build_partner_b = LifePopulation._int_table(d.get("build_partner_b", null))
