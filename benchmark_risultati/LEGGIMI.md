# Risultati dei benchmark
`pc_2026-12-11.csv`: PC i7-7700HQ, Godot 4.7.2, headless, carico SINTETICO (non ancora persone vere), 11/12/2026.
Comando: `godot --headless --path progetto -s res://bench/run_bench.gd -- --out="PERCORSO.csv"` (percorso tra virgolette!).

| Abitanti | ms per tick | Velocità max (1x = 1 tick/s) | Salvataggio |
|---|---|---|---|
| 100 | 0,31 | 3.239x | 5 KB |
| 1.000 | 3,0 | 330x | 37 KB |
| 2.500 | 7,5 | 133x | 89 KB |
| 5.000 | 15,1 | 66x | 177 KB |
| 10.000 | 30,5 | 33x | 353 KB |
| 20.000 | 59,6 | 17x | 705 KB |

- [DATO] Costo lineare: ~3 µs per abitante per tick. Percorso A* su 128×128: 0,29 ms l'uno.
- [DATO] Salvataggio e caricamento sotto i 2 ms anche con 20.000 abitanti; ricarica identica (hash) in tutti i casi.
- [DATO] RAM dei dati: ~36 byte per abitante (dal file salvato); la RAM del processo non cambia in modo misurabile (~100 MB = Godot).
- [STIMA] Il costo viene dal giro su TUTTI gli abitanti a ogni tick (bisogni + passo). Aggiornando i bisogni solo al
  momento della decisione e muovendo solo gli abitanti vicini alla camera, il costo può scendere di molto.
- [N.D.] Con la grafica accesa, e sul Raspberry: da misurare.
