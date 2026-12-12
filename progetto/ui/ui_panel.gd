# SPDX-License-Identifier: AGPL-3.0-or-later
class_name UIPanel
extends PanelContainer
## Base dei pannelli grandi dell'interfaccia (scheda persona, cronaca, Libro
## degli interventi): sfondo scuro, testi tradotti, misura presa da `ui_scale`,
## pulsanti alti abbastanza per il dito e una barra in cima con il «×».
##
## Le funzioni `make_*` creano un pezzo già grande come serve **adesso**: il
## contenuto si rifà quando cambia (o quando cambia la misura dello schermo), e
## i pezzi vecchi si buttano via interi con `clear`, così non resta in giro
## niente e non c'è un registro da tenere aggiornato.
##
## Ogni pulsante creato qui è **protetto dal trascinamento** (`ButtonPressGuard`):
## un dito che si posa su un pulsante e poi scorre non fa scattare `pressed`, e il
## movimento scorre il `ScrollContainer` che contiene il pulsante. La regola è
## quella della mappa (`TouchGestures`, 12 px × scala), scritta una volta sola.
##
## Non conosce né il mondo né la simulazione: quello lo fanno i pannelli che lo
## estendono.

## Ruoli dei testi, per la misura del carattere.
enum Role {
	BODY,
	SMALL,
	TITLE,
}

const FONT_SIZE: float = 17.0
const SMALL_FONT_SIZE: float = 14.0
const TITLE_FONT_SIZE: float = 21.0
## Pulsante toccabile col dito (le regole del progetto: almeno 40 px per scala).
const BUTTON_MIN_WIDTH: float = 66.0
const BUTTON_MIN_HEIGHT: float = 40.0
const SQUARE_BUTTON: float = 40.0
## Il «×» dei pannelli a tutto schermo (modalità compatta) è più grande.
const COMPACT_SQUARE_BUTTON: float = 56.0
const BAR_HEIGHT: float = 14.0
const CONTENT_MARGIN: float = 8.0
const SEPARATION: float = 6.0
const CORNER_RADIUS: int = 6
const PANEL_COLOR: Color = Color(0.05, 0.08, 0.14, 1.0)   # opaco: sotto può esserci un altro pannello
const TEXT_COLOR: Color = Color(0.94, 0.96, 1.0)
const DIM_COLOR: Color = Color(0.72, 0.78, 0.88)
const TITLE_COLOR: Color = Color(1.0, 0.88, 0.55)
const BAR_BACKGROUND: Color = Color(0.16, 0.20, 0.28)
## Simbolo del pulsante che chiude (un carattere, non un'immagine).
const CLOSE_GLYPH: String = "×"
## Nome del nodo che sorveglia i pulsanti del pannello (uno per pannello).
const PRESS_GUARD_NAME: String = "PressGuard"

## Un gesto cominciato su un pulsante, in pixel di schermo.
##
## È logica pura (nessun nodo, nessun evento): si prova nei test senza finestra.
## Il conto è quello di `TouchGestures`: sotto la soglia il dito è fermo e il
## tocco resta un clic; appena la supera è un trascinamento, e il primo
## spostamento porta con sé tutto il movimento fatto prima, così il contenuto
## che scorre non resta indietro rispetto al dito.
class PressGesture:
	extends RefCounted

	## Dove è cominciata la pressione, in pixel di schermo.
	var start: Vector2 = Vector2.ZERO
	## Quanto può muoversi il dito prima di contare come trascinamento, in pixel.
	var threshold: float = TouchGestures.TAP_MAX_DISTANCE
	## Vero da quando il movimento ha superato la soglia.
	var dragging: bool = false
	## Ultimo punto considerato per i movimenti dopo l'inizio del trascinamento.
	var _last: Vector2 = Vector2.ZERO

	func _init(point: Vector2, max_distance: float) -> void:
		start = point
		_last = point
		threshold = maxf(max_distance, 0.0)

	## Il dito (o il mouse) adesso è in `point`: restituisce lo spostamento da
	## far scorrere al contenitore (zero finché la pressione resta un tocco).
	func move(point: Vector2) -> Vector2:
		if dragging:
			var step: Vector2 = point - _last
			_last = point
			return step
		if point.distance_to(start) <= threshold:
			return Vector2.ZERO
		dragging = true
		_last = point
		return point - start

