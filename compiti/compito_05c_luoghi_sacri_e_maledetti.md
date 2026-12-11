# Compito 5c – Luoghi sacri e maledetti

## Obiettivo
Dove le persone ricordano tanti **doni** nasce un **luogo sacro**; dove ricordano tante **punizioni** nasce un
**luogo maledetto**, che le persone evitano un po'. I luoghi si vedono sulla mappa e svaniscono quando il ricordo
si spegne. Piano: `../ANALISI_MIRACOLI_E_TERRE.md` (idea 3, punto 5). NON fare pannelli né testi della Cronaca (5d).

## Come è oggi (letto dal direttore)
- `sim/belief/belief_system.gd` (5a+5b accettati): tabella per miracolo (`_miracle_*`: evento, tipo «gift» /
  «punishment», tick, x, y, testimoni, dimenticato), ricordi con forza (`_memory_*`), passaggio giornaliero
  `_daily_pass`. Funzioni pubbliche: `memories_of`, `miracle_info`, `miracles`, `faith_of`, `fear_of`, `village_mood`.
- `sim/life/life_system.gd`: comandi `life_heal/harm/kill` in `apply_command`; il posto dove gironzolare si sceglie in
  `_idle_target`, la pianta di cibo in `_food_spot` / `_search_food_from`.
- Regola dei blocchi (`sim/core/sim_system.gd`): un blocco LEGGE un altro solo con funzioni pubbliche; per CAMBIARE
  il comportamento di un altro blocco si usano **comandi** (`world.commands.push(tipo, args, tick)`, applicati al
  passo successivo da `World.step`) o eventi. Quindi `BeliefSystem` non tocca la vita: le manda un comando.
- Disegno: `render/village_renderer.gd` (`setup(life, terrain)`, mesh per chunk, ridisegno quando cambia la
  `_signature_of()`), collegato in `scenes/main.gd` (righe ~122-125 e ~207-210). Modalità foto di `main.gd`:
  `--screenshot=`, `--size=`, `--days=`, `--hour=`, `--zoom=` (vedi il commento in cima a `main.gd`).

