# SPDX-License-Identifier: AGPL-3.0-or-later
class_name CameraController
extends Camera2D
## Camera dell'osservatore: si sposta col dito (un dito trascina), con due dita
## fa zoom attorno al punto medio, con la rotella o le frecce/WASD come sempre.
## Il mouse resta: tasto sinistro che trascina (oltre la soglia del tocco) o
## destro/centrale subito, rotella per lo zoom, clic = selezione.
## All'avvio e a ogni mondo nuovo inquadra tutta la terraferma.
##
## Non sa niente della simulazione: sposta solo la vista e segnala i tocchi.
##
## Niente doppie azioni: Godot, con `emulate_mouse_from_touch`, fabbrica un
## evento mouse per ogni dito (e arriva PRIMA dell'evento di tocco); quelli
## portano `device == InputEvent.DEVICE_ID_EMULATION` e qui vengono ignorati,
## così un dito non sposta la mappa due volte né seleziona due volte. Gli stessi
## eventi emulati servono ai pulsanti dell'interfaccia, che senza di loro non
## sentirebbero il dito.

## Il dito ha toccato la mappa: la selezione la fa chi ci ascolta (in pixel di
## schermo, perché la camera sa solo dove si guarda).
signal tapped(screen_position: Vector2)
## La vista si è mossa per volontà del giocatore (dito, rotella, frecce): chi
## stava seguendo una persona smette di seguirla.
signal view_moved

## Limiti dello zoom e passo della rotella. Il minimo è basso apposta: a
## 480×320 la terraferma intera (circa 6000 × 3100 pixel di mondo) entra solo
## sotto 0.075. È un sedicesimo esatto, così il confronto con lo zoom della
## camera (numeri a 32 bit) non ha sorprese.
const MIN_ZOOM: float = 0.0625
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 1.12
## Zoom con cui il gioco si apre sulla piazza del villaggio: 2.5 su una finestra
## 1280×720, dove le persone si vedono bene. Cresce col lato corto della
## finestra, così si guarda sempre circa lo stesso pezzo di mondo.
const FOCUS_ZOOM: float = 2.5
const FOCUS_REFERENCE_SHORT_SIDE: float = 720.0
## Velocità delle frecce in pixel di schermo al secondo.
const KEY_PAN_SPEED: float = 900.0
## Margine attorno alla terraferma quando la camera la inquadra tutta.
const FIT_MARGIN: float = 1.06
## Rapidità (1/s) con cui la camera raggiunge il punto che sta seguendo: alta,
## così mentre si cammina la figura resta al centro (a 1x lo scarto è di un pixel
## o due) e un salto breve diventa una scivolata invece di uno scatto.
const FOLLOW_RATE: float = 10.0
## Indice finto del mouse nei gesti (le dita hanno indici da 0 in su).
const MOUSE_POINTER: int = -1

## Gesti del dito e del mouse (logica pura, sta in `ui/touch_gestures.gd`).
var gestures: TouchGestures = TouchGestures.new()

func _ready() -> void:
	make_current()
	get_window().focus_exited.connect(_on_focus_exited)

func _process(delta: float) -> void:
	gestures.ui_scale = UiScale.for_window(get_viewport().get_visible_rect().size)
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
		view_moved.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_use(gestures.begin(touch.index, touch.position, _now_milliseconds()))
		else:
			_use(gestures.release(touch.index, touch.position, _now_milliseconds()))
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		_use(gestures.move(drag.index, drag.position, _now_milliseconds()))
	elif event is InputEventMouseButton:
		_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if is_emulated_pointer(motion):
			return
		_use(gestures.move(MOUSE_POINTER, motion.position, _now_milliseconds()))

