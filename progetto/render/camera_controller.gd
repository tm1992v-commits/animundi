# SPDX-License-Identifier: AGPL-3.0-or-later
class_name CameraController
extends Camera2D
## Camera dell'osservatore: frecce o WASD per spostarsi, trascinamento col
## tasto destro o centrale, rotella per lo zoom (0.25x - 3x). All'avvio si
## mette al centro dell'isola con lo zoom che la mostra intera.
##
## Non sa niente della simulazione: sposta solo la vista.

## Limiti dello zoom e passo della rotella.
const MIN_ZOOM: float = 0.25
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 1.12
## Velocità delle frecce in pixel di schermo al secondo.
const KEY_PAN_SPEED: float = 900.0
## Margine attorno all'isola quando la camera la inquadra tutta.
const FIT_MARGIN: float = 1.06

var _dragging: bool = false

func _ready() -> void:
	make_current()

func _process(delta: float) -> void:
	var direction: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		direction.y += 1.0
	if direction != Vector2.ZERO:
		position += direction.normalized() * KEY_PAN_SPEED * delta / zoom.x

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_dragging = button.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_zoom_at(ZOOM_STEP, button.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_zoom_at(1.0 / ZOOM_STEP, button.position)
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		# Trascinare = far seguire il mondo al mouse.
		position -= motion.relative / zoom.x

## Inquadra `world_rect` dentro una finestra di `viewport_size` pixel, con un
## piccolo margine. Lo zoom resta dentro i limiti.
func fit_to_rect(world_rect: Rect2, viewport_size: Vector2, margin: float = FIT_MARGIN) -> void:
	if world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0:
		return
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var safe_margin: float = maxf(margin, 1.0)
	var needed: float = minf(viewport_size.x / (world_rect.size.x * safe_margin),
			viewport_size.y / (world_rect.size.y * safe_margin))
	var level: float = clampf(needed, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(level, level)
	position = world_rect.get_center()

## Inquadra `world_rect` nella finestra vera (da chiamare quando si è in scena).
func fit_to_viewport(world_rect: Rect2) -> void:
	fit_to_rect(world_rect, get_viewport_rect().size)

## Zoom di un passo verso il punto `screen_point` (la casella sotto il mouse
## resta ferma).
func _zoom_at(factor: float, screen_point: Vector2) -> void:
	var center: Vector2 = get_viewport_rect().size * 0.5
	var new_zoom: float = clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(new_zoom, zoom.x):
		return
	var before: Vector2 = position + (screen_point - center) / zoom.x
	var after: Vector2 = position + (screen_point - center) / new_zoom
	zoom = Vector2(new_zoom, new_zoom)
	position += before - after
