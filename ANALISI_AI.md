# Animundi – Analisi del sistema AI personalizzabile (punti 8, 9, 10 del documento aggiornato)
*11/12/2026 · Claude (Opus) · stato: **BOZZA DA APPROVARE**. Nessun codice AI scritto. Fonti ufficiali lette l'11/12
dall'agente `ricercatore-fonti` (link in fondo). [DATO] verificato · [STIMA] · [IPOTESI] · [N.D.] non disponibile.*

---

## 0. In breve
- **Si può fare**, ed è già compatibile con quello che abbiamo costruito: il mondo cambia solo tramite **comandi**
  controllati e registrati. L'AI sarà solo un altro modo di **proporre** comandi o contenuti, sempre con la tua
  approvazione. Se l'AI è spenta, il mondo vive uguale (regola già scritta nel progetto).
- **Un solo «linguaggio» per quasi tutti:** DeepSeek, OpenAI e Ollama (modelli sul proprio PC) parlano lo stesso
  formato (OpenAI Chat Completions). Anthropic va meglio col suo formato nativo. → **2 adattatori** coprono tutto.
- **DeepSeek Flash** esiste davvero: nell'API si chiama `deepseek-flash` [DATO]. Proposto come predefinito, non obbligatorio.
- **La parte difficile è la chiave**: Godot non ha un portachiavi del sistema e la sua cifratura dei file è debole
  [DATO]. Serve il portachiavi del sistema operativo; dove non c'è, la chiave vale solo finché il gioco è aperto.
- **Quando:** dopo il prototipo (persone, animali, salvataggio, poteri). Prima il mondo deve reggersi da solo.

---

## 1. Architettura AI multi-provider (punto 8)

### 1.1 Dove sta
```
 SIMULAZIONE (sim/)  ◀── comandi ──  INTERFACCIA (ui/)  ◀──  AI (ai/)  ──▶  provider (internet o PC locale)
        │                                 ▲                   │
        └──── eventi ────────────────────┘                   └── CREDENZIALI (portachiavi del sistema)
```
- `ai/` è un blocco **separato**: la simulazione non sa che esiste. Nessun file di `sim/` importa niente da `ai/`.
- L'AI non scrive mai nei dati del mondo: produce **proposte** (JSON) → validazione → anteprima → **tuo ok** →
  diventano **comandi** nella stessa coda dei poteri divini → finiscono nel Libro degli interventi con la nota «via AI».

### 1.2 I pezzi (nomi in inglese nel codice, come chiedi)
| Pezzo | Cosa fa |
|---|---|
| `AIProviderManager` | Sceglie provider e modello per ogni tipo di attività, applica limiti e timeout, tiene il registro d'uso |
| `OpenAIChatAdapter` | Formato Chat Completions: **DeepSeek, OpenAI, Ollama, altri compatibili, endpoint personalizzati** |
| `AnthropicMessagesAdapter` | Formato nativo Messages di Anthropic (il loro accesso «compatibile OpenAI» è dichiarato solo per prove [DATO]) |
| `CapabilityMatrix` | File di dati: per ogni modello cosa sa fare (JSON semplice, schema JSON, strumenti, streaming, visione, contesto, ragionamento) |
| `CredentialStore` | Salva/legge/cancella la chiave nel portachiavi del sistema (vedi §2) |
| `ContextBuilder` | Prepara SOLO i dati necessari alla richiesta e li mostra prima dell'invio |
| `ResponseValidator` | Controlla la risposta: JSON valido → schema → limiti numerici → regole del mondo |
| `ProposalPreview` (ui) | Anteprima, modifica, approva/rifiuta |
| `PromptLibrary` | Modelli di richiesta in file, versionati, importabili/esportabili (§3) |
| `UsageLog` | Richieste, token (quando il provider li dà), modello, durata, errori. Mai chiavi, mai testi se non lo vuoi |

### 1.3 Provider: cosa sappiamo oggi
| | DeepSeek | OpenAI | Anthropic (nativo) | Ollama (locale) |
|---|---|---|---|---|
| Formato | Chat Completions (anche Anthropic e Responses) | Chat Completions, Responses | Messages | Chat Completions |
| JSON semplice | sì (`json_object`; la risposta può arrivare vuota: va gestito) | sì | — | sì |
| Schema JSON rigido | [N.D.] | sì | sì | sì (campo `format`) |
| Strumenti (tool calling) | sì (rigido in beta) | sì | sì | sì (senza `tool_choice`) |
| Visione | solo Flash | sì | sì | sì (base64) |
| Contesto | 1M | 1,05M | 1M | dipende dal modello |
| Costo | Flash 0,15 $ in / 0,60 $ out per milione di token (doppio nelle ore di punta) | da 0,10/0,50 a 8/40 $ | da 0,10/0,50 a 8/40 $ | gratis (gira sul PC) |
- **Conseguenza:** non usiamo lo «schema rigido» come requisito, perché DeepSeek non lo garantisce [N.D.]. Chiediamo
  JSON semplice + **la nostra validazione** sempre (che serve comunque: un JSON valido può avere valori assurdi).
