# SPDX-License-Identifier: AGPL-3.0-or-later
class_name WorldClock
extends RefCounted
## Orologio del mondo: il tempo avanza solo a tick e tutte le grandezze
## temporali sono derivate dal solo contatore `tick`, così il calcolo è
## deterministico e salvabile con un singolo intero.

const MINUTES_PER_TICK: int = 10
const MINUTES_PER_HOUR: int = 60
const HOURS_PER_DAY: int = 24
const DAYS_PER_SEASON: int = 30
const SEASONS_PER_YEAR: int = 4

## Grandezze derivate: 6 tick per ora, 144 per giorno, 120 giorni per anno.
const MINUTES_PER_DAY: int = MINUTES_PER_HOUR * HOURS_PER_DAY
const TICKS_PER_HOUR: int = 6
const TICKS_PER_DAY: int = TICKS_PER_HOUR * HOURS_PER_DAY
const TICKS_PER_SEASON: int = TICKS_PER_DAY * DAYS_PER_SEASON
const TICKS_PER_YEAR: int = TICKS_PER_SEASON * SEASONS_PER_YEAR
const DAYS_PER_YEAR: int = DAYS_PER_SEASON * SEASONS_PER_YEAR

const SEASON_NAMES: Array[String] = ["Primavera", "Estate", "Autunno", "Inverno"]

var tick: int = 0

func advance() -> void:
	tick += 1

func minute_of_day() -> int:
	return (tick * MINUTES_PER_TICK) % MINUTES_PER_DAY

@warning_ignore("integer_division")
func hour() -> int:
	return (tick * MINUTES_PER_TICK / MINUTES_PER_HOUR) % HOURS_PER_DAY

@warning_ignore("integer_division")
func total_days() -> int:
	return tick / TICKS_PER_DAY

func day_of_season() -> int:
	return total_days() % DAYS_PER_SEASON

@warning_ignore("integer_division")
func season() -> int:
	return (total_days() / DAYS_PER_SEASON) % SEASONS_PER_YEAR

func day_of_year() -> int:
	return total_days() % DAYS_PER_YEAR

@warning_ignore("integer_division")
func year() -> int:
	return total_days() / DAYS_PER_YEAR

func is_new_day() -> bool:
	return tick % TICKS_PER_DAY == 0

func is_new_season() -> bool:
	return tick % TICKS_PER_SEASON == 0

func is_new_year() -> bool:
	return tick % TICKS_PER_YEAR == 0

func season_name() -> String:
	return SEASON_NAMES[season()]

func to_dict() -> Dictionary:
	return {"tick": tick}

func from_dict(d: Dictionary) -> void:
	tick = int(d.get("tick", 0))
