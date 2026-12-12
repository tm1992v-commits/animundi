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

## 4) «Elimina» chiede conferma: il secondo clic VERO uccide.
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

## 5) La stessa cosa su uno schermo da telefono (480×320): i poteri devono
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
