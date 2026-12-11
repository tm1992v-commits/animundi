# Compito 7b – Case Kenney nel gioco vero (scala 0,6)

## Obiettivo
Carmelo ha visto la prova 7a (`docs/prototipi/kenney_prima_dopo_1280.png`, `kenney_dopo_scala06_1280.png`) e ha
scelto: **case Kenney a scala 0,6**, **alberi: restano i nostri** (gli alberi Kenney verde-acqua stonano).
Ora le case Kenney entrano nel gioco vero al posto delle case disegnate oggi da `render/village_renderer.gd`.

## Parti (una alla volta, ognuna verificata prima della successiva)
1. **Pareti più chiare.** Nella prova le pareti visibili escono a ~0,35× del colore della tavolozza (troppo cupe).
   In `strumenti/fabbrica_sprite/stile_animundi.py` aggiungi un'opzione di luce per gli OGGETTI (es. luce più alta
   o un po' di luce ambiente) senza cambiare la pecora: la pecora deve uscire con lo stesso md5
   `03fac3d5d81fc06d5637f985ec079296`. Rifai `casa_legno` e `casa_pietra`. Misura: colore medio delle pareti
   ≥ 0,6× la tavolozza.
2. **Più varietà (facoltativo, se semplice):** 3-4 case diverse montate con `componi_casa.py` (legno, pietra,
   intonaco; con e senza comignolo), così il villaggio non è tutto uguale. Una casa in costruzione se il gioco ha
   case non finite (guarda come le disegna `village_renderer.gd`).
3. **Nel gioco:** sposta i fogli definitivi in una cartella del gioco (es. `progetto/assets/sprite/case/`), e fai
   disegnare a `village_renderer.gd` lo sprite della casa (scala 0,6 × `scale` del JSON, direzione scelta in modo
   stabile dalla casella) al posto della casa disegnata. **Ordine di profondità**: le case devono stare dietro alle
   persone e agli alberi più in basso sullo schermo e davanti a quelli più in alto: usa `render/depth_order.gd`
   (leggilo, c'è già una regola) invece di inventarne una nuova. Luoghi sacri/maledetti e selezione restano uguali.
4. **Persone (solo prova, non nel gioco):** nella foto della prova 7a le persone Kenney a 15 px sono piccole e
   scure. Rifai una foto di confronto con le persone a 1,5× e con la luce nuova, in `docs/prototipi/`, e scrivi il
   tuo parere: le decide Carmelo.

## File
Modificabili: "strumenti/fabbrica_sprite/", "progetto/render/village_renderer.gd", "progetto/assets/sprite/",
"progetto/tests/" (un test nuovo che controlla che il renderer carichi i fogli e scelga la casa in modo stabile),
"progetto/prototipi/sprite_kenney/", "docs/prototipi/", "docs/screenshots/".
NON toccare: `progetto/sim/`, `progetto/project.godot` (se l'editor lo riscrive: `git show HEAD:progetto/project.godot > progetto/project.godot`),
`sorgenti/`, `COPYRIGHT.md` (lo aggiorna il direttore).

## Vincoli
SPDX AGPL-3.0-or-later; nessun file di terzi nuovo; `nice` e `timeout`; un solo Blender alla volta; niente commit.
Renderer Compatibility; fogli ≤ 4096 px; niente nodi per ogni casa se le case sono tante (MultiMesh o disegno unico,
come per le pecore). **Codice entro il passo 20, rapporto con `fine` entro il passo 100.** Dopo 2 tentativi falliti
su una parte: fermati, scrivi cosa hai visto, passa alla successiva.

## Criteri di accettazione (li controlla il direttore guardando le foto)
- Foto del gioco vero con `--days=12` a 480×320, 800×480, 1280×720, 1920×1080 in `docs/screenshots/case_kenney_*.png`:
  case Kenney a 0,6, pareti chiare, nessuna persona/albero disegnato dalla parte sbagliata.
- Pecora identica (md5). `run_tests.gd` tutti passati (oggi 245) + il test nuovo.
- FPS a 1280×720 non più bassi di prima (misura prima/dopo nella stessa sessione).
- Rapporto onesto: cosa è fatto, cosa no, misure.
