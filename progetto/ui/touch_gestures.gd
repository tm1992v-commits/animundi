# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TouchGestures
extends RefCounted
## Riconosce i gesti del dito e del mouse: un dito che trascina sposta la vista,
## due dita fanno zoom attorno al punto medio, un tocco breve sceglie una casella.
##
## È logica pura: riceve indici, posizioni e tempi, e restituisce un `Gesture`
## che chi chiama (la camera, i test) applica. Non conosce nodi, non legge
## orologi, non chiama il caso: le stesse posizioni danno sempre lo stesso
## risultato.
##
## Regole fisse:
## - un trascinamento non produce mai anche un tocco;
## - il passaggio da due dita a una non produce salti: a ogni cambio di numero di
##   dita le posizioni di riferimento vengono riallineate a quelle attuali;
## - un gesto che ha coinvolto più di un dito non seleziona niente.

## Che cosa è successo.
enum Kind { NONE, PAN, ZOOM, TAP }

## Durata massima di un tocco, in millisecondi.
const TAP_MAX_MILLISECONDS: float = 300.0
## Movimento massimo di un tocco, in pixel di schermo per unità di `ui_scale`
## (12 px × scala: sotto questa soglia il dito è considerato fermo).
const TAP_MAX_DISTANCE: float = 12.0
## Distanza minima fra due dita per poterne calcolare il rapporto di zoom.
const MIN_GAP: float = 0.01

## Un gesto riconosciuto: che cosa fare e con quali numeri.
class Gesture:
	extends RefCounted
	## Che gesto è (uno dei valori di Kind).
	var kind: Kind = Kind.NONE
	## Spostamento da applicare, in pixel di schermo (PAN, e il trascinamento
	## del punto medio in ZOOM).
	var pan: Vector2 = Vector2.ZERO
	## Rapporto di zoom fra la distanza attuale delle dita e quella precedente
	## (ZOOM: 1.0 = nessun cambiamento, 2.0 = dita il doppio più lontane).
	var zoom: float = 1.0
	## Punto medio precedente delle dita, in pixel di schermo: il punto del mondo
	## che deve restare sotto le dita dopo lo zoom (ZOOM).
	var pivot: Vector2 = Vector2.ZERO
	## Punto toccato, in pixel di schermo (TAP).
	var point: Vector2 = Vector2.ZERO

## Un dito premuto (o il mouse, che ha un indice suo).
class Finger:
	extends RefCounted
	## Indice del dito dato da Godot (o quello finto del mouse).
	var index: int = 0
	## Posizione attuale, in pixel di schermo.
	var position: Vector2 = Vector2.ZERO
	## Posizione da cui si misura il movimento del prossimo evento.
	var previous: Vector2 = Vector2.ZERO
	## Dove è cominciato il tocco.
	var start: Vector2 = Vector2.ZERO
	## Quando è cominciato, in millisecondi.
	var started_ms: float = 0.0
	## Vero quando il dito ha già superato la soglia del tocco.
	var moved: bool = false

## Scala dell'interfaccia: moltiplica la soglia del tocco, così su uno schermo
## piccolo e con i pulsanti grandi la soglia resta la stessa «a dito».
var ui_scale: float = 1.0

## Dita premute, in ordine di indice: le prime due fanno lo zoom.
var _fingers: Array[Finger] = []
## Vero se il gesto in corso ha mai avuto più di un dito (niente tocco).
var _multi_seen: bool = false

## Quanto può muoversi un dito prima di contare come trascinamento.
func tap_distance() -> float:
	return TAP_MAX_DISTANCE * maxf(ui_scale, 1.0)

## Quante dita sono premute adesso.
func finger_count() -> int:
	return _fingers.size()

## Dimentica tutto: si usa quando la finestra perde il fuoco, così un dito
## alzato fuori dalla finestra non resta premuto per sempre.
func reset() -> void:
	_fingers.clear()
	_multi_seen = false

## Un dito (o il mouse) comincia a premere in `position`; `time_ms` serve solo a
## distinguere un tocco breve. Con `immediate` il dito sposta subito, senza
## aspettare la soglia del tocco (tasto destro e centrale del mouse).
func begin(index: int, position: Vector2, time_ms: float, immediate: bool = false) -> Gesture:
	var result: Gesture = Gesture.new()
	if _find(index) >= 0:
		return result
	var finger: Finger = Finger.new()
	finger.index = index
	finger.position = position
	finger.previous = position
	finger.start = position
	finger.started_ms = time_ms
	finger.moved = immediate
	_store(finger)
	if _fingers.size() > 1:
		_multi_seen = true
		_rebase()
	return result

