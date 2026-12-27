# Registro di avanzamento: oggetti, collisioni, retrovisore, menu

Serve a riprendere il lavoro se la conversazione si interrompe. Richiesta: "Master prompt - Revisione consumabili, collisioni, telecamera e navigazione" (27/12/2026).
Pubblicato con la 0.10.0 (2026-12-27), insieme alle nove piste ridisegnate, alla grafica nuova, ai motori per kart e alle cilindrate 500 e 1000.

## Stato
| Blocco | Stato | Prova |
|---|---|---|
| A. Regole degli oggetti (`core/item_*.gd`): 4 nuovi, probabilità, hitbox | fatto | `test_items` |
| B. Rete: stato nuovo, cubi oltre 32, posizioni oltre 819 m | fatto | `test_items`, `net_test` |
| C. Grafica: icone, modelli, effetti, suoni | fatto | `test_items`, `test_view` |
| D. Bordi e cadute: Nastro d'Aurora, controllo di tutte le piste | fatto | `test_limits` |
| E. Pulsante per guardare dietro | fatto | `test_touch`, `test_view` |
| F. Navigazione dei menu | fatto | `test_menu` |
| G. Prove complete, documentazione, note della versione 0.10.0 | fatto quando `tests/tutte.sh` finisce senza `FALLITA` | `tutte.sh` |

Restano le verifiche sul telefono: aspetto, suoni, fluidità, comodità del pulsante per guardare dietro.

## Decisioni
- Oggetti sostituiti (stessa funzione): Fungo → Peperino, Tre funghi → Tris piccante, Fungo dorato → Peperino d'oro, Buccia → Saponetta, Pigna → Copertone. Ridisegnati: Calabrone, Bolla, Temporale.
- Oggetti nuovi: Girandola (contro il primo), Gazzosa (razzo automatico), Discosfera (invulnerabilità), Torta in faccia (visuale).
- Chi vince fra gli effetti: caduta > Gazzosa > Discosfera > Bolla > colpo subito.
- Aggiornamento dentro il gioco, niente APK nuovo: i tasti si leggono nel codice, `project.godot` cambia solo nel numero di versione.
- Aggiornando dopo essere tornati alla schermata iniziale, il gioco chiede di chiudere e riaprire: le classi vecchie sono già in memoria.

## Difetti trovati e cause
- Nastro d'Aurora: si cadeva quando il *centro* del kart passava l'orlo, anche in volo. Ora si cade con meno di due ruote sulla strada, e in volo solo quando si dovrebbe toccare terra.
- Imbocchi delle scorciatoie: si poteva passare al taglio stando già oltre il suo bordo, che tirava il kart di lato fino a 1,4 m. Ora si cambia striscia solo dove ci si sta (`TrackPath.locate`).
- Imbocchi delle scorciatoie: fino a 36 m per pista di bordo che fermava il kart senza muretto disegnato. Ora il disegno usa la regola della guida (`TrackPath.walled`).
- Muretti: il kart ci entrava con la fiancata e fra asfalto e muro c'era mezzo metro scoperto. Ora stanno a mezzo kart dal limite (`TrackView.WALL`).
- Oggetti lanciati: si controllava solo il punto d'arrivo, quindi a forte velocità attraversavano i kart. Ora si controlla il percorso (`ItemHit.sweep`).
- Rete: le posizioni oltre 819 m non stavano nel messaggio (Spa arriva a 916) e i cubi oltre il 32º non si aggiornavano (Spa ne ha 36).
