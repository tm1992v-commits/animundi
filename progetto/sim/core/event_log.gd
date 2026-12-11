# SPDX-License-Identifier: AGPL-3.0-or-later
class_name EventLog
extends RefCounted
## Registro cronologico degli eventi del mondo.
## Tiene un indice subject -> id per interrogare rapidamente gli eventi di un
## singolo soggetto senza scandire tutto il registro.

var _events: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _by_subject: Dictionary = {}
var _next_id: int = 1

func add(tick: int, type: String, subject: int, data: Dictionary) -> int:
	var id: int = _next_id
	_next_id += 1
	var event: Dictionary = {
		"id": id,
		"tick": tick,
		"type": type,
		"subject": subject,
		"data": data.duplicate(true),
	}
	_events.append(event)
	_by_id[id] = event
	if not _by_subject.has(subject):
		_by_subject[subject] = []
	var ids: Array = _by_subject[subject]
	ids.append(id)
	return id

func count() -> int:
	return _events.size()

## Evento con quell'id, oppure {} se non esiste. La copia restituita è
## staccata dal registro: chi legge non può alterare la storia.
func get_event(id: int) -> Dictionary:
	if not _by_id.has(id):
		return {}
	var event: Dictionary = _by_id[id]
	return event.duplicate(true)

## Eventi di un soggetto, in ordine di registrazione (copie staccate).
func by_subject(subject: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _by_subject.has(subject):
		return result
	var ids: Array = _by_subject[subject]
	for id: Variant in ids:
		var event: Dictionary = _by_id[id]
		result.append(event.duplicate(true))
	return result

## Eventi con tick maggiore o uguale a `tick` (copie staccate).
func since_tick(tick: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event: Dictionary in _events:
		if int(event["tick"]) >= tick:
			result.append(event.duplicate(true))
	return result

## Ultimo id assegnato, 0 se il registro è vuoto. Serve a chi legge il registro
## a ogni tick e vuole solo gli eventi nuovi (vedi `since_id`).
func last_id() -> int:
	return _next_id - 1

## Eventi con id maggiore di `last_id_seen`, in ordine di registrazione (copie
## staccate). Gli id sono consecutivi, quindi il costo è proporzionale ai soli
## eventi nuovi e non a tutto il registro: è questa la lettura da fare a ogni
## tick. Con 0 (o meno) si riparte dal principio.
func since_id(last_id_seen: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var first: int = maxi(last_id_seen + 1, 1)
	for id: int in range(first, _next_id):
		if not _by_id.has(id):
			continue
		var event: Dictionary = _by_id[id]
		result.append(event.duplicate(true))
	return result

func to_dict() -> Dictionary:
	return {"next_id": _next_id, "events": _events.duplicate(true)}

func from_dict(d: Dictionary) -> void:
	_events.clear()
	_by_id.clear()
	_by_subject.clear()
	_next_id = int(d.get("next_id", 1))
	var saved: Array = d.get("events", [])
	for entry: Variant in saved:
		var event: Dictionary = entry
		var copy: Dictionary = event.duplicate(true)
		_events.append(copy)
		_by_id[int(copy["id"])] = copy
		var subject: int = int(copy["subject"])
		if not _by_subject.has(subject):
			_by_subject[subject] = []
		var ids: Array = _by_subject[subject]
		ids.append(int(copy["id"]))
