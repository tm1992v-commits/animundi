# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase

const BLOCKS: int = 10
const TICKS_PER_BLOCK: int = 1000
const HALF_BLOCKS: int = 5

const WORLD_SEED: int = 2024
const OTHER_SEED: int = 777
## Hash del mondo di riferimento dopo BLOCKS blocchi: se cambia, la
## simulazione non è più deterministica rispetto alle versioni precedenti.
const GOLDEN_HASH: int = 1348532314


## Sistema di prova: conta i tick, consuma il proprio flusso casuale, registra
## eventi ogni tanto e accetta il comando "add".
class CounterSystem extends SimSystem:
	var counter: int = 0
	var roll_total: int = 0

	func _init() -> void:
		system_name = "counter"

	func tick(world: World) -> void:
		counter += 1
		var stream: RandomNumberGenerator = world.rng.stream("counter")
		var roll: int = stream.randi_range(0, 999)
		roll_total += roll
		if roll % 997 == 0:
			world.events.add(world.clock.tick, "lucky_roll", 1, {"roll": roll})

	func apply_command(world: World, cmd: Dictionary) -> bool:
		if str(cmd.get("type", "")) != "add":
			return false
		var args: Dictionary = cmd["args"]
		var amount: int = int(args.get("amount", 1))
		counter += amount
		world.events.add(world.clock.tick, "added", 1, {"amount": amount})
		return true

	func to_dict() -> Dictionary:
		return {"counter": counter, "roll_total": roll_total}

	func from_dict(d: Dictionary) -> void:
		counter = int(d.get("counter", 0))
		roll_total = int(d.get("roll_total", 0))


## Sistema di prova che registra l'ordine delle chiamate.
class OrderProbe extends SimSystem:
	var seen_ticks: Array[int] = []

	func _init(probe_name: String) -> void:
		system_name = probe_name

	func tick(world: World) -> void:
		seen_ticks.append(world.clock.tick)

	func to_dict() -> Dictionary:
		return {"seen_ticks": seen_ticks.duplicate()}

	func from_dict(d: Dictionary) -> void:
		seen_ticks.clear()
		var saved: Array = d.get("seen_ticks", [])
		for value: Variant in saved:
			seen_ticks.append(int(value))


func _build_world(seed_value: int) -> World:
	var world: World = World.new(seed_value)
	world.add_system(CounterSystem.new())
	return world

func _events_of_type(world: World, type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) == type:
			found.append(event)
	return found

## Guida due mondi con gli stessi comandi, blocco per blocco.
func _drive(first: World, second: World, from_block: int, to_block: int) -> void:
	for block: int in range(from_block, to_block):
		var amount: int = block + 1
		first.commands.push("add", {"amount": amount}, first.clock.tick)
		second.commands.push("add", {"amount": amount}, second.clock.tick)
		first.commands.push("vola", {}, first.clock.tick)
		second.commands.push("vola", {}, second.clock.tick)
		first.run(TICKS_PER_BLOCK)
		second.run(TICKS_PER_BLOCK)


func test_base_system_is_inert() -> void:
	var base: SimSystem = SimSystem.new()
	var world: World = World.new(1)
	base.tick(world)
	var command: Dictionary = {"type": "qualcosa", "args": {}, "issued_tick": 0, "id": 1}
	assert_false(base.apply_command(world, command), "il sistema base non accetta comandi")
	assert_eq(base.to_dict(), {}, "il sistema base non ha stato da salvare")
	base.from_dict({"ignorato": true})
	assert_eq(base.to_dict(), {}, "from_dict del sistema base non cambia nulla")
	assert_eq(base.system_name, "", "il sistema base non ha nome")
	assert_eq(world.events.count(), 0, "il sistema base non produce eventi")

func test_systems_run_in_order_before_clock_advance() -> void:
	var world: World = World.new(1)
	var first: OrderProbe = OrderProbe.new("primo")
	var second: OrderProbe = OrderProbe.new("secondo")
	world.add_system(first)
	world.add_system(second)
	world.step()
	var expected_one: Array[int] = [0]
	assert_eq(first.seen_ticks, expected_one, "il primo sistema vede il tick 0")
	assert_eq(second.seen_ticks, expected_one, "il secondo sistema vede il tick 0")
	assert_eq(world.clock.tick, 1, "l'orologio avanza dopo i sistemi")
	world.run(2)
	var expected_three: Array[int] = [0, 1, 2]
	assert_eq(first.seen_ticks, expected_three, "ordine dei tick del primo sistema")
	assert_eq(second.seen_ticks, expected_three, "ordine dei tick del secondo sistema")

