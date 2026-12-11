# SPDX-License-Identifier: AGPL-3.0-or-later
class_name UiScale
extends RefCounted
## Quanto deve essere grande l'interfaccia per una finestra di una certa misura:
## da uno schermo tascabile (480×320, lato corto 320) al monitor del PC.
##
## La misura si ricava dal LATO CORTO della finestra, così un telefono in
## verticale e uno in orizzontale hanno pulsanti uguali «al dito». La curva è
## lineare a tratti fra tre punti di riferimento: cresce sempre (mai più piccola
## sui lati corti più grandi) e non scende mai sotto 1.0, che è il minimo
## leggibile col dito.
##
## Solo funzioni statiche e pure: nessun nodo, nessuno stato.

## Punti di riferimento: lato corto in pixel e scala corrispondente.
const SMALL_SHORT_SIDE: float = 320.0
const MEDIUM_SHORT_SIDE: float = 720.0
const LARGE_SHORT_SIDE: float = 1080.0
const SMALL_SCALE: float = 1.0
const MEDIUM_SCALE: float = 1.25
const LARGE_SCALE: float = 1.6
## Estremi della scala: sotto il lato corto più piccolo resta 1.0, sopra il più
## grande resta 1.6 (gli schermi enormi mostrano più mondo, non pulsanti enormi).
const MIN_SCALE: float = SMALL_SCALE
const MAX_SCALE: float = LARGE_SCALE
## Sotto questa larghezza (in pixel) l'interfaccia passa alla barra unica.
const COMPACT_WIDTH: float = 800.0

## Scala dell'interfaccia per un lato corto di `side` pixel (in 1.0 - 1.6).
static func for_short_side(side: float) -> float:
	if side <= SMALL_SHORT_SIDE:
		return MIN_SCALE
	if side >= LARGE_SHORT_SIDE:
		return MAX_SCALE
	if side <= MEDIUM_SHORT_SIDE:
		return lerpf(SMALL_SCALE, MEDIUM_SCALE,
				(side - SMALL_SHORT_SIDE) / (MEDIUM_SHORT_SIDE - SMALL_SHORT_SIDE))
	return lerpf(MEDIUM_SCALE, LARGE_SCALE,
			(side - MEDIUM_SHORT_SIDE) / (LARGE_SHORT_SIDE - MEDIUM_SHORT_SIDE))

## Scala dell'interfaccia per una finestra larga `view_size.x` e alta
## `view_size.y`: conta il lato corto.
static func for_window(view_size: Vector2) -> float:
	return for_short_side(minf(view_size.x, view_size.y))

## Vero se la finestra è stretta e serve la barra unica (sotto 800 px).
static func is_compact(width: float) -> bool:
	return width < COMPACT_WIDTH
