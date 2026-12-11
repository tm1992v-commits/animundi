# SPDX-License-Identifier: AGPL-3.0-or-later
extends TestCase

func test_add_and_get_event() -> void:
	var log: EventLog = EventLog.new()
	var first: int = log.add(5, "nascita", 7, {"nome": "Alba"})
	var second: int = log.add(5, "morte", 8, {})
	assert_eq(first, 1, "primo id evento")
	assert_eq(second, 2, "secondo id evento")
	assert_eq(log.count(), 2, "conteggio eventi")
	var event: Dictionary = log.get_event(first)
	assert_eq(str(event["type"]), "nascita", "tipo dell'evento")
	assert_eq(int(event["tick"]), 5, "tick dell'evento")
	assert_eq(int(event["subject"]), 7, "soggetto dell'evento")
	assert_eq(event["data"], {"nome": "Alba"}, "dati dell'evento")
	assert_true(log.get_event(999).is_empty(), "id inesistente restituisce un dizionario vuoto")

func test_data_and_subject_are_copied() -> void:
	var log: EventLog = EventLog.new()
	var data: Dictionary = {"valore": 1}
	log.add(0, "prova", 3, data)
	data["valore"] = 42
	var event: Dictionary = log.get_event(1)
	assert_eq(event["data"], {"valore": 1}, "i dati sono una copia")
	event["data"]["valore"] = 7
	assert_eq(log.get_event(1)["data"], {"valore": 1}, "leggere l'evento non altera il registro")

func test_by_subject() -> void:
	var log: EventLog = EventLog.new()
	var a: int = log.add(0, "uno", 1, {})
	log.add(1, "due", 2, {})
	var c: int = log.add(2, "tre", 1, {})
	log.add(3, "quattro", -1, {})
	var d: int = log.add(4, "cinque", 1, {})
	var of_one: Array[Dictionary] = log.by_subject(1)
	assert_eq(of_one.size(), 3, "eventi del soggetto 1")
	assert_eq(int(of_one[0]["id"]), a, "primo evento del soggetto 1")
	assert_eq(int(of_one[1]["id"]), c, "secondo evento del soggetto 1")
	assert_eq(int(of_one[2]["id"]), d, "terzo evento del soggetto 1")
	assert_true(log.by_subject(42).is_empty(), "soggetto senza eventi")

func test_since_tick() -> void:
	var log: EventLog = EventLog.new()
	log.add(0, "a", 1, {})
	log.add(5, "b", 1, {})
	log.add(5, "c", 2, {})
	log.add(9, "d", -1, {})
	assert_eq(log.since_tick(0).size(), 4, "dal tick 0 ci sono tutti gli eventi")
	var from_five: Array[Dictionary] = log.since_tick(5)
	assert_eq(from_five.size(), 3, "eventi dal tick 5 compreso")
	assert_eq(int(from_five[0]["tick"]), 5, "primo evento dal tick 5")
	assert_true(log.since_tick(10).is_empty(), "nessun evento dopo il tick 9")

func test_round_trip() -> void:
	var log: EventLog = EventLog.new()
	log.add(0, "a", 1, {"x": 1})
	log.add(7, "b", 2, {})
	log.add(7, "c", 1, {"x": 3})
	var saved: Dictionary = log.to_dict()
	var restored: EventLog = EventLog.new()
	restored.from_dict(saved)
	assert_eq(restored.count(), 3, "eventi ripristinati")
	assert_eq(restored.to_dict(), saved, "dizionario ripristinato identico")
	assert_eq(restored.by_subject(1).size(), 2, "indice per soggetto ricostruito")
	assert_eq(restored.since_tick(7).size(), 2, "interrogazione per tick dopo il ripristino")
	assert_eq(restored.get_event(2)["data"], {}, "evento senza dati ripristinato")
	var next_id: int = restored.add(8, "d", -1, {})
	assert_eq(next_id, 4, "gli id proseguono dopo il ripristino")
	assert_eq(restored.by_subject(-1).size(), 1, "indice del soggetto aggiornato dopo il ripristino")

func test_since_id_reads_only_new_events() -> void:
	var log: EventLog = EventLog.new()
	assert_eq(log.last_id(), 0, "registro vuoto: nessun id")
	assert_true(log.since_id(0).is_empty(), "registro vuoto: nessun evento nuovo")
	var first: int = log.add(0, "a", 1, {"x": 1})
	log.add(1, "b", 2, {})
	var third: int = log.add(2, "c", 3, {"x": 3})
	assert_eq(log.last_id(), third, "l'ultimo id è quello dell'ultimo evento")
	assert_eq(log.since_id(0).size(), 3, "dal principio ci sono tutti gli eventi")
	var fresh: Array[Dictionary] = log.since_id(first)
	assert_eq(fresh.size(), 2, "dopo il primo restano due eventi nuovi")
	assert_eq(int(fresh[0]["id"]), first + 1, "il primo nuovo è l'id consecutivo")
	assert_eq(int(fresh[1]["id"]), third, "l'ultimo nuovo è l'ultimo evento")
	assert_eq(str(fresh[1]["type"]), "c", "gli eventi nuovi arrivano in ordine")
	assert_true(log.since_id(third).is_empty(), "dopo l'ultimo non c'è niente")
	assert_true(log.since_id(third + 10).is_empty(), "un id oltre la fine non rompe")
	assert_eq(log.since_id(-5).size(), 3, "un id negativo vale come «dal principio»")
	fresh[0]["data"]["x"] = 99
	assert_eq(log.get_event(first + 1)["data"], {},
			"gli eventi nuovi sono copie: leggerli non altera il registro")

func test_since_id_after_round_trip() -> void:
	var log: EventLog = EventLog.new()
	log.add(0, "a", 1, {})
	var second: int = log.add(5, "b", 2, {"v": 2})
	var restored: EventLog = EventLog.new()
	restored.from_dict(log.to_dict())
	assert_eq(restored.last_id(), second, "l'ultimo id sopravvive al salvataggio")
	assert_eq(restored.since_id(0).size(), 2, "anche gli eventi, dopo il ripristino")
	assert_true(restored.since_id(second).is_empty(), "dopo il ripristino non ci sono eventi nuovi")
	restored.add(6, "c", 3, {})
	var fresh: Array[Dictionary] = restored.since_id(second)
	assert_eq(fresh.size(), 1, "gli eventi aggiunti dopo il ripristino sono nuovi")
	assert_eq(int(fresh[0]["id"]), second + 1, "e hanno l'id consecutivo")
	assert_eq(int(fresh[0]["tick"]), 6, "col tick giusto")
	# Un registro salvato con un buco non deve far saltare la lettura.
	var holed: EventLog = EventLog.new()
	holed.from_dict({
		"next_id": 5,
		"events": [
			{"id": 1, "tick": 0, "type": "a", "subject": 1, "data": {}},
			{"id": 3, "tick": 1, "type": "c", "subject": 1, "data": {}},
		],
	})
	var holed_fresh: Array[Dictionary] = holed.since_id(0)
	assert_eq(holed_fresh.size(), 2, "i due eventi che ci sono si leggono lo stesso")
	assert_eq(int(holed_fresh[1]["id"]), 3, "nell'ordine giusto")
