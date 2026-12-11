# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test del movimento fluido (compito 7d): a metà tick la figura è a metà strada,
## in pausa non si muove, a 1000x arriva entro due fotogrammi, un salto di più di
## due caselle è istantaneo, il verso è giusto nei quattro versi, la salita è
## interpolata. Poi i collegamenti: il disegno delle persone, il tocco che prende
## la figura dove si vede e la camera che segue scivolando.
##
## Nessuno di questi test deve cambiare lo stato del mondo: il movimento fluido è
## solo disegno. Nessuno apre una finestra.

const WORLD_SEED: int = 12345
## Ricerca di qualcuno che cammina, come nel resto delle prove di disegno.
const WALK_SEARCH_TICKS: int = 400
## Fotogramma di prova per le velocità alte (60 al secondo).
const FRAME_SECONDS: float = 1.0 / 60.0

func _runner() -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(WORLD_SEED)
	return runner

func _people_of(runner: SimulationRunner) -> PeopleRenderer:
	var people: PeopleRenderer = PeopleRenderer.new()
	people.runner = runner
	people.cull_to_screen = false
	people.setup(runner.life, runner.terrain, runner.world.clock, runner.world.events)
	return people

## Centro (coordinate del mondo) di una casella, altezza compresa.
func _cell(x: int, y: int, height: float = 0.0) -> Vector2:
	return Iso.cell_center_to_screen(x, y, height)

## Prima persona viva che sta camminando verso un obiettivo, -1 se nessuna.
func _first_mover(runner: SimulationRunner) -> int:
	for id: int in runner.life.alive_ids():
		if runner.life.population.target_x[id] >= 0:
			return id
	return -1

## Una persona che ha appena fatto un passo: id, casella di partenza e d'arrivo.
## `{}` se non se ne trova.
func _walker_and_step(runner: SimulationRunner) -> Dictionary:
	for _step: int in range(WALK_SEARCH_TICKS):
		runner.world.step()
		var mover: int = _first_mover(runner)
		if mover < 0:
			continue
		var start: Vector2i = Vector2i(runner.life.population.pos_x[mover],
				runner.life.population.pos_y[mover])
		runner.world.step()
		var goal: Vector2i = Vector2i(runner.life.population.pos_x[mover],
				runner.life.population.pos_y[mover])
		if goal != start:
			return {"id": mover, "start": start, "goal": goal}
	return {}

# --- il blocco riusabile ------------------------------------------------------

func test_a_half_tick_puts_the_figure_halfway() -> void:
	var motion: SmoothMotion = SmoothMotion.new()
	var from: Vector2 = _cell(10, 10)
	var to: Vector2 = _cell(11, 10)
	motion.snap(3, from)
	motion.set_target(3, to)
	assert_true(motion.is_moving(3), "il passo è cominciato")
	assert_true(motion.position_of(3).is_equal_approx(from),
			"la figura riparte da dove si vede, non salta")
	motion.advance(0.5, 1.0)
	var half: Vector2 = motion.position_of(3)
	var to_start: float = half.distance_to(from)
	var to_goal: float = half.distance_to(to)
	assert_true(to_start > 0.0, "a metà tick non è più sulla casella vecchia")
	assert_true(to_goal > 0.0, "e non è ancora su quella nuova")
	assert_true(is_equal_approx(to_start, to_goal), "è a metà strada (%.3f e %.3f)"
			% [to_start, to_goal])
	assert_true(is_equal_approx(to_start * 2.0, from.distance_to(to)),
			"la metà è metà del passo intero")
	assert_eq(motion.facing_of(3), SmoothMotion.FACING_EAST, "va verso est")
	motion.advance(0.5, 1.0)
	assert_true(motion.position_of(3).is_equal_approx(to), "finito il tick è arrivata")
	assert_false(motion.is_moving(3), "e non sta più camminando")
	assert_true(is_equal_approx(motion.progress_of(3), 1.0), "il passo è al completo")
	motion.reset()
	assert_eq(motion.count(), 0, "azzerando non resta niente")
	assert_false(motion.has(3), "nemmeno la posizione")

