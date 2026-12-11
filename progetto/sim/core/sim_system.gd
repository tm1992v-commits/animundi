# SPDX-License-Identifier: AGPL-3.0-or-later
class_name SimSystem
extends RefCounted
## Base dei sistemi di simulazione.
## `World` li chiama in ordine di aggiunta: prima offre i comandi, poi esegue
## un tick. Un sistema non conosce gli altri, solo il mondo che lo contiene.
##
## REGOLA DI PROGETTO (accesso fra blocchi): un blocco può LEGGERE un altro
## blocco e chiamarne le funzioni pubbliche documentate (quelle senza `_`
## davanti); non tocca mai i suoi array interni. Il blocco si ottiene con
## `world.get_system("nome")`; i legami forti restano solo comandi ed eventi.

var system_name: String = ""

## Esegue un passo di simulazione. Da sovrascrivere nei sistemi concreti.
func tick(_world: World) -> void:
	pass

## Prova ad applicare un comando. Restituisce false se il comando non è suo.
func apply_command(_world: World, _cmd: Dictionary) -> bool:
	return false

## Stato del sistema per il salvataggio. Da sovrascrivere.
func to_dict() -> Dictionary:
	return {}

## Ripristina lo stato del sistema. Da sovrascrivere.
func from_dict(_d: Dictionary) -> void:
	pass
