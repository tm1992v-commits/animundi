# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase

const ONE_DAY: int = 144
const ONE_SEASON: int = ONE_DAY * 30
const ONE_YEAR: int = ONE_SEASON * 4

func test_tick_zero_is_the_beginning() -> void:
	var clock: WorldClock = WorldClock.new()
	assert_eq(clock.tick, 0, "tick iniziale")
	assert_eq(clock.year(), 0, "anno al tick 0")
	assert_eq(clock.season(), 0, "stagione al tick 0")
	assert_eq(clock.season_name(), "Primavera", "nome stagione al tick 0")
	assert_eq(clock.day_of_season(), 0, "giorno della stagione al tick 0")
	assert_eq(clock.day_of_year(), 0, "giorno dell'anno al tick 0")
	assert_eq(clock.hour(), 0, "ora al tick 0")
	assert_eq(clock.minute_of_day(), 0, "minuto del giorno al tick 0")
	assert_eq(clock.total_days(), 0, "giorni totali al tick 0")
	assert_true(clock.is_new_day(), "tick 0 apre il giorno 0")
	assert_true(clock.is_new_season(), "tick 0 apre la stagione 0")
	assert_true(clock.is_new_year(), "tick 0 apre l'anno 0")

func test_derived_constants() -> void:
	assert_eq(WorldClock.TICKS_PER_HOUR, 6, "tick per ora")
	assert_eq(WorldClock.TICKS_PER_DAY, 144, "tick per giorno")
	assert_eq(WorldClock.TICKS_PER_SEASON, 4320, "tick per stagione")
	assert_eq(WorldClock.TICKS_PER_YEAR, 17280, "tick per anno")
	assert_eq(WorldClock.DAYS_PER_YEAR, 120, "giorni per anno")
	assert_eq(WorldClock.MINUTES_PER_DAY, 1440, "minuti per giorno")

func test_after_one_day() -> void:
	var clock: WorldClock = WorldClock.new()
	clock.advance()
	assert_false(clock.is_new_day(), "il tick 1 non apre un giorno")
	for _i: int in range(ONE_DAY - 2):
		clock.advance()
	assert_eq(clock.tick, ONE_DAY - 1, "tick prima del nuovo giorno")
	assert_false(clock.is_new_day(), "l'ultimo tick del giorno 0 non apre un giorno")
	clock.advance()
	assert_eq(clock.tick, ONE_DAY, "tick del nuovo giorno")
	assert_true(clock.is_new_day(), "il tick 144 apre il giorno 1")
	assert_eq(clock.total_days(), 1, "giorni totali dopo un giorno")
	assert_eq(clock.day_of_season(), 1, "giorno della stagione dopo un giorno")
	assert_eq(clock.day_of_year(), 1, "giorno dell'anno dopo un giorno")
	assert_eq(clock.year(), 0, "l'anno non è ancora cambiato")
	assert_false(clock.is_new_season(), "nessuna nuova stagione dopo un giorno")
	assert_false(clock.is_new_year(), "nessun nuovo anno dopo un giorno")
	clock.advance()
	assert_false(clock.is_new_day(), "il tick 145 non apre un giorno")

func test_hours_and_minutes() -> void:
	var clock: WorldClock = WorldClock.new()
	clock.tick = 7
	assert_eq(clock.minute_of_day(), 70, "minuti al tick 7")
	assert_eq(clock.hour(), 1, "ora al tick 7")
	clock.tick = ONE_DAY - 1
	assert_eq(clock.minute_of_day(), 1430, "minuti all'ultimo tick del giorno")
	assert_eq(clock.hour(), 23, "ora all'ultimo tick del giorno")
	clock.tick = ONE_DAY
	assert_eq(clock.minute_of_day(), 0, "minuti al primo tick del giorno dopo")
	assert_eq(clock.hour(), 0, "ora al primo tick del giorno dopo")

func test_after_one_season() -> void:
	var clock: WorldClock = WorldClock.new()
	clock.tick = ONE_SEASON
	assert_eq(clock.season(), 1, "stagione dopo 30 giorni")
	assert_eq(clock.season_name(), "Estate", "nome della seconda stagione")
	assert_eq(clock.day_of_season(), 0, "primo giorno della nuova stagione")
	assert_eq(clock.day_of_year(), 30, "giorno dell'anno a inizio estate")
	assert_true(clock.is_new_season(), "il primo tick della stagione la apre")
	assert_true(clock.is_new_day(), "il primo tick della stagione apre anche il giorno")
	clock.tick = ONE_SEASON * 3
	assert_eq(clock.season_name(), "Inverno", "quarta stagione")
	assert_eq(clock.year(), 0, "ancora anno 0 a inizio inverno")

func test_after_one_year() -> void:
	var clock: WorldClock = WorldClock.new()
	clock.tick = ONE_YEAR
	assert_eq(clock.year(), 1, "anno dopo 120 giorni")
	assert_eq(clock.season(), 0, "la primavera riparte")
	assert_eq(clock.season_name(), "Primavera", "nome stagione a capodanno")
	assert_eq(clock.day_of_year(), 0, "giorno dell'anno a capodanno")
	assert_eq(clock.day_of_season(), 0, "giorno della stagione a capodanno")
	assert_eq(clock.total_days(), 120, "giorni totali dopo un anno")
	assert_true(clock.is_new_year(), "il tick 17280 apre l'anno 1")
	assert_true(clock.is_new_season(), "capodanno apre anche la stagione")
	clock.tick = ONE_YEAR * 3 + ONE_DAY * 5
	assert_eq(clock.year(), 3, "quarto anno")
	assert_eq(clock.day_of_year(), 5, "sesto giorno dell'anno")

func test_round_trip() -> void:
	var clock: WorldClock = WorldClock.new()
	clock.tick = ONE_YEAR + ONE_SEASON + 77
	var saved: Dictionary = clock.to_dict()
	var restored: WorldClock = WorldClock.new()
	restored.from_dict(saved)
	assert_eq(restored.tick, clock.tick, "tick ripristinato")
	assert_eq(restored.year(), clock.year(), "anno ripristinato")
	assert_eq(restored.season(), clock.season(), "stagione ripristinata")
	assert_eq(restored.day_of_season(), clock.day_of_season(), "giorno stagione ripristinato")
	assert_eq(restored.hour(), clock.hour(), "ora ripristinata")
	assert_eq(restored.minute_of_day(), clock.minute_of_day(), "minuto ripristinato")
	assert_eq(restored.to_dict(), saved, "dizionario ripristinato identico")