func test_in_pause_the_figure_stays_where_it_is_and_goes_on_from_there() -> void:
	var motion: SmoothMotion = SmoothMotion.new()
	var from: Vector2 = _cell(4, 7)
	var to: Vector2 = _cell(5, 7)
	motion.snap(0, from)
	motion.set_target(0, to)
	motion.advance(0.25, 1.0)
	var quarter: Vector2 = motion.position_of(0)
	motion.advance(30.0, 0.0)
	assert_true(motion.position_of(0).is_equal_approx(quarter),
			"col mondo in pausa la figura resta dov'è")
	for _step: int in range(20):
		motion.advance(0.1, 0.0)
	assert_true(motion.position_of(0).is_equal_approx(quarter), "e non si muove nemmeno dopo")
	motion.advance(0.25, 1.0)
	var resumed: Vector2 = motion.position_of(0)
	assert_true(resumed.distance_to(quarter) > 0.0, "alla ripresa riparte da lì")
	assert_true(is_equal_approx(resumed.distance_to(from) * 2.0, from.distance_to(to)),
			"e continua il passo da dove era, senza salti all'indietro")
	assert_true(resumed.distance_to(quarter) > 0.0 and resumed.distance_to(to) > 0.0,
			"sta fra il punto della pausa e l'arrivo")

func test_at_a_thousand_times_it_arrives_within_two_frames() -> void:
	var from: Vector2 = _cell(20, 20)
	var to: Vector2 = _cell(21, 20)
	# 1000x: un tick dura un millesimo di secondo, il fotogramma un sessantesimo.
	var fast: SmoothMotion = SmoothMotion.new()
	fast.snap(0, from)
	fast.set_target(0, to)
	fast.advance(FRAME_SECONDS, 1.0 / 1000.0)
	assert_true(fast.position_of(0).is_equal_approx(to),
			"a 1000x la figura è già arrivata dopo un fotogramma")
	assert_false(fast.is_moving(0), "e non sta più camminando")
	# 100x: un tick dura un centesimo, quindi un fotogramma ne fa più di uno.
	var hundred: SmoothMotion = SmoothMotion.new()
	hundred.snap(0, from)
	hundred.set_target(0, to)
	var frames: int = 0
	while hundred.is_moving(0) and frames < 2:
		hundred.advance(FRAME_SECONDS, 1.0 / 100.0)
		frames += 1
	assert_true(hundred.position_of(0).is_equal_approx(to),
			"a 100x arriva entro due fotogrammi (%d)" % frames)
	assert_true(is_equal_approx(hundred.progress_of(0), 1.0), "e il passo è completo")
	# 1x: un tick dura un secondo, quindi un fotogramma non basta.
	var slow: SmoothMotion = SmoothMotion.new()
	slow.snap(0, from)
	slow.set_target(0, to)
	slow.advance(FRAME_SECONDS, 1.0)
	assert_true(slow.is_moving(0), "a 1x dopo un fotogramma sta ancora camminando")
	assert_true(slow.progress_of(0) < 0.1, "ed è appena partita (%.3f)" % slow.progress_of(0))

func test_a_jump_longer_than_two_cells_is_instant() -> void:
	var from: Vector2 = _cell(10, 10)
	var motion: SmoothMotion = SmoothMotion.new()
	motion.snap(0, from)
	var far: Vector2 = _cell(14, 10)
	motion.set_target(0, far)
	assert_true(motion.position_of(0).is_equal_approx(far),
			"un salto di quattro caselle è istantaneo (niente scivolate fra le case)")
	assert_false(motion.is_moving(0), "non c'è nessun passo in corso")
	# Due caselle invece si percorrono: è il massimo che si disegna camminando.
	var near: Vector2 = _cell(12, 10)
	var gliding: SmoothMotion = SmoothMotion.new()
	gliding.snap(1, from)
	gliding.set_target(1, near)
	assert_true(gliding.is_moving(1), "due caselle si percorrono")
	assert_true(SmoothMotion.SNAP_STEPS >= 2.0, "la soglia è di due passi di casella")

