# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test di World.get_system: un blocco si fa trovare per nome, un nome
## sconosciuto dà null. È l'accesso in sola lettura permesso fra blocchi.

## Sistema di prova: nessuna logica, serve solo ad avere un nome.
class NamedSystem extends SimSystem:
	func _init(name_value: String) -> void:
		system_name = name_value

func test_get_system_returns_registered_system() -> void:
	var world: World = World.new(1)
	var first: NamedSystem = NamedSystem.new("primo")
	var second: NamedSystem = NamedSystem.new("secondo")
	world.add_system(first)
	world.add_system(second)
	assert_eq(world.get_system("primo"), first, "il primo sistema si trova per nome")
	assert_eq(world.get_system("secondo"), second, "anche il secondo")
	assert_eq(world.systems.size(), 2, "get_system non aggiunge né toglie sistemi")

func test_get_system_unknown_name_is_null() -> void:
	var world: World = World.new(1)
	world.add_system(NamedSystem.new("primo"))
	assert_true(world.get_system("manca") == null, "un nome sconosciuto dà null")
	assert_true(world.get_system("") == null, "anche il nome vuoto, se nessuno lo usa")

func test_get_system_on_empty_world_is_null() -> void:
	var world: World = World.new(0)
	assert_true(world.get_system("terrain") == null, "un mondo senza sistemi non trova niente")
	assert_eq(world.systems.size(), 0, "e resta vuoto")

func test_get_system_sees_restored_systems() -> void:
	var world: World = World.new(3)
	world.add_system(NamedSystem.new("primo"))
	var saved: Dictionary = world.to_dict()
	var restored_systems: Array[SimSystem] = [NamedSystem.new("primo")]
	var resumed: World = World.from_dict(saved, restored_systems)
	assert_eq(resumed.get_system("primo"), resumed.systems[0],
		"dopo un caricamento get_system trova il sistema riagganciato")
