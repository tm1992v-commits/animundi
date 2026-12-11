# SPDX-License-Identifier: AGPL-3.0-or-later
class_name MeshPainter
extends RefCounted
## Attrezzi per costruire mesh di triangoli colorati ai vertici: un triangolo,
## un poligono convesso a ventaglio, un quadrilatero e un'ellisse a spicchi.
##
## Li usano il terreno, le piante e il villaggio, così la forma dei triangoli è
## una sola in tutto il disegno. Solo funzioni statiche e pure: chi chiama passa
## gli array da riempire, qui non c'è stato e non si crea nessun nodo.

## Spicchi dell'ellisse usata per le ombre (bastano a nascondere gli angoli).
const ELLIPSE_SEGMENTS: int = 8

## Aggiunge un triangolo: un vertice e un colore per punto, nello stesso ordine.
static func push_triangle(vertices: Array[Vector2], colors: Array[Color], a: Vector2,
		b: Vector2, c: Vector2, color: Color) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(color)
	colors.append(color)
	colors.append(color)

## Triangola un poligono convesso a ventaglio dal primo vertice.
static func push_polygon(vertices: Array[Vector2], colors: Array[Color],
		points: Array[Vector2], color: Color) -> void:
	for i: int in range(1, points.size() - 1):
		push_triangle(vertices, colors, points[0], points[i], points[i + 1], color)

## Quadrilatero convesso (a, b, c, d in ordine): due triangoli.
static func push_quad(vertices: Array[Vector2], colors: Array[Color], a: Vector2,
		b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	push_triangle(vertices, colors, a, b, c, color)
	push_triangle(vertices, colors, a, c, d, color)

## Rettangolo con i lati paralleli agli assi dello schermo, dato l'angolo in
## alto a sinistra e la misura.
static func push_rect(vertices: Array[Vector2], colors: Array[Color],
		top_left: Vector2, size: Vector2, color: Color) -> void:
	push_quad(vertices, colors, top_left, top_left + Vector2(size.x, 0.0),
			top_left + size, top_left + Vector2(0.0, size.y), color)

## Ellisse piena a spicchi, usata per le ombre.
static func append_ellipse(vertices: Array[Vector2], colors: Array[Color], center: Vector2,
		radii: Vector2, color: Color, segments: int = ELLIPSE_SEGMENTS) -> void:
	if segments < 3:
		return
	var previous: Vector2 = center + Vector2(radii.x, 0.0)
	for step: int in range(1, segments + 1):
		var angle: float = TAU * float(step) / float(segments)
		var current: Vector2 = center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
		push_triangle(vertices, colors, center, previous, current, color)
		previous = current

## Punti di un poligono regolare attorno a `center`: `radius` in pixel, `flatten`
## schiaccia l'asse verticale (0.8 = un po' più largo che alto) e `angle_offset`
## gira la figura.
static func regular_polygon(center: Vector2, radius: float, sides: int,
		flatten: float = 1.0, angle_offset: float = 0.0) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for side: int in range(sides):
		var angle: float = TAU * float(side) / float(sides) + angle_offset
		points.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * flatten))
	return points

## Pezzo di poligono regolare fra due indici (compresi) più il centro: è la
## «fetta» illuminata o in ombra delle chiome, come nell'esempio di stile.
static func polygon_slice(points: Array[Vector2], from: int, to: int,
		center: Vector2) -> Array[Vector2]:
	var slice: Array[Vector2] = []
	var total: int = points.size()
	if total == 0:
		return slice
	for step: int in range(from, to + 1):
		slice.append(points[posmod(step, total)])
	slice.append(center)
	return slice

## Copia di una figura spostata di `center`.
static func offset_points(points: PackedVector2Array, center: Vector2) -> Array[Vector2]:
	var moved: Array[Vector2] = []
	for point: Vector2 in points:
		moved.append(center + point)
	return moved
