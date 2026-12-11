# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## Simulazione lunga del villaggio, senza grafica:
##   $GODOT --headless --path . -s res://bench/run_life_sim.gd -- --years=60 --seed=12345
## Simula gli anni richiesti (predefinito 50) col seme dato e stampa una riga per
## anno: anno, vivi, nascite, morti per causa, coppie, case, scorta di cibo e
## millisecondi di calcolo dell'anno. Non è il gioco: è il metro con cui si
## regolano i numeri di `data/life.json`.

const WORLD_SEED: int = 12345
const DEFAULT_YEARS: int = 50
## Come il gioco: il mondo comincia alle 08:00 del primo giorno.
const START_HOUR: int = 8
const CAUSES: PackedStringArray = ["hunger", "exhaustion", "old_age", "illness", "divine"]

func _init() -> void:
	quit(_run())

func _run() -> int:
	var years: int = DEFAULT_YEARS
	var seed_value: int = WORLD_SEED
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--years="):
			years = int(argument.substr("--years=".length()))
		elif argument.begins_with("--seed="):
			seed_value = int(argument.substr("--seed=".length()))
	if years < 1:
		printerr("--years deve essere almeno 1")
		return 2
	var world: World = World.new(seed_value)
	world.clock.tick = START_HOUR * WorldClock.TICKS_PER_HOUR
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	var nature: NatureSystem = NatureSystem.new()
	world.add_system(nature)
	nature.generate(world)
	var life: LifeSystem = LifeSystem.new()
	world.add_system(life)
	life.generate(world)
	print("# seme %d, %d anni, mappa %dx%d, fondazione in %d,%d"
			% [seed_value, years, terrain.map.size, terrain.map.size,
			life.village.plaza.x, life.village.plaza.y])
	print("anno;vivi;nascite;fame;sfinimento;vecchiaia;malattia;divino;coppie;case;cibo;ms_anno")
	var previous: Dictionary = life.stats()
	var total_started: int = Time.get_ticks_usec()
	for year: int in range(1, years + 1):
		var started: int = Time.get_ticks_usec()
		world.run(WorldClock.TICKS_PER_YEAR)
		var elapsed_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
		var current: Dictionary = life.stats()
		var deaths: Dictionary = current["deaths"]
		var previous_deaths: Dictionary = previous["deaths"]
		var row: PackedStringArray = PackedStringArray()
		row.append(str(year))
		row.append(str(int(current["population"])))
		row.append(str(int(current["births"]) - int(previous["births"])))
		for cause: String in CAUSES:
			row.append(str(int(deaths.get(cause, 0)) - int(previous_deaths.get(cause, 0))))
		row.append(str(int(current["couples_alive"])))
		row.append(str(int(current["houses"])))
		row.append(str(int(current["food"])))
		row.append("%.1f" % elapsed_ms)
		print(";".join(row))
		previous = current
	var total_ms: float = float(Time.get_ticks_usec() - total_started) / 1000.0
	_print_summary(world, life, total_ms, years)
	return 0

## Riepilogo finale: chi è vivo, le età, i conti della cronaca e il tempo.
func _print_summary(world: World, life: LifeSystem, total_ms: float, years: int) -> void:
	var stats: Dictionary = life.stats()
	var ages: PackedInt32Array = PackedInt32Array()
	var oldest: int = -1
	var oldest_name: String = ""
	for id: int in life.alive_ids():
		var info: Dictionary = life.person_info(id)
		var age: int = int(info["age_years"])
		ages.append(age)
		if age > oldest:
			oldest = age
			oldest_name = str(info["full_name"])
	var average: float = 0.0
	if not ages.is_empty():
		var sum: int = 0
		for age: int in ages:
			sum += age
		average = float(sum) / float(ages.size())
	print("# fine: vivi %d, età media %.1f, più vecchio %s (%d anni), case %d, cantiere %d"
			% [int(stats["population"]), average, oldest_name, oldest,
			int(stats["houses"]), int(life.village.build_count())])
	print("# nascite %d, coppie formate %d, coppie vive %d, morti %s"
			% [int(stats["births"]), int(stats["couples"]), int(stats["couples_alive"]),
			str(stats["deaths"])])
	print("# età alla morte: %s" % str(_death_ages(world)))
	print("# tempo: %.1f ms per %d anni (%.1f ms per anno)"
			% [total_ms, years, total_ms / float(maxi(1, years))])

## Quanti sono morti in ogni fascia d'età: dice se la gente arriva davvero a
## 50-70 anni.
func _death_ages(world: World) -> Dictionary:
	var bands: Dictionary = {"0-4": 0, "5-14": 0, "15-39": 0, "40-59": 0, "60-69": 0, "70-79": 0, "80+": 0}
	for event: Dictionary in world.events.since_tick(0):
		if str(event["type"]) != "death":
			continue
		var age: int = int(event["data"].get("age_years", 0))
		if age < 5:
			bands["0-4"] = int(bands["0-4"]) + 1
		elif age < 15:
			bands["5-14"] = int(bands["5-14"]) + 1
		elif age < 40:
			bands["15-39"] = int(bands["15-39"]) + 1
		elif age < 60:
			bands["40-59"] = int(bands["40-59"]) + 1
		elif age < 70:
			bands["60-69"] = int(bands["60-69"]) + 1
		elif age < 80:
			bands["70-79"] = int(bands["70-79"]) + 1
		else:
			bands["80+"] = int(bands["80+"]) + 1
	return bands
