# SPDX-License-Identifier: AGPL-3.0-or-later
class_name DayNight
extends CanvasModulate
## Colora tutta la scena secondo l'ora del mondo: notte blu scuro ma leggibile,
## alba e tramonto arancioni, giorno bianco. I passaggi sono morbidi
## (interpolazione con smoothstep fra i momenti chiave), quindi non si vedono
## salti né a occhio né nei test.
##
## Il colore è una moltiplicazione su quello dei materiali: bianco = giorno
## pieno. La funzione pura `color_for_minute` è il cuore del nodo e si prova
## senza scena.

## Un giorno di orologio ha 1440 minuti (lo stesso conto di `WorldClock`).
const MINUTES_PER_DAY: int = 1440

## Notte: blu scuro, ma i colori del terreno restano riconoscibili.
const NIGHT: Color = Color("#7385BF")
## Alba e tramonto: arancioni caldi.
const DAWN: Color = Color("#FFC08A")
const DUSK: Color = Color("#FF9E63")
## Giorno: nessuna tinta.
const DAY: Color = Color("#FFFFFF")

## Momenti chiave della giornata (minuti dalla mezzanotte) e loro colore.
const KEY_MINUTES: PackedInt32Array = [0, 270, 390, 480, 1020, 1110, 1200, 1440]
const KEY_COLORS: PackedColorArray = [NIGHT, NIGHT, DAWN, DAY, DAY, DUSK, NIGHT, NIGHT]

## Orologio da seguire (solo letto). Se manca, il colore resta quello attuale.
var clock: WorldClock = null

func _ready() -> void:
	_apply()

func _process(_delta: float) -> void:
	_apply()

## Colore della luce per un minuto della giornata (0 = mezzanotte, 720 =
## mezzogiorno). Accetta anche minuti fuori giro e li riporta dentro.
static func color_for_minute(minute_of_day: int) -> Color:
	var minute: int = minute_of_day % MINUTES_PER_DAY
	if minute < 0:
		minute += MINUTES_PER_DAY
	for index: int in range(KEY_MINUTES.size() - 1):
		var from_minute: int = KEY_MINUTES[index]
		var to_minute: int = KEY_MINUTES[index + 1]
		if minute < from_minute or minute > to_minute:
			continue
		var span: float = float(to_minute - from_minute)
		if span <= 0.0:
			return KEY_COLORS[index]
		var t: float = smoothstep(0.0, 1.0, float(minute - from_minute) / span)
		return KEY_COLORS[index].lerp(KEY_COLORS[index + 1], t)
	return NIGHT

func _apply() -> void:
	if clock == null:
		return
	color = color_for_minute(clock.minute_of_day())
