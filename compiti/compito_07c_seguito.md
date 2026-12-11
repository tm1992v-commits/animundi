# Compito 7c – seguito (dal direttore)

Buon lavoro di impostazione, e grazie del rapporto onesto. Si completa: **non** ripristinare, parti da dove sei.

## Decisioni
- **Porta:** usa solo i fotogrammi 0 (porta verso +y) e 3 (porta verso +x), così la porta si vede sempre. Controlla
  sui pixel di un fotogramma (colore della porta in `componi_casa.py`) che la porta stia davvero su quel lato. Se
  non è così, correggi la tabella e scrivilo.
- **`ui/text_format.gd`:** autorizzato a toccarlo per aggiungere la chiave «In casa» / «At home» in `UIText.ALL_KEYS`.
- **Pesi strada < 1:** va bene anche se i percorsi non sono minimi. In alternativa metti i costi normali a 1 e le
  strade al minimo 1 (`road_weight` ≥ 1 sulle caselle NON strada: per esempio prato 1,6 e strada 1), così la Manhattan
  resta ammissibile. Scegli tu e scrivi perché.
- **`_route_usable`:** non scandire tutto il cammino a ogni decisione. Tieni un contatore `structures_version` che
  sale quando nasce una struttura, e ricontrolla il cammino solo se è cambiato dall'ultima volta.

## Ordine (fermati e verifica dopo ognuno)
1. Correggi i 4 errori di parse e fai passare `godot --headless --check-only` sui file toccati.
2. `_ensure_village()` per i salvataggi vecchi, `_trace_all_roads()` dopo la fondazione.
3. Adatta i test esistenti che falliscono (`test_life.gd`, `test_house_sprites.gd`, il banco
   `bench/run_life_sim.gd`), **senza indebolirli**: un obiettivo «magazzino» ora vuol dire «porta del magazzino».
   Tutti i test devono passare.
4. Test nuovi dei criteri di accettazione (nessuno su strutture per 5 anni su 3 semi; porte raggiungibili;
   `indoors`; salvataggio vecchio; determinismo).
5. Banco 60 anni seme 12345: numeri prima/dopo (prima: 5496 ms/anno, 62 vivi, 17 case).
6. Renderer: `village_renderer.gd` legge tipo, direzione e caselle dal villaggio (casa di pietra su 2 caselle) e
   disegna le strade; `people_renderer.gd` non disegna chi è `indoors`; scheda «In casa».
7. Foto `docs/screenshots/strade_*.png` (480×320, 1280×720, 1920×1080, `--days=12`).

Se finisci i passi prima della fine, fermati al punto 5 con tutto verde piuttosto che lasciare di nuovo il progetto
rotto: **a ogni `fine` il progetto deve compilare e i test devono passare**.