- **I nomi dei modelli e i prezzi stanno in un file di dati con la data**, non nel codice: cambiano spesso. La stima
  dei costi si mostra solo se c'è un prezzo con data; altrimenti si mostrano solo i token.
- **Streaming** (testo che arriva a pezzi): utile solo per le spiegazioni lunghe. In Godot richiede `HTTPClient` a
  basso livello [IPOTESI] e **non funziona nella versione web** [DATO]. → prima versione senza streaming.
- Ogni provider si verifica con un **test di connessione** reale prima di essere dato per «supportato». Niente
  promesse di compatibilità universale.

---

## 2. Sicurezza delle chiavi e dei dati (punto 9)

### 2.1 Dove salvare la chiave
| Sistema | Soluzione | Stato |
|---|---|---|
| Linux (PC, Raspberry con desktop) | Portachiavi via `secret-tool` (pacchetto `libsecret-tools`), chiave passata da **stdin**, mai negli argomenti (si vedrebbero con `ps`) | [DATO] lo strumento esiste; installato di serie su Mint/Raspberry Pi OS [N.D.] |
| Raspberry senza desktop | Nessun portachiavi aperto [IPOTESI] → **chiave solo per la sessione** (in memoria, si reinserisce a ogni avvio) | da provare |
| Windows | Credential Manager (`CredWrite`/`CredRead`): serve codice nativo → candidato plugin **godot-keyring** (MIT, compatibile con AGPL; poco maturo: 21 commit, nessuna release) | da valutare, **serve il tuo ok** per usarlo |
| macOS | Keychain; il comando `security` con la password negli argomenti è insicuro [DATO] → codice nativo o plugin | rimandato |
| Android | Keystore protegge chiavi crittografiche, non testi [DATO]; nessuna API in Godot [N.D.] | rimandato |
| Web | Nessun modo sicuro + limiti CORS | AI **non disponibile** nella versione web |
- **Mai** la cifratura dei file di Godot per le chiavi: usa l'MD5 della password senza «sale» [DATO, dal codice di
  Godot]; e se la password sta nel gioco, chiunque la trova.
- Se il portachiavi non c'è: **non si salva niente in chiaro**. Si offre «usa solo per questa sessione».

### 2.2 Dove la chiave non finisce mai
Salvataggi del mondo · file delle civiltà o dei contenuti · prompt (anche esportati) · registri d'uso · log di Godot ·
repository GitHub · pacchetti distribuiti · messaggi d'errore mostrati a schermo. Un **test automatico** cercherà la
chiave di prova in tutti i file prodotti dal gioco dopo una sessione: se la trova, il test fallisce.

### 2.3 Collegamento
Diretto dal programma dell'utente al provider, HTTPS con controllo dei certificati (`TLSOptions.client()` [DATO]).
Nessun server nostro, nessuna nostra chiave dentro il gioco: **paga l'utente il suo provider**.

### 2.4 Privacy
- Prima di ogni invio: riquadro «Cosa sto mandando» (es. «la specie Cervo, la regione selezionata, 12 eventi»).
- Mai tutto il mondo: il `ContextBuilder` ha un tetto di dimensione e sceglie solo ciò che serve.
- Pagina «Privacy» semplice nelle impostazioni: chi riceve i dati, che li riceve il provider scelto secondo le sue condizioni.

### 2.5 Costi
Limiti configurabili (richieste al giorno, token per richiesta), **conferma** sopra una soglia, **nessuna richiesta
automatica** di serie, modello economico per i compiti semplici e più potente per quelli complessi (scelta per attività).

---

## 3. Libreria di prompt e regole (punto 10)

### 3.1 Prompt
- File in `data/prompts/` (uno per modello di richiesta): `id`, `versione`, `attività` (specie, pianta, edificio,
  cultura, tecnologia, evento, regola, analisi…), testo con segnaposti (`{regione}`, `{clima}`…), **schema della
  risposta** (in `data/schemas/`), livello consigliato (economico/potente).
- Uguali per tutti i provider: le differenze le gestisce l'adattatore.
- Modificabili, duplicabili, esportabili/importabili come **pacchetti** (file zip con elenco e versioni); quelli
  predefiniti documentati e numerati.

