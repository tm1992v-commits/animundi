# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## Esecutore dei test: `nice $GODOT --headless --path . -s res://tests/run_tests.gd`.
## Trova i file res://tests/test_*.gd, esegue i metodi test_* e stampa un
## riepilogo; il codice di uscita è 0 solo se non c'è nessun fallimento.

const TESTS_DIR: String = "res://tests"
const BASE_FILE: String = "test_case.gd"

func _init() -> void:
	var passed: int = 0
	var failed: int = 0
	for file_name: String in _discover_test_files():
		var label: String = file_name.get_basename()
		var script: GDScript = load(TESTS_DIR + "/" + file_name) as GDScript
		if script == null:
			print("FAIL %s: script non caricabile" % label)
			failed += 1
			continue
		var instance: RefCounted = script.new() as RefCounted
		if not (instance is TestCase):
			print("FAIL %s: non estende TestCase" % label)
			failed += 1
			continue
		var test_case: TestCase = instance as TestCase
		var methods: Array[String] = _test_methods(test_case)
		if methods.is_empty():
			print("FAIL %s: nessun metodo test_" % label)
			failed += 1
			continue
		for method_name: String in methods:
			test_case.failures.clear()
			test_case.call(method_name)
			if test_case.failures.is_empty():
				passed += 1
				print("PASS %s.%s" % [label, method_name])
			else:
				failed += 1
				for reason: String in test_case.failures:
					print("FAIL %s.%s: %s" % [label, method_name, reason])
	print("RISULTATO: %d passati, %d falliti" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _discover_test_files() -> Array[String]:
	var found: Array[String] = []
	for file_name: String in DirAccess.get_files_at(TESTS_DIR):
		if file_name.begins_with("test_") and file_name.ends_with(".gd") and file_name != BASE_FILE:
			found.append(file_name)
	found.sort()
	return found

func _test_methods(test_case: TestCase) -> Array[String]:
	var found: Array[String] = []
	for method_info: Dictionary in test_case.get_method_list():
		var method_name: String = str(method_info["name"])
		if method_name.begins_with("test_") and not found.has(method_name):
			found.append(method_name)
	found.sort()
	return found
