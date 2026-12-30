# Mappa del codice

Generata da `python3 tools/mappa.py`: non modificarla a mano. Le funzioni che iniziano con `_` sono interne e non compaiono.

## `boot/` Avvio, schermata iniziale, aggiornamenti

- **`boot/boot.gd`**: Primo codice eseguito. Applica l'ultimo aggiornamento scaricato, poi apre la schermata iniziale.
- **`boot/title.gd`**: Schermata iniziale: GIOCA, AGGIORNA, NOVITA'. Al primo avvio di una versione nuova mostra da sola le novita'.
  - `show_news`
- **`boot/updater.gd`**: Aggiornamenti da GitHub Releases, senza reinstallare l'APK.
  - `apply_installed`, `begin`, `passed`, `notes`, `current_version`, `newer`, `repo_url`, `source`, `check`, `download`, `progress`

## `core/` Simulazione della gara, senza grafica

- **`core/arena_bot.gd`** (`ArenaBot`): Pilota automatico delle arene: cerca un cubo se non ha niente in mano, altrimenti da' la caccia al kart piu' vicino. Con la bomba insegue, senza la bomba scappa da chi ce l'ha.
  - `drive`
- **`core/arena_rules.gd`** (`ArenaRules`): Regole delle arene: Battaglia (3 palloncini a testa) e Bomba (chi ce l'ha quando scoppia e' fuori). Decide solo l'host.
  - `alive`, `step`, `holder`, `rank`, `toward`
- **`core/bot_driver.gd`** (`BotDriver`): Pilota automatico: segue la linea, frena per la curvatura, usa drift e scorciatoie.
  - `set_level`, `think`
