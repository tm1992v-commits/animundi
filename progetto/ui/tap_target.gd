# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TapTarget
extends RefCounted
## Cosa c'è sotto il dito: prima la persona, poi la casella.
##
## Un tocco prende la persona che sta **sulla** casella toccata o, se non c'è,
## quella più vicina entro un passo: con il dito è facile cadere a lato di una
## figurina, e certo non si vuole aprire la casella quando lì c'è gente.
##
## Solo funzioni statiche e pure: legge `LifeSystem`, non lo cambia.

## Quante caselle attorno al punto si guardano per trovare una persona.
const PERSON_RADIUS: int = 1

## Id della persona da aprire toccando `cell`; -1 se lì non c'è nessuno (allora
## vale la casella).
static func pick(life: LifeSystem, cell: Vector2i) -> int:
	if life == null or cell.x < 0 or cell.y < 0:
		return -1
	var here: int = life.person_at(cell.x, cell.y)
	if here >= 0:
		return here
	return life.nearest_person(cell.x, cell.y, PERSON_RADIUS)
