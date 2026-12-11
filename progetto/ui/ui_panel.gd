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

## Scala dell'interfaccia e disposizione stretta in uso.
var ui_scale: float = 1.0
var compact: bool = false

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
