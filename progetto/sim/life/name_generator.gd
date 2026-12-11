# SPDX-License-Identifier: AGPL-3.0-or-later
class_name LifeNames
extends RefCounted
## Generatore di nomi inventati per le persone del villaggio: un nome proprio
## costruito da sillabe nostre più una desinenza maschile o femminile, e un
## cognome di famiglia preso da un elenco nostro. Tutto viene da
## `data/names.json`: qui c'è solo la forma del calcolo.
##
## Deterministico: l'unica fonte di casualità è il flusso del mondo che il
## chiamante passa a ogni generazione.

const DEFAULT_PARAMS_PATH: String = "res://data/names.json"

## Valori predefiniti, identici a `data/names.json`: servono se il file manca,
## è rotto o incompleto. Un test controlla che restino allineati al file.
const DEFAULT_PARAMS: Dictionary = {
	"two_stem_chance": 0.7,
	"stems": [
		"ar", "bel", "ca", "do", "el", "fa", "gi", "lu", "mar", "ne",
		"or", "pe", "ri", "sa", "to", "va", "zo", "mi", "tan", "le",
		"ni", "ro", "vi", "gra", "sto", "an", "sil", "bran", "cor", "dal",
		"fen", "gal", "lor", "mer", "nor", "per", "ser", "tor", "val", "zen",
	],
	"male_endings": ["o", "io", "ano", "ino", "ardo", "ello", "one", "ilo", "eno"],
	"female_endings": ["a", "ia", "ina", "ella", "etta", "ora", "iva", "ana", "ena"],
	"surnames": [
		"Verdesi", "Montacchi", "Fiumani", "Sassoli", "Terraghi", "Nocelli",
		"Pratini", "Cembrani", "Salveti", "Falchetti", "Cordami", "Rivani",
		"Boscardi", "Vignoli", "Pietrasi", "Fontari", "Collazzi", "Rivoreti",
		"Castagni", "Lupetti", "Merlanti", "Selveggi", "Tramonti", "Vallesi",
	],
}

## Parametri dei nomi (da JSON, completati con i predefiniti).
var params: Dictionary = {}

func _init(params_path: String = DEFAULT_PARAMS_PATH) -> void:
	_load_params(params_path)

## Nome proprio inventato: una o due sillabe più la desinenza del sesso.
func first_name(stream: RandomNumberGenerator, female: bool) -> String:
	var stems: Array = params["stems"]
	var endings: Array = params[female_endings_key(female)]
	if stems.is_empty() or endings.is_empty():
		return ""
	var name: String = str(stems[stream.randi_range(0, stems.size() - 1)])
	if stream.randf() < float(params["two_stem_chance"]):
		name += str(stems[stream.randi_range(0, stems.size() - 1)])
	name += str(endings[stream.randi_range(0, endings.size() - 1)])
	return name.capitalize()

## Cognome di famiglia preso dall'elenco; stringa vuota se l'elenco manca.
func surname(stream: RandomNumberGenerator) -> String:
	var surnames: Array = params["surnames"]
	if surnames.is_empty():
		return ""
	return str(surnames[stream.randi_range(0, surnames.size() - 1)])

## Chiave dei dati che contiene le desinenze del sesso.
static func female_endings_key(female: bool) -> String:
	return "female_endings" if female else "male_endings"

## I parametri arrivano dal file dei dati; se manca o è rotto si usano i
## predefiniti uguali al JSON (e si segnala l'errore nei log).
func _load_params(path: String) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LifeNames: impossibile leggere %s, uso i valori predefiniti" % path)
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("LifeNames: JSON non valido in %s alla riga %d, uso i valori predefiniti"
				% [path, json.get_error_line()])
		return
	var loaded: Variant = json.data
	if not (loaded is Dictionary):
		push_error("LifeNames: %s non contiene un oggetto JSON, uso i valori predefiniti" % path)
		return
	var loaded_dict: Dictionary = loaded
	for key: Variant in loaded_dict:
		params[str(key)] = loaded_dict[key]