## Cosa fare
1. **Luoghi nel blocco credenze** (a ogni nuovo giorno, dopo l'oblio):
   - per ogni miracolo NON dimenticato calcola il **peso** dei doni e delle punizioni attorno al suo luogo: somma
     delle forze dei ricordi dei vivi di tutti i miracoli entro `place_radius` caselle (Manhattan), divisa per tipo;
     conta anche quanti miracoli diversi ci sono;
   - nasce un luogo se: peso del tipo ≥ `place_threshold`, miracoli diversi di quel tipo ≥ `place_min_miracles`,
     il tipo vince sull'altro, e non c'è già un luogo vivo entro `place_radius`. Centro = luogo del miracolo che
     ha dato il peso più alto (a parità l'id evento minore). Tipo: «sacred» (doni) o «cursed» (punizioni);
   - un luogo **svanisce** quando il suo peso (calcolato allo stesso modo attorno al centro) scende sotto
     `place_threshold × place_fade_ratio`;
   - eventi nel registro: `place_born` (`subject` = id del luogo, `data` = {kind, x, y}) e `place_faded` (stessi dati
     + `days` di vita); id dei luoghi crescenti da 1; tabelle compatte, una riga per luogo, salvate in `to_dict`;
   - funzioni pubbliche: `places() -> Array[Dictionary]` (vivi, in ordine di id: id, kind, x, y, weight, born_tick),
     `place_at(x, y) -> Dictionary` (luogo vivo che copre la casella, {} se nessuno).
2. **Evitare i luoghi maledetti (comando):**
   - quando nasce o svanisce un luogo maledetto, `BeliefSystem` manda `life_avoid_area` con args
     `{"area": id_luogo, "x", "y", "radius": place_radius, "active": true/false}`;
   - `LifeSystem.apply_command` accetta `life_avoid_area` (rifiuta args non validi), tiene l'elenco delle aree
     (salvato in `to_dict`) e: in `_idle_target` non sceglie mai un punto dentro un'area attiva (se il punto
     estratto ci cade, prova la casa, poi resta dov'è); nella scelta del cibo una pianta dentro un'area si prende
     **solo se** non ce n'è un'altra raggiungibile entro la ricerca normale. I percorsi possono attraversare le aree.
   - I valori del comportamento («evitare») stanno nei dati di `data/life.json` se servono numeri.
3. **Disegno sulla mappa:** `VillageRenderer.setup(life, terrain, belief = null)` (parametro facoltativo, chiamate
   vecchie valide); se `belief` c'è disegna per ogni luogo vivo un segno sobrio nello stile del villaggio (stessi
   strumenti di poligoni già usati, niente immagini o asset esterni): **sacro** = cerchio di pietre chiare con una
   piccola fiamma dorata al centro; **maledetto** = pietre scure e una macchia viola-grigia sul terreno. Il segno deve
   leggersi a 480×320 e non coprire le persone (stesso ordine di profondità del villaggio). La firma di ridisegno
   include i luoghi. In `scenes/main.gd` passa `runner.belief` nelle due chiamate a `village.setup`.
4. **Modalità foto:** in `main.gd` aggiungi `--miracles=gift:N` / `--miracles=punishment:N` (solo in modalità foto,
   come `--days`): prima di `--days`, N comandi `life_heal` (o `life_harm` con amount 0.3, che non uccide) su persone
   vive scelte in ordine di id, uno al giorno, così dopo `--days` il luogo può esistere. Documenta l'argomento nel
   commento in cima.
5. **Dati** in `data/belief.json` + `DEFAULT_PARAMS` (il test di allineamento esiste):
   `"place_radius": 4, "place_threshold": 12.0, "place_min_miracles": 2, "place_fade_ratio": 0.4`.
   (Un miracolo nel villaggio visto da 24 persone pesa ~24: per questo servono almeno 2 miracoli diversi.)

## File che puoi cambiare
"progetto/sim/belief/belief_system.gd", "progetto/data/belief.json", "progetto/sim/life/life_system.gd" (comando
e scelta dei posti), "progetto/data/life.json" (solo se servono numeri nuovi), "progetto/render/village_renderer.gd",
"progetto/scenes/main.gd" (solo setup e `--miracles`), "progetto/tests/" (test nuovi; i vecchi non si indeboliscono).

## Vincoli
SPDX, tipi statici, nessun warning, determinismo (solo `world.rng.stream`), niente `Time` in `sim/`. `sim/` senza
nodi. Nessun asset esterno. Comandi con `timeout` e `nice`; le foto aprono una finestra: permesso SOLO per le foto
richieste qui sotto. Non fare commit. **Codice entro il passo 25, rapporto con `fine` entro il passo 100-110.**
Se `--days` alto + miracoli non basta a far nascere un luogo, scrivi i numeri veri nel rapporto, non cambiare le
soglie da solo.

## Test richiesti
- `tests/test_belief.gd`: nasce un sacro con 2 doni vicini sopra soglia; NON nasce con 1 solo miracolo; nasce un
  maledetto con punizioni; due luoghi non nascono a meno di `place_radius`; il luogo svanisce quando i ricordi si
  spengono (eventi `place_born` e `place_faded` una volta sola); comando `life_avoid_area` mandato alla nascita e
  alla fine di un maledetto; salva/riprendi e determinismo con luoghi.
- `tests/test_life.gd`: `life_avoid_area` accettato/rifiutato; con un'area attiva `_idle_target` (attraverso la
  partita, non chiamando la funzione privata se evitabile) non porta mai dentro l'area in 30 giorni; cibo dentro
  l'area preso solo se non c'è altro; area tolta con `active: false`; salvataggio dell'elenco.
- Rendering (nei file di test del render già esistenti o nuovo): con un luogo sacro e uno maledetto la mesh del
  villaggio cambia; senza `belief` tutto come prima.

## Foto richieste (in `/tmp/foto_5c/`, il direttore le guarda)
`--miracles=gift:3 --days=10 --hour=10` a 480×320 e 1920×1080; `--miracles=punishment:3 --days=10 --hour=10` a
480×320. Zoom sul villaggio. Riporta nel rapporto se il luogo è nato e dove.

## Criteri di accettazione (li controlla il direttore)
Tutti i test passano (208 + nuovi), uscita 0; `git diff --stat` solo sui file elencati; gioco senza finestra
(`--headless --quit-after 300`) senza errori; foto in cui il segno si vede; rapporto onesto.