## Vero se l'evento è un mouse fabbricato da Godot a partire da un dito: quelli
## si lasciano ai pulsanti e non si applicano una seconda volta alla mappa.
static func is_emulated_pointer(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION

## Rettangolo (coordinate del mondo) che contiene la terraferma della mappa,
## cime comprese: è quello che la camera inquadra col pulsante «Isola intera».
static func island_rect(map: TerrainMap, max_height: int) -> Rect2:
	if map == null or map.size <= 0:
		return Rect2()
	var lowest: Vector2i = Vector2i(map.size, map.size)
	var highest: Vector2i = Vector2i(-1, -1)
	for y: int in range(map.size):
		for x: int in range(map.size):
			if map.get_biome(x, y) == TerrainMap.BIOME_WATER:
				continue
			lowest.x = mini(lowest.x, x)
			lowest.y = mini(lowest.y, y)
			highest.x = maxi(highest.x, x)
			highest.y = maxi(highest.y, y)
	if highest.x < 0:
		return Iso.map_screen_rect(map.size, max_height)
	# Angoli della macchia di terra: la proiezione isometrica li manda agli
	# estremi orizzontali, la cima più alta e il lato più lontano a quelli
	# verticali.
	var left: float = Iso.tile_to_screen(float(lowest.x), float(highest.y + 1), 0.0).x
	var right: float = Iso.tile_to_screen(float(highest.x + 1), float(lowest.y), 0.0).x
	var top: float = Iso.tile_to_screen(float(lowest.x), float(lowest.y), float(max_height)).y
	var bottom: float = Iso.tile_to_screen(float(highest.x + 1), float(highest.y + 1), 0.0).y
	return Rect2(left, top, right - left, bottom - top)

## Zoom d'apertura del gioco, quello che mette bene in vista le persone: 2.5 su
## 1280×720 e proporzionale al lato corto sulle altre finestre (dentro i limiti
## dello zoom).
static func village_zoom(viewport_size: Vector2) -> float:
	var short_side: float = minf(viewport_size.x, viewport_size.y)
	if short_side <= 0.0:
		return FOCUS_ZOOM
	return clampf(FOCUS_ZOOM * short_side / FOCUS_REFERENCE_SHORT_SIDE, MIN_ZOOM, MAX_ZOOM)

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

## Segue il punto `world_point` scivolandoci sopra invece di saltarci: `delta`
## secondi reali. Oltre `snap_over` unità si va dritti (con zero non si salta
## mai), altrimenti una persona presa in consegna dall'altra parte dell'isola
## farebbe volare la vista per mezza mappa.
func follow_point(world_point: Vector2, delta: float, snap_over: float = 0.0) -> void:
	if delta <= 0.0 or (snap_over > 0.0 and position.distance_to(world_point) > snap_over):
		position = world_point
		return
	position = position.lerp(world_point, 1.0 - exp(-FOLLOW_RATE * delta))

## Applica un gesto: spostamento, zoom attorno al perno o tocco.
func _use(gesture: TouchGestures.Gesture) -> void:
	match gesture.kind:
		TouchGestures.Kind.PAN:
			# Trascinare = far seguire il mondo al dito.
			position -= gesture.pan / zoom.x
			view_moved.emit()
		TouchGestures.Kind.ZOOM:
			_zoom_with_pan(gesture.zoom, gesture.pivot, gesture.pan)
			view_moved.emit()
		TouchGestures.Kind.TAP:
			tapped.emit(gesture.point)

## Un pulsante del mouse: rotella = zoom, sinistro = trascina o tocca, destro e
## centrale = trascinano subito. Gli eventi emulati dal dito si lasciano stare.
func _mouse_button(button: InputEventMouseButton) -> void:
	if is_emulated_pointer(button):
		return
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if button.pressed:
				_zoom_at(ZOOM_STEP, button.position)
		MOUSE_BUTTON_WHEEL_DOWN:
			if button.pressed:
				_zoom_at(1.0 / ZOOM_STEP, button.position)
		MOUSE_BUTTON_LEFT:
			if button.pressed:
				_use(gestures.begin(MOUSE_POINTER, button.position, _now_milliseconds()))
			else:
				_use(gestures.release(MOUSE_POINTER, button.position, _now_milliseconds()))
		MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if button.pressed:
				_use(gestures.begin(MOUSE_POINTER, button.position, _now_milliseconds(), true))
			else:
				_use(gestures.release(MOUSE_POINTER, button.position, _now_milliseconds()))

## Zoom di un passo verso il punto `screen_point` (la casella sotto il mouse
## resta ferma).
func _zoom_at(factor: float, screen_point: Vector2) -> void:
	_zoom_with_pan(factor, screen_point, Vector2.ZERO)

## Zoom di `factor` attorno a `pivot` (il punto del mondo sotto le dita resta
## lì) e poi spostamento di `pan` pixel: è quello che serve al pizzicare.
func _zoom_with_pan(factor: float, pivot: Vector2, pan: Vector2) -> void:
	var center: Vector2 = get_viewport_rect().size * 0.5
	var new_zoom: float = clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(new_zoom, zoom.x) and pan == Vector2.ZERO:
		return
	var world_at_pivot: Vector2 = position + (pivot - center) / zoom.x
	zoom = Vector2(new_zoom, new_zoom)
	position = world_at_pivot - (pivot + pan - center) / new_zoom

## Millisecondi dell'orologio di sistema: servono solo a distinguere un tocco
## breve da un trascinamento, mai alla simulazione.
func _now_milliseconds() -> float:
	return float(Time.get_ticks_msec())

## Finestra senza fuoco: le dita non ci sono più, si riparte da zero, così un
## dito alzato fuori dalla finestra non resta premuto per sempre.
func _on_focus_exited() -> void:
	gestures.reset()
