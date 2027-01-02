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
| cilindrate | `cc`, `cc_spinta`, `cc_sterzo` in `data/physics.json`; prova `tests/test_cc.gd` |
| piste | `data/tracks.json`, ma ciò che scrive un generatore (tracciato; nelle otto originali anche ostacoli, rampe, cubi, zone e scorciatoie; tutta Nastro d'Arcobaleno) si cambia nella sua sorgente e si rigenera: `tests/check_generatori.py` segnala i ritocchi che andrebbero persi. Piste nuove in fondo all'elenco. Montecarlo si rigenera con `tools/make_montecarlo.py`, Spa e Shanghai con `tools/make_circuiti.py`, Nastro d'Arcobaleno con `tools/make_aurora.py`. Le altre otto nascono da `tools/piste_base.json` con `tools/make_curve.py` (vertici `[x, y, quota, raggio]`: rettilinei veri e curve di larghezza diversa, circa 60-70% di dritto e 6-9 curve al km come nei circuiti reali), poi `tests/find_shortcuts.gd` e `tools/make_curve.py --tagli`. Facoltativi: `tunnel`, `mare`, `solo_pista` (senza tagli), `sospesa` (senza bordi: si cade) |
| dislivelli, curve inclinate | campi `rilievi` e `pieghe` in `tools/piste_base.json` e `tools/make_aurora.py` (poi si rigenera), forme in `core/rilievi.gd`; quanto contano salite, discese, creste e inclinazione: `pendenza` in `data/physics.json`. Montecarlo, Spa e Shanghai non ne hanno e la loro guida resta uguale. Chi mette qualcosa accanto alla strada usa `Strip.side` (quota sul bordo), non `pts + right`. Prova `tests/test_dislivelli.gd` |
| strisce dello scatto per terra | `tools/make_strisce.py`, che scrive `pads` in `data/tracks.json` (va rilanciato per ultimo se cambi un tracciato, rampe, cubi, ostacoli o scorciatoie); si accendono con `strisce` in `data/physics.json`, disegno in `art/luci.gd` (`ramp`) |
| larghezza delle piste | `width` in `data/tracks.json` (Nastro d'Arcobaleno: `tools/make_aurora.py`) |
| menu di pausa | `game/options_panel.gd`; in pausa `Sound.hush` lascia solo la musica |
| salti acrobatici | rampe con `"salto": true` in `tools/piste_base.json` (poi `tools/make_curve.py`), numeri `stunt` in `data/physics.json`, regole in `core/kart_sim.gd` (`_launch`, `_touch_down`), rampa in `art/trampolino.gd`, ali e capriole in `game/stunt_view.gd`; prova `tests/test_salti.gd` |
| cosa c'e' sotto i salti (ruscello, mare, vasca, spuntoni) | campo `sotto` della rampa in `tools/piste_base.json`; posto e lunghezza `TRAP_AT`, `TRAP_LEN` in `core/track_path.gd`, effetto in `surfaces` di `data/physics.json` e nel passo di `core/kart_sim.gd`, disegno in `art/insidie.gd`. `solo_andata` toglie la rampa quando si corre al contrario. Prova `tests/test_salti.gd` |
| girare pilota e kart nel menu | `game/menu_showroom.gd` (`_touch`, `_steered`): dito, mouse o levetta destra; prova `tests/test_vetrina.gd` |
| grande planata di Nastro d'Arcobaleno | in `tools/make_aurora.py`: rampa con `volo` (metri al massimo) e `gravita`, rilievo `dirupo`, ostacoli con `aereo`; regole in `core/track_path.gd` (`soar`, `flight_y`), anelli in `art/trampolino.gd` (`_rings`). Una pista con `volo` non si corre al contrario. Prova `tests/test_salti.gd` |
| annuncio della pista (sipario, riprese dall'alto) | `game/herald.gd` (durate in testa al file; `showpiece` sceglie il tratto da mostrare), chiamato da `game/main.gd` (`_announce`). Nelle prove senza schermo è spento: si accende con `-- --annuncio`. Prova `tests/test_annuncio.gd` |
| colori di Nastro d'Arcobaleno | `art/aurora.gd` (strada, veli, arcobaleni), bande della pista in `game/track_view.gd` |
| difficoltà dei bot | `bot_levels` in `data/physics.json`, guida in `core/bot_driver.gd` |
| caduta e ritorno in pista | `core/kart_sim.gd` (`wheels_on`, `_drop`, `_lost_step`), scena in `art/aurora.gd`, animazione in `game/kart_view.gd` |
| scorciatoie nascoste | `art/hideout.gd` |
| Bosco delle Lucciole: albero gigante, sciami, orizzonte | `art/lucciole.gd`; luna in `art/cielo.gd`; strada viva (riflessi e venature): campo `vena` nel `look` della pista, disegno in `Materia.ROAD` |
| spettacolo di ogni mappa (lanterne, balene, aurora, vulcani, aerei, mongolfiere, ologramma, faro, dirigibile, drago) e sagome all'orizzonte | `art/meraviglie.gd`, una funzione per scenario; si muove tutto nella scheda grafica. `_spin` fa girare in tondo, `_rail` segue la strada. Niente deve entrare in pista: prova `tests/test_meraviglie.gd` |
| colori e carattere di una pista | `look` in `data/tracks.json`: `colore` (vivacita'), `vivo` (riflessi della strada), `vena` (venature luminose); colori delle nuvole in `LOOKS` di `art/cielo.gd` |
| volume degli oggetti lontani | `scolpito` in `art/materia.gd` (lato al sole e lato in ombra anche dove le ombre non arrivano), `LOD` in `game/race.gd`, foschia in `game/track_view.gd` |
| paesaggi | `data/landscapes.json`, modelli in `art/landscape_models.gd`, `art/harbor_models.gd`, `art/theme_models.gd` (anche ostacoli), `art/place_models.gd` (edifici dei luoghi e arredi accanto al muretto: `edge` in `data/landscapes.json`), `art/circuit_models.gd`; ostacoli in `art/obstacle_models.gd` |
| piloti e kart | `tools/make_roster.py`, che scrive `data/characters.json` e `data/karts.json` |
| oggetti: regole | `data/items.json` (numeri), `core/item_system.gd` (in testa: come aggiungerne uno), probabilità in `core/item_odds.gd`, collisioni in `core/item_hit.gd`, effetti su chi li subisce in `core/kart_sim.gd` |
| cubi presi da chi e' ospite in rete | `ItemSystem._shared` (vale anche per lui il cubo che vedeva ancora; tetto `item_box_late` in `data/physics.json`), `Net.late_of`, `NetRacer._grab` (sparisce subito sul suo schermo); prova `tests/test_cubi_rete.gd` |
| oggetti: aspetto | icone `game/item_icons.gd`, modelli `game/item_art.gd`, effetti sul kart `game/kart_powers.gd`, panna sullo schermo `game/splat_view.gd`; `tests/preview_items.gd` disegna `docs/oggetti.png` |
| bordi, muretti, passaggi fra strada e scorciatoie | `core/track_path.gd` (`locate`, `walled`), disegno in `game/track_view.gd`. Per vedere le collisioni vere: F3 o `-- --hitbox` nelle build di sviluppo (`game/hitbox_view.gd`) |
| arrivo, podio, risultati | `game/finish_banner.gd` (fascia dell'arrivo), `game/podium.gd` (podio 3D sulla pista), `game/results_view.gd` (classifica e riquadri) |
| numero di giri della gara | consigliato: `laps` in `data/tracks.json`; scelta: `Settings.v.laps` e `net.setup.laps` (0 = consigliato), regola in `RaceWorld.laps_for` |
| modalità di gioco (elenco, coppe, punti, chi passa il turno, tappe) | `core/modes.gd` prepara ogni partita (`plan`, `next`, `table`); scelta nel menu in `game/menu_flow.gd`, nella stanza in `game/main.gd` (`_room_picks`), risultati in `game/results_view.gd`. Prove `tests/test_modi.gd` (regole), `tests/test_menu_modi.gd` (schermate), `tests/net_modi.sh` (rete) |
| Contro il tempo | `core/clock_rules.gd` (secondi iniziali e regalati), archi in `game/gates.gd` |
| Gran Premio | due tappe sulla stessa pista (`Modes.qualifying` = la prima); giri e regole della qualifica in `core/qualy_rules.gd` (`RaceWorld.alone`: niente urti ne' scie), tabella dei tempi in `game/results_view.gd` (`_grid`) |
| Eliminazione senza pause, portale | `game/relay.gd`: una `Race` per mappa, tutte preparate prima del via; distanza di apertura, attese e disegno dello squarcio in testa al file. Passaggio di un kart: `Race.join`, `KartSim.cross`. In rete: `Net.route`. Classifica per chi e' fuori: `game/live_table.gd`. Prove `tests/test_portale.gd`, `tests/net_modi.sh` |
| distanza fra i kart al via | `griglia` in `data/physics.json`; prova `tests/test_griglia.gd` |
| aspetto dei piloti | `art/kart_model.gd`, dettagli da vicino (bocca, sopracciglia, vestiti) in `art/pilot_trim.gd`; poi si rifanno i modelli della schermata iniziale e i ritratti del menu (righe sotto); `tests/test_piloti.gd` trova pezzi staccati, coperti o che sfarfallano |
| regole a sorpresa | `core/twists.gd` |
| fantasma, guardare la gara da eliminati | `game/ghost.gd` (prova `tests/test_fantasma.gd`); `game/watch_bar.gd` e `Race._spectate` |
| allenamento, tempi sul giro, record | `Race.practice`, `RaceWorld.marks`; salvataggio in `game/records.gd`, schermata in `game/records_view.gd`; prova `tests/test_allenamento.gd` (con una cartella come argomento salva le foto) |
| Gazzosa: quanto si avvicina al primo | `rocket_gap`, `rocket_gap_time` in `data/physics.json`, regola in `ItemSystem._leash`; prova `tests/test_razzo.gd` |
| archi attorno al kart: chi e' dietro o di fianco | `game/rival_tags.gd` (distanze, quanti, spessore in testa al file); prova in `tests/test_view.gd` |
| telecamera, guardare dietro | `game/race.gd` (`_look_back`), pulsante in `game/touch_controls.gd` (tasto C) |
| gamepad | `game/pad.gd` (tipi di pad in `TYPES`; tasti di partenza in `START`, differenze di un tipo in `OWN`, nomi in `NAMES`; selezione nei menu), `game/pad_panel.gd` (schermata per scegliere il tipo e cambiare i tasti), `boot/title.gd` (`_input`, schermata iniziale); una schermata nuova deve comparire in `pad_scope` di `game/main.gd`, `game/race.gd` o `game/menu_flow.gd`. Prova `tests/test_pad.gd` |
| comandi a schermo | `game/touch_controls.gd`, `game/gyro_steer.gd`; posto in `game/hud_layout.gd`, disegno in `game/hud_skin.gd` |
| HUD in gara: stili, posti, aspetto | `game/hud_layout.gd` (stili, posti di partenza, scelte di chi gioca), `game/hud_skin.gd` (disegno nei tre stili), `game/hud_piece.gd` (un elemento), `game/hud_view.gd` (dati della gara), schermata HUD in `game/hud_panel.gd`, Personalizza in `game/hud_editor.gd`. Un elemento nuovo va in `spec`, `NAMES`, `HudSkin.draw` e `sample`. Prova `tests/test_hud.gd` |
| menu | `game/menu_flow.gd` (riquadri a sinistra, scelta in grande a destra), opzioni in `game/menu_options.gd`, pilota e kart animati in `game/menu_showroom.gd` (`KartModel.stand`, `pose`), ritratti dei riquadri in `art/menu/ritratti/` (si rifanno con `tools/render_ritratti.gd` se cambiano modelli o colori), passaggi fra schermate e tasto indietro in `game/main.gd` (`back`, `home`), stile in `game/menu_style.gd` |
| schermata iniziale e aggiornamenti | `boot/`; pianetino animato in `boot/pianeta.gd` (passo, inclinazione), modelli gia' pronti in `art/titolo/`: si rifanno con `tools/make_titolo.gd` se cambiano piloti, kart o colori. Prova `tests/test_pianeta.gd` |
| multiplayer locale | `net/`, chat della stanza in `game/lobby_chat.gd` |
| multiplayer online | `net/far_peer.gd`, strada diretta fra i telefoni in `net/direct_link.gd`, server in `server/stanze.py` (gira su un computer, non nel gioco), indirizzo in `data/online.json` (vuoto = online spento); prove `tests/online_test.sh` e `tests/pausa_test.sh` (gioco ridotto a icona). Se cambi `server/stanze.py` va reinstallato con `server/installa.sh`: la release non lo aggiorna |
| quando suonano e si vedono gli effetti in gara (urti, turbo, conto, giri, vibrazioni) | `game/race_effects.gd` |
| motori dei kart | `data/motori.json` (una voce per kart), poi `tools/make_motori.py`; marce e giri in `game/engine_sound.gd` |
| suoni e musiche | `tools/make_audio.py`, `tools/make_caduta.py`, `tools/make_music.py`; il campo `brano` di ogni pista sceglie la musica (`audio/musica_*.ogg`), `Sound.TWIN` quella che la sostituisce se si rigioca subito. Nei menu suona `musica_menu` (`boot/musica.gd`, prova `tests/test_musica.gd`). Le musiche vogliono numpy e ffmpeg |
| icona | `tools/make_icon.py`, poi `tools/render_icon.gd` |

## Come scorre il programma
`boot/boot.tscn` (applica l'aggiornamento scaricato) → `boot/title.tscn` (GIOCA, AGGIORNA, NOVITÀ) → `game/main.tscn` (menu, stanze) → `Race` (gara).
In gara `RaceWorld` calcola tutto a 60 passi al secondo; `Race`, `TrackView` e `KartView` disegnano soltanto.

## Regole da non rompere
- `core/` non usa nodi, grafica né casualità senza seme: il multiplayer richiede risultati identici su ogni telefono.
- Dove un kart si ferma o cade lo decide solo `core/`; il disegno lo chiede (`TrackPath.walled`), non lo stima: altrimenti nascono muri invisibili.
- `boot/title.gd` può girare con un `boot/updater.gd` più vecchio (quello dell'APK): non deve usare funzioni aggiunte dopo.
- In `boot/` non nominare classi del gioco (`Catalog`, `MenuStyle`...): resterebbero in memoria vecchie e l'aggiornamento non le sostituirebbe.
- Se cambi `KartSim.snapshot()` cambia anche `restore()` e `net/snap.gd`.
- Un aggiornamento dal gioco sostituisce codice, dati, immagini e suoni. **Non** può cambiare motore, permessi, icona o `project.godot`: in quel caso aumenta `SHELL` in `boot/updater.gd`, così il gioco manda a scaricare l'APK nuovo.
- Il nome del pacchetto `it.sgommata.gioco` e la chiave di firma non si cambiano: Android rifiuterebbe l'aggiornamento.
- Il gioco deve restare leggero: dopo aver toccato piste, paesaggi o modelli confronta i numeri di `tests/misure.gd` (Godot con `--headless --path . -s tests/misure.gd`) prima e dopo. Quel conto ignora ombre e semplificazioni da lontano: il peso vero si misura con `tests/misure_schermo.gd`, che vuole uno schermo. Se cambia la colonna "impronta" è cambiata la guida o la gara.
- Mai mettere nel repository chiavi, password, APK o dati personali.
- Niente materiale di terzi senza licenza libera. Font: Barlow Condensed e DM Sans (OFL); forma di Montecarlo, Spa e Shanghai da bacinger/f1-circuits (MIT). Licenze in `art/menu/`.

## Pubblicare una versione
1. Fai le modifiche.
2. Aggiungi **in cima** a `data/patch_notes.json` una voce con versione più alta (`X.Y.Z`), data, titolo e novità scritte per chi gioca. Quella voce *è* la versione del gioco e il testo mostrato al primo avvio.
3. `python3 tools/versione.py && python3 tools/mappa.py`
4. `tests/tutte.sh` deve finire senza `FALLITA`. Le prove sono divise in gruppi, in testa al file: su GitHub girano insieme, e una prova nuova va messa in un gruppo. Se cambi un comportamento apposta, aggiorna anche la sua prova.
5. Manda su `main`. GitHub Actions rifà le prove e pubblica la release; i telefoni la trovano con AGGIORNA.

Senza una nuova voce in `patch_notes.json` il codice viene provato ma non pubblicato.

## Stile
- Un compito per file, con una riga `##` in testa. Commenta il perché, non il cosa.
- Tipi espliciti o `:=`, tabulazioni, nomi brevi. I numeri di gioco stanno in `data/`, non nel codice.
- `game/`, `core/` e gli altri file della 0.5.8 senza commenti interni sono stati ricostruiti da un APK: aggiungi spiegazioni quando ci lavori.
