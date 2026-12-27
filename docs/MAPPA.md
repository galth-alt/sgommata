# Mappa del codice

Generata da `python3 tools/mappa.py`: non modificarla a mano. Le funzioni che iniziano con `_` sono interne e non compaiono.

## `boot/` Avvio, schermata iniziale, aggiornamenti

- **`boot/boot.gd`**: Primo codice eseguito. Applica l'ultimo aggiornamento scaricato, poi apre la schermata iniziale.
- **`boot/title.gd`**: Schermata iniziale: GIOCA, AGGIORNA, NOVITA'. Al primo avvio di una versione nuova mostra da sola le novita'.
  - `show_news`
- **`boot/updater.gd`**: Aggiornamenti da GitHub Releases, senza reinstallare l'APK.
  - `apply_installed`, `begin`, `passed`, `notes`, `current_version`, `newer`, `repo_url`, `source`, `check`, `download`, `progress`

## `core/` Simulazione della gara, senza grafica

- **`core/bot_driver.gd`** (`BotDriver`): Pilota automatico: segue la linea, frena per la curvatura, usa drift e scorciatoie.
  - `set_level`, `think`
- **`core/catalog.gd`** (`Catalog`): Carica e valida i contenuti da data/*.json. Aggiungere una pista, un pilota o un kart = aggiungere una voce al JSON.
  - `ensure`, `by_id`, `validate`
- **`core/item_system.gd`** (`ItemSystem`): Cubi, oggetti in mano, trappole e colpi in volo. Decide solo l'host; i client ricevono lo stato gia deciso.
  - `step`, `roll`, `drop`, `use`
- **`core/kart_input.gd`** (`KartInput`): Comandi di un singolo passo. In rete viaggia impacchettato in 2 byte.
  - `pack`, `unpack`
- **`core/kart_sim.gd`** (`KartSim`): Fisica arcade di un kart: deterministica e senza nodi. La usano host, client (predizione), bot e test.
  - `dir`, `place`, `respawn`, `lost`, `add_boost`, `mushroom`, `strike`, `hit`, `slip_progress`, `exit_time`, `charge`, `step`, `snapshot`, `restore`
- **`core/kart_specs.gd`** (`KartSpecs`): Parametri fisici finali di una coppia pilota + kart.
  - `make`
- **`core/race_world.gd`** (`RaceWorld`): Gara completa e autorevole: via, contatti, scia, ostacoli, checkpoint, giri, classifica. Gira sull'host.
  - `add_kart`, `free_refs`, `laps`, `finished`, `step`, `obstacles_ahead`
- **`core/steer_assist.gd`** (`SteerAssist`): Aiuto leggero: vicino al bordo e puntando fuori, aggiunge un po' di sterzo verso la strada. Agisce sui comandi, quindi vale uguale in rete.
  - `apply`
- **`core/track_path.gd`** (`TrackPath`): Tracciato campionato a passo costante. Fonte unica di: altezza, bordi, superficie, avanzamento, linea IA.
  - `make_branch`, `ramp_height`, `on_pad`, `surface_at`, `locate`, `loc_at`, `point`, `obstacle_pos`

## `game/` Schermo, comandi, menu

- **`game/gyro_steer.gd`** (`GyroSteer`): Telefono come volante. La gravita da l'angolo assoluto, il giroscopio la prontezza (filtro complementare).
  - `update`, `calibrate`
- **`game/hud_view.gd`** (`HudView`): Posizione, classifica, giri, tempo, minimappa, linee di velocita e lampi.
  - `setup`, `tick`, `slipstream_burst`, `words`
- **`game/item_art.gd`** (`ItemArt`): Disegni degli oggetti: icone 2D per il pulsante e volumi 3D in pista. Tutto originale e generato dal codice.
  - `icon`, `box`, `update_box`, `pickup_atlas`, `thing`
- **`game/kart_view.gd`** (`KartView`): Un kart in gara: modello, interpolazione, particelle, segni delle gomme.
  - `setup`, `set_distance`, `falling`, `rescued`, `label`, `push`, `draw_at`, `surface`
- **`game/lobby_chat.gd`** (`LobbyChat`): Chat scritta della stanza. Resta aperta mentre il resto della stanza si aggiorna, cosi' chi scrive non perde il testo.
  - `setup`, `send`, `refresh`
- **`game/main.gd`**: Menu: gara da soli, oppure stanza con gli amici vicini.
  - `profile`, `end_race`, `leave_race`, `clear`, `screen`, `menu`, `names_tracks`, `driver_picks`, `friends`, `show_rooms`, `enter`, `room`, `text`, `button`, `pick`, `go`
- **`game/menu_backdrop.gd`** (`MenuBackdrop`): Sfondo disegnato dei menu.
- **`game/menu_circuit.gd`** (`MenuCircuit`): Mappa del tracciato nel menu: disegna pista, partenza e il punto dello scorcio scelto.
  - `set_course`, `select_sector`
- **`game/menu_flow.gd`** (`MenuFlow`): Menu principale in 4 passi (0 configura, 1 pilota, 2 kart, 3 circuito). Scrive le scelte in Settings; emette solo o multi_selected alla fine.
  - `show_step`, `advance`, `previous`, `race_menu_active`
- **`game/menu_scenery.gd`** (`MenuScenery`): Anteprima 3D della pista nel menu: costruisce la pista vera in qualita bassa e fotografa uno di 4 scorci.
  - `set_course`, `look_sector`
- **`game/menu_showroom.gd`** (`MenuShowroom`): Piedistallo 3D che gira con kart e pilota scelti. show_model: 0 insieme, 1 solo pilota, 2 solo kart.
  - `light`, `show_model`
- **`game/menu_style.gd`** (`MenuStyle`): Stile comune dei menu: colori, font, tema e costruttori di pulsanti, etichette e pannelli.
  - `flat`, `theme`, `label`, `select_button`, `button`, `panel`, `spacer`
- **`game/options_panel.gd`** (`OptionsPanel`): Pausa e impostazioni. Ogni modifica vale subito.
  - `setup`, `row`, `toggle`, `slider`, `button`
- **`game/race.gd`** (`Race`): Schermata di gara: fa avanzare RaceWorld a 60 Hz e ne disegna lo stato.
  - `start`, `begin`, `me`, `show_results`, `clock`, `toggle_pause`
- **`game/race_effects.gd`** (`RaceEffects`): Suoni, scintille, vibrazioni e scritte dei giri durante la gara. Legge lo stato della gara e non cambia mai la simulazione.
  - `play`
- **`game/settings.gd`** (`Settings`): Preferenze del telefono, salvate in user://settings.cfg.
  - `load_file`, `put`
- **`game/sound.gd`** (`Sound`): Motore, effetti e musica. I volumi stanno nelle impostazioni.
  - `wav`, `song_of`, `hurry`, `play`, `drive`
- **`game/touch_controls.gd`** (`TouchControls`): Comandi a schermo: slider mobile a sinistra, pulsanti a destra. Il giroscopio sostituisce solo lo sterzo.
  - `buttons`, `release`, `clear`, `toggle_gyro`, `calibrate`, `sample`, `arrow`
- **`game/track_view.gd`** (`TrackView`): Costruisce la pista visibile dai dati. FASE 1: volumi semplici; modelli e scenari definitivi in fase 3.
  - `build`, `mat`, `quad`, `tri4`, `update_items`, `lit`, `update`

## `net/` Multiplayer locale

- **`net/net.gd`** (`Net`): Gioco con amici vicini: stesso Wi-Fi o hotspot. Un telefono ospita e decide tutto, gli altri mandano solo i comandi.
  - `version`, `host`, `join`, `ip_ok`, `close`, `clean`, `hello`, `refuse`, `update_profile`, `update_setup`, `lobby`, `write`, `tidy`, `chat_up`, `chat_down`, `say`, `say_up`, `say_down`, `seat`, `driver_of`, `launch`, `start_race`, `loaded`, `im_ready`, `all_ready`, `finish_race`, `over`, `send_inputs`, `input_up`, `take_input`, `ack_of`, `send_snap`, `snap_down`, `find`, `stop_find`
- **`net/net_racer.gd`** (`NetRacer`): Lato client: il proprio kart risponde subito (predizione + correzione), gli altri scorrono 100 ms indietro (interpolazione).
  - `own_input`, `step`
- **`net/room_code.gd`** (`RoomCode`): Il codice stanza e l'indirizzo locale dell'host scritto corto: 4 caratteri sulle reti 192.168.x.x, 7 altrove.
  - `encode`, `decode`, `local_ips`
- **`net/snap.gd`** (`Snap`): Fotografia compatta della gara spedita dall'host. ~36 byte per kart, piu lo stato completo del kart di chi riceve.
  - `write`, `read`

## `art/` Modelli, shader, paesaggi, effetti

- **`art/aurora.gd`** (`Aurora`): Scena di "Nastro d'Aurora": cielo stellato, veli di luce, mare di nuvole, isole sospese e lanterne lungo i bordi. Tutto originale.
  - `sky`, `build`, `lanterns`
- **`art/circuit_models.gd`** (`CircuitModels`): Modelli per Spa e Shanghai: case di pietra delle Ardenne, balle di gomme, pagode, lanterne, torre a sfere, tettoie a fiore. Li richiama LandscapeModels.make.
  - `make`
- **`art/course_relief.gd`** (`CourseRelief`): Terreno collinare: una griglia di altezze che sale verso i tratti alti della pista restando sempre sotto la strada.
  - `build`, `height_at`, `footprint`
- **`art/fx.gd`** (`Fx`): Particelle: fumo, polvere, scintille, braci, esplosioni, coriandoli.
  - `make`, `burst`
- **`art/harbor.gd`** (`Harbor`): Mare e banchine accanto alla pista (dati "mare" in tracks.json: tratto {from, to} con il mare a sinistra, larghezza della riva).
  - `flat`, `area`, `wet`, `side`, `node`, `lift`, `both`
- **`art/harbor_models.gd`** (`HarborModels`): Modelli di Montecarlo: palazzi con balconi, casino', tribune, yacht, bandiere. Li richiama LandscapeModels.make.
  - `make`, `block`, `casino`, `dome`, `stand`, `yacht`
- **`art/hideout.gd`** (`Hideout`): Nasconde le scorciatoie: ciuffi che si attraversano davanti all'ingresso e all'uscita, e altri identici lungo la pista per confondere.
  - `build`
- **`art/kart_model.gd`** (`KartModel`): Kart + pilota animabili: corpo, 4 ruote, testa, coda, fiamme. Il davanti e -Z.
  - `build`, `animate`
- **`art/landscape.gd`** (`Landscape`): Riempie i lati della pista con gli elementi di data/landscapes.json (4 zone per pista, 3 distanze). Controlla che nulla finisca sulla strada e fonde tutto in pochi blocchi per zona: ogni blocco e' una sola chiamata di disegno.
  - `build`, `clear_of_path`
- **`art/landscape_ground.gd`** (`LandscapeGround`): Shader di terreno e mare per i paesaggi.
  - `terrain`, `water`
- **`art/landscape_models.gd`** (`LandscapeModels`): Modelli del paesaggio costruiti dal codice (case, alberi, rocce, cristalli...). make(tipo, variante) restituisce {body, light}: forma opaca e forma luminosa (MeshKit).
  - `box`, `ball`, `col`, `roof`, `tree`, `window`, `house`, `crystal`, `mushroom`, `rock`, `make`
- **`art/mesh_kit.gd`** (`MeshKit`): Costruisce modelli morbidi da cartone animato fondendo tante forme in una sola mesh con colori per vertice.
  - `blob`, `lathe`, `tube`, `ring`, `tri`, `quad`, `plate`, `add`, `bounds`, `mesh`, `node`, `toon`, `toon_far`, `matte`, `flame`, `glow`
- **`art/obstacle_models.gd`** (`ObstacleModels`): Modelli originali degli ostacoli di Corso Tramonto, Scogliera, Bosco, Vetta e Nastro d'Aurora. Centrati a meta' altezza, muso verso -Z.
  - `make`
- **`art/road_grid.gd`** (`RoadGrid`): Risponde in fretta a "c'e' strada entro r metri da qui?": i punti della pista stanno in caselle, cosi' si guardano solo quelli vicini.
  - `near`
- **`art/shaders.gd`** (`Shaders`): Materiali con shader. La trama di rumore e una sola, generata all'avvio e condivisa.
  - `noise`, `make`
- **`art/skid_marks.gd`** (`SkidMarks`): Segni delle gomme: gli ultimi 400 pezzetti, riusati in cerchio.
  - `add`
- **`art/theme_models.gd`** (`ThemeModels`): Modelli originali di Canyon Rosso, Fabbrica Neon e Rovine Perdute, piu' i loro ostacoli. Li richiama LandscapeModels.make.
  - `make`, `obstacle`
- **`art/tunnel.gd`** (`Tunnel`): Galleria sopra la strada (dati "tunnel" in tracks.json: lista di {at, to}): muro a destra, colonne aperte sul mare a sinistra, luci sul soffitto.
  - `build`
- **`art/volcano.gd`** (`VolcanoScenery`): NON USATO dalla 0.5.8 (sostituito da Landscape): tenuto perche contiene lo scenario di lava animata.
  - `build`, `lapillo`, `geyser`

## `tests/` Prove

- **`tests/check_tracks.gd`**: Geometria: raggio minimo, distanza fra tratti vicini, pendenza. Disegna docs/piste.png.
- **`tests/drift_table.gd`**: Raggio di curva a 25 m/s al variare dello sterzo, normale e in drift.
- **`tests/find_shortcuts.gd`**: Cerca per ogni pista con tagli la scorciatoia migliore e scrive data/shortcuts.json; poi python3 tools/make_curve.py --tagli la mette in data/tracks.json.
- **`tests/misure.gd`**: Misura il peso di ogni pista: tempi di costruzione e di calcolo, e quanto la scheda grafica deve disegnare lungo un giro. Uso: -s tests/misure.gd
- **`tests/net_test.gd`**: Partita vera fra processi separati. Uso: tests/net_test.sh [perdita] [ritardo]
- **`tests/preview.gd`** (`Preview`): Disegnatore minimo su CPU: serve a controllare forme, colori e inquadrature senza scheda grafica. Niente particelle, ombre o bagliore.
- **`tests/preview_models.gd`**: Provini dei modelli: docs/modelli.png (davanti e dietro)
- **`tests/preview_race.gd`**: Fotogrammi di gara senza scheda grafica: docs/gara_N.png. Uso: -- pista secondi...
- **`tests/preview_title.gd`**: Immagine approssimata della schermata iniziale e delle novita' (docs/titolo_N.png) senza scheda grafica: ricalca title.gd in SVG.
- **`tests/run_tests.gd`**: Suite senza grafica: godot --headless --path . -s tests/run_tests.gd   (exit code = prove fallite)
- **`tests/smoke_scene.gd`**: Costruisce davvero le scene di gara di tutte le piste (senza schermo): trova errori di script, non difetti visivi.
- **`tests/test_menu.gd`**: Percorre i menu come chi gioca: avanti, indietro, scelte che restano, gara e stanza che le ricevono. Il layout lo prova test_touch.
- **`tests/test_touch.gd`**: Comandi a schermo: devono stare dentro lo schermo e rispondere a dita vere (eventi touch), a varie proporzioni.
- **`tests/update_test.gd`**: Una fase della prova di aggiornamento; la lancia tests/update_test.sh sul gioco esportato.
- **`tests/check_generatori.py`**: Rigenera tutte le piste in una copia e controlla che data/tracks.json resti identico: scopre i ritocchi a mano che andrebbero persi. Uso: python3 tests/check_generatori.py
- **`tests/net_test.sh`**: Tre copie del gioco in partita fra loro. $1 = pacchetti persi (0..1), $2 = ritardo in secondi
- **`tests/tutte.sh`**: Tutte le prove automatiche. Uso: tests/tutte.sh   (GODOT=percorso di Godot 4.8, se non e' quello predefinito)
- **`tests/update_test.sh`**: Prova completa dell'aggiornamento: gioco esportato alla versione attuale + finta release 99.0.0 su un server locale.

## `tools/` Strumenti

- **`tools/render_icon.gd`**: Converte gli SVG di tools/make_icon.py nei PNG richiesti da Android (icona adattiva + icona classica).
- **`tools/make_audio.py`**: Sintetizza motore ed effetti in audio/*.wav (nessun campione di terzi). Le musiche sono in tools/make_music.py. Uso: python3 tools/make_audio.py
- **`tools/make_aurora.py`**: Disegna "Nastro d'Aurora", la pista sospesa originale: un nastro senza bordi, tutto curve, che passa sotto se stesso. Uso: python3 tools/make_aurora.py
- **`tools/make_circuiti.py`**: Converte i tracciati reali di Spa e Shanghai nel formato di data/tracks.json. Uso: python3 tools/make_circuiti.py
- **`tools/make_curve.py`**: Rende tortuose le otto piste originali: aggiunge serpentine e tornanti ai tratti dolci di tools/piste_base.json. Uso: python3 tools/make_curve.py, poi tests/find_shortcuts.gd
- **`tools/make_icon.py`**: Disegna l'icona del gioco (SVG) in art/icona/. Poi tools/render_icon.gd la converte nei PNG per Android.
- **`tools/make_montecarlo.py`**: Converte il tracciato reale di Monaco nel formato di data/tracks.json (pista "montecarlo"). Uso: python3 tools/make_montecarlo.py
- **`tools/make_music.py`**: Compone e sintetizza le musiche di gara in audio/musica_*.wav, piu' i suoni di caduta e lanterne. Uso: python3 tools/make_music.py [brano...]
- **`tools/make_roster.py`**: Scrive data/characters.json e data/karts.json. Uso: python3 tools/make_roster.py (poi i JSON si possono ritoccare a mano).
- **`tools/mappa.py`**: Scrive docs/MAPPA.md: per ogni script a cosa serve e quali funzioni offre. Uso: python3 tools/mappa.py [--controlla]
- **`tools/versione.py`**: Porta la versione di data/patch_notes.json (prima voce) in project.godot ed export_presets.cfg.
- **`tools/ci_godot.sh`**: Installa Godot per GitHub Actions. Con "android" aggiunge i modelli di esportazione. Scrive GODOT in $GITHUB_ENV.