- **`core/catalog.gd`** (`Catalog`): Carica e valida i contenuti da data/*.json. Aggiungere una pista, un pilota o un kart = aggiungere una voce al JSON.
  - `ensure`, `by_id`, `validate`
- **`core/clock_rules.gd`** (`ClockRules`): Contro il tempo: si parte con pochi secondi, ogni traguardo intermedio (RaceWorld.CHECKPOINTS a giro) ne aggiunge, sempre meno. Quando finiscono conta la strada fatta.
  - `gift`, `step`, `distance`
- **`core/item_hit.gd`** (`ItemHit`): Forme di collisione degli oggetti. Kart = due cerchi (muso e coda) alti TALL; oggetto = cilindro con raggio e altezza di data/items.json.
  - `kart`, `sweep`
- **`core/item_odds.gd`** (`ItemOdds`): Probabilita' degli oggetti. Quattro pesi per oggetto (dal primo all'ultimo) in data/items.json, corretti da distacchi, fase della gara e potenza.
  - `need`, `weights`, `pick`
- **`core/item_system.gd`** (`ItemSystem`): Cubi, oggetti in mano e corpi in pista (trappole, colpi, girandola). Decide solo l'host; i client ricevono lo stato gia' deciso.
  - `step`, `roll`, `give`, `drop`, `use`, `flying`
- **`core/kart_input.gd`** (`KartInput`): Comandi di un singolo passo. In rete viaggia impacchettato in 2 byte.
  - `pack`, `unpack`
- **`core/kart_sim.gd`** (`KartSim`): Fisica arcade di un kart: deterministica e senza nodi. La usano host, client (predizione), bot e test.
  - `dir`, `place`, `respawn`, `lost`, `add_boost`, `mighty`, `ride`, `shine`, `pie`, `mushroom`, `strike`, `hit`, `stunt_time`, `air_left`, `slip_progress`, `exit_time`, `charge`, `step`, `wheels_on`, `snapshot`, `restore`
- **`core/kart_specs.gd`** (`KartSpecs`): Parametri fisici finali di una coppia pilota + kart.
  - `make`
- **`core/modes.gd`** (`Modes`): Le modalita' di gioco e come si preparano le loro gare. Tutto qui e' puro calcolo: chi ospita prepara `info` e la spedisce, i conti della classifica tornano uguali su ogni telefono.
  - `by_id`, `in_arena`, `staged`, `field`, `laps_of`, `cuts`, `route`, `plan`, `team_score`, `team_winner`, `last_leg`, `table`, `next`, `seat`, `course`, `rule`
- **`core/race_world.gd`** (`RaceWorld`): Gara completa e autorevole: via, contatti, scia, ostacoli, checkpoint, giri, classifica. Gira sull'host.
  - `add_kart`, `free_refs`, `laps`, `laps_for`, `lap_times`, `finished`, `step`, `arena`, `mates`, `obstacles_ahead`
- **`core/steer_assist.gd`** (`SteerAssist`): Aiuto leggero: vicino al bordo e puntando fuori, aggiunge un po' di sterzo verso la strada. Agisce sui comandi, quindi vale uguale in rete.
  - `apply`
- **`core/track_path.gd`** (`TrackPath`): Tracciato campionato a passo costante. Fonte unica di: altezza, bordi, superficie, avanzamento, linea IA.
  - `make_branch`, `ramp_height`, `stunt_edge`, `on_pad`, `surface_at`, `locate`, `loc_at`, `point`, `spot`, `along`, `branch_point`, `walled`, `obstacle_pos`
- **`core/twists.gd`** (`Twists`): Gare a sorpresa: ogni volta una regola diversa, estratta con il seme della gara (quindi uguale per tutti).
  - `choose`, `reversible`, `apply`, `backwards`

## `game/` Schermo, comandi, menu

- **`game/engine_sound.gd`** (`EngineSound`): La voce del motore di un kart: due registrazioni, bassi e alti giri, che si danno il cambio. Le marce fanno salire e scendere i giri come in una macchina vera.
  - `setup`, `top`, `drive`
- **`game/finish_banner.gd`** (`FinishBanner`): Il momento dell'arrivo: una fascia che attraversa lo schermo con posizione e tempo, mentre la telecamera gira attorno al kart.
- **`game/gates.gd`** (`Gates`): Traguardi intermedi del Contro il tempo: un arco luminoso a ogni checkpoint, dove si guadagnano secondi.
  - `build`
- **`game/ghost.gd`** (`Ghost`): Il fantasma dell'allenamento: registra il giro in corso e fa correre la sagoma del giro migliore. Un file per pista, cilindrata e scelta dei cubi, in user://fantasmi.
  - `file`, `setup`, `record`, `lap`, `show_at`
- **`game/gyro_steer.gd`** (`GyroSteer`): Telefono come volante. La gravita da l'angolo assoluto, il giroscopio la prontezza (filtro complementare).
  - `update`, `calibrate`
- **`game/hitbox_view.gd`** (`HitboxView`): Strumento per chi sviluppa: disegna le forme di collisione vere sopra la gara. F3 oppure -- --hitbox. Nelle versioni distribuite non esiste:
  - `asked`, `draw`
- **`game/hud_view.gd`** (`HudView`): Posizione, classifica, giri, tempo, minimappa, linee di velocita e lampi.
  - `setup`, `tick`, `shown`, `gift`, `slipstream_burst`, `words`, `notice`
- **`game/item_art.gd`** (`ItemArt`): Modelli 3D degli oggetti: cubo da raccogliere e corpi in pista, con la loro animazione. Una funzione _<id> per oggetto. Icone in item_icons.gd.
  - `box`, `update_box`, `pickup_atlas`, `has_model`, `thing`, `animate`
- **`game/item_icons.gd`** (`ItemIcons`): Icone degli oggetti in stile adesivo: forme piene con un solo contorno scuro attorno a tutto. Stessi colori dei modelli 3D di item_art.gd.
  - `has`, `shapes`, `draw`
- **`game/kart_badge.gd`** (`KartBadge`): Cio' che la modalita' fa vedere sopra un kart: palloncini (Battaglia), bomba con la miccia (Bomba), segnaposto della squadra (Squadre).
  - `setup`, `tick`
- **`game/kart_powers.gd`** (`KartPowers`): Cio' che gli oggetti fanno vedere addosso a un kart: Bolla, Gazzosa, Discosfera, nuvola del Temporale, panna. Legge KartSim e non lo cambia.
  - `setup`, `draw`
- **`game/kart_view.gd`** (`KartView`): Un kart in gara: modello, interpolazione, particelle, segni delle gomme.
  - `setup`, `set_distance`, `falling`, `rescued`, `label`, `push`, `draw_at`, `dust`, `contact`, `surface`
- **`game/lobby_chat.gd`** (`LobbyChat`): Chat scritta della stanza. Resta aperta mentre il resto della stanza si aggiorna, cosi' chi scrive non perde il testo.
  - `setup`, `send`, `refresh`
- **`game/main.gd`**: Menu: gara da soli, oppure stanza con gli amici vicini. Da ogni schermata si torna indietro di una, fino a quella iniziale.
  - `pad_scope`, `back`, `leave_room`, `home`, `profile`, `end_race`, `leave_race`, `clear`, `screen`, `menu`, `names_tracks`, `driver_picks`, `pair`, `friends`, `show_rooms`, `enter`, `friends_again`, `room`, `text`, `button`, `pick`, `go_on`, `go`
- **`game/menu_backdrop.gd`** (`MenuBackdrop`): Sfondo disegnato dei menu.
- **`game/menu_circuit.gd`** (`MenuCircuit`): Mappa del tracciato nel menu: disegna pista, partenza e il punto dello scorcio scelto.
  - `set_course`, `select_sector`
- **`game/menu_flow.gd`** (`MenuFlow`): Menu principale in 4 passi (0 configura, 1 pilota, 2 kart, 3 circuito). Scrive le scelte in Settings; emette solo o multi_selected alla fine.
  - `show_step`, `advance`, `previous`, `pad_scope`, `race_menu_active`, `close_modes`
- **`game/menu_scenery.gd`** (`MenuScenery`): Anteprima 3D della pista nel menu: costruisce la pista vera in qualita bassa e fotografa uno di 4 scorci.
  - `set_course`, `look_sector`
- **`game/menu_showroom.gd`** (`MenuShowroom`): Piedistallo 3D che gira con kart e pilota scelti. show_model: 0 insieme, 1 solo pilota, 2 solo kart.
  - `light`, `show_model`
- **`game/menu_style.gd`** (`MenuStyle`): Stile comune dei menu: colori, font, tema e costruttori di pulsanti, etichette e pannelli.
  - `flat`, `theme`, `label`, `select_button`, `button`, `panel`, `spacer`, `choice`, `switch`, `slider`
- **`game/options_panel.gd`** (`OptionsPanel`): Menu di pausa: a sinistra dove si e' e cosa fare, a destra sterzo, aiuti e volumi. Ogni modifica vale subito.
  - `setup`
- **`game/pad.gd`** (`Pad`): Gamepad: legge qualsiasi pad (tasti, levette, grilletti, o pad che si presentano come tastiera) e muove la selezione nei menu.
  - `codes`, `devices`, `held`, `stick`, `cross`, `code_of`, `label`, `kind`, `title`, `assign`, `codes_all`, `listen`, `choices`, `neighbour`
- **`game/pad_panel.gd`** (`PadPanel`): Comandi del gamepad: quali tasti fanno cosa, e come cambiarli. Le righe si accendono mentre si preme, cosi' si prova subito.
  - `open`, `close`
- **`game/pick_list.gd`** (`PickList`): Le voci di una tendina come elenco di pulsanti: la tendina di Godot non si comanda col gamepad.
  - `open`, `close`
- **`game/podium.gd`** (`Podium`): Premiazione sulla pista della gara: i primi tre sul podio davanti al traguardo, con i coriandoli. In allenamento c'e' solo chi gioca.
  - `setup`, `tick`
- **`game/race.gd`** (`Race`): Schermata di gara: fa avanzare RaceWorld a 60 Hz e ne disegna lo stato.
  - `practice`, `play`, `start`, `begin`, `me`, `things`, `laps_done`, `best_lap`, `close_race`, `follow`, `winners`, `show_results`, `clock`, `pad_scope`, `toggle_pause`
- **`game/race_effects.gd`** (`RaceEffects`): Suoni, scintille, vibrazioni e scritte dei giri durante la gara. Legge lo stato della gara e non cambia mai la simulazione.
  - `play`
- **`game/records.gd`** (`Records`): Migliori giri fatti su questo telefono, in user://tempi.json: una classifica per ogni pista, cilindrata e scelta dei cubi.
  - `key`, `list`, `best`, `add`, `farthest`, `add_far`, `kart_name`, `driver_name`
- **`game/records_view.gd`** (`RecordsView`): Classifica dei tempi: a sinistra le piste con il loro record, a destra i migliori giri con pilota e kart. Si apre sopra i menu e i risultati.
  - `open`, `close`
- **`game/results_view.gd`** (`ResultsView`): Risultati a fine gara: posizione e tempi di chi gioca a sinistra, sotto il podio (Podium), classifica completa a destra. In allenamento la classifica e' quella dei propri giri.
  - `setup`, `line`
- **`game/rival_tags.gd`** (`RivalTags`): Bollini di chi sta dietro o di fianco: colore del suo kart, posizione in gara e metri. Il bordo va dal giallo al rosso quando si avvicina.
  - `setup`, `seen`, `rivals`, `spot`, `tick`, `tint`
- **`game/settings.gd`** (`Settings`): Preferenze del telefono, salvate in user://settings.cfg.
  - `load_file`, `put`
- **`game/sound.gd`** (`Sound`): Motore, effetti e musica. I volumi stanno nelle impostazioni.
  - `wav`, `song_of`, `tune`, `hurry`, `hush`, `play`, `power`, `drive`
- **`game/splat_view.gd`** (`SplatView`): Torta in faccia: la panna copre quasi tutta la visuale, sotto a comandi e informazioni. Le chiazze colano
  - `layout`, `throw`, `tick`
- **`game/stunt_view.gd`** (`StuntView`): Salto acrobatico visto da fuori: ali che si aprono in volo e giravolte del kart. Legge KartSim e non cambia nulla della gara.
  - `setup`, `push`, `undo`, `draw`
- **`game/touch_controls.gd`** (`TouchControls`): Comandi a schermo: slider mobile a sinistra, pulsanti a destra. Il giroscopio sostituisce solo lo sterzo.
  - `buttons`, `looking`, `release`, `clear`, `toggle_gyro`, `calibrate`, `sample`, `arrow`
- **`game/track_view.gd`** (`TrackView`): Costruisce la pista visibile dai dati. FASE 1: volumi semplici; modelli e scenari definitivi in fase 3.
  - `build`, `mat`, `quad`, `tri4`, `update_items`, `lit`, `update`
- **`game/watch_bar.gd`** (`WatchBar`): Per chi e' fuori e guarda gli altri: chi si sta seguendo, pulsante per cambiare kart e per uscire.

## `net/` Multiplayer, vicino e online

- **`net/direct_link.gd`** (`DirectLink`): Strada diretta fra due telefoni lontani (UDP), senza passare dal server: porta solo i pacchetti che si possono perdere. La usa FarPeer, che intanto resta collegato al server e lo riprende se questa cade.
  - `start`, `stop`, `new_key`, `open`, `refresh`, `forget`, `places`, `up`, `ping`, `send`, `poll`
- **`net/far_peer.gd`** (`FarPeer`): Collegamento fra case diverse: gli stessi messaggi della rete locale, ma passando dal server delle stanze (server/stanze.py, che descrive il formato).
  - `open`, `enter`, `delay`
- **`net/net.gd`** (`Net`): Gioco con amici, vicini (stesso Wi-Fi o hotspot) o lontani (FarPeer, tramite il server delle stanze). Un telefono ospita e decide tutto, gli altri mandano solo i comandi.
  - `version`, `host`, `host_far`, `join`, `ip_ok`, `close`, `clean`, `hello`, `refuse`, `far_state`, `update_profile`, `update_setup`, `lobby`, `write`, `tidy`, `chat_up`, `chat_down`, `say`, `say_up`, `say_down`, `seat`, `watching`, `driver_of`, `launch`, `launch_next`, `start_race`, `loaded`, `im_ready`, `all_ready`, `finish_race`, `over`, `send_inputs`, `input_up`, `take_input`, `ack_of`, `send_snap`, `snap_down`, `find`, `stop_find`
- **`net/net_racer.gd`** (`NetRacer`): Lato client: il proprio kart risponde subito (predizione + correzione), gli altri scorrono 100 ms indietro (interpolazione).
  - `own_input`, `step`
- **`net/room_code.gd`** (`RoomCode`): Il codice stanza e l'indirizzo locale dell'host scritto corto: 4 caratteri sulle reti 192.168.x.x, 7 altrove.
  - `encode`, `is_far`, `decode`, `local_ips`
- **`net/snap.gd`** (`Snap`): Fotografia compatta della gara spedita dall'host. ~37 byte per kart, piu lo stato completo del kart di chi riceve.
  - `write`, `read`

## `server/` Server delle stanze online: gira su un computer, non nel gioco

- **`server/stanze.py`**: Server delle stanze online: fa incontrare i telefoni e passa i pacchetti fra chi ospita e i suoi amici. Uso: python3 server/stanze.py [porta] [secondi di attesa]
- **`server/installa.sh`**: Installa il server delle stanze come servizio sempre acceso. Uso: sudo bash server/installa.sh   (per toglierlo: sudo bash server/installa.sh togli)

## `art/` Modelli, shader, paesaggi, effetti

- **`art/aurora.gd`** (`Aurora`): Scena di "Nastro d'Aurora": cielo stellato, veli di luce, mare di nuvole, isole sospese e lanterne lungo i bordi. Tutto originale.
  - `sky`, `build`, `lanterns`
- **`art/cielo.gd`** (`Cielo`): Cielo con sole, stelle e nuvole a volume. Il volume si attraversa a passi (raymarching) in un'immagine piccola, rifatta solo ogni tanto: il cielo poi la legge e basta.
  - `build`
- **`art/circuit_models.gd`** (`CircuitModels`): Modelli per Spa e Shanghai: case di pietra delle Ardenne, balle di gomme, pagode, lanterne, torre a sfere, tettoie a fiore. Li richiama LandscapeModels.make.
  - `make`
- **`art/course_relief.gd`** (`CourseRelief`): Terreno collinare: una griglia di altezze che sale verso i tratti alti della pista restando sempre sotto la strada.
  - `build`, `height_at`, `footprint`
- **`art/forme.gd`** (`Forme`): Forme organiche per il paesaggio: rocce scolpite, chiome, conifere, fronde, scarpate a strati. Tutte sono funzioni pure: stesso seme, stessa forma.
  - `noise`, `stone`, `outward`, `foliage`, `tier`, `frond`, `trunk`, `crag`, `block`
- **`art/fx.gd`** (`Fx`): Particelle: fumo, polvere, scintille, detriti, schizzi, braci, foglie al vento. Le muove tutte la scheda grafica (GPUParticles3D).
  - `make`, `own`, `tint`, `warm`, `burst`, `air`
- **`art/harbor.gd`** (`Harbor`): Mare e banchine accanto alla pista (dati "mare" in tracks.json: tratto {from, to} con il mare a sinistra, larghezza della riva).
  - `flat`, `area`, `wet`, `side`, `node`, `lift`, `both`
- **`art/harbor_models.gd`** (`HarborModels`): Modelli di Montecarlo: palazzi con balconi, casino', tribune, yacht, bandiere. Li richiama LandscapeModels.make.
  - `make`, `block`, `casino`, `dome`, `stand`, `yacht`
- **`art/hideout.gd`** (`Hideout`): Nasconde le scorciatoie: ciuffi che si attraversano davanti all'ingresso e all'uscita, e altri identici lungo la pista per confondere.
  - `build`
- **`art/kart_model.gd`** (`KartModel`): Kart + pilota animabili: corpo, 4 ruote, testa, coda, fiamme. Il davanti e -Z.
  - `build`, `ride`, `animate`
- **`art/landscape.gd`** (`Landscape`): Riempie i lati della pista con gli elementi di data/landscapes.json (4 zone per pista, 3 distanze). Controlla che nulla finisca sulla strada e fonde tutto in pochi blocchi per zona: ogni blocco e' una sola chiamata di disegno.
  - `build`, `clear_of_path`
- **`art/landscape_ground.gd`** (`LandscapeGround`): Shader del mare. Il terreno sta in Materia.
  - `water`
- **`art/landscape_models.gd`** (`LandscapeModels`): Modelli del paesaggio costruiti dal codice (case, alberi, rocce, cristalli...). make(tipo, variante) restituisce {body, light}: forma opaca e forma luminosa (MeshKit).
  - `box`, `ball`, `col`, `roof`, `tree`, `window`, `house`, `crystal`, `mushroom`, `rock`, `make`
- **`art/luci.gd`** (`Luci`): Cose che si illuminano da sole: fari e stop dei kart, aloni sull'asfalto, rampe, bordi al neon. Il bagliore (bloom) fa il resto, ma solo dove il colore supera il bianco.
  - `kart`, `halo`, `light`, `ramp`
- **`art/materia.gd`** (`Materia`): Di che cosa e' fatta una superficie. Ogni vertice porta un codice nell'alfa del colore: cosi' un solo shader (e una sola chiamata) veste roccia, foglie, legno e intonaco.
  - `di`, `make`, `scene`, `kart`, `sky`, `terrain`, `ground`
- **`art/mesh_kit.gd`** (`MeshKit`): Costruisce modelli morbidi da cartone animato fondendo tante forme in una sola mesh con colori per vertice.
  - `blob`, `lathe`, `tube`, `ring`, `tri`, `quad`, `plate`, `add`, `simplify`, `bounds`, `mesh`, `node`, `toon`, `toon_far`, `matte`, `flame`, `glow`
- **`art/obstacle_models.gd`** (`ObstacleModels`): Modelli originali degli ostacoli di Corso Tramonto, Scogliera, Bosco, Vetta e Nastro d'Aurora. Centrati a meta' altezza, muso verso -Z.
  - `make`
- **`art/place_models.gd`** (`PlaceModels`): Edifici a tema (portici, campanile, mulino, rifugio, saloon, tempio...) e arredi da bordo pista (staccionate, stendardi, massi, aiuole). Li richiama LandscapeModels.make.
  - `make`
- **`art/prato.gd`** (`Prato`): Erba, fiori, sassi, foglie cadute e cespi: migliaia di copie disegnate dalla scheda grafica con pochissime chiamate (MultiMesh).
  - `shape`, `build`
- **`art/raggi.gd`** (`Raggi`): Luce che si vede nell'aria. Due pezzi leggeri: lame di luce fra gli alberi (qualita' media e alta) e raggi che partono dal sole e si spezzano dietro le sagome (solo alta, solo quando il sole e' davanti).
  - `build`
- **`art/raggi_sole.gd`**: Spegne i raggi dal sole quando il sole e' alle spalle: a schermo non costano nulla.
- **`art/road_grid.gd`** (`RoadGrid`): Risponde in fretta a "c'e' strada entro r metri da qui?": i punti della pista stanno in caselle, cosi' si guardano solo quelli vicini.
  - `near`
- **`art/shaders.gd`** (`Shaders`): Materiali con shader. La trama di rumore e una sola, generata all'avvio e condivisa.
  - `noise`, `make`
- **`art/skid_marks.gd`** (`SkidMarks`): Tracce delle ruote che restano in pista: gomma sull'asfalto, solchi su terra, sabbia, neve ed erba. Una sola chiamata di disegno per tutti i kart.
  - `mark`, `step`
- **`art/theme_models.gd`** (`ThemeModels`): Modelli originali di Canyon Rosso, Fabbrica Neon e Rovine Perdute, piu' i loro ostacoli. Li richiama LandscapeModels.make.
  - `make`, `obstacle`
- **`art/trampolino.gd`** (`Trampolino`): Rampa dei salti acrobatici: pedana con frecce luminose, sponde, piloni con le bandiere e tre archi di luce lungo il volo.
  - `build`
- **`art/tunnel.gd`** (`Tunnel`): Galleria sopra la strada (dati "tunnel" in tracks.json: lista di {at, to}): muro a destra, colonne aperte sul mare a sinistra, luci sul soffitto.
  - `build`
- **`art/volcano.gd`** (`VolcanoScenery`): NON USATO dalla 0.5.8 (sostituito da Landscape): tenuto perche contiene lo scenario di lava animata.
  - `build`, `lapillo`, `geyser`

## `tests/` Prove

- **`tests/check_tracks.gd`**: Geometria: raggio minimo, distanza fra tratti vicini, pendenza. Disegna docs/piste.png.
- **`tests/drift_table.gd`**: Raggio di curva a 25 m/s al variare dello sterzo, normale e in drift.
- **`tests/find_shortcuts.gd`**: Cerca per ogni pista con tagli la scorciatoia migliore e scrive data/shortcuts.json; poi python3 tools/make_curve.py --tagli la mette in data/tracks.json.
- **`tests/foto.gd`**: Fotografa la gara vera (serve uno schermo, anche finto). Uso: -s tests/foto.gd -- cartella qualita pista:secondi[:dietro|alto|lato] ...
- **`tests/misure.gd`**: Misura il peso di ogni pista: tempi di costruzione e di calcolo, e quanto la scheda grafica deve disegnare lungo un giro. Uso: -s tests/misure.gd
- **`tests/misure_schermo.gd`**: Quanto disegna davvero la scheda grafica lungo un giro, ombre e semplificazioni da lontano comprese: a differenza di tests/misure.gd serve uno schermo, anche finto.
- **`tests/net_modi.gd`**: Modalita' fra telefoni diversi: eliminazione a 20 (due giocatori fuori al primo taglio che poi guardano) e battaglia. Uso: tests/net_modi.sh [perdita] [ritardo]
- **`tests/net_test.gd`**: Partita vera fra processi separati. Uso: tests/net_test.sh [perdita] [ritardo]
- **`tests/online_test.gd`**: Partita online vera: tre copie del gioco che si trovano con il server delle stanze. amico1 trova la strada diretta e a meta' gara la perde, amico2 passa sempre dal server. Uso: tests/online_test.sh
- **`tests/pausa_test.gd`**: Stanza online con il gioco ridotto a icona: tests/pausa_test.sh congela davvero il processo di chi ospita, come fa Android, e poi quello di un ospite.
- **`tests/preview.gd`** (`Preview`): Disegnatore minimo su CPU: serve a controllare forme, colori e inquadrature senza scheda grafica. Niente particelle, ombre o bagliore.
- **`tests/preview_items.gd`**: Tavola degli oggetti senza scheda grafica: docs/oggetti.png (icone, modelli in pista, effetti addosso al kart). Uso: -s tests/preview_items.gd
- **`tests/preview_models.gd`**: Provini dei modelli: docs/modelli.png (davanti e dietro)
- **`tests/preview_race.gd`**: Fotogrammi di gara senza scheda grafica: docs/gara_N.png. Uso: -- pista secondi...
- **`tests/preview_title.gd`**: Immagine approssimata della schermata iniziale e delle novita' (docs/titolo_N.png) senza scheda grafica: ricalca title.gd in SVG.
- **`tests/run_tests.gd`**: Suite senza grafica: godot --headless --path . -s tests/run_tests.gd   (exit code = prove fallite)
- **`tests/smoke_scene.gd`**: Costruisce davvero le scene di gara di tutte le piste (senza schermo): trova errori di script, non difetti visivi.
- **`tests/test_allenamento.gd`**: Allenamento, tempi e risultati: giri liberi da soli, cubi a scelta, record salvati e ordinati, schermate di fine gara e classifica. Con -- cartella salva anche le foto (serve uno schermo).
- **`tests/test_cc.gd`**: Cilindrate 500 e 1000: si va davvero piu' forte, i bot finiscono ogni pista e gli oggetti lanciati restano piu' veloci dei kart. Uso: -s tests/test_cc.gd
- **`tests/test_diretto.gd`**: Strada diretta fra due telefoni finti sullo stesso computer: aggancio, pacchetti grandi, spazzatura, chiave sbagliata, caduta e ritorno.
- **`tests/test_items.gd`**: Oggetti: ogni uso, chi vince fra gli effetti, urti a ogni velocita' e quota, probabilita', fotografia di rete. Uso: -s tests/test_items.gd
- **`tests/test_limits.gd`**: Bordi, quote, cadute e rientri di tutte le piste: cio' che si vede deve essere cio' che si tocca. Uso: -s tests/test_limits.gd
- **`tests/test_menu.gd`**: Percorre i menu come chi gioca: avanti, indietro, scelte che restano, gara e stanza che le ricevono. Il layout lo prova test_touch.
- **`tests/test_menu_modi.gd`**: Ogni modalita' come la vive chi gioca da solo: scelta nel menu, gara, risultati, tappa seguente, eliminazione e ritorno al menu.
- **`tests/test_modi.gd`**: Regole delle modalita', senza schermo: preparazione delle partite, torneo, eliminazione, squadre, arene, bomba, contro il tempo, gare a sorpresa.
- **`tests/test_motori.gd`**: Voci dei motori: una per kart, cicli chiusi, marce che non balbettano, giri che seguono la velocita'. Uso: -s tests/test_motori.gd
- **`tests/test_pad.gd`**: Gamepad: dal menu alla gara, pausa e ritorno, usando soltanto eventi di un pad. Poi tasti cambiati, assi strani, pad-tastiera e schermata iniziale.
- **`tests/test_razzo.gd`**: La Gazzosa porta alle spalle del primo ma non lo supera e non lo tocca: ogni pista, cilindrate e distacchi diversi, con il primo guidato da un bot.
- **`tests/test_salti.gd`**: Salti acrobatici: si vola dritti e si atterra in pista a ogni cilindrata, nei due versi; l'acrobazia finita da' lo scatto, quella interrotta no; i bot le fanno; lo stato passa per la rete.
- **`tests/test_strisce.gd`**: Strisce dello scatto: su ogni pista e nei due versi chi ci passa sopra parte, chi passa accanto no, e non stanno in curva ne' sopra i cubi.
- **`tests/test_touch.gd`**: Comandi a schermo: devono stare dentro lo schermo e rispondere a dita vere (eventi touch), a varie proporzioni.
- **`tests/test_view.gd`**: Cio' che si vede in gara: guardare dietro, panna sulla visuale, avvisi, trasformazioni. Nulla di questo deve cambiare la simulazione. Uso: -s tests/test_view.gd
- **`tests/update_test.gd`**: Una fase della prova di aggiornamento; la lancia tests/update_test.sh sul gioco esportato.
- **`tests/check_generatori.py`**: Rigenera tutte le piste in una copia e controlla che data/tracks.json resti identico: scopre i ritocchi a mano che andrebbero persi. Uso: python3 tests/check_generatori.py
- **`tests/test_stanze.py`**: Prova del server delle stanze con ospiti maleducati: codici sbagliati, pacchetti rotti, troppi dati. Uso: python3 tests/test_stanze.py porta (server acceso con 4 secondi di attesa)
- **`tests/net_modi.sh`**: Tre copie del gioco: eliminazione e battaglia. $1 = pacchetti persi (0..1), $2 = ritardo in secondi
- **`tests/net_test.sh`**: Tre copie del gioco in partita fra loro. $1 = pacchetti persi (0..1), $2 = ritardo in secondi
- **`tests/online_test.sh`**: Server delle stanze su una porta di prova, poi tre copie del gioco in gara attraverso di lui. $1 = ritardo in secondi, $2 = indirizzo di un server gia' acceso (facoltativo)
- **`tests/pausa_test.sh`**: Riduce a icona chi ospita una stanza online (processo congelato per 25 s, piu' di quanto il server aspetti) e poi un ospite: la stanza deve restare aperta. $1 = indirizzo di un server gia' acceso (facoltativo)
- **`tests/tutte.sh`**: Tutte le prove automatiche. Uso: tests/tutte.sh   (GODOT=percorso di Godot 4.8, se non e' quello predefinito)
- **`tests/update_test.sh`**: Prova completa dell'aggiornamento: gioco esportato alla versione attuale + finta release 99.0.0 su un server locale.

## `tools/` Strumenti

- **`tools/make_trame.gd`**: Disegna le trame originali di terreno, strada, rocce e foglie in un'unica tavola: art/trame/trame.png (8 riquadri da 512). Uso: godot --headless --path . -s tools/make_trame.gd
- **`tools/render_icon.gd`**: Converte gli SVG di tools/make_icon.py nei PNG richiesti da Android (icona adattiva + icona classica).
- **`tools/make_arene.py`**: Scrive data/arene.json: le arene di Battaglia e Bomba.
- **`tools/make_audio.py`**: Sintetizza gli effetti in audio/*.wav (nessun campione di terzi). I motori sono in tools/make_motori.py. Le musiche sono in tools/make_music.py. Uso: python3 tools/make_audio.py
- **`tools/make_aurora.py`**: Disegna "Nastro d'Aurora", la pista sospesa originale: un nastro senza bordi, con rettilinei e curve larghe, che passa sotto se stesso. Uso: python3 tools/make_aurora.py
- **`tools/make_caduta.py`**: Sintetizza i suoni di Nastro d'Aurora in audio/: caduta.wav (il fischio di chi precipita) e lanterne.wav (il ritorno in pista). Uso: python3 tools/make_caduta.py
- **`tools/make_circuiti.py`**: Converte i tracciati reali di Spa e Shanghai nel formato di data/tracks.json. Uso: python3 tools/make_circuiti.py
- **`tools/make_curve.py`**: Costruisce le otto piste originali dal disegno in tools/piste_base.json: rettilinei uniti da curve di raggio scelto. Uso: python3 tools/make_curve.py, poi tests/find_shortcuts.gd
- **`tools/make_icon.py`**: Disegna l'icona del gioco (SVG) in art/icona/. Poi tools/render_icon.gd la converte nei PNG per Android.
- **`tools/make_montecarlo.py`**: Converte il tracciato reale di Monaco nel formato di data/tracks.json (pista "montecarlo"). Uso: python3 tools/make_montecarlo.py
- **`tools/make_motori.py`**: Sintetizza la voce di ogni kart da data/motori.json in audio/motori/<kart>_{basso,alto}.wav (nessun campione di terzi). Uso: python3 tools/make_motori.py [kart...]
- **`tools/make_music.py`**: Compone e sintetizza le musiche di gara in audio/musica_*.ogg: una per pista, 2-3 minuti l'una, in ciclo perfetto. Uso: python3 tools/make_music.py [brano...]
- **`tools/make_roster.py`**: Scrive data/characters.json e data/karts.json. Uso: python3 tools/make_roster.py (poi i JSON si possono ritoccare a mano).
- **`tools/make_strisce.py`**: Mette per terra le strisce dello scatto (campo "pads" di data/tracks.json) su tutte le piste. Uso: python3 tools/make_strisce.py, dopo gli altri generatori di piste.
- **`tools/mappa.py`**: Scrive docs/MAPPA.md: per ogni script a cosa serve e quali funzioni offre. Uso: python3 tools/mappa.py [--controlla]
- **`tools/versione.py`**: Porta la versione di data/patch_notes.json (prima voce) in project.godot ed export_presets.cfg.
- **`tools/ci_godot.sh`**: Installa Godot per GitHub Actions. Con "android" aggiunge i modelli di esportazione. Scrive GODOT in $GITHUB_ENV.
