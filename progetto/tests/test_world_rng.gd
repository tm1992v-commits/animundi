# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase

const SAMPLES: int = 100

func _draw(stream: RandomNumberGenerator, count: int) -> Array[int]:
	var numbers: Array[int] = []
	for _i: int in range(count):
		numbers.append(stream.randi())
	return numbers

func test_same_seed_same_sequence() -> void:
	var first: WorldRng = WorldRng.new(1234)
	var second: WorldRng = WorldRng.new(1234)
	var a: Array[int] = _draw(first.stream("popolazione"), SAMPLES)
	var b: Array[int] = _draw(second.stream("popolazione"), SAMPLES)
	assert_eq(a, b, "stesso seme, stesso flusso, stessa sequenza")

func test_different_seed_different_sequence() -> void:
	var first: WorldRng = WorldRng.new(1234)
	var second: WorldRng = WorldRng.new(1235)
	var a: Array[int] = _draw(first.stream("popolazione"), SAMPLES)
	var b: Array[int] = _draw(second.stream("popolazione"), SAMPLES)
	assert_ne(a, b, "semi diversi danno sequenze diverse")

func test_different_streams_different_sequences() -> void:
	var rng: WorldRng = WorldRng.new(99)
	var a: Array[int] = _draw(rng.stream("alpha"), SAMPLES)
	var b: Array[int] = _draw(rng.stream("beta"), SAMPLES)
	assert_ne(a, b, "flussi diversi danno sequenze diverse")
	assert_ne(rng.stream("alpha").seed, rng.stream("beta").seed, "semi dei flussi diversi")

func test_new_stream_does_not_disturb_existing_one() -> void:
	var quiet: WorldRng = WorldRng.new(7)
	var noisy: WorldRng = WorldRng.new(7)
	var quiet_numbers: Array[int] = _draw(quiet.stream("a"), SAMPLES)
	# Sul secondo mondo creo prima un altro flusso e lo consumo.
	var extra: RandomNumberGenerator = noisy.stream("b")
	_draw(extra, 37)
	var noisy_numbers: Array[int] = _draw(noisy.stream("a"), SAMPLES)
	assert_eq(quiet_numbers, noisy_numbers, "creare il flusso b non cambia il flusso a")

func test_restore_continues_sequence() -> void:
	var rng: WorldRng = WorldRng.new(2024)
	var stream: RandomNumberGenerator = rng.stream("clima")
	_draw(stream, SAMPLES)
	var saved: Dictionary = rng.to_dict()
	var expected: Array[int] = _draw(stream, SAMPLES)
	var restored: WorldRng = WorldRng.new(0)
	restored.from_dict(saved)
	var actual: Array[int] = _draw(restored.stream("clima"), SAMPLES)
	assert_eq(actual, expected, "dopo il ripristino la sequenza continua identica")

func test_restore_keeps_seed() -> void:
	var rng: WorldRng = WorldRng.new(555)
	rng.stream("eventi")
	var restored: WorldRng = WorldRng.new(0)
	restored.from_dict(rng.to_dict())
	assert_eq(restored.world_seed, 555, "il seme del mondo è ripristinato")
	assert_eq(restored.stream("nuovo").seed, WorldRng.new(555).stream("nuovo").seed,
			"un flusso non salvato nasce dallo stesso seme")

func test_derived_seed_is_stable() -> void:
	# Valore fissato: se cambia, i salvataggi vecchi non sarebbero più
	# compatibili. Verifica la stabilità fra esecuzioni.
	assert_eq(WorldRng.derive_seed(42, "popolazione"), 3451895191, "seme derivato noto")
	assert_ne(WorldRng.derive_seed(42, "popolazione"), WorldRng.derive_seed(43, "popolazione"),
			"seme del mondo influenza il flusso")
	assert_ne(WorldRng.derive_seed(42, "popolazione"), WorldRng.derive_seed(42, "clima"),
			"nome del flusso influenza il seme")
	assert_eq(WorldRng.hash_string(""), 2166136261, "FNV-1a della stringa vuota")