## Un dito che scorre non clicca: la protezione dei pulsanti dei pannelli.
##
## Godot da solo rinuncia al clic soltanto quando il puntatore esce dal
## rettangolo del pulsante: se il trascinamento resta dentro un pulsante grande
## (o se è il contenuto a scorrere sotto il dito) al rilascio `pressed` scatta lo
## stesso. Qui vale invece la regola della mappa: superata la soglia del tocco la
## pressione è annullata — il rilascio non fa scattare niente e il pulsante torna
## non premuto — e il movimento scorre il `ScrollContainer` più vicino, come se il
## dito fosse sullo spazio vuoto.
##
## Vive in un nodo (uno per pannello, figlio del pannello stesso) perché serve
## vedere anche il movimento **fuori** dal pulsante: `gui_input` del pulsante dice
## soltanto dove è cominciata la pressione, `_input` segue tutto il resto del
## gesto. Il dito arriva qui come mouse emulato da Godot
## (`input_devices/pointing/emulate_mouse_from_touch`), gli stessi eventi che
## muovono i pulsanti: gli eventi di tocco grezzi si ignorano, o si conterebbe
## due volte lo stesso movimento.
class ButtonPressGuard:
	extends Node

	## Soglia in pixel di schermo, chiesta a ogni pressione: la scala
	## dell'interfaccia può cambiare mentre il gioco gira.
	var threshold: Callable = Callable()

	## Pulsante che sta ricevendo la pressione (null se nessuno).
	var _button: Button = null
	## Contenitore che scorre, il più vicino sopra il pulsante.
	var _scroll: ScrollContainer = null
	## Il gesto in corso; null quando nessun dito sta premendo un pulsante.
	var _gesture: PressGesture = null
	## Vero quando la pressione è già stata annullata (si annulla una volta sola).
	var _cancelled: bool = false
	## Spostamento non ancora applicato allo scorrimento (le frazioni di pixel).
	var _pending: Vector2 = Vector2.ZERO

	## Mette `button` sotto sorveglianza: da qui in poi un trascinamento che
	## comincia su di lui non fa scattare `pressed`.
	func watch(button: Button) -> void:
		button.gui_input.connect(_on_button_gui_input.bind(button))

	## Il `ScrollContainer` più vicino sopra `control` (null se non c'è).
	static func scroll_container_of(control: Control) -> ScrollContainer:
		var node: Node = control.get_parent()
		while node != null:
			var scroll: ScrollContainer = node as ScrollContainer
			if scroll != null:
				return scroll
			node = node.get_parent()
		return null

	func _input(event: InputEvent) -> void:
		if _gesture == null:
			return
		if event is InputEventMouseMotion:
			_follow(event as InputEventMouseMotion)
		elif event is InputEventMouseButton:
			var click: InputEventMouseButton = event as InputEventMouseButton
			if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
				_stop()

	## La pressione è cominciata su `button`: si ricorda dove e che cosa scorre.
	func _on_button_gui_input(event: InputEvent, button: Button) -> void:
		var press: InputEventMouseButton = event as InputEventMouseButton
		if press == null or press.button_index != MOUSE_BUTTON_LEFT or not press.pressed:
			return
		if button.disabled or _gesture != null:
			return
		_button = button
		_scroll = scroll_container_of(button)
		_cancelled = false
		_pending = Vector2.ZERO
		_gesture = PressGesture.new(
				button.get_global_transform_with_canvas() * press.position, _threshold())

	func _follow(motion: InputEventMouseMotion) -> void:
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			# Il dito non è più giù: il rilascio è andato perso (finestra persa).
			_stop()
			return
		var movement: Vector2 = _gesture.move(motion.position)
		if not _gesture.dragging:
			return
		if not _cancelled:
			_cancelled = true
			_cancel_press()
		_scroll_by(movement)

	## Annulla la pressione in corso: Godot non ha un «annulla» pubblico, e
	## l'unico interruttore che azzera la pressione di un `BaseButton` è
	## `disabled`; si spegne e si riaccende dentro lo stesso fotogramma, così non
	## si vede niente e il pannello non se ne accorge.
	func _cancel_press() -> void:
		if not is_instance_valid(_button) or _button.disabled:
			return
		_button.disabled = true
		_button.disabled = false

	func _scroll_by(movement: Vector2) -> void:
		if not is_instance_valid(_scroll) or movement == Vector2.ZERO:
			return
		_pending += movement
		var step: Vector2 = Vector2(roundf(_pending.x), roundf(_pending.y))
		_pending -= step
		_scroll.scroll_vertical -= int(step.y)
		_scroll.scroll_horizontal -= int(step.x)

	func _stop() -> void:
		_button = null
		_scroll = null
		_gesture = null
		_cancelled = false
		_pending = Vector2.ZERO

	func _threshold() -> float:
		if threshold.is_valid():
			return maxf(float(threshold.call()), 0.0)
		return TouchGestures.TAP_MAX_DISTANCE

## Scala dell'interfaccia e disposizione stretta in uso.
var ui_scale: float = 1.0
var compact: bool = false
## Chi sorveglia i pulsanti del pannello (creato alla prima richiesta).
var _press_guard: ButtonPressGuard = null