## Un dito si muove in `position`. Restituisce PAN (un dito oltre la soglia) o
## ZOOM (due dita), altrimenti NONE.
func move(index: int, position: Vector2, _time_ms: float) -> Gesture:
	var result: Gesture = Gesture.new()
	var slot: int = _find(index)
	if slot < 0:
		return result
	_fingers[slot].position = position
	if _fingers.size() == 1:
		_pan_with_one_finger(slot, result)
	elif _fingers.size() == 2:
		_pinch(result)
	else:
		# Più di due dita: si registrano le posizioni ma non si sposta niente,
		# così quando se ne alzano il gesto riparte senza salti.
		_rebase()
	return result

## Un dito si alza in `position`: può essere un tocco (TAP) se è stato breve,
## quasi fermo e solo.
func release(index: int, position: Vector2, time_ms: float) -> Gesture:
	var result: Gesture = Gesture.new()
	var slot: int = _find(index)
	if slot < 0:
		return result
	var finger: Finger = _fingers[slot]
	finger.position = position
	var alone: bool = _fingers.size() == 1
	var brief: bool = time_ms - finger.started_ms < TAP_MAX_MILLISECONDS
	var still: bool = position.distance_to(finger.start) <= tap_distance()
	_fingers.remove_at(slot)
	if alone and not _multi_seen and not finger.moved and brief and still:
		result.kind = Kind.TAP
		result.point = position
	_multi_seen = not _fingers.is_empty()
	_rebase()
	return result

## Un dito sparisce senza lasciare gesti (per esempio un tocco annullato dal
## sistema): nessun tocco, nessun pan.
func cancel(index: int) -> void:
	var slot: int = _find(index)
	if slot < 0:
		return
	_fingers.remove_at(slot)
	_multi_seen = not _fingers.is_empty()
	_rebase()

## Spostamento con un dito solo: sotto la soglia non succede niente, così un
## clic non è un trascinamento; appena la si supera si recupera tutto il
## movimento, così la mappa non resta indietro rispetto al dito.
func _pan_with_one_finger(slot: int, result: Gesture) -> void:
	var finger: Finger = _fingers[slot]
	if not finger.moved:
		if finger.position.distance_to(finger.start) <= tap_distance():
			return
		finger.moved = true
	result.pan = finger.position - finger.previous
	finger.previous = finger.position
	if result.pan != Vector2.ZERO:
		result.kind = Kind.PAN

## Zoom con due dita: rapporto fra le distanze e punto medio. Il punto medio
## precedente è il perno, il suo spostamento è il pan da fare insieme.
func _pinch(result: Gesture) -> void:
	var first: Finger = _fingers[0]
	var second: Finger = _fingers[1]
	var previous_middle: Vector2 = (first.previous + second.previous) * 0.5
	var previous_gap: float = first.previous.distance_to(second.previous)
	var middle: Vector2 = (first.position + second.position) * 0.5
	var gap: float = first.position.distance_to(second.position)
	first.previous = first.position
	second.previous = second.position
	first.moved = true
	second.moved = true
	result.pan = middle - previous_middle
	result.pivot = previous_middle
	if previous_gap <= MIN_GAP:
		# Dita sovrapposte: il rapporto non si può calcolare, si sposta e basta.
		if result.pan != Vector2.ZERO:
			result.kind = Kind.PAN
		return
	result.zoom = gap / previous_gap
	result.kind = Kind.ZOOM

## Riallinea le posizioni di riferimento: dopo un cambio di numero di dita il
## primo movimento vale solo il movimento vero, senza salti.
func _rebase() -> void:
	for finger: Finger in _fingers:
		finger.previous = finger.position

func _find(index: int) -> int:
	for position: int in range(_fingers.size()):
		if _fingers[position].index == index:
			return position
	return -1

## Inserisce il dito tenendo l'elenco ordinato per indice: le prime due dita
## che fanno lo zoom sono sempre le stesse due.
func _store(finger: Finger) -> void:
	var slot: int = _fingers.size()
	for position: int in range(_fingers.size()):
		if _fingers[position].index > finger.index:
			slot = position
			break
	_fingers.insert(slot, finger)