func test_a_person_never_seen_before_appears_where_it_is() -> void:
	var motion: SmoothMotion = SmoothMotion.new()
	var target: Vector2 = _cell(1, 2)
	motion.set_target(7, target)
	assert_true(motion.position_of(7).is_equal_approx(target),
			"chi nasce si vede subito sulla sua casella")
	assert_false(motion.is_moving(7), "senza scivolare dall'angolo della mappa")
	assert_true(motion.has(7), "la posizione ora si sa")
	assert_false(motion.has(6), "gli id mai visti non hanno posizione")
	assert_eq(motion.facing_of(7), SmoothMotion.FACING_NONE, "senza passo non c'è verso")
	assert_eq(motion.position_of(6), Vector2.ZERO, "e nessun punto da disegnare")
	assert_eq(motion.moving_count(), 0, "nessuno in cammino")

func test_the_facing_is_right_in_the_four_directions() -> void:
	var origin: Vector2 = Vector2(500.0, 500.0)
	for facing: int in SmoothMotion.FACINGS:
		var motion: SmoothMotion = SmoothMotion.new()
		motion.snap(0, origin)
		motion.set_target(0, origin + SmoothMotion.step_vector(facing))
		assert_eq(motion.facing_of(0), facing, "il verso %d è quello giusto" % facing)
	# Salire o scendere non cambia il verso: una rampa non fa sembrare «nord» chi
	# sta andando verso est.
	var climber: SmoothMotion = SmoothMotion.new()
	climber.snap(0, origin)
	climber.set_target(0, origin + SmoothMotion.step_vector(SmoothMotion.FACING_EAST)
			+ Vector2(0.0, -2.0 * Iso.HEIGHT_STEP))
	assert_eq(climber.facing_of(0), SmoothMotion.FACING_EAST,
			"chi sale verso est va verso est")
	var downer: SmoothMotion = SmoothMotion.new()
	downer.snap(0, origin)
	downer.set_target(0, origin + SmoothMotion.step_vector(SmoothMotion.FACING_NORTH)
			+ Vector2(0.0, 2.0 * Iso.HEIGHT_STEP))
	assert_eq(downer.facing_of(0), SmoothMotion.FACING_NORTH,
			"e chi scende verso nord va verso nord")
	assert_eq(SmoothMotion.facing_of_delta(Vector2.ZERO), SmoothMotion.FACING_NONE,
			"senza spostamento non c'è verso")

func test_the_climb_is_interpolated() -> void:
	var motion: SmoothMotion = SmoothMotion.new()
	var low: Vector2 = _cell(20, 20, 0.0)
	var high: Vector2 = _cell(20, 21, 3.0)
	assert_true(high.y < low.y, "tre gradini più in alto stanno più su sullo schermo")
	motion.snap(0, low)
	motion.set_target(0, high)
	motion.advance(0.5, 1.0)
	var middle: Vector2 = motion.position_of(0)
	assert_true(middle.y < low.y and middle.y > high.y, "a metà salita è fra i due livelli")
	assert_true(is_equal_approx(middle.y, (low.y + high.y) * 0.5),
			"l'altezza è interpolata a metà (%.2f fra %.2f e %.2f)"
					% [middle.y, low.y, high.y])
	assert_true(is_equal_approx(middle.x, (low.x + high.x) * 0.5),
			"anche lo spostamento orizzontale è a metà")

# --- il disegno delle persone -------------------------------------------------

func test_the_world_speed_sets_how_long_a_step_lasts() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	runner.set_speed(1)
	assert_true(is_equal_approx(people.seconds_per_tick(), 1.0),
			"a 1x un passo dura un secondo")
	runner.set_speed(1000)
	assert_true(is_equal_approx(people.seconds_per_tick(), 0.001),
			"a 1000x un millesimo di secondo")
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	assert_true(is_equal_approx(people.seconds_per_tick(), 0.0),
			"in pausa il passo non avanza")
	people.runner = null
	assert_true(is_equal_approx(people.seconds_per_tick(), 1.0),
			"senza runner (prove di disegno) vale 1x")
	people.free()
	runner.free()