func test_accepted_command_produces_event() -> void:
	var world: World = _build_world(5)
	world.run(3)
	var command_id: int = world.commands.push("add", {"amount": 5}, world.clock.tick)
	world.step()
	assert_eq(world.commands.size(), 0, "la coda è stata consumata")
	assert_eq(world.clock.tick, 4, "un solo tick consumato")
	var applied: Array[Dictionary] = _events_of_type(world, "command_applied")
	assert_eq(applied.size(), 1, "un solo evento di comando accettato")
	var event: Dictionary = applied[0]
	assert_eq(int(event["tick"]), 3, "evento registrato al tick di emissione")
	assert_eq(int(event["data"]["command_id"]), command_id, "id del comando nell'evento")
	var counter_system: CounterSystem = world.systems[0] as CounterSystem
	assert_eq(counter_system.counter, 4 + 5, "il comando ha modificato lo stato del sistema")

func test_unknown_command_is_rejected() -> void:
	var world: World = _build_world(5)
	var command_id: int = world.commands.push("vola", {"altezza": 10}, world.clock.tick)
	world.step()
	assert_eq(world.commands.size(), 0, "anche il comando rifiutato viene consumato")
	var rejected: Array[Dictionary] = _events_of_type(world, "command_rejected")
	assert_eq(rejected.size(), 1, "un evento di rifiuto")
	assert_eq(int(rejected[0]["data"]["command_id"]), command_id, "id del comando rifiutato")

func test_same_seed_same_hash() -> void:
	var first: World = _build_world(WORLD_SEED)
	var second: World = _build_world(WORLD_SEED)
	_drive(first, second, 0, BLOCKS)
	assert_eq(first.clock.tick, BLOCKS * TICKS_PER_BLOCK, "diecimila tick percorsi")
	assert_eq(first.state_hash(), second.state_hash(), "stesso seme e stessi comandi, stesso hash")
	# Valore fissato: dimostra che il risultato è lo stesso anche fra esecuzioni
	# diverse, non solo dentro la stessa partita.
	assert_eq(first.state_hash(), GOLDEN_HASH, "hash del mondo di riferimento")
	assert_true(first.events.count() > 0, "il sistema di prova ha registrato eventi")

func test_different_seed_different_hash() -> void:
	var first: World = _build_world(WORLD_SEED)
	var second: World = _build_world(OTHER_SEED)
	_drive(first, second, 0, BLOCKS)
	assert_ne(first.state_hash(), second.state_hash(), "semi diversi, hash diversi")
	var first_counter: CounterSystem = first.systems[0] as CounterSystem
	var second_counter: CounterSystem = second.systems[0] as CounterSystem
	assert_ne(first_counter.roll_total, second_counter.roll_total,
			"il seme cambia davvero i numeri estratti, non solo l'etichetta")

func test_save_and_resume_matches_uninterrupted() -> void:
	var reference: World = _build_world(WORLD_SEED)
	var interrupted: World = _build_world(WORLD_SEED)
	_drive(reference, interrupted, 0, HALF_BLOCKS)
	assert_eq(interrupted.clock.tick, HALF_BLOCKS * TICKS_PER_BLOCK, "metà percorso prima del salvataggio")
	var saved: Dictionary = interrupted.to_dict()
	var restored_systems: Array[SimSystem] = [CounterSystem.new()]
	var resumed: World = World.from_dict(saved, restored_systems)
	assert_eq(resumed.clock.tick, interrupted.clock.tick, "orologio ripristinato")
	assert_eq(resumed.events.count(), interrupted.events.count(), "eventi ripristinati")
	assert_eq(resumed.systems.size(), 1, "il sistema è stato riagganciato")
	_drive(reference, resumed, HALF_BLOCKS, BLOCKS)
	assert_eq(resumed.clock.tick, BLOCKS * TICKS_PER_BLOCK, "fine percorso dopo il ripristino")
	assert_eq(reference.state_hash(), resumed.state_hash(), "salvataggio e ripresa non cambiano il mondo")
	assert_eq(reference.to_dict(), resumed.to_dict(), "stato salvato identico a quello mai interrotto")
