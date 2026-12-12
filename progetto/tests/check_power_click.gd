# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## Prova del **clic vero** del mouse (compito 5e, parte 1): apre la scena
## principale, manda un movimento, una pressione e un rilascio del tasto
## sinistro al punto in cui sta davvero un pulsante (`Viewport.push_input`),
## lasciando passare qualche fotogramma fra l'uno e l'altro, e controlla che il
## potere sia partito: la salute cambia, l'evento `divine_*` finisce nel
## registro, la riga in fondo racconta cosa è successo e sulla figurina si
## accende l'effetto.
##
## Da qui passa anche il **dito vero** (compito T1): `Input.parse_input_event`
## manda un `InputEventScreenTouch`/`InputEventScreenDrag` come quello di un
## telefono, Godot ne fabbrica il mouse emulato e lo consegna ai pulsanti. Serve
## a provare che un dito fermo su un pulsante è ancora un clic, che un
## trascinamento invece non fa scattare niente (né «Elimina», né una riga dei
## rapporti) e che lo stesso trascinamento fa scorrere la scheda.
##
## Perché non sta in `run_tests.gd`: i test di lì girano tutti dentro un solo
## fotogramma, mentre i pannelli hanno bisogno di qualche fotogramma per
## disporre i pulsanti (e il clic ha bisogno di un fotogramma fra pressione e
## rilascio, come un dito vero). Per questo è uno script a sé, con un ciclo di
## fotogrammi suo.
##
## Come si lancia (dalla cartella `progetto`):
##   nice $GODOT --path . -s res://tests/check_power_click.gd
##   nice $GODOT --headless --path . -s res://tests/check_power_click.gd
## Il secondo funziona perché lo script porta da sé la finestra a 1280×720
## (`root.size`): in `--headless` la finestra nasce 64×64 e nessun pulsante
## cadrebbe al posto giusto. Esce con 0 solo se tutti i controlli passano.

## Misura della finestra delle prove e misura «da telefono» per l'ultima.
const WINDOW_SIZE: Vector2i = Vector2i(1280, 720)
const SMALL_WINDOW_SIZE: Vector2i = Vector2i(480, 320)
## Fotogrammi di attesa dopo l'apertura della scena (la disposizione dei pannelli
## arriva al primo o al secondo fotogramma) e fra pressione e rilascio.
const SETTLE_FRAMES: int = 20
const FRAMES_BETWEEN: int = 2
## Fotogrammi in cui il pulsante deve stare fermo prima del clic, e attesa
## massima perché si fermi.
const STEADY_FRAMES: int = 3
const STEADY_MAX_FRAMES: int = 240
## Quanti fotogrammi si aspetta che il mondo a 10x consumi il comando.
const RUN_FRAMES: int = 90
## Tolleranza sul confronto della salute: nel tick che esegue il comando la
## salute cala anche per la sua regola di ogni tick.
const PERSON_EPSILON: float = 0.02
## Quanto si trascina nelle prove del dito, in quanti passi (come un dito vero) e
## quanto è piccolo un «movimento piccolo» che deve restare un clic.
const DRAG_PIXELS: float = 40.0
const DRAG_STEPS: int = 8
const SMALL_MOVE: float = 5.0
## Di quanto ci si può discostare fra lo scorrimento atteso e quello ottenuto.
const SCROLL_TOLERANCE: int = 2
## Fotogrammi di attesa dopo che il dito si è alzato: il pulsante decide lì.
const TOUCH_SETTLE_FRAMES: int = 3
## Punto a pochi pixel dal bordo alto del pulsante: è lì che il dito di chi
## scorre si posa spesso, e con un trascinamento di `DRAG_PIXELS` il puntatore
## resta **dentro** il pulsante (è il caso in cui Godot da solo fa scattare il
## clic).
const TOP_INSET: float = 3.0
## Di quanti giorni si fa vivere il mondo per volta, e al massimo quanti, per
## trovare una persona con un rapporto da mostrare in scheda.
const RELATION_STEP_DAYS: int = 30
const RELATION_MAX_DAYS: int = 150

