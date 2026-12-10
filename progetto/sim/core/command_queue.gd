# SPDX-License-Identifier: AGPL-3.0-or-later
class_name CommandQueue
extends RefCounted
## Coda dei comandi esterni (giocatore, interfaccia, test).
## I comandi restano in coda finché il mondo non li consuma con take_all().

var _next_id: int = 1
var _pending: Array[Dictionary] = []

## Accoda un comando e restituisce il suo id progressivo.
func push(type: String, args: Dictionary, current_tick: int) -> int:
	var id: int = _next_id
	_next_id += 1
	_pending.append({
		"type": type,
		"args": args.duplicate(true),
		"issued_tick": current_tick,
		"id": id,
	})
	return id

## Restituisce i comandi in ordine di arrivo e svuota la coda.
func take_all() -> Array[Dictionary]:
	var taken: Array[Dictionary] = _pending
	_pending = []
	return taken

func size() -> int:
	return _pending.size()

func to_dict() -> Dictionary:
	return {"next_id": _next_id, "pending": _pending.duplicate(true)}

func from_dict(d: Dictionary) -> void:
	_next_id = int(d.get("next_id", 1))
	_pending = []
	var saved: Array = d.get("pending", [])
	for entry: Variant in saved:
		var command: Dictionary = entry
		_pending.append(command.duplicate(true))
