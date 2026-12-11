# Compito 4d – Cambio di stagione senza ridisegno (O1 bis)

## Problema (misurato dal direttore, `strumenti/misura_scatti_1000x.gd`)
A 1000x: 56 FPS ma **42 fotogrammi oltre 33 ms in 20 s** (prima del villaggio erano 6). Arrivano a gruppi di ~8-10
fotogrammi di fila, tutti con `rebuilt_chunks_last_frame = 2`, ciascuno di 35-50 ms: è il cambio di stagione
distribuito (O1). Ogni chunk ora costa ~17-20 ms da ricostruire (terreno + piante), quindi anche 2 per fotogramma sono
troppi. In più a ogni stagione c'è un fotogramma isolato da ~68 ms con 0 chunk (da capire: misuralo e dillo).

## Obiettivo
Il cambio di stagione non deve più causare fotogrammi oltre 33 ms (a 1000x sul PC).

## Approccio richiesto
1. **Prima misura** (script in `/tmp/`): ms per `build_chunk_arrays` del terreno e per la mesh delle piante, per chunk;
   e cosa succede nel fotogramma da 68 ms (profilare `SimulationRunner`, `LifeSystem`, `NatureSystem`, renderer).
2. **Terreno**: preparare le 4 mesh di stagione di ogni chunk (ArrayMesh) una volta sola, distribuite nei primi
   fotogrammi dopo l'avvio o dopo «Nuovo mondo» (prima la stagione corrente, poi le altre, al massimo ~8 ms di lavoro
   per fotogramma); al cambio di stagione si **scambia** solo la mesh (`mesh_instance.mesh = ...`), costo ~0. Una
   modifica del terreno (comandi) invalida solo le mesh di quel chunk.
   Misura e riporta la memoria in più (stima: 4× le mesh del terreno).
3. **Piante**: la loro mesh cambia con la stagione e quando una pianta passa da «con frutti» a «senza». Rendila
   economica: o anch'essa 4 versioni preparate per stagione + ridisegno solo del chunk sporco per i frutti, o un
   disegno più leggero. Scegli e motiva con i numeri.
4. Se il fotogramma da 68 ms viene dalla simulazione (es. lavoro giornaliero/stagionale tutto in un tick), dividilo o
   rendilo più leggero **senza cambiare i risultati** (stesso `state_hash` dopo 2 anni con 3 semi rispetto a prima:
   aggiungi il test).

## Vincoli
Scrivi solo in `render/`, `sim/` solo se il punto 4 lo richiede (e allora con il test di uguaglianza degli hash),
`tests/`. Non cambiare l'aspetto (foto prima/dopo identiche: confronta i pixel di una foto
`--screenshot --days=40 --hour=10` prima e dopo, tolleranza zero o quasi, e riporta la differenza).
SPDX, tipi statici, `timeout`+`nice`. **Codice entro il passo 20, rapporto entro il passo 100.**

## Prove
1. Tutti i test passano (182 + nuovi). 2. `godot --path . -s ../strumenti/misura_scatti_1000x.gd` (questa misura apre
una finestra: è permesso SOLO per questa misura, max 3 volte) → riporta FPS e fotogrammi lenti prima/dopo.
3. Confronto pixel prima/dopo.