var _failures: int = 0
var _checks: int = 0
var _main: Node = null
var _hud: HUD = null
var _runner: SimulationRunner = null

func _init() -> void:
	_go.call_deferred()

func _frames(count: int) -> void:
	for _step: int in range(count):
		await process_frame

## Un controllo con la sua riga di esito.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS %s" % label)
		return
	_failures += 1
	print("FAIL %s" % label)

## Il primo pulsante **visibile** con quel testo, cercato in tutto l'albero.
func _find_button(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		var button: Button = child as Button
		if button != null and button.text == text and button.is_visible_in_tree():
			return button
		var deeper: Button = _find_button(child, text)
		if deeper != null:
			return deeper
	return null

## Aspetta che il pulsante stia **fermo** per qualche fotogramma: con la
## finestra vera la scheda si aggiorna mentre il mondo gira e il contenuto può
## spostarsi di qualche pixel. Un giocatore vero clicca un pulsante che vede
## fermo, non uno che si sta spostando.
func _wait_steady(control: Control, frames: int = STEADY_FRAMES) -> void:
	if not is_instance_valid(control):
		return
	var last: Rect2 = control.get_global_rect()
	var same: int = 0
	for _step: int in range(STEADY_MAX_FRAMES):
		await process_frame
		if not is_instance_valid(control):
			return
		var now: Rect2 = control.get_global_rect()
		if now == last:
			same += 1
			if same >= frames:
				return
		else:
			same = 0
			last = now

## Manda movimento, pressione e rilascio sul centro di `control`, come farebbe
## un mouse: prima aspetta che il pulsante stia fermo, poi porta il puntatore
## sul pulsante, preme, riporta il puntatore (il pulsante può essersi spostato
## di un pixel mentre la scheda si aggiornava) e rilascia. Vero se il pulsante
## ha ricevuto **sia** la pressione sia il rilascio e ha emesso `pressed`.
func _click(control: Control) -> bool:
	await _wait_steady(control)
	if not is_instance_valid(control):
		print("  il pulsante non esiste più")
		return false
	var fired: Array[int] = [0]
	var probe: Callable = func() -> void: fired[0] += 1
	(control as BaseButton).pressed.connect(probe)
	var ok: bool = await _press_and_release(control, fired)
	(control as BaseButton).pressed.disconnect(probe)
	if not ok and is_instance_valid(control):
		# Un secondo tentativo, come farebbe chi riprova a cliccare.
		print("  secondo tentativo")
		await _wait_steady(control)
		var again: Array[int] = [0]
		var probe2: Callable = func() -> void: again[0] += 1
		(control as BaseButton).pressed.connect(probe2)
		ok = await _press_and_release(control, again)
		(control as BaseButton).pressed.disconnect(probe2)
	return ok

## Un clic completo; `fired[0]` conta i `pressed` emessi.
func _press_and_release(control: Control, fired: Array[int]) -> bool:
	var at: Vector2 = control.get_global_rect().get_center()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	await _frames(1)
	var hovered: Control = root.gui_get_hovered_control()
	if hovered != control:
		print("  il puntatore in %s trova %s invece di %s" % [str(at), str(hovered),
				str(control)])
		return false
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	root.push_input(press)
	await _frames(1)
	if not _is_pressed(control):
		print("  la pressione non è arrivata sul pulsante in %s" % str(at))
		return false
	# Il puntatore torna sul pulsante dove sta adesso: se la scheda si è
	# aggiornata fra pressione e rilascio, il clic resta sul pulsante.
	var now_at: Vector2 = control.get_global_rect().get_center()
	var follow: InputEventMouseMotion = InputEventMouseMotion.new()
	follow.position = now_at
	follow.global_position = now_at
	root.push_input(follow)
	await _frames(FRAMES_BETWEEN)
	if not _is_pressed(control):
		print("  la pressione è caduta prima del rilascio (pulsante spostato?)")
		return false
	var release: InputEventMouseButton = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = now_at
	release.global_position = now_at
	root.push_input(release)
	await _frames(FRAMES_BETWEEN)
	if fired[0] < 1:
		print("  il rilascio non ha fatto scattare «pressed» (in %s)" % str(now_at))
		return false
	return true

## Vero se il controllo è un pulsante premuto in questo momento.
func _is_pressed(control: Control) -> bool:
	var button: Button = control as Button
	return button != null and button.button_pressed

## Un dito che si posa in `from`, si sposta di `movement` in `steps` passi e si
## alza. Gli eventi sono quelli veri del telefono (`InputEventScreenTouch` e
## `InputEventScreenDrag`); `Input.parse_input_event` fa nascere da sé il mouse
## emulato che arriva ai pulsanti, come sul telefono vero. Restituisce quanti
## `pressed` ha emesso il pulsante.
func _touch_drag(control: Control, from: Vector2, movement: Vector2,
		steps: int = DRAG_STEPS) -> int:
	if not is_instance_valid(control):
		return 0
	var fired: Array[int] = [0]
	var probe: Callable = func() -> void: fired[0] += 1
	(control as BaseButton).pressed.connect(probe)
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = 0
	touch.position = from
	touch.pressed = true
	Input.parse_input_event(touch)
	await _frames(1)
	for step: int in range(1, steps + 1):
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = 0
		drag.position = from + movement * (float(step) / float(steps))
		drag.relative = movement / float(steps)
		Input.parse_input_event(drag)
		await _frames(1)
	var up: InputEventScreenTouch = InputEventScreenTouch.new()
	up.index = 0
	up.position = from + movement
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(TOUCH_SETTLE_FRAMES)
	if is_instance_valid(control):
		(control as BaseButton).pressed.disconnect(probe)
	return fired[0]

## Lo stesso gesto con il mouse (`Viewport.push_input`).
func _mouse_drag(control: Control, from: Vector2, movement: Vector2,
		steps: int = DRAG_STEPS) -> int:
	if not is_instance_valid(control):
		return 0
	var fired: Array[int] = [0]
	var probe: Callable = func() -> void: fired[0] += 1
	(control as BaseButton).pressed.connect(probe)
	var hover: InputEventMouseMotion = InputEventMouseMotion.new()
	hover.position = from
	hover.global_position = from
	root.push_input(hover)
	await _frames(1)
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	root.push_input(press)
	await _frames(1)
	for step: int in range(1, steps + 1):
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = from + movement * (float(step) / float(steps))
		motion.global_position = motion.position
		motion.relative = movement / float(steps)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
		await _frames(1)
	var release: InputEventMouseButton = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = from + movement
	release.global_position = release.position
	root.push_input(release)
	await _frames(TOUCH_SETTLE_FRAMES)
	if is_instance_valid(control):
		(control as BaseButton).pressed.disconnect(probe)
	return fired[0]

## Il punto in cui il dito si posa: pochi pixel sotto il bordo alto del pulsante.
func _top_point(control: Control) -> Vector2:
	var rect: Rect2 = control.get_global_rect()
	return Vector2(rect.get_center().x, rect.position.y + TOP_INSET)

## Il primo pulsante di una riga dei rapporti che si vede tutto dentro l'area che
## scorre, o null se non ce n'è.
func _relation_button() -> Button:
	var shown: Rect2 = _hud.card._scroll.get_global_rect()
	for row: Dictionary in _hud.card._relation_rows:
		var button: Button = row["button"] as Button
		if button.is_visible_in_tree() and shown.encloses(button.get_global_rect()):
			return button
	return null

## Apre la prima persona viva che ha almeno un rapporto e porta la sezione sotto
## gli occhi; -1 se non c'è. Il passo sociale fa nascere i rapporti dopo qualche
## settimana di mondo, quindi il mondo viene fatto vivere finché ce n'è uno (la
## ricerca guarda i dati, senza aprire una scheda per volta).
func _show_person_with_relations() -> int:
	var days: int = 0
	while days <= RELATION_MAX_DAYS:
		var candidate: int = _person_with_relations()
		if candidate >= 0:
			_hud.show_person(candidate)
			await _frames(3)
			var section: VBoxContainer = _hud.card._relations_section
			_hud.card._scroll.scroll_vertical = int(section.position.y)
			await _frames(2)
			if _relation_button() != null:
				return candidate
		_runner.world.run(RELATION_STEP_DAYS * WorldClock.TICKS_PER_DAY)
		days += RELATION_STEP_DAYS
		await _frames(1)
	return -1

## La prima persona viva che la scheda mostrerebbe con almeno un rapporto.
func _person_with_relations() -> int:
	for candidate: int in _runner.life.alive_ids():
		if not UIText.relation_rows(_runner.world, _runner.life, candidate).is_empty():
			return candidate
	return -1

## Prima persona viva vicino alla piazza del villaggio.
func _nearest_person() -> int:
	var info: Dictionary = _runner.life.village_info()
	return _runner.life.nearest_person(int(info.get("plaza_x", -1)),
			int(info.get("plaza_y", -1)), 64)

func _health(id: int) -> float:
	return float(_runner.life.person_info(id).get("health", 0.0))

## Vero se nel registro c'è un evento di quel tipo dopo `since`.
func _has_event(type_name: String, since: int) -> bool:
	for event: Dictionary in _runner.world.events.since_id(since):
		if str(event.get("type", "")) == type_name:
			return true
	return false

func _go() -> void:
	root.size = WINDOW_SIZE
	await _frames(1)
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	await _frames(SETTLE_FRAMES)
	_hud = _main.hud
	_runner = _main.runner
	print("finestra %s, interfaccia %s" % [str(root.size),
			"compatta" if _hud.compact else "normale"])
	await _simple_button()
	await _power_in_pause()
	await _power_at_ten_times()
	await _drag_on_buttons()
	await _kill_with_two_clicks()
	await _small_screen()
	print("RISULTATO: %d controlli, %d falliti" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

## 1) Il metodo del clic funziona: «Cronaca» apre la cronaca.
func _simple_button() -> void:
	var cronaca: Button = _find_button(_hud, tr("hud_chronicle"))
	_check(cronaca != null, "il pulsante «Cronaca» è nella barra")
	if cronaca == null:
		return
	var arrived: bool = await _click(cronaca)
	_check(arrived, "il clic arriva su «Cronaca»")
	_check(_hud.is_chronicle_open(), "il clic VERO su «Cronaca» apre la cronaca")
	_hud.close_panels()
	await _frames(3)

## 2) «Ferisci» nella scheda aperta, col mondo in pausa.
func _power_in_pause() -> void:
	_runner.set_speed(SimulationRunner.SPEED_PAUSED)
	var id: int = _nearest_person()
	_check(id >= 0, "c'è una persona viva vicino alla piazza")
	if id < 0:
		return
	_hud.show_person(id)
	await _frames(5)
	_check(_hud.is_person_open(), "la scheda della persona è aperta")
	var ferisci: Button = _find_button(_hud.card, tr("power_harm"))
	_check(ferisci != null, "il pulsante «Ferisci» è nella scheda")
	_check_powers_inside_card()
	if ferisci == null:
		return
	var before: float = _health(id)
	var tick: int = _runner.world.clock.tick
	var events: int = _runner.world.events.last_id()
	var arrived: bool = await _click(ferisci)
	_check(arrived, "il clic arriva su «Ferisci» col mondo in pausa")
	_check(absf(_health(id) - (before - PersonCard.HARM_AMOUNT)) < PERSON_EPSILON,
			"la salute scende da %.3f a %.3f" % [before, _health(id)])
	_check(_runner.world.clock.tick == tick + 1,
			"col mondo fermo è bastato un tick solo (%d)" % _runner.world.clock.tick)
	_check(_has_event(LifeSystem.EVENT_DIVINE_HARM, events),
			"l'intervento finisce nel registro del mondo")
	_check(_hud.is_toast_visible(), "la riga in fondo racconta cosa è successo")
	_check(_hud.toast_text().contains(UIText.person_name(_runner.life, id)),
			"la riga dice di chi si tratta: «%s»" % _hud.toast_text())
	await _frames(3)
	_check(_main.people.effect_snapshot().size() >= 1,
			"sulla figurina si accende l'effetto della ferita")
	await _frames(FRAMES_BETWEEN)

## 3) «Guarisci» col mondo a 10x.
func _power_at_ten_times() -> void:
	var id: int = _hud.open_person_id()
	_runner.set_speed(10)
	var events: int = _runner.world.events.last_id()
	var guarisci: Button = _find_button(_hud.card, tr("power_heal"))
	_check(guarisci != null, "il pulsante «Guarisci» è nella scheda")
	if guarisci == null:
		return
	var arrived: bool = await _click(guarisci)
	_check(arrived, "il clic arriva su «Guarisci» col mondo a 10x")
	for _step: int in range(RUN_FRAMES):
		if _health(id) > 0.9:
			break
		await _frames(1)
	_check(_health(id) > 0.9, "la guarigione arriva col mondo in corsa (salute %.2f)"
			% _health(id))
	_check(_has_event(LifeSystem.EVENT_DIVINE_HEAL, events),
			"anche la guarigione finisce nel registro")
	_check(_hud.is_toast_visible(), "la riga racconta anche la guarigione")
	_runner.set_speed(SimulationRunner.SPEED_PAUSED)
	await _frames(3)

## 4) Un dito che scorre non clicca (compito T1): il tocco fermo su «Guarisci»
## resta un clic, il trascinamento da «Elimina», da una riga dei rapporti o col
## mouse annulla la pressione, e lo stesso trascinamento fa scorrere la scheda.
func _drag_on_buttons() -> void:
	var id: int = _hud.open_person_id()
	_check(id >= 0, "la scheda di una persona è aperta per le prove del dito")
	if id < 0:
		return
	var card: PersonCard = _hud.card
	var events: int = _runner.world.events.last_id()
	var guarisci: Button = _find_button(card, tr("power_heal"))
	_check(guarisci != null, "il pulsante «Guarisci» è nella scheda")
	if guarisci == null:
		return
	var fired: int = await _touch_drag(guarisci, guarisci.get_global_rect().get_center(),
			Vector2.ZERO, 1)
	_check(fired == 1, "il tocco fermo su «Guarisci» fa scattare il pulsante")
	_check(_has_event(LifeSystem.EVENT_DIVINE_HEAL, events), "e il comando del potere parte")
	await _frames(FRAMES_BETWEEN)

	# «Elimina»: il dito si posa sulla parte alta del pulsante, scorre di 40 px in
	# basso e si alza. Il puntatore resta dentro il pulsante: è il caso in cui
	# Godot da solo fa partire comunque il comando.
	var scroll: ScrollContainer = card._scroll
	scroll.scroll_vertical = 200
	await _frames(2)
	var scroll_before: int = scroll.scroll_vertical
	_check(scroll_before >= 100, "la scheda è scesa di %d px, così può ancora scorrere"
			% scroll_before)
	var elimina: Button = _find_button(card, tr("power_kill"))
	_check(elimina != null, "il pulsante «Elimina» è nella scheda")
	if elimina == null:
		return
	var from: Vector2 = _top_point(elimina)
	_check(elimina.get_global_rect().has_point(from),
			"il dito si posa su «Elimina» in %s" % str(from))
	var kills: int = _runner.world.events.last_id()
	fired = await _touch_drag(elimina, from, Vector2(0.0, DRAG_PIXELS))
	_check(fired == 0, "trascinando da «Elimina» il pulsante non scatta")
	_check(not card.is_waiting_for_kill_confirmation(),
			"e la scheda non chiede la conferma di eliminare")
	_check(not _has_event(LifeSystem.EVENT_DIVINE_KILL, kills), "e nessuna eliminazione parte")
	var scroll_after: int = scroll.scroll_vertical
	_check(absi(scroll_before - scroll_after - int(DRAG_PIXELS)) <= SCROLL_TOLERANCE,
			"lo stesso trascinamento fa scorrere la scheda: %d → %d (atteso %d)"
					% [scroll_before, scroll_after, scroll_before - int(DRAG_PIXELS)])
	await _frames(FRAMES_BETWEEN)

	# Un movimento piccolo (5 px) è ancora un clic.
	_hud.show_person(id)
	await _frames(3)
	card = _hud.card
	card._scroll.scroll_vertical = 0
	await _frames(2)
	guarisci = _find_button(card, tr("power_heal"))
	_check(guarisci != null, "«Guarisci» è ancora nella scheda")
	if guarisci != null:
		events = _runner.world.events.last_id()
		fired = await _touch_drag(guarisci, guarisci.get_global_rect().get_center(),
				Vector2(0.0, SMALL_MOVE), 1)
		_check(fired == 1, "5 px di movimento sono ancora un clic")
		_check(_has_event(LifeSystem.EVENT_DIVINE_HEAL, events), "e il comando parte lo stesso")
	await _frames(FRAMES_BETWEEN)

	# La stessa cosa col mouse.
	scroll.scroll_vertical = 200
	await _frames(2)
	scroll_before = scroll.scroll_vertical
	elimina = _find_button(card, tr("power_kill"))
	_check(elimina != null, "«Elimina» è ancora nella scheda")
	if elimina != null:
		kills = _runner.world.events.last_id()
		fired = await _mouse_drag(elimina, _top_point(elimina), Vector2(0.0, DRAG_PIXELS))
		_check(fired == 0, "col mouse, trascinando da «Elimina» il pulsante non scatta")
		_check(not card.is_waiting_for_kill_confirmation(),
				"e nemmeno col mouse la scheda chiede la conferma")
		_check(not _has_event(LifeSystem.EVENT_DIVINE_KILL, kills),
				"e nessuna eliminazione parte col mouse")
		scroll_after = scroll.scroll_vertical
		_check(absi(scroll_before - scroll_after - int(DRAG_PIXELS)) <= SCROLL_TOLERANCE,
				"e col mouse la scheda scorre: %d → %d (atteso %d)"
						% [scroll_before, scroll_after, scroll_before - int(DRAG_PIXELS)])
	await _frames(FRAMES_BETWEEN)

	# Una riga dei rapporti: trascinare non deve cambiare la persona della scheda.
	var with_relations: int = await _show_person_with_relations()
	_check(with_relations >= 0, "c'è una persona con un rapporto da mostrare")
	var relation: Button = _relation_button()
	if with_relations >= 0 and relation != null:
		fired = await _touch_drag(relation, _top_point(relation), Vector2(0.0, DRAG_PIXELS))
		_check(fired == 0, "trascinando da una riga dei rapporti il pulsante non scatta")
		_check(_hud.open_person_id() == with_relations,
				"e la scheda resta sulla stessa persona (%d)" % with_relations)
		if relation != null:
			# Il tocco fermo sulla stessa riga, invece, apre davvero quella persona.
			var other: int = -1
			for index: int in range(_hud.card._relation_rows.size()):
				if (_hud.card._relation_rows[index]["button"] as Button) == relation:
					other = int(_hud.card._relation_ids[index])
			fired = await _touch_drag(relation, relation.get_global_rect().get_center(),
					Vector2.ZERO, 1)
			_check(fired == 1, "il tocco fermo su una riga dei rapporti la fa scattare")
			_check(other >= 0 and _hud.open_person_id() == other,
					"e apre la scheda dell'altro (%d → %d)" % [with_relations, other])
	await _frames(FRAMES_BETWEEN)

	# La scheda torna su una persona viva, per i clic veri che vengono dopo.
	var back: int = _nearest_person()
	_check(back >= 0, "dopo il giro del mondo c'è ancora una persona viva")
	if back >= 0:
		_hud.show_person(back)
		await _frames(3)
	_hud.card._scroll.scroll_vertical = 0
	await _frames(3)

## 5) «Elimina» chiede conferma: il secondo clic VERO uccide.
func _kill_with_two_clicks() -> void:
	var id: int = _hud.open_person_id()
	var events: int = _runner.world.events.last_id()
	var elimina: Button = _find_button(_hud.card, tr("power_kill"))
	_check(elimina != null, "il pulsante «Elimina» è nella scheda")
	if elimina == null:
		return
	var arrived: bool = await _click(elimina)
	_check(arrived, "il clic arriva su «Elimina»")
	_check(_hud.card.is_waiting_for_kill_confirmation(), "la scheda chiede conferma")
	var conferma: Button = _find_button(_hud.card, tr("power_kill_yes"))
	_check(conferma != null, "il pulsante di conferma è nella scheda")
	if conferma == null:
		return
	arrived = await _click(conferma)
	_check(arrived, "il clic arriva sulla conferma")
	_check(not bool(_runner.life.person_info(id).get("alive", true)),
			"la persona è stata eliminata")
	_check(_has_event(LifeSystem.EVENT_DIVINE_KILL, events),
			"l'eliminazione finisce nel registro")
	await _frames(3)
	_check(_main.people.effect_snapshot().size() >= 1,
			"la figurina eliminata sfuma (effetto acceso)")
	_check(_hud.is_toast_visible(), "la riga dice chi è stato eliminato")

## Vero se tutti i pulsanti della fila dei poteri stanno **dentro** la scheda:
## a 480×320 una fila troppo larga uscirebbe dal pannello (e chi gioca non
## vedrebbe il quarto potere).
func _check_powers_inside_card() -> void:
	var card_rect: Rect2 = _hud.card.get_global_rect()
	var row: HBoxContainer = _hud.card._powers_row
	var inside: bool = true
	var shown: PackedStringArray = PackedStringArray()
	for child: Node in row.get_children():
		var button: Button = child as Button
		if button == null:
			continue
		var rect: Rect2 = button.get_global_rect()
		shown.append("«%s» %s" % [button.text, str(rect)])
		if not card_rect.encloses(rect):
			inside = false
	_check(inside, "i poteri stanno dentro la scheda a %s: scheda %s · %s"
			% [str(root.size), str(card_rect), " · ".join(shown)])

## 6) La stessa cosa su uno schermo da telefono (480×320): i poteri devono
## restare cliccabili anche lì.
func _small_screen() -> void:
	root.size = SMALL_WINDOW_SIZE
	await _frames(SETTLE_FRAMES)
	_check(_hud.compact, "a 480×320 l'interfaccia è quella compatta")
	var id: int = _nearest_person()
	if id < 0:
		return
	_hud.show_person(id)
	await _frames(5)
	# «Fai rubare» è il quarto potere: deve stare dentro la scheda, senza
	# scorrere, come gli altri tre (il tocco lo deve trovare dove si vede).
	var ruba: Button = _find_button(_hud.card, tr("power_steal"))
	_check(ruba != null, "a 480×320 «Fai rubare» è nella scheda")
	_check_powers_inside_card()
	var ferisci: Button = _find_button(_hud.card, tr("power_harm"))
	_check(ferisci != null, "a 480×320 «Ferisci» è nella scheda")
	if ferisci == null:
		return
	var before: float = _health(id)
	var arrived: bool = await _click(ferisci)
	_check(arrived, "a 480×320 il clic arriva su «Ferisci»")
	_check(_health(id) < before, "a 480×320 il potere va a segno (salute %.2f → %.2f)"
			% [before, _health(id)])
	# Anche la conferma di «Elimina» deve stare dentro lo schermo piccolo.
	var elimina: Button = _find_button(_hud.card, tr("power_kill"))
	_check(elimina != null, "a 480×320 «Elimina» è nella scheda")
	if elimina == null:
		return
	arrived = await _click(elimina)
	_check(arrived, "a 480×320 il clic arriva su «Elimina»")
	var conferma: Button = _find_button(_hud.card, tr("power_kill_yes"))
	_check(conferma != null, "a 480×320 la conferma è nella scheda")
	if conferma == null:
		return
	arrived = await _click(conferma)
	_check(arrived, "a 480×320 il clic arriva sulla conferma")
	_check(not bool(_runner.life.person_info(id).get("alive", true)),
			"a 480×320 l'eliminazione va a segno")
