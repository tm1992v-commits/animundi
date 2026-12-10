# SPDX-License-Identifier: AGPL-3.0-or-later
class_name TestCase
extends RefCounted
## Base minima dei test: ogni asserzione fallita finisce in `failures`,
## l'esecutore legge l'array e decide PASS/FAIL.

var failures: Array[String] = []

func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s: atteso %s, ottenuto %s" % [msg, var_to_str(expected), var_to_str(actual)])

func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	if actual == unexpected:
		failures.append("%s: valore inatteso %s" % [msg, var_to_str(actual)])

func assert_true(condition: bool, msg: String = "") -> void:
	if not condition:
		failures.append("%s: condizione falsa" % msg)

func assert_false(condition: bool, msg: String = "") -> void:
	if condition:
		failures.append("%s: condizione vera" % msg)