## Rifa sfondo, testi fissi e contenuto con la scala in uso. Lo chiama chi
## possiede il pannello (la `HUD`) a ogni cambio di misura.
func apply_scale() -> void:
	add_theme_stylebox_override("panel", _panel_style())
	refresh(true)

## Rifa il contenuto; con `force` anche se sembra non essere cambiato niente.
func refresh(force: bool = false) -> void:
	pass

## Cifra del carattere di un ruolo alla scala in uso.
func font_size(role: int) -> int:
	match role:
		Role.SMALL:
			return maxi(1, roundi(SMALL_FONT_SIZE * ui_scale))
		Role.TITLE:
			return maxi(1, roundi(TITLE_FONT_SIZE * ui_scale))
		_:
			return maxi(1, roundi(FONT_SIZE * ui_scale))

## Misura di un pulsante quadrato («×», «☰»).
func square_size() -> float:
	var base: float = COMPACT_SQUARE_BUTTON if compact else SQUARE_BUTTON
	return base * ui_scale

## Quanto può muoversi il dito prima di contare come trascinamento, in pixel di
## schermo: la stessa soglia della mappa, chiesta a `TouchGestures` invece di
## riscriverla qui (12 px per unità di scala, mai sotto quella nominale).
static func tap_distance_for(scale: float) -> float:
	var rule: TouchGestures = TouchGestures.new()
	rule.ui_scale = scale
	return rule.tap_distance()

## Come `tap_distance_for`, alla scala in uso adesso.
func tap_distance() -> float:
	return tap_distance_for(ui_scale)

## Il sorvegliante dei pulsanti di `holder`, creato alla prima richiesta: uno per
## pannello (o per la HUD), ricordato come figlio con il nome `PRESS_GUARD_NAME`.
static func press_guard_of(holder: Node, threshold: Callable) -> ButtonPressGuard:
	var found: ButtonPressGuard = holder.get_node_or_null(PRESS_GUARD_NAME) as ButtonPressGuard
	if found != null:
		return found
	var guard: ButtonPressGuard = ButtonPressGuard.new()
	guard.name = PRESS_GUARD_NAME
	guard.threshold = threshold
	holder.add_child(guard)
	return guard

## Il sorvegliante dei pulsanti di questo pannello.
func press_guard() -> ButtonPressGuard:
	if _press_guard == null:
		_press_guard = press_guard_of(self, tap_distance)
	return _press_guard

# --- pezzi di interfaccia ----------------------------------------------------

func make_label(text: String, role: int = Role.BODY, color: Color = TEXT_COLOR) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size(role))
	label.add_theme_color_override("font_color", color)
	return label

func make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(BUTTON_MIN_WIDTH * ui_scale, BUTTON_MIN_HEIGHT * ui_scale)
	button.add_theme_font_size_override("font_size", font_size(Role.BODY))
	button.add_theme_color_override("font_color", TEXT_COLOR)
	press_guard().watch(button)
	return button

func make_square_button(text: String) -> Button:
	var button: Button = make_button(text)
	var side: float = square_size()
	button.custom_minimum_size = Vector2(side, maxf(side, BUTTON_MIN_HEIGHT * ui_scale))
	return button

func make_box(horizontal: bool) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(SEPARATION * ui_scale))
	return box

## Barra di un valore 0-100, con il colore del bisogno.
func make_bar(color: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, BAR_HEIGHT * ui_scale)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _bar_style(BAR_BACKGROUND))
	bar.add_theme_stylebox_override("fill", _bar_style(color))
	return bar

## Testo lungo, con i nomi toccabili (`[url=id]`): serve alla cronaca e alla
## biografia.
func make_rich_text() -> RichTextLabel:
	var text: RichTextLabel = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_active = true
	text.fit_content = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.custom_minimum_size = Vector2(0.0, font_size(Role.BODY) * 4.0)
	text.add_theme_font_size_override("normal_font_size", font_size(Role.BODY))
	text.add_theme_font_size_override("bold_font_size", font_size(Role.BODY))
	text.add_theme_color_override("default_color", TEXT_COLOR)
	return text

## Svuota un contenitore buttando via i pezzi vecchi. Dentro l'albero la
## distruzione è rimandata (può essere chiamata da un pulsante che si sta
## premendo); fuori dall'albero, come nei test, è subito.
func clear(node: Node) -> void:
	var immediate: bool = not is_inside_tree()
	for child: Node in node.get_children():
		node.remove_child(child)
		if immediate:
			child.free()
		else:
			child.queue_free()

## Riga di intestazione: titolo a sinistra e «×» a destra.
func make_header(title: Label, close_button: Button, box: BoxContainer) -> void:
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	box.add_child(title)
	box.add_child(close_button)

# --- stili -------------------------------------------------------------------

func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(CONTENT_MARGIN * ui_scale)
	return style

func _bar_style(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(maxi(1, roundi(3.0 * ui_scale)))
	return style
