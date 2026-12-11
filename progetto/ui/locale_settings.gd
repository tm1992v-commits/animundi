# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LocaleSettings
extends RefCounted
## Lingua dell'interfaccia (R8): all'avvio si parte dalla lingua del sistema
## (italiano se lo è, altrimenti inglese), poi vale la scelta del giocatore,
## ricordata in `user://settings.cfg`.
##
## Solo funzioni statiche e pure, più le due che leggono e scrivono il file
## delle impostazioni: nessun nodo, così si prova senza finestra.

## Codici di lingua ammessi, nell'ordine in cui si mostrano nel menu.
const ITALIAN: String = "it"
const ENGLISH: String = "en"
const LANGUAGES: PackedStringArray = [ITALIAN, ENGLISH]
## Lingua di partenza quando quella del sistema non è l'italiano.
const FALLBACK: String = ENGLISH
## File delle impostazioni del giocatore e chiavi dentro di esso.
const SETTINGS_PATH: String = "user://settings.cfg"
const SECTION: String = "ui"
const KEY_LANGUAGE: String = "language"
## Prefisso del codice di lingua italiano («it», «it_IT», «IT_it»).
const ITALIAN_PREFIX: String = "it"

## Lingua da usare per un codice di sistema come «it_IT» o «en_US»: italiano se
## comincia per «it», altrimenti inglese.
static func language_for(locale_code: String) -> String:
	var lower: String = locale_code.strip_edges().to_lower()
	if lower.begins_with(ITALIAN_PREFIX):
		return ITALIAN
	return FALLBACK

## Lingua del sistema su cui gira il gioco.
static func system_language() -> String:
	return language_for(OS.get_locale())

## Lingua scelta dal giocatore, letta dal file delle impostazioni; stringa vuota
## se non c'è o non è una lingua ammessa.
static func load_choice(path: String = SETTINGS_PATH) -> String:
	var settings: ConfigFile = ConfigFile.new()
	if settings.load(path) != OK:
		return ""
	var code: String = str(settings.get_value(SECTION, KEY_LANGUAGE, ""))
	if not LANGUAGES.has(code):
		return ""
	return code

## Ricorda la lingua scelta. Falso se il codice non è ammesso o il file non si
## può scrivere.
static func save_choice(code: String, path: String = SETTINGS_PATH) -> bool:
	if not LANGUAGES.has(code):
		return false
	var settings: ConfigFile = ConfigFile.new()
	settings.load(path)
	settings.set_value(SECTION, KEY_LANGUAGE, code)
	return settings.save(path) == OK

## Lingua con cui cominciare: quella scelta dal giocatore, altrimenti quella del
## sistema.
static func start_language(path: String = SETTINGS_PATH) -> String:
	var saved: String = load_choice(path)
	if saved.is_empty():
		return system_language()
	return saved

## Mette in uso la lingua (le traduzioni cambiano subito) senza salvarla.
static func apply(code: String) -> void:
	TranslationServer.set_locale(code if LANGUAGES.has(code) else FALLBACK)

## Scelta del giocatore: mette in uso la lingua e la ricorda.
static func choose(code: String, path: String = SETTINGS_PATH) -> bool:
	if not LANGUAGES.has(code):
		return false
	apply(code)
	return save_choice(code, path)
