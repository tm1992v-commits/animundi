# SPDX-License-Identifier: AGPL-3.0-or-later
class_name ChroniclePanel
extends UIPanel
## Due pannelli in uno, perché si leggono allo stesso modo:
## - la **cronaca**: gli ultimi avvenimenti del mondo in parole (nascite, morti,
##   coppie, case), i più recenti in alto;
## - il **Libro degli interventi**: i poteri divini usati, con cosa, quando, su
##   chi e la conseguenza diretta. In fondo la sezione «Conseguenze successive»,
##   per ora vuota con la nota «in arrivo».
##
## I nomi sono toccabili: aprono la scheda di quella persona. Le voci dei luoghi
## (nascita e fine di un luogo sacro o maledetto) portano la casella: toccarle
## chiede di portare lì la camera (`place_chosen`). Tutto si legge dal registro
## degli eventi del mondo; il pannello non cambia niente.

signal closed
signal person_chosen(person: int)
## Il giocatore ha toccato la voce di un luogo: la camera vada su (x, y).
signal place_chosen(x: int, y: int)

## Prefisso dei collegamenti che portano a una casella invece che a una persona.
const PLACE_PREFIX: String = "place:"

const MODE_CHRONICLE: String = "chronicle"
const MODE_BOOK: String = "book"

## Il mondo da leggere (solo lettura).
var world: World = null
var life: LifeSystem = null
## Cosa sta mostrando: `MODE_CHRONICLE` o `MODE_BOOK`.
var mode: String = MODE_CHRONICLE

var _title: Label = null
var _close_button: Button = null
var _text: RichTextLabel = null
var _footer: Label = null
## Le voci mostrate adesso (per i test e per chi vuole leggerle).
var _rows: Array[Dictionary] = []
var _last_signature: String = ""

func _ready() -> void:
	build()

## Costruisce intestazione, testo e nota finale.
func build() -> void:
	if _title != null:
		return
	var root: VBoxContainer = make_box(false)
	add_child(root)
	var header: HBoxContainer = make_box(true)
	_title = make_label("", Role.TITLE, TITLE_COLOR)
	_close_button = make_square_button(CLOSE_GLYPH)
	_close_button.pressed.connect(_on_close_pressed)
	make_header(_title, _close_button, header)
	root.add_child(header)
	_text = make_rich_text()
	_text.meta_clicked.connect(_on_meta_clicked)
	root.add_child(_text)
	_footer = make_label("", Role.SMALL, DIM_COLOR)
	_footer.visible = false
	root.add_child(_footer)

## Aggancia il mondo da leggere.
func setup(simulation_world: World, life_system: LifeSystem) -> void:
	world = simulation_world
	life = life_system
	_last_signature = ""

## Mostra la cronaca.
func show_chronicle() -> void:
	mode = MODE_CHRONICLE
	_last_signature = ""
	refresh()

## Mostra il Libro degli interventi.
func show_book() -> void:
	mode = MODE_BOOK
	_last_signature = ""
	refresh()

## Vero se sta mostrando il Libro degli interventi.
func is_book() -> bool:
	return mode == MODE_BOOK

## Rifa il testo; con `force` anche se non è cambiato niente.
func refresh(force: bool = false) -> void:
	build()
	var signature: String = "%s|%s|%d" % [mode, TranslationServer.get_locale(),
			0 if world == null else world.events.count()]
	if not force and signature == _last_signature:
		return
	_last_signature = signature
	_title.text = tr("book_title") if is_book() else tr("chronicle_title")
	_footer.visible = is_book()
	_footer.text = "%s · %s" % [tr("book_later_title"), tr("book_coming_soon")]
	_rows = []
	if world != null and life != null:
		if is_book():
			_rows = UIText.book_entries(world, life, UIText.BOOK_LIMIT)
		else:
			_rows = UIText.chronicle_entries(world, life, UIText.CHRONICLE_LIMIT)
	_text.text = _bbcode()
	if _text.is_inside_tree():
		_text.scroll_to_line(0)

## Le voci mostrate, dalla più recente.
func rows() -> Array[Dictionary]:
	return _rows

## Solo i testi delle voci, nell'ordine in cui si vedono.
func plain_rows() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _rows:
		texts.append(str(entry.get("text", "")))
	return texts

## La nota finale («Conseguenze successive · in arrivo»), vuota nella cronaca.
func footer_text() -> String:
	return _footer.text if _footer != null and _footer.visible else ""

## Il testo che si vede, come BBCode (per i test).
func shown_text() -> String:
	return _text.text if _text != null else ""

func _bbcode() -> String:
	if _rows.is_empty():
		return tr("book_empty") if is_book() else tr("chronicle_empty")
	var blocks: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _rows:
		var text: String = _escape(str(entry.get("text", "")))
		var person: int = int(entry.get("person", -1))
		var x: int = int(entry.get("x", -1))
		var y: int = int(entry.get("y", -1))
		if person >= 0:
			blocks.append("[url=%d]%s[/url]" % [person, text])
		elif x >= 0 and y >= 0:
			blocks.append("[url=%s%d,%d]%s[/url]" % [PLACE_PREFIX, x, y, text])
		else:
			blocks.append(text)
	return "\n\n".join(blocks)

## Nei testi non devono finire parentesi quadre: le leggerebbe il BBCode.
func _escape(text: String) -> String:
	return text.replace("[", "(").replace("]", ")")

func _on_close_pressed() -> void:
	closed.emit()

func _on_meta_clicked(meta: Variant) -> void:
	var text: String = str(meta)
	if text.begins_with(PLACE_PREFIX):
		var coords: PackedStringArray = text.trim_prefix(PLACE_PREFIX).split(",")
		if coords.size() == 2 and coords[0].strip_edges().is_valid_int() \
				and coords[1].strip_edges().is_valid_int():
			place_chosen.emit(int(coords[0]), int(coords[1]))
		return
	if not text.is_valid_int():
		return
	person_chosen.emit(int(text))
