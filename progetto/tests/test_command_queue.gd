# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase

func test_arrival_order_and_progressive_ids() -> void:
	var queue: CommandQueue = CommandQueue.new()
	var first: int = queue.push("costruisci", {"x": 1}, 10)
	var second: int = queue.push("assegna", {"x": 2}, 11)
	var third: int = queue.push("costruisci", {"x": 3}, 12)
	assert_eq(first, 1, "primo id")
	assert_eq(second, 2, "secondo id")
	assert_eq(third, 3, "terzo id")
	assert_eq(queue.size(), 3, "dimensione coda")
	var taken: Array[Dictionary] = queue.take_all()
	assert_eq(taken.size(), 3, "comandi estratti")
	assert_eq(str(taken[0]["type"]), "costruisci", "primo comando in ordine di arrivo")
	assert_eq(str(taken[1]["type"]), "assegna", "secondo comando in ordine di arrivo")
	assert_eq(str(taken[2]["type"]), "costruisci", "terzo comando in ordine di arrivo")
	assert_eq(taken[0]["args"], {"x": 1}, "argomenti del primo comando")
	assert_eq(int(taken[0]["issued_tick"]), 10, "tick di emissione")
	assert_eq(int(taken[0]["id"]), first, "id dentro il comando")
	assert_eq(queue.size(), 0, "take_all svuota la coda")

func test_take_all_on_empty_queue() -> void:
	var queue: CommandQueue = CommandQueue.new()
	var taken: Array[Dictionary] = queue.take_all()
	assert_true(taken.is_empty(), "coda vuota restituisce un array vuoto")
	assert_eq(queue.size(), 0, "coda ancora vuota")

func test_args_are_copied() -> void:
	var queue: CommandQueue = CommandQueue.new()
	var args: Dictionary = {"quantita": 3}
	queue.push("produci", args, 0)
	args["quantita"] = 99
	var taken: Array[Dictionary] = queue.take_all()
	var stored: Dictionary = taken[0]["args"]
	assert_eq(int(stored["quantita"]), 3, "gli argomenti sono una copia")

func test_round_trip_keeps_pending_and_ids() -> void:
	var queue: CommandQueue = CommandQueue.new()
	queue.push("uno", {}, 0)
	queue.push("due", {"n": 2}, 1)
	var saved: Dictionary = queue.to_dict()
	var restored: CommandQueue = CommandQueue.new()
	restored.from_dict(saved)
	assert_eq(restored.size(), 2, "comandi in attesa ripristinati")
	var next_id: int = restored.push("tre", {}, 2)
	assert_eq(next_id, 3, "gli id proseguono dopo il ripristino")
	var taken: Array[Dictionary] = restored.take_all()
	assert_eq(str(taken[1]["type"]), "due", "ordine conservato dopo il ripristino")
	assert_eq(taken[1]["args"], {"n": 2}, "argomenti conservati dopo il ripristino")
