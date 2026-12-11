# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase
## Test di tocco e schermi diversi: gesti del dito (spostamento, zoom, tocco),
## scala dell'interfaccia, modalità compatta, inquadratura della terraferma a
## qualunque misura di finestra e pannelli che restano dentro lo schermo.
##
## La logica dei gesti e la scala sono pure, quindi si provano senza finestra:
## nessuno di questi test deve aprire niente.

const WORLD_SEED: int = 12345
## Un tocco è «breve» sotto i 300 ms: qui si usa un tempo comodo.
const TAP_TIME_MS: float = 100.0
## Misure di finestra che il gioco deve gestire (le stesse delle prove).
const SCREEN_SIZES: Array[Vector2] = [
	Vector2(480.0, 320.0),
	Vector2(800.0, 480.0),
	Vector2(1280.0, 720.0),
	Vector2(1920.0, 1080.0),
]

func _gestures() -> TouchGestures:
	return TouchGestures.new()

## Terreno generato dal seme, come nella scena vera.
func _terrain(seed_value: int) -> TerrainSystem:
	var world: World = World.new(seed_value)
	var terrain: TerrainSystem = TerrainSystem.new()
	world.add_system(terrain)
	terrain.generate(world)
	return terrain

func test_one_finger_drag_pans_by_the_movement() -> void:
	var gestures: TouchGestures = _gestures()
	assert_eq(gestures.begin(0, Vector2(100.0, 100.0), 0.0).kind,
			TouchGestures.Kind.NONE, "il dito che si posa non sposta niente")
	var gesture: TouchGestures.Gesture = gestures.move(0, Vector2(150.0, 130.0), TAP_TIME_MS)
	assert_eq(gesture.kind, TouchGestures.Kind.PAN, "un dito che trascina sposta la vista")
	assert_eq(gesture.pan, Vector2(50.0, 30.0), "lo spostamento è quello del dito")
	# Secondo movimento: si somma il solo movimento nuovo.
	assert_eq(gestures.move(0, Vector2(140.0, 140.0), TAP_TIME_MS * 2.0).pan,
			Vector2(-10.0, 10.0), "il secondo movimento vale solo il suo spostamento")
	# Un dito che si muove di poco non sposta niente (così un clic resta un clic).
	var still: TouchGestures = _gestures()
	still.begin(0, Vector2(100.0, 100.0), 0.0)
	assert_eq(still.move(0, Vector2(103.0, 104.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "sotto la soglia del tocco la mappa non si muove")

func test_pinch_apart_zooms_in_around_the_middle() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0)
	gestures.begin(1, Vector2(200.0, 100.0), 0.0)
	# La prima delle due dita si allontana: da 100 a 120 pixel di distanza.
	var gesture: TouchGestures.Gesture = gestures.move(0, Vector2(80.0, 100.0), TAP_TIME_MS)
	assert_eq(gesture.kind, TouchGestures.Kind.ZOOM, "due dita fanno zoom")
	assert_true(gesture.zoom > 1.0, "dita che si allontanano: zoom maggiore di 1 (%.3f)"
			% gesture.zoom)
	assert_true(absf(gesture.zoom - 1.2) < 0.0001, "rapporto fra le distanze (%.3f)"
			% gesture.zoom)
	assert_eq(gesture.pivot, Vector2(150.0, 100.0), "lo zoom gira attorno al punto medio")
	assert_eq(gesture.pan, Vector2(-10.0, 0.0), "il punto medio si è spostato con le dita")
	# Poi si allontana anche la seconda: il rapporto è sempre «adesso / prima».
	var second: TouchGestures.Gesture = gestures.move(1, Vector2(220.0, 100.0), TAP_TIME_MS * 2.0)
	assert_eq(second.kind, TouchGestures.Kind.ZOOM, "ancora zoom")
	assert_true(absf(second.zoom - 140.0 / 120.0) < 0.0001, "nuovo rapporto (%.3f)"
			% second.zoom)
	assert_eq(second.pivot, Vector2(140.0, 100.0), "il perno è il punto medio di prima")
	assert_eq(second.pan, Vector2(10.0, 0.0), "il punto medio torna al centro")
	# Dita che si avvicinano: lo zoom cala.
	var back: TouchGestures.Gesture = gestures.move(1, Vector2(100.0, 100.0), TAP_TIME_MS * 3.0)
	assert_eq(back.kind, TouchGestures.Kind.ZOOM, "anche avvicinarsi è zoom")
	assert_true(back.zoom < 1.0, "dita che si avvicinano: zoom minore di 1 (%.3f)" % back.zoom)

func test_short_tap_is_one_tap_only() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(200.0, 150.0), 0.0)
	assert_eq(gestures.move(0, Vector2(203.0, 152.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "un dito quasi fermo non sposta la vista")
	var tap: TouchGestures.Gesture = gestures.release(0, Vector2(203.0, 152.0), TAP_TIME_MS)
	assert_eq(tap.kind, TouchGestures.Kind.TAP, "tocco breve: si sceglie la casella")
	assert_eq(tap.point, Vector2(203.0, 152.0), "il tocco cade dove il dito si è alzato")
	assert_eq(gestures.release(0, Vector2(203.0, 152.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "un dito alzato una volta sola non tocca due volte")
	assert_eq(gestures.release(0, Vector2(203.0, 152.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "e nemmeno alla terza")
	assert_eq(gestures.finger_count(), 0, "non resta nessun dito premuto")

func test_short_tap_on_the_second_finger_alone() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0)
	gestures.release(0, Vector2(100.0, 100.0), TAP_TIME_MS)
	assert_eq(gestures.release(0, Vector2(100.0, 100.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "il tocco è già stato contato")

func test_long_drag_is_never_a_tap() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0)
	assert_eq(gestures.move(0, Vector2(300.0, 100.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.PAN, "un dito che va lontano trascina")
	var release: TouchGestures.Gesture = gestures.release(0, Vector2(300.0, 100.0),
			TAP_TIME_MS + 10.0)
	assert_eq(release.kind, TouchGestures.Kind.NONE, "chi ha trascinato non tocca")
	# Anche restando quasi fermo, un dito tenuto giù troppo a lungo non è un tocco.
	var slow: TouchGestures = _gestures()
	slow.begin(0, Vector2(50.0, 50.0), 0.0)
	var slow_release: TouchGestures.Gesture = slow.release(0, Vector2(51.0, 50.0),
			TouchGestures.TAP_MAX_MILLISECONDS + 1.0)
	assert_eq(slow_release.kind, TouchGestures.Kind.NONE, "un dito pigro non è un tocco")

func test_two_fingers_never_tap() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0)
	gestures.begin(1, Vector2(140.0, 100.0), 0.0)
	gestures.move(0, Vector2(90.0, 100.0), TAP_TIME_MS)
	assert_eq(gestures.release(1, Vector2(150.0, 100.0), TAP_TIME_MS * 2.0).kind,
			TouchGestures.Kind.NONE, "alzare un dito di due non sceglie niente")
	assert_eq(gestures.release(0, Vector2(90.0, 100.0), TAP_TIME_MS * 3.0).kind,
			TouchGestures.Kind.NONE, "e nemmeno alzare il secondo")
	# Finito il gesto a due dita, un tocco normale torna a funzionare.
	gestures.begin(0, Vector2(300.0, 200.0), 0.0)
	assert_eq(gestures.release(0, Vector2(300.0, 200.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.TAP, "dopo il gesto a due dita il tocco singolo vale ancora")

func test_two_fingers_to_one_does_not_jump() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0)
	gestures.begin(1, Vector2(200.0, 100.0), 0.0)
	gestures.move(0, Vector2(80.0, 100.0), TAP_TIME_MS)
	gestures.move(1, Vector2(220.0, 100.0), TAP_TIME_MS)
	# Si alza un dito: il passaggio a un dito non deve spostare la mappa.
	var release: TouchGestures.Gesture = gestures.release(1, Vector2(220.0, 100.0),
			TAP_TIME_MS * 2.0)
	assert_eq(release.kind, TouchGestures.Kind.NONE, "alzare un dito non sposta niente")
	assert_eq(release.pan, Vector2.ZERO, "nessuno spostamento nel passaggio 2 → 1")
	assert_eq(gestures.finger_count(), 1, "resta un dito")
	# Il dito rimasto riprende a trascinare dal punto in cui è, senza saltare.
	var move: TouchGestures.Gesture = gestures.move(0, Vector2(85.0, 105.0), TAP_TIME_MS * 2.0)
	assert_eq(move.kind, TouchGestures.Kind.PAN, "il dito rimasto trascina")
	assert_eq(move.pan, Vector2(5.0, 5.0), "solo il movimento nuovo, senza salti")

func test_immediate_pointer_drags_at_once() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(100.0, 100.0), 0.0, true)
	assert_eq(gestures.move(0, Vector2(102.0, 101.0), TAP_TIME_MS).pan, Vector2(2.0, 1.0),
			"il tasto destro/centrale sposta subito, sotto la soglia del tocco")
	assert_eq(gestures.release(0, Vector2(102.0, 101.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "chi trascina col destro non seleziona")

func test_cancelled_touch_selects_nothing() -> void:
	var gestures: TouchGestures = _gestures()
	gestures.begin(0, Vector2(10.0, 10.0), 0.0)
	gestures.cancel(0)
	assert_eq(gestures.finger_count(), 0, "il tocco annullato non lascia dita premute")
	assert_eq(gestures.release(0, Vector2(10.0, 10.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.NONE, "e non produce un tocco")
	gestures.begin(0, Vector2(10.0, 10.0), 0.0)
	assert_eq(gestures.release(0, Vector2(10.0, 10.0), TAP_TIME_MS).kind,
			TouchGestures.Kind.TAP, "dopo l'annullamento si ricomincia da capo")

func test_tap_distance_follows_the_ui_scale() -> void:
	var gestures: TouchGestures = _gestures()
	assert_eq(gestures.tap_distance(), TouchGestures.TAP_MAX_DISTANCE,
			"a scala 1.0 la soglia del tocco è quella nominale")
	gestures.ui_scale = 1.6
	assert_eq(gestures.tap_distance(), TouchGestures.TAP_MAX_DISTANCE * 1.6,
			"con l'interfaccia più grande la soglia cresce con lei")
	gestures.ui_scale = 0.2
	assert_eq(gestures.tap_distance(), TouchGestures.TAP_MAX_DISTANCE,
			"la soglia non scende mai sotto quella nominale")

func test_ui_scale_grows_with_the_short_side() -> void:
	assert_eq(UiScale.for_short_side(320.0), 1.0, "schermo tascabile: scala 1.0")
	assert_true(UiScale.for_short_side(320.0) >= 1.0, "la scala non scende mai sotto 1.0")
	assert_true(UiScale.for_short_side(100.0) >= 1.0, "nemmeno su una finestra minuscola")
	assert_true(is_equal_approx(UiScale.for_short_side(720.0), 1.25), "lato corto 720: 1.25")
	assert_true(is_equal_approx(UiScale.for_short_side(1080.0), 1.6), "lato corto 1080: 1.6")
	assert_eq(UiScale.for_short_side(4000.0), UiScale.MAX_SCALE,
			"oltre il massimo la scala resta ferma")
	var previous: float = 0.0
	var steps: int = 0
	for side: int in range(100, 2000, 10):
		var scale: float = UiScale.for_short_side(float(side))
		assert_true(scale >= UiScale.MIN_SCALE, "scala mai sotto il minimo (%d px)" % side)
		assert_true(scale <= UiScale.MAX_SCALE, "scala mai sopra il massimo (%d px)" % side)
		if scale < previous:
			steps += 1
		previous = scale
	assert_eq(steps, 0, "la scala non cala mai quando lo schermo cresce")
	# Il lato corto conta anche su un telefono in verticale.
	assert_eq(UiScale.for_window(Vector2(1080.0, 400.0)), UiScale.for_short_side(400.0),
			"conta il lato corto, non la larghezza")

func test_compact_mode_under_800_pixels() -> void:
	assert_true(UiScale.is_compact(480.0), "480 px di larghezza: modalità compatta")
	assert_true(UiScale.is_compact(799.0), "799 px: ancora compatta")
	assert_false(UiScale.is_compact(800.0), "800 px: modalità normale")
	assert_false(UiScale.is_compact(1920.0), "1920 px: modalità normale")

func test_emulated_mouse_from_touch_is_recognised() -> void:
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	assert_true(CameraController.is_emulated_pointer(emulated),
			"il mouse che Godot fabbrica da un dito si riconosce")
	var real: InputEventMouseButton = InputEventMouseButton.new()
	real.device = 0
	assert_false(CameraController.is_emulated_pointer(real), "il mouse vero non si scambia per un dito")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	assert_true(CameraController.is_emulated_pointer(motion),
			"anche il movimento del mouse emulato si riconosce")

func test_camera_shows_the_whole_island_on_every_screen() -> void:
	var terrain: TerrainSystem = _terrain(WORLD_SEED)
	var rect: Rect2 = CameraController.island_rect(terrain.map, terrain.max_height())
	assert_true(rect.size.x > 0.0 and rect.size.y > 0.0, "la terraferma ha una misura")
	assert_true(rect.size.x < Iso.map_screen_rect(terrain.map.size, terrain.max_height()).size.x,
			"la terraferma è più piccola della mappa con il mare attorno")
	var camera: CameraController = CameraController.new()
	for screen: Vector2 in SCREEN_SIZES:
		camera.fit_to_rect(rect, screen)
		assert_true(camera.zoom.x >= CameraController.MIN_ZOOM,
				"zoom non sotto il minimo a %dx%d" % [int(screen.x), int(screen.y)])
		assert_true(rect.size.x * camera.zoom.x <= screen.x,
				"la terraferma ci sta in larghezza a %dx%d" % [int(screen.x), int(screen.y)])
		assert_true(rect.size.y * camera.zoom.y <= screen.y,
				"la terraferma ci sta in altezza a %dx%d" % [int(screen.x), int(screen.y)])
		assert_eq(camera.position, rect.get_center(),
				"la camera guarda il centro della terraferma a %dx%d"
						% [int(screen.x), int(screen.y)])
	# A 480×320 serve uno zoom più basso di quello del passato (0.25).
	camera.fit_to_rect(rect, Vector2(480.0, 320.0))
	assert_true(camera.zoom.x < 0.25, "a 480×320 lo zoom scende sotto 0.25 (%.3f)"
			% camera.zoom.x)
	camera.free()

func test_island_rect_falls_back_to_the_map_when_all_water() -> void:
	var map: TerrainMap = TerrainMap.new(8, 4)
	for y: int in range(8):
		for x: int in range(8):
			map.set_biome(x, y, TerrainMap.BIOME_WATER)
	assert_eq(CameraController.island_rect(map, 9), Iso.map_screen_rect(8, 9),
			"senza terra si inquadra tutta la mappa")
	assert_eq(CameraController.island_rect(null, 9), Rect2(), "senza mappa non c'è rettangolo")
	# Una sola casella di terra: il rettangolo la contiene.
	map.set_biome(3, 4, TerrainMap.BIOME_GRASS)
	var rect: Rect2 = CameraController.island_rect(map, 9)
	assert_true(rect.has_point(Iso.cell_center_to_screen(3, 4, 0.0)),
			"il rettangolo contiene la casella di terra")

func test_hud_panels_stay_on_screen_at_every_size() -> void:
	var terrain: TerrainSystem = _terrain(WORLD_SEED)
	var runner: SimulationRunner = SimulationRunner.new()
	runner.world = World.new(WORLD_SEED)
	runner.terrain = terrain
	var hud: HUD = HUD.new()
	hud.build()
	hud.setup(runner)
	for screen: Vector2 in SCREEN_SIZES:
		hud.apply_view_size(screen)
		var label: String = "%dx%d" % [int(screen.x), int(screen.y)]
		assert_true(hud.ui_scale >= UiScale.MIN_SCALE, "scala sopra il minimo a " + label)
		assert_true(hud.is_compact() == UiScale.is_compact(screen.x),
				"modalità compatta solo sulle finestre strette, a " + label)
		var screen_rect: Rect2 = Rect2(Vector2.ZERO, screen)
		for node: Node in hud.get_children():
			if not (node is PanelContainer):
				continue
			var panel: PanelContainer = node as PanelContainer
			if not panel.visible:
				continue
			var rect: Rect2 = panel.get_rect()
			assert_true(rect.size.x > 0.0 and rect.size.y > 0.0, "pannello con misura vera a " + label)
			assert_true(screen_rect.encloses(rect), "pannello dentro lo schermo a %s: %s"
					% [label, rect])
		# I pulsanti si toccano col dito: alti almeno 40 px × scala.
		for node: Node in hud.get_children():
			var panel: PanelContainer = node as PanelContainer
			if panel == null or not panel.visible:
				continue
			var buttons: Array[Button] = _buttons_of(panel)
			for button: Button in buttons:
				assert_true(button.custom_minimum_size.y >= 40.0 * hud.ui_scale - 0.01,
						"pulsante alto almeno 40 × scala a %s (%.1f)" % [label,
								button.custom_minimum_size.y])
	# La barra compatta mostra i suoi tre pulsanti a 480×320.
	hud.apply_view_size(Vector2(480.0, 320.0))
	assert_true(hud.is_compact(), "a 480×320 la modalità è compatta")
	assert_false(hud.is_menu_open(), "il menu parte chiuso")
	hud.show_cell(Vector2i(12, 34), TerrainMap.BIOME_FOREST, 5)
	hud.apply_view_size(Vector2(480.0, 320.0))
	assert_true(hud.is_cell_open(), "il pannello della casella si apre")
	assert_true(Rect2(Vector2.ZERO, Vector2(480.0, 320.0)).encloses(
			_panel_with_button(hud, HUD.CLOSE_GLYPH)),
			"il pannello della casella sta dentro 480×320")
	hud.hide_cell()
	assert_false(hud.is_cell_open(), "e si chiude col »×«")
	hud.free()
	runner.free()

## Tutti i pulsanti dentro un nodo (l'interfaccia è fatta di pannelli e righe).
func _buttons_of(root: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in root.get_children():
		if child is Button:
			found.append(child as Button)
		else:
			found.append_array(_buttons_of(child))
	return found

## Rettangolo del pannello visibile che contiene il pulsante con quel simbolo.
func _panel_with_button(hud: HUD, glyph: String) -> Rect2:
	for node: Node in hud.get_children():
		var panel: PanelContainer = node as PanelContainer
		if panel == null or not panel.visible:
			continue
		for button: Button in _buttons_of(panel):
			if button.text == glyph:
				return panel.get_rect()
	return Rect2()
