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
	var persona: PersonaSystem = PersonaSystem.new()
	world.add_system(persona)
	var social: SocialSystem = SocialSystem.new()
	world.add_system(social)
	print("# seme %d, %d anni, mappa %dx%d, fondazione in %d,%d"
			% [seed_value, years, terrain.map.size, terrain.map.size,
			life.village.plaza.x, life.village.plaza.y])
	print("anno;vivi;nascite;fame;sfinimento;vecchiaia;malattia;divino;coppie;case;cibo;cibo_min;cibo_max;ricerche;ms_anno;cantieri;senza_casa;rifiutati;legna;tagli;lavoro_cantiere")
	var previous: Dictionary = life.stats()
	var previous_searches: int = life.path_searches
	var previous_refused: int = life.house_spot_failures
	var previous_chopped: int = nature.chopped_total
	var previous_work: int = life.build_work_done
	var total_searches: int = 0
	var total_started: int = Time.get_ticks_usec()
	for year: int in range(1, years + 1):
		var started: int = Time.get_ticks_usec()
		var lowest_stock: int = life.village.stock
		var highest_stock: int = life.village.stock
		for _day: int in range(WorldClock.DAYS_PER_YEAR):
			world.run(WorldClock.TICKS_PER_DAY)
			lowest_stock = mini(lowest_stock, life.village.stock)
			highest_stock = maxi(highest_stock, life.village.stock)
		var elapsed_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
		var current: Dictionary = life.stats()
		var searches: int = life.path_searches - previous_searches
		previous_searches = life.path_searches
		total_searches += searches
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
		row.append(str(lowest_stock))
		row.append(str(highest_stock))
		row.append(str(searches))
		row.append("%.1f" % elapsed_ms)
		row.append(str(life.village.build_count()))
		row.append(str(_couples_without_house(life)))
		row.append(str(life.house_spot_failures - previous_refused))
		previous_refused = life.house_spot_failures
		# Colonne nuove del 7e, in fondo: legna in magazzino, legna tagliata
		# nell'anno e tick di lavoro passati sui cantieri nell'anno.
		row.append(str(life.village.wood_stock))
		row.append(str(nature.chopped_total - previous_chopped))
		previous_chopped = nature.chopped_total
		row.append(str(life.build_work_done - previous_work))
		previous_work = life.build_work_done
		print(";".join(row))
		previous = current
	var total_ms: float = float(Time.get_ticks_usec() - total_started) / 1000.0
	_print_summary(world, life, total_ms, years)
	_print_social(social, life)
	_print_path_cost(life, terrain, nature, total_searches, years)
	return 0

## Quanti rapporti non sono reciproci nel sentimento: A pensa bene di B
## (reputazione almeno 10) mentre B pensa male di A (sotto zero).
func _non_reciprocal(social: SocialSystem, life: LifeSystem) -> int:
	var total: int = 0
	for person: int in life.alive_ids():
		for row: Dictionary in social.relations_of(person):
			var other: int = int(row["other"])
			if other <= person:
				continue
			var mine: int = int(row["reputation"])
			var theirs: int = social.opinion(other, person)
			if (mine >= 10 and theirs < 0) or (theirs >= 10 and mine < 0):
				total += 1
	return total

## Riga di statistiche sociali: rapporti, quante etichette, incontri, passi
## passivi applicati, eventi scritti e opinione media.
func _print_social(social: SocialSystem, life: LifeSystem) -> void:
	var stats: Dictionary = social.stats()
	var labels: Dictionary = stats["labels"]
	print("# social: %d rapporti fra %d persone, incontri %d, passi %d, eventi %d, opinione media %.1f, luoghi %d, non reciproci %d | nemici %d, rivali %d, antipatie %d, conoscenti %d, amici %d, buoni amici %d, migliori amici %d, parenti %d"
			% [int(stats["relations"]), int(stats["people"]), int(stats["meetings"]),
			int(stats["passive_steps"]), int(stats["changes"]), float(stats["average_opinion"]),
			int(stats["places"]), _non_reciprocal(social, life),
			int(labels.get(SocialSystem.LABEL_ENEMY, 0)),
			int(labels.get(SocialSystem.LABEL_RIVAL, 0)),
			int(labels.get(SocialSystem.LABEL_DISLIKE, 0)),
			int(labels.get(SocialSystem.LABEL_ACQUAINTANCE, 0)),
			int(labels.get(SocialSystem.LABEL_FRIEND, 0)),
			int(labels.get(SocialSystem.LABEL_GOOD_FRIEND, 0)),
			int(labels.get(SocialSystem.LABEL_BEST_FRIEND, 0)),
			int(stats["families"])])

