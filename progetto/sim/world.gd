# SPDX-License-Identifier: AGPL-3.0-or-later
class_name World
extends RefCounted
## Il mondo: unico punto che conosce orologio, casualità, comandi, eventi e
## sistemi. Avanza solo tramite step(): nessun legame con la scena o con il
## rendering, così gira anche con --headless.

var world_seed: int = 0
var clock: WorldClock
var rng: WorldRng
var commands: CommandQueue
var events: EventLog
## L'ordine di aggiunta è l'ordine di esecuzione.
var systems: Array[SimSystem] = []

func _init(seed_value: int) -> void:
	world_seed = seed_value
	clock = WorldClock.new()
	rng = WorldRng.new(seed_value)
	commands = CommandQueue.new()
	events = EventLog.new()

func add_system(s: SimSystem) -> void:
	systems.append(s)

## Sistema registrato con quel nome, oppure null se non c'è. È l'unico modo
## con cui un blocco può leggerne un altro: ne chiama le funzioni pubbliche,
## non ne tocca mai gli array interni.
func get_system(name: String) -> SimSystem:
	for system: SimSystem in systems:
		if system.system_name == name:
			return system
	return null

func step() -> void:
	var pending: Array[Dictionary] = commands.take_all()
	for cmd: Dictionary in pending:
		var accepted: bool = false
		for system: SimSystem in systems:
			if system.apply_command(self, cmd):
				accepted = true
				break
		var event_type: String = "command_applied" if accepted else "command_rejected"
		events.add(clock.tick, event_type, -1, {
			"command_id": int(cmd["id"]),
			"type": str(cmd["type"]),
		})
	for system: SimSystem in systems:
		system.tick(self)
	clock.advance()

func run(ticks: int) -> void:
	for _i: int in range(ticks):
		step()

## Impronta deterministica dello stato: due mondi con lo stesso seme e gli
## stessi comandi devono produrre lo stesso valore.
func state_hash() -> int:
	return var_to_str(_state_payload()).hash()

## Stato completo del mondo; è anche il formato di salvataggio.
func to_dict() -> Dictionary:
	return _state_payload()

## Costruisce il payload con chiavi in ordine fisso, usato da to_dict e da
## state_hash.
func _state_payload() -> Dictionary:
	var systems_state: Array = []
	for system: SimSystem in systems:
		systems_state.append({"name": system.system_name, "state": system.to_dict()})
	return {
		"world_seed": world_seed,
		"clock": clock.to_dict(),
		"rng": rng.to_dict(),
		"commands": commands.to_dict(),
		"events": events.to_dict(),
		"systems": systems_state,
	}

## Ricostruisce un mondo da un salvataggio; `systems` sono le istanze fresche
## di cui il chiamante dispone, ripristinate per nome.
static func from_dict(d: Dictionary, systems: Array[SimSystem]) -> World:
	var world: World = World.new(int(d.get("world_seed", 0)))
	var clock_data: Dictionary = d.get("clock", {})
	world.clock.from_dict(clock_data)
	var rng_data: Dictionary = d.get("rng", {})
	world.rng.from_dict(rng_data)
	var commands_data: Dictionary = d.get("commands", {})
	world.commands.from_dict(commands_data)
	var events_data: Dictionary = d.get("events", {})
	world.events.from_dict(events_data)
	for system: SimSystem in systems:
		world.add_system(system)
	var saved_systems: Array = d.get("systems", [])
	for entry: Variant in saved_systems:
		var saved: Dictionary = entry
		var saved_name: String = str(saved.get("name", ""))
		var saved_state: Dictionary = saved.get("state", {})
		for system: SimSystem in world.systems:
			if system.system_name == saved_name:
				system.from_dict(saved_state)
				break
	return world
