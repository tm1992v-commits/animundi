# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TapTarget
extends RefCounted
## Cosa c'è sotto il dito: prima la persona, poi la casella.
##
## La persona si prende **dove si vede**: la figura disegnata sta a metà strada
## fra due caselle mentre cammina, quindi si guarda la posizione del disegno
## (`PeopleRenderer.person_near`), non la casella d'arrivo. Con il dito è facile
## cadere a lato di una figurina, e certo non si vuole aprire la casella quando lì
## c'è gente: se sotto il dito non c'è nessuno si guarda la casella e le sue
## vicine (`pick`).
##
## Solo funzioni statiche e pure: leggono `LifeSystem` e il disegno, non li
## cambiano.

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

## Id della persona da aprire toccando il punto `world_point` (le coordinate del
## mondo in cui si disegna), con `tolerance` unità di spazio attorno alla figura.
## Prima si cerca la figura disegnata sotto il dito; se non c'è, valgono le regole
## della casella (`cell`, che è quella toccata).
static func pick_at_point(people: PeopleRenderer, life: LifeSystem, world_point: Vector2,
		tolerance: float, cell: Vector2i) -> int:
	if people != null:
		var drawn: int = people.person_near(world_point, tolerance)
		if drawn >= 0:
			return drawn
	return pick(life, cell)