## Quante coppie vive non hanno ancora una casa (abitano con i genitori).
func _couples_without_house(life: LifeSystem) -> int:
	var total: int = 0
	for id: int in life.alive_ids():
		var partner: int = int(life.population.partner[id])
		if partner <= id:
			continue
		if int(life.population.house[id]) < 0 or int(life.population.house[partner]) < 0:
			total += 1
	return total

## Costo di una ricerca del cammino: si misura su una griglia di prova identica a
## quella del blocco vita (regione = mappa, caselle non calpestabili solide) e su
## percorsi veri del villaggio: dalle case, dalla piazza e dalle piante al
## magazzino. La costruzione della griglia non entra nella media.
func _print_path_cost(life: LifeSystem, terrain: TerrainSystem, nature: NatureSystem,
		total_searches: int, years: int) -> void:
	var size: int = terrain.map.size
	var started: int = Time.get_ticks_usec()
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, size, size)
	grid.cell_size = Vector2(1.0, 1.0)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y: int in range(size):
		for x: int in range(size):
			if not life._walkable(x, y):
				grid.set_point_solid(Vector2i(x, y), true)
	var build_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	var warehouse: Vector2i = life.village.warehouse_door
	var starts: Array[Vector2i] = []
	for house: Dictionary in life.houses():
		starts.append(Vector2i(int(house["door_x"]), int(house["door_y"])))
	starts.append(life.village.plaza)
	var plant_count: int = nature.plant_count()
	var stride: int = maxi(1, plant_count / 200)
	for plant: int in range(0, plant_count, stride):
		if int(nature.plant_food[plant]) <= 0:
			continue
		var position: Vector2i = nature.plant_position(plant)
		if absi(position.x - warehouse.x) + absi(position.y - warehouse.y) > 15:
			continue
		if life._walkable(position.x, position.y):
			starts.append(position)
	var measured: int = 0
	var steps: int = 0
	var usec: int = 0
	for start: Vector2i in starts:
		if not life._walkable(start.x, start.y):
			continue
		var before: int = Time.get_ticks_usec()
		var path: Array[Vector2i] = grid.get_id_path(start, warehouse)
		var spent: int = Time.get_ticks_usec() - before
		if path.is_empty():
			continue
		usec += spent
		steps += path.size()
		measured += 1
	print("# cammino: %d ricerche in %d anni (%.1f per anno), griglia costruita in %.1f ms"
			% [total_searches, years, float(total_searches) / float(maxi(1, years)), build_ms])
	print("# cammino: %d percorsi di prova, lunghezza media %.1f caselle, %.2f us per get_id_path"
			% [measured, float(steps) / float(maxi(1, measured)),
			float(usec) / float(maxi(1, measured))])
	print("# cammino: %.2f ms spesi in ricerca per anno simulato (ricerche x costo)"
			% [float(total_searches) / float(maxi(1, years))
			* float(usec) / float(maxi(1, measured)) / 1000.0])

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
	print("# età dei vivi: %d sotto 18, %d fra 18 e 49, %d da 50 in su"
			% [_ages_below(ages, 18), _ages_between(ages, 18, 50), _ages_at_least(ages, 50)])
	print("# nascite %d, coppie formate %d, coppie vive %d, morti %s"
			% [int(stats["births"]), int(stats["couples"]), int(stats["couples_alive"]),
			str(stats["deaths"])])
	print("# età alla morte: %s" % str(_death_ages(world)))
	print("# tempo: %.1f ms per %d anni (%.1f ms per anno)"
			% [total_ms, years, total_ms / float(maxi(1, years))])

## Quanti vivi hanno meno di `limit` anni.
func _ages_below(ages: PackedInt32Array, limit: int) -> int:
	var total: int = 0
	for age: int in ages:
		if age < limit:
			total += 1
	return total

## Quanti vivi hanno fra `low` (compreso) e `high` (escluso) anni.
func _ages_between(ages: PackedInt32Array, low: int, high: int) -> int:
	var total: int = 0
	for age: int in ages:
		if age >= low and age < high:
			total += 1
	return total

## Quanti vivi hanno almeno `limit` anni.
func _ages_at_least(ages: PackedInt32Array, limit: int) -> int:
	var total: int = 0
	for age: int in ages:
		if age >= limit:
			total += 1
	return total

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
