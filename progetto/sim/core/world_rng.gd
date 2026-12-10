# SPDX-License-Identifier: AGPL-3.0-or-later
class_name WorldRng
extends RefCounted
## Generatore di numeri casuali del mondo.
## Ogni sistema ha il proprio flusso, con un seme derivato in modo
## deterministico dal seme del mondo e dal nome del flusso: aggiungere un
## sistema nuovo non altera le sequenze degli altri.

const FNV_OFFSET_32: int = 0x811C9DC5
const FNV_PRIME_32: int = 0x01000193
const MASK_32: int = 0xFFFFFFFF

var world_seed: int = 0

var _streams: Dictionary = {}

func _init(seed_value: int = 0) -> void:
	world_seed = seed_value

## Restituisce il flusso `name`, creandolo al primo uso.
func stream(name: String) -> RandomNumberGenerator:
	if _streams.has(name):
		return _streams[name]
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = derive_seed(world_seed, name)
	_streams[name] = generator
	return generator

## Seme del flusso ricavato da seme del mondo e nome del flusso.
static func derive_seed(seed_value: int, name: String) -> int:
	var h: int = hash_string(name)
	h = ((h ^ (seed_value & MASK_32)) * FNV_PRIME_32) & MASK_32
	h = ((h ^ ((seed_value >> 32) & MASK_32)) * FNV_PRIME_32) & MASK_32
	return h

## FNV-1a a 32 bit: stabile fra esecuzioni e indipendente dall'hash interno
## dell'engine. Resta sempre dentro i 32 bit bassi, quindi niente overflow.
static func hash_string(text: String) -> int:
	var h: int = FNV_OFFSET_32
	for i: int in range(text.length()):
		h = ((h ^ text.unicode_at(i)) * FNV_PRIME_32) & MASK_32
	return h

func to_dict() -> Dictionary:
	var stream_states: Dictionary = {}
	for stream_name: String in _streams:
		var generator: RandomNumberGenerator = _streams[stream_name]
		stream_states[stream_name] = {"seed": generator.seed, "state": generator.state}
	return {"world_seed": world_seed, "streams": stream_states}

func from_dict(d: Dictionary) -> void:
	world_seed = int(d.get("world_seed", 0))
	_streams.clear()
	var saved: Dictionary = d.get("streams", {})
	for stream_name: String in saved:
		var entry: Dictionary = saved[stream_name]
		var generator: RandomNumberGenerator = RandomNumberGenerator.new()
		generator.seed = int(entry.get("seed", 0))
		generator.state = int(entry.get("state", 0))
		_streams[stream_name] = generator
