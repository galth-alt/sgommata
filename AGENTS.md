# Istruzioni per chi lavora al gioco (persone e IA)

**Sgommata!** è un gioco di kart arcade per Android, in GDScript con **Godot 4.8** (renderer Mobile). Testi del gioco e commenti sono in italiano.
Questo repository è l'unica fonte: non si scambiano APK o zip. Chi modifica parte da `main` aggiornato e rimanda qui il lavoro.

## Dove guardare
1. Questo file.
2. `docs/MAPPA.md`: ogni script, a cosa serve e le sue funzioni.
3. Il file da modificare: la riga `##` in testa spiega il suo compito.

| Voglio cambiare | File |
|---|---|
| guida, drift, scatti, scia | `data/physics.json` (numeri), `core/kart_sim.gd` (regole) |
| piste | `data/tracks.json`, ma ciò che scrive un generatore (tracciato; nelle otto originali anche ostacoli, rampe, cubi, zone e scorciatoie; tutta Nastro d'Aurora) si cambia nella sua sorgente e si rigenera: `tests/check_generatori.py` segnala i ritocchi che andrebbero persi. Piste nuove in fondo all'elenco. Montecarlo si rigenera con `tools/make_montecarlo.py`, Spa e Shanghai con `tools/make_circuiti.py`, Nastro d'Aurora con `tools/make_aurora.py`. Le altre otto nascono da `tools/piste_base.json` con `tools/make_curve.py` (serpentine), poi `tests/find_shortcuts.gd` e `tools/make_curve.py --tagli`. Facoltativi: `tunnel`, `mare`, `solo_pista` (senza tagli), `sospesa` (senza bordi: si cade) |
| difficoltà dei bot | `bot_levels` in `data/physics.json`, guida in `core/bot_driver.gd` |
| caduta e ritorno in pista | `core/kart_sim.gd` (`_drop`, `_lost_step`), scena in `art/aurora.gd`, animazione in `game/kart_view.gd` |
| scorciatoie nascoste | `art/hideout.gd` |
| paesaggi | `data/landscapes.json`, modelli in `art/landscape_models.gd`, `art/harbor_models.gd`, `art/theme_models.gd` (anche ostacoli), `art/circuit_models.gd`; ostacoli in `art/obstacle_models.gd` |
| piloti e kart | `tools/make_roster.py`, che scrive `data/characters.json` e `data/karts.json` |
| oggetti | `data/items.json`, `core/item_system.gd`, icone in `game/item_art.gd` |
| comandi a schermo | `game/touch_controls.gd`, `game/gyro_steer.gd` |
| menu | `game/menu_flow.gd`, stile in `game/menu_style.gd` |
| schermata iniziale e aggiornamenti | `boot/` |
| multiplayer locale | `net/`, chat della stanza in `game/lobby_chat.gd` |
| quando suonano e si vedono gli effetti in gara (urti, turbo, conto, giri, vibrazioni) | `game/race_effects.gd` |
| suoni e musiche | `tools/make_audio.py`, `tools/make_music.py`; il campo `brano` di ogni pista sceglie la musica (importarle con `compress/mode=2`) |
| icona | `tools/make_icon.py`, poi `tools/render_icon.gd` |

## Come scorre il programma
`boot/boot.tscn` (applica l'aggiornamento scaricato) → `boot/title.tscn` (GIOCA, AGGIORNA, NOVITÀ) → `game/main.tscn` (menu, stanze) → `Race` (gara).
In gara `RaceWorld` calcola tutto a 60 passi al secondo; `Race`, `TrackView` e `KartView` disegnano soltanto.

## Regole da non rompere
- `core/` non usa nodi, grafica né casualità senza seme: il multiplayer richiede risultati identici su ogni telefono.
- In `boot/` non nominare classi del gioco (`Catalog`, `MenuStyle`...): resterebbero in memoria vecchie e l'aggiornamento non le sostituirebbe.
- Se cambi `KartSim.snapshot()` cambia anche `restore()` e `net/snap.gd`.
- Un aggiornamento dal gioco sostituisce codice, dati, immagini e suoni. **Non** può cambiare motore, permessi, icona o `project.godot`: in quel caso aumenta `SHELL` in `boot/updater.gd`, così il gioco manda a scaricare l'APK nuovo.
- Il nome del pacchetto `it.sgommata.gioco` e la chiave di firma non si cambiano: Android rifiuterebbe l'aggiornamento.
- Il gioco deve restare leggero: dopo aver toccato piste, paesaggi o modelli confronta i numeri di `tests/misure.gd` (Godot con `--headless --path . -s tests/misure.gd`) prima e dopo. Se cambia la colonna "impronta" è cambiata la guida o la gara.
- Mai mettere nel repository chiavi, password, APK o dati personali.
- Niente materiale di terzi senza licenza libera. Font: Barlow Condensed e DM Sans (OFL); forma di Montecarlo, Spa e Shanghai da bacinger/f1-circuits (MIT). Licenze in `art/menu/`.

## Pubblicare una versione
1. Fai le modifiche.
2. Aggiungi **in cima** a `data/patch_notes.json` una voce con versione più alta (`X.Y.Z`), data, titolo e novità scritte per chi gioca. Quella voce *è* la versione del gioco e il testo mostrato al primo avvio.
3. `python3 tools/versione.py && python3 tools/mappa.py`
4. `tests/tutte.sh` deve finire senza `FALLITA`. Se cambi un comportamento apposta, aggiorna anche la sua prova.
5. Manda su `main`. GitHub Actions rifà le prove e pubblica la release; i telefoni la trovano con AGGIORNA.

Senza una nuova voce in `patch_notes.json` il codice viene provato ma non pubblicato.

## Stile
- Un compito per file, con una riga `##` in testa. Commenta il perché, non il cosa.
- Tipi espliciti o `:=`, tabulazioni, nomi brevi. I numeri di gioco stanno in `data/`, non nel codice.
- `game/`, `core/` e gli altri file della 0.5.8 senza commenti interni sono stati ricostruiti da un APK: aggiungi spiegazioni quando ci lavori.
