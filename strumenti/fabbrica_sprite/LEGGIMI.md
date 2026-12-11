# Fabbrica degli sprite · Sprite factory
Trasforma modelli 3D (anche di terzi, solo con licenza compatibile) in fogli di sprite isometrici con lo stile di
Animundi. · Turns 3D models into isometric sprite sheets in Animundi's style.

```bash
blender -b --factory-startup --disable-autoexec MODEL.blend --python rendi_animale.py -- --out OUT --name sheep --dirs 8
python3 monta_atlante.py OUT ../../progetto/prototipi/sprite/sheep
```
- Camera ortogonale 2:1 come il gioco, luce fissa, colori del materiale, contorno; 8 direzioni; ombra aggiunta nel foglio.
- Fogli ≤ 4096 px (limite del driver del Raspberry Pi 4). · Sheets ≤ 4096 px (Raspberry Pi 4 driver limit).
- `--disable-autoexec`: gli script dentro i file .blend scaricati non vengono eseguiti.

## Sorgenti · Sources
| Cartella | Autore | Licenza | Link |
|---|---|---|---|
| `sorgenti/quaternius_farm_animals/` (Cow, Horse, Llama, Pig, Pug, Sheep, Zebra + Preview.gif) | Quaternius | CC0 1.0 (scritta sulla pagina ufficiale, letta l'11/12/2026) | https://quaternius.itch.io/lowpoly-animated-animals |
Zip originale scaricato l'11/12/2026, sha256 `b4bc5f209368cafc21962934e7d676cf1cfb1f746a363086cd9f45c4385db70e`.
