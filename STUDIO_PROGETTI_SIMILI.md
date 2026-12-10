# Progetti simili e regole da riusare
*11/12/2026 · ricerca dell'agente `ricercatore-fonti` (licenze lette su GitHub l'11/12) · Animundi è AGPL-3.0-or-later (dall'11/12; la GPL-3.0 si può unire, sezione 13).*

**Regola:** le idee e le formule si riusano sempre, riscritte da noi. Il **codice o i dati** si possono prendere solo se la
licenza è compatibile con AGPL-3.0, con l'ok di Carmelo e una riga in `COPYRIGHT.md`.

## Cosa si può prendere
| Progetto | Licenza | Codice/dati in Animundi? | Regole da studiare |
|---|---|---|---|
| Thrive (Godot, evoluzione) https://github.com/Revolutionary-Games/Thrive | GPL-3.0+ | ✅ codice sì (è C#: si traduce) · grafica [N.D.] → no | popolazioni: prima il cibo, poi la riproduzione, passo = 1 mese («auto-evo», «CPA») |
| Unciv (Civ V) https://github.com/yairm210/Unciv | MPL-2.0 (JSON [IPOTESI] uguale) | ✅ compatibile | tecnologie a colonne con epoca e costo, prerequisiti; edifici con costo, rendite, manutenzione, requisiti |
| biosim4 (evoluzione) https://github.com/davidrmiller/biosim4 | MIT | ✅ | sopravvivenza e nuove generazioni |
| Freeciv https://github.com/freeciv/freeciv | GPL-2.0 («or later» [N.D.]) | ⚠️ solo regole finché non si verifica «or later» | ogni abitante mangia 2 cibo; granaio da 20 a 40 per crescere (`data/civ2civ3/game.ruleset`) |
| Cataclysm DDA https://github.com/CleverRaven/Cataclysm-DDA | CC BY-SA 3.0 | ❌ solo regole (CC BY-SA 3.0 non è compatibile con GPL-3) | animali: numero di piccoli, giorni tra i parti, stagioni di riproduzione, invecchiamento (`doc/JSON/MONSTERS.md`) |
| Ingnomia (coloni) https://github.com/rschurade/Ingnomia | AGPL-3.0, grafica non libera | ❌ meglio evitare | bisogni e lavori [N.D.] |
| DwarfCorp | MIT «modificata», grafica proprietaria | ❌ | — (fermo dal 2024) |
| Polyworld | Apple Public Source 2.0 | ❌ | energia, cibo, accoppiamento [N.D.] |
| LegendsViewer-Next (Dwarf Fortress) | [N.D.] | ❌ | solo visualizzatore di storie e alberi di famiglia: idea per la nostra interfaccia |

## Modelli classici (liberi, di nessuno)
- **Utility AI** (Dave Mark, Kevin Dill, GDC 2010): ogni azione ha un punteggio dai bisogni tramite «curve»; vince il più
  alto. → cuore delle persone.
- **GOAP** (Jeff Orkin): pianificare una serie di azioni verso un obiettivo. → più avanti (mestieri complessi).
- **Lotka-Volterra** (predatori e prede) e **crescita logistica** (popolazione che sale fino a un tetto). → animali e
  vegetazione.
- **ONU World Population Prospects 2024**: fertilità e mortalità per età (pubblicazioni CC BY 3.0 IGO, dati [N.D.]).
  → curve di nascita e morte credibili (solo come riferimento, i numeri li scriviamo noi).

## Ordine consigliato per il prototipo
1. **Utility AI** → bisogni e azioni delle persone (compito 3).
2. **Cataclysm (regole) + Lotka-Volterra** → animali con stagioni, piccoli, equilibrio predatori/prede.
3. **Freeciv (regole) / Thrive** → villaggio che cresce col cibo, carestie.
4. Più avanti: **Unciv** per lo schema delle tecnologie.

Genealogie e storia: nessun progetto aperto buono → le progettiamo noi (Dwarf Fortress, chiuso, solo come ispirazione).
