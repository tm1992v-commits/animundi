# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Iso
extends RefCounted
## Proiezione isometrica del mondo: da casella a punto sullo schermo e ritorno.
## Le misure sono quelle dell'esempio di stile: quadretto largo 48 pixel, alto
## 24, e un gradino di altezza vale 9 pixel.
##
## Solo funzioni statiche e pure: nessuno stato, nessun nodo, nessun numero
## casuale. Il vertice (0, 0) del mondo cade nel punto (0, 0) dello spazio in
## cui disegna chi chiama.

const TILE_WIDTH: float = 48.0
const TILE_HEIGHT: float = 24.0
const HEIGHT_STEP: float = 9.0
## Metà quadretto: la proiezione passa sempre da qui.
const HALF_TILE_WIDTH: float = TILE_WIDTH * 0.5
const HALF_TILE_HEIGHT: float = TILE_HEIGHT * 0.5
## Centro di una casella, in frazioni di casella.
const CELL_CENTER: float = 0.5

## Punto sullo schermo del vertice di casella (x, y) che sta all'altezza
## `height` (in gradini). x e y sono in caselle e possono essere frazionari.
static func tile_to_screen(x: float, y: float, height: float) -> Vector2:
	return Vector2((x - y) * HALF_TILE_WIDTH, (x + y) * HALF_TILE_HEIGHT - height * HEIGHT_STEP)

## Punto sullo schermo del centro della casella (cx, cy).
static func cell_center_to_screen(cx: int, cy: int, height: float) -> Vector2:
	return tile_to_screen(float(cx) + CELL_CENTER, float(cy) + CELL_CENTER, height)

## Casella che sta sotto `screen` (coordinate del mondo) se la superficie fosse
## piatta all'altezza `height`.
static func plane_cell(screen: Vector2, height: float) -> Vector2i:
	var span_x: float = screen.x / HALF_TILE_WIDTH
	var span_y: float = (screen.y + height * HEIGHT_STEP) / HALF_TILE_HEIGHT
	return Vector2i(floori((span_x + span_y) * 0.5), floori((span_y - span_x) * 0.5))

## Casella sotto il punto `screen`: prova le altezze dalla più alta alla più
## bassa e restituisce la prima la cui superficie combacia con `height_at`
## (una funzione (x, y) -> altezza della casella), cioè il tetto della colonna
## che si vede davanti. Se nessuna combacia — il mouse è su un fianco o fuori
## dall'isola — restituisce la casella al livello del mare; chi chiama decide
## se è dentro la mappa.
static func screen_to_tile(screen: Vector2, height_at: Callable, max_height: int) -> Vector2i:
	for height: int in range(max_height, -1, -1):
		var cell: Vector2i = plane_cell(screen, float(height))
		var real: Variant = height_at.call(cell.x, cell.y)
		if real is int and int(real) == height:
			return cell
	return plane_cell(screen, 0.0)

## Rettangolo (coordinate del mondo) che contiene tutta la mappa disegnata,
## cime comprese: serve alla camera per inquadrare l'isola intera.
static func map_screen_rect(size: int, max_height: int) -> Rect2:
	var half_width: float = float(size) * HALF_TILE_WIDTH
	var peak: float = float(max_height) * HEIGHT_STEP
	var full_height: float = float(size) * TILE_HEIGHT + peak
	return Rect2(Vector2(-half_width, -peak), Vector2(half_width * 2.0, full_height))