func test_the_figure_is_drawn_mid_step_and_arrives_at_high_speed() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var walk: Dictionary = _walker_and_step(runner)
	assert_false(walk.is_empty(), "dopo qualche tick qualcuno fa un passo")
	if walk.is_empty():
		people.free()
		runner.free()
		return
	var mover: int = int(walk["id"])
	var start: Vector2 = Vector2(walk["start"])
	var goal: Vector2 = Vector2(walk["goal"])
	runner.set_speed(1)
	people.update_people(0.25)
	var shown: Vector2 = people.shown_cell(mover)
	assert_true(shown.distance_to(start) > 0.0, "a un quarto di passo è partita")
	assert_true(shown.distance_to(goal) > 0.0, "ma non è ancora arrivata")
	assert_true(is_equal_approx(shown.distance_to(start) + shown.distance_to(goal),
			start.distance_to(goal)), "e sta sulla linea fra le due caselle (%.2f)"
					% shown.distance_to(start))
	# A 1000x la figura va dritta sulla casella e ci arriva in un fotogramma.
	runner.set_speed(1000)
	people.update_people(FRAME_SECONDS)
	assert_true(people.shown_cell(mover).distance_to(goal) < 0.01,
			"a 1000x arriva sulla casella in un fotogramma")
	people.free()
	runner.free()

func test_in_pause_the_figure_stops_where_it_is() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var walk: Dictionary = _walker_and_step(runner)
	assert_false(walk.is_empty(), "dopo qualche tick qualcuno fa un passo")
	if walk.is_empty():
		people.free()
		runner.free()
		return
	var mover: int = int(walk["id"])
	runner.set_speed(1)
	people.update_people(0.25)
	var mid: Vector2 = people.shown_cell(mover)
	runner.set_speed(SimulationRunner.SPEED_PAUSED)
	for _step: int in range(10):
		people.update_people(0.1)
	assert_true(people.shown_cell(mover).is_equal_approx(mid),
			"col mondo in pausa la figura resta dove si vede")
	runner.set_speed(1)
	people.update_people(0.25)
	assert_true(people.shown_cell(mover).distance_to(mid) > 0.0,
			"alla ripresa riparte da lì")
	assert_true(people.shown_cell(mover).distance_to(Vector2(walk["goal"]))
			< mid.distance_to(Vector2(walk["goal"])), "e va avanti, non indietro")
	people.free()
	runner.free()

func test_a_teleport_is_drawn_instantly() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var id: int = runner.life.alive_ids()[0]
	var far_x: int = int(runner.life.population.pos_x[id]) + 6
	var far_y: int = int(runner.life.population.pos_y[id]) + 6
	runner.life.population.pos_x[id] = far_x
	runner.life.population.pos_y[id] = far_y
	people.update_people(0.016)
	assert_true(people.shown_cell(id).is_equal_approx(Vector2(far_x, far_y)),
			"un teletrasporto si vede subito, senza scivolare attraverso le case")
	people.free()
	runner.free()

func test_who_goes_indoors_disappears_at_the_door_and_comes_back_there() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var walk: Dictionary = _walker_and_step(runner)
	assert_false(walk.is_empty(), "dopo qualche tick qualcuno fa un passo")
	if walk.is_empty():
		people.free()
		runner.free()
		return
	var mover: int = int(walk["id"])
	var alive: int = runner.life.alive_count()
	runner.set_speed(1)
	people.update_people(0.25)
	# Arrivata alla porta va dentro: la si vede ancora finché cammina, poi sparisce.
	runner.life.population.indoors[mover] = 1
	people.update_people(0.016)
	assert_eq(people.drawn_last_frame, alive, "chi sta arrivando alla porta si vede ancora")
	people.update_people(1.0)
	assert_eq(people.drawn_last_frame, alive - 1, "arrivata alla porta sparisce")
	var door: Vector2 = people.shown_cell(mover)
	# Esce: ricompare esattamente sulla porta, senza salti.
	runner.life.population.indoors[mover] = 0
	people.update_people(0.016)
	assert_eq(people.drawn_last_frame, alive, "uscita di casa si rivede")
	assert_true(people.shown_cell(mover).is_equal_approx(door),
			"e ricompare sulla porta dove era sparita")
	people.free()
	runner.free()

