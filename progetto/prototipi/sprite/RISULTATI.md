# Prototipo sprite – risultati (11/12/2026) · Sprite prototype – results
Pecora CC0 (Quaternius) resa con `strumenti/fabbrica_sprite`; 8 direzioni, riposo/camminata/corsa/morte, 184 fotogrammi
in un foglio 1536×936 (675 KB PNG). Tutte le pecore = 1 MultiMesh, nessun nodo per animale. Prova sul PC, isola intera
in vista, 14 s. · Measured on the dev PC, whole island in view.

| Animali | FPS | CPU (un core) | RAM | Memoria video | Aggiornamento animali per fotogramma |
|---|---|---|---|---|---|
| 0 | 58 | 12% | 195 MB | 15,9 MB | – |
| 300 | 58 | 19% | 210 MB | 23,2 MB | 1,1 ms |
| 3000 | 58 | 72% | 210 MB | 23,3 MB | 9,9 ms |

- [DATO] La GPU non è il limite (FPS uguali fino a 3000); il costo è il ciclo GDScript che aggiorna gli animali (~3,3 µs
  ciascuno per fotogramma). Foglio con mipmap: +7 MB di memoria video.
- [STIMA] Pi 4 (CPU ~4-5 volte più lenta): 300 animali ~5 ms per fotogramma, va bene; 3000 no senza le ottimizzazioni
  O11-O12 di `OTTIMIZZAZIONI.md` (aggiornare solo gli animali sullo schermo, scrivere tutti i dati in un colpo con
  `MultiMesh.buffer`, cambiare fotogramma solo 8 volte al secondo).
- Difetto Godot trovato: nel renderer Compatibility le `varying` in fragment() arrivavano sbagliate nelle MultiMesh 2D;
  risolto calcolando l'UV in vertex().

## Da risolvere prima del gioco vero · To solve before the real game
1. **Profondità**: gli animali stanno su un livello sopra il terreno, quindi passano davanti agli alberi e alle colline.
   Soluzione proposta: alberi e oggetti come sprite nello stesso livello ordinato per profondità (o un livello per chunk).
2. Stile: la pecora è più «3D» del resto del mondo; provare luce più piatta o una tavolozza ridotta in `rendi_animale.py`.
3. Animazioni che mancano nel pacchetto (mangiare, dormire): fotogrammi nostri in Blender o il pacchetto «Ultimate»
   (Google Drive di Quaternius bloccato per troppi download l'11/12, da riprovare).

Foto: `docs/prototipi/sprite_prima_dopo.png`, `docs/prototipi/sprite_300_pecore_isola.png`.
