# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test della regola «un dito che scorre non clicca» (compito T1).
##
## La regola sta nel componente base dei pulsanti (`ui/ui_panel.gd`) ed è fatta di
## due pezzi: `PressGesture`, che è logica pura (dove è cominciata la pressione,
## quando diventa un trascinamento, di quanto far scorrere) e `ButtonPressGuard`,
## il nodo che la applica a tutti i pulsanti di un pannello. Qui si provano le due
## cose senza finestra: la soglia presa da `TouchGestures` (mai un numero nuovo),
## il gesto, il `ScrollContainer` da far scorrere e il fatto che **ogni** pulsante
## della scheda sia sorvegliato.
##
## Gli eventi veri (tocco e mouse mandati alla finestra nella scena della scheda)
## stanno in `tests/check_power_click.gd`, che ha un ciclo di fotogrammi: la suite
## gira dentro `run_tests.gd`, dove la finestra non è ancora dentro l'albero di
## scena e `Viewport.push_input` risponde «!is_inside_tree» (provato), quindi lì
## nessun evento può arrivare a un pulsante.

const WORLD_SEED: int = 12345
## Scala dell'interfaccia di un telefono (lato corto 1080) e di una finestra
## minuscola, per la soglia.
const PHONE_SCALE: float = 1.6

## Un mondo pronto, con il villaggio già fondato.
func _runner(seed_value: int) -> SimulationRunner:
	var runner: SimulationRunner = SimulationRunner.new()
	runner.new_world(seed_value)
	return runner

## Una scheda aperta sulla prima persona viva, pronta da leggere.
func _card(runner: SimulationRunner) -> PersonCard:
	var card: PersonCard = PersonCard.new()
	card.build()
	card.setup(runner.world, runner.life)
	var ids: PackedInt32Array = runner.life.alive_ids()
	card.set_person(ids[0] if not ids.is_empty() else -1)
	return card

## Tutti i pulsanti dentro un nodo.
func _buttons_of(root: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in root.get_children():
		var button: Button = child as Button
		if button != null:
			found.append(button)
		found.append_array(_buttons_of(child))
	return found

## Vero se `guard` ascolta gli eventi di `button`.
func _watched_by(button: Button, guard: UIPanel.ButtonPressGuard) -> bool:
	for connection: Dictionary in button.gui_input.get_connections():
		var listener: Callable = connection["callable"] as Callable
		if listener.get_object() == guard:
			return true
	return false

func test_a_still_press_stays_a_click() -> void:
	var gesture: UIPanel.PressGesture = UIPanel.PressGesture.new(Vector2(100.0, 100.0),
			TouchGestures.TAP_MAX_DISTANCE)
	assert_eq(gesture.move(Vector2(100.0, 100.0)), Vector2.ZERO,
			"un dito che non si muove non sposta niente")
	assert_false(gesture.dragging, "e la pressione resta un clic")
	assert_eq(gesture.move(Vector2(103.0, 104.0)), Vector2.ZERO,
			"5 px di movimento sono ancora un tocco")
	assert_false(gesture.dragging, "sotto la soglia il pulsante resta da premere")

func test_over_the_threshold_the_press_is_cancelled() -> void:
	# 40 px in basso, in otto passi da 5 px come li manda un dito vero.
	var gesture: UIPanel.PressGesture = UIPanel.PressGesture.new(Vector2(200.0, 300.0),
			TouchGestures.TAP_MAX_DISTANCE)
	var scrolled: Vector2 = Vector2.ZERO
	for step: int in range(1, 9):
		var movement: Vector2 = gesture.move(Vector2(200.0, 300.0 + 5.0 * float(step)))
		if step < 3:
			assert_eq(movement, Vector2.ZERO, "il passo %d è ancora dentro la soglia" % step)
			assert_false(gesture.dragging, "il passo %d non è un trascinamento" % step)
		scrolled += movement
	assert_true(gesture.dragging, "oltre la soglia la pressione è annullata")
	assert_eq(scrolled, Vector2(0.0, 40.0),
			"lo scorrimento è tutto il movimento del dito, non solo i passi dopo la soglia")

func test_the_threshold_is_the_one_of_the_map() -> void:
	# La soglia non è un numero nuovo: è quella di `TouchGestures`, con la stessa
	# regola della scala (mai sotto quella nominale).
	assert_eq(UIPanel.tap_distance_for(1.0), TouchGestures.TAP_MAX_DISTANCE,
			"a scala 1.0 la soglia è quella della mappa")
	for scale_value: float in [0.2, 1.0, 1.25, 1.6]:
		var rule: TouchGestures = TouchGestures.new()
		rule.ui_scale = scale_value
		assert_eq(UIPanel.tap_distance_for(scale_value), rule.tap_distance(),
				"a scala %.2f la soglia è quella di TouchGestures" % scale_value)
	assert_eq(UIPanel.tap_distance_for(0.2), TouchGestures.TAP_MAX_DISTANCE,
			"la soglia non scende mai sotto quella nominale")
	var card: PersonCard = PersonCard.new()
	card.ui_scale = PHONE_SCALE
	assert_eq(card.tap_distance(), TouchGestures.TAP_MAX_DISTANCE * PHONE_SCALE,
			"la scheda usa la soglia della sua scala")
	card.free()

func test_the_guard_scrolls_the_container_it_is_inside() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	var body: VBoxContainer = VBoxContainer.new()
	scroll.add_child(body)
	var button: Button = Button.new()
	body.add_child(button)
	var row: HBoxContainer = HBoxContainer.new()
	var nested: Button = Button.new()
	body.add_child(row)
	row.add_child(nested)
	assert_eq(UIPanel.ButtonPressGuard.scroll_container_of(button), scroll,
			"il contenitore che scorre si trova salendo dal pulsante")
	assert_eq(UIPanel.ButtonPressGuard.scroll_container_of(nested), scroll,
			"anche da un pulsante dentro una riga")
	assert_eq(UIPanel.ButtonPressGuard.scroll_container_of(scroll), null,
			"il contenitore stesso non ne ha un altro sopra di sé")
	scroll.free()

func test_every_button_of_the_card_is_guarded() -> void:
	var runner: SimulationRunner = _runner(WORLD_SEED)
	var card: PersonCard = _card(runner)
	assert_true(card.person_id >= 0, "c'è una persona viva da mostrare")
	var guard: UIPanel.ButtonPressGuard = card.press_guard()
	assert_true(guard != null, "la scheda ha il suo sorvegliante")
	assert_eq(card.get_node_or_null(UIPanel.PRESS_GUARD_NAME), guard,
			"il sorvegliante è un figlio della scheda")
	assert_eq(card.press_guard(), guard, "chi lo chiede due volte trova sempre quello")
	var buttons: Array[Button] = _buttons_of(card)
	assert_true(buttons.size() >= 5, "la scheda ha i suoi pulsanti (ne ho trovati %d)"
			% buttons.size())
	for button: Button in buttons:
		assert_true(_watched_by(button, guard), "il pulsante «%s» è sorvegliato" % button.text)
	card.free()
	runner.free()