### 3.2 Regole strutturate (il «laboratorio avanzato»)
Un **motore di regole** interno, utile anche SENZA AI (le puoi scrivere tu o i modder):
```json
{ "id": "migrazione_per_fame", "versione": 1, "attiva": true,
  "evento": "controllo_giornaliero", "soggetto": "branco",
  "condizioni": [ {"misura": "giorni_senza_cibo", "op": ">=", "valore": 10} ],
  "azioni": [ {"tipo": "aumenta_probabilita", "di": "migrazione", "verso": "regione_con_piu_cibo", "quanto": 0.3} ],
  "limiti": {"max_per_anno": 2}, "priorita": 5, "durata_giorni": 30, "attesa_giorni": 60 }
```
- Le **misure** e le **azioni** possibili sono un elenco chiuso, scritto da noi e testato. L'AI può solo combinarle.
- Ogni regola si verifica (schema + limiti), si prova in un **mondo di prova** separato prima di attivarla, si
  disattiva con un interruttore, si esporta.
- **Nessun codice generato dall'AI viene eseguito** nella prima versione. Codice vero: solo molto più avanti, in un
  ambiente separato, con controlli e il tuo ok esplicito (come chiede il documento).

### 3.3 Assistente divino (linguaggio naturale)
«Crea una foresta qui» → l'AI risponde con **chiamate a funzioni autorizzate** (le stesse dei poteri divini:
`terrain_set_biome`, `spawn_species`…) → anteprima → tuo ok → comandi. Le domande («perché questo regno è in crisi?»)
usano la cronaca e i dati: l'AI legge, non scrive.

---

## 4. Fattibile / sperimentale / rimandato
| | |
|---|---|
| ✅ Fattibile | Adattatori Chat Completions e Messages, test di connessione, JSON + validazione + anteprima, prompt in file, registro d'uso, limiti |
| 🧪 Da sperimentare | Portachiavi su Raspberry e Windows; qualità delle specie generate da DeepSeek Flash; assistente divino con strumenti; motore di regole |
| 🍓 Pesante per Raspberry | Modelli locali (Ollama) sul Raspberry stesso [STIMA: troppo lenti]; con provider online il Raspberry fa solo da client e va bene |
| ⏳ Rimandato | Streaming, macOS/Android/web, codice generato dall'AI, condivisione online di pacchetti |

## 5. Rischi
| Rischio | Cosa facciamo |
|---|---|
| Chiave rubata o finita in un file | Portachiavi o sola sessione; test automatico che la cerca in tutti i file |
| Risposte assurde o pericolose per il mondo | Validazione a 4 livelli + anteprima + ok; mai applicazione automatica |
| Provider che cambiano modelli e prezzi | Nomi e prezzi in file con data; test di connessione |
| Costi inattesi per l'utente | Limiti, conferme, niente richieste automatiche |
| L'AI diventa una stampella del mondo | Regola: la simulazione non chiama mai l'AI; benchmark sempre con AI spenta |
| Plugin di terzi per il portachiavi | Solo con licenza compatibile (MIT ok) e tuo ok; lettura del codice prima |

## 6. Nella roadmap
Dopo la fase 5 (salvataggio e misure) → **Fase 6-bis «AI base»**, con il primo test che chiedi:
configurare un provider (DeepSeek Flash predefinito) → inserire e salvare la chiave in modo sicuro → test di
connessione → «genera una specie animale» → JSON → validazione → anteprima → approvazione → la specie nasce nel mondo.
Prima serve il blocco **animali con specie da file di dati** (fase 3), così la specie generata ha un posto dove vivere.

## 7. Cosa ti chiedo di decidere (dopo aver letto)
1. Approvi questa architettura AI?
2. Su Windows: possiamo valutare il plugin `godot-keyring` (MIT) quando arriveremo lì?

---
**Fonti (lette l'11/12/2026):** https://api-docs.deepseek.com/ · https://api-docs.deepseek.com/quick_start/pricing ·
https://api-docs.deepseek.com/guides/json_mode · https://api-docs.deepseek.com/guides/tool_calls ·
https://developers.openai.com/api/docs/models · https://developers.openai.com/api/docs/guides/structured-outputs ·
https://platform.claude.com/docs/en/about-claude/models/overview · https://platform.claude.com/docs/en/api/openai-sdk ·
https://platform.claude.com/docs/en/build-with-claude/structured-outputs · https://docs.ollama.com/api/openai-compatibility ·
https://docs.ollama.com/capabilities/structured-outputs · https://docs.godotengine.org/en/stable/classes/class_httpclient.html ·
https://docs.godotengine.org/en/stable/classes/class_httprequest.html · https://docs.godotengine.org/en/stable/classes/class_tlsoptions.html ·
https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html ·
https://github.com/godotengine/godot/blob/master/core/io/file_access_encrypted.cpp ·
https://packages.debian.org/stable/libsecret-tools · https://manpages.debian.org/trixie/libsecret-tools/secret-tool.1.en.html ·
https://learn.microsoft.com/en-us/windows/win32/api/wincred/nf-wincred-credreadw ·
https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cmdkey · https://github.com/shomykohai/godot-keyring