func test_the_tap_takes_the_person_where_you_see_them() -> void:
	var runner: SimulationRunner = _runner()
	var people: PeopleRenderer = _people_of(runner)
	people.update_people(0.0)
	var walk: Dictionary = _walker_and_step(runner)
	assert_false(walk.is_empty(), "dopo qualche tick qualcuno fa un passo")
	if walk.is_empty():
		people.free()
		runner.free()
		return
	var mover: int = int(walk["id"])
	runner.set_speed(1)
	people.update_people(0.5)
	var drawn: Vector2 = people.shown_screen_position(mover)
	assert_true(drawn.distance_to(people.shown_screen_position(mover)) < 0.01,
			"il disegno sa dove sta la figura")
	assert_eq(people.person_near(drawn, 1.0), mover, "il dito prende la figura dove si vede")
	# Il capo è sopra i piedi: anche lì la figura si prende.
	var head: Vector2 = drawn + Vector2(0.0, PeopleRenderer.HEAD_CENTER_Y)
	assert_eq(people.person_near(head, 1.0), mover, "anche toccando la testa")
	# Il dito sulla casella d'arrivo, a metà passo, non trova la figura: non c'è
	# ancora.
	var goal_point: Vector2 = _cell(walk["goal"].x, walk["goal"].y,
			float(runner.terrain.map.get_height(walk["goal"].x, walk["goal"].y)))
	assert_ne(people.person_near(goal_point, 1.0), mover,
			"nella casella d'arrivo la figura non c'è ancora")
	# E la regola del tocco: prima la figura disegnata, poi la casella.
	var start_cell: Vector2i = Vector2i(walk["start"])
	assert_eq(TapTarget.pick_at_point(people, runner.life, drawn, 1.0, start_cell), mover,
			"il tocco prende la persona dove si vede, non dove arriverà")
	var elsewhere: Vector2i = Vector2i(-1, -1)
	for y: int in range(runner.terrain.map.size):
		for x: int in range(runner.terrain.map.size):
			if runner.life.nearest_person(x, y, TapTarget.PERSON_RADIUS) < 0:
				elsewhere = Vector2i(x, y)
				break
		if elsewhere.x >= 0:
			break
	assert_eq(TapTarget.pick_at_point(people, runner.life, Vector2(1.0e6, 1.0e6), 1.0,
			elsewhere), -1, "lontano da tutti vale la casella (e lì non c'è nessuno)")
	assert_eq(TapTarget.pick_at_point(null, runner.life, drawn, 1.0, start_cell),
			TapTarget.pick(runner.life, start_cell), "senza disegno vale la regola della casella")
	people.free()
	runner.free()

func test_the_camera_follows_softly() -> void:
	var camera: CameraController = CameraController.new()
	camera.position = Vector2.ZERO
	var target: Vector2 = Vector2(100.0, 0.0)
	camera.follow_point(target, FRAME_SECONDS, 0.0)
	assert_true(camera.position.x > 0.0, "la camera si muove verso la persona")
	assert_true(camera.position.x < target.x, "senza saltarci sopra")
	for _step: int in range(60):
		camera.follow_point(target, FRAME_SECONDS, 0.0)
	assert_true(camera.position.distance_to(target) < 1.0,
			"dopo un secondo la camera è arrivata (scarto %.3f)"
					% camera.position.distance_to(target))
	# Oltre mezzo schermo ci va dritta: è un teletrasporto, non un passo.
	camera.position = Vector2.ZERO
	camera.follow_point(Vector2(5000.0, 0.0), FRAME_SECONDS, 100.0)
	assert_true(camera.position.is_equal_approx(Vector2(5000.0, 0.0)),
			"da lontano la camera ci va subito")
	camera.position = Vector2.ZERO
	camera.follow_point(Vector2(10.0, 10.0), 0.0)
	assert_true(camera.position.is_equal_approx(Vector2(10.0, 10.0)),
			"senza tempo trascorso punta e basta (primo fotogramma)")
	camera.free()
