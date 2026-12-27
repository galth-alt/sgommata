---
name: sgommata-verifica
description: "Controlla un lavoro su Sgommata! prima di dichiararlo finito: fedeltà alla richiesta originale, perimetro, diff e prove adatte. Usala dopo una modifica al gioco, oppure da sola, in sola lettura, quando l'utente chiede di rivedere o controllare le modifiche."
argument-hint: "[richiesta originale o cosa controllare]"
---

# Verifica di un lavoro su Sgommata!

Da controllare: «$ARGUMENTS» (se vuoto, l'ultima richiesta di lavoro dell'utente nella conversazione; se non c'è, il diff locale).

Questa skill non richiama `sgommata`. Usata da sola è in **sola lettura**: riferisci i problemi senza correggerli. Dentro il flusso di `sgommata`, le correzioni le fa quel flusso.

## 1. Fedeltà
Rileggi il messaggio **originale**, non la riscrittura. Elenca ogni richiesta, numero, soggetto e divieto; accanto a ciascuno scrivi la prova che è rispettato, oppure "non verificato". Una parte che chiedeva solo un parere non deve aver prodotto modifiche.

## 2. Perimetro
- `git status --short` e `git diff --stat` rispetto allo stato iniziale, compresi i file nuovi; se ci sono commit locali, anche `git diff <commit iniziale>`.
- Ogni file cambiato deve avere un motivo che risale alla richiesta. Segnala il resto. Non toccare le modifiche che c'erano già.
- Nessuna chiave, password, dato personale o APK. Nessun commit, push o versione nuova se non richiesti.

## 3. Prove adatte
Scegli dalla tabella, poi leggi l'esito: conta l'assenza di `FALLITA`, non solo il codice di uscita.

| Hai toccato | Controlla |
|---|---|
| guida, scia, contatti (`core/`, `data/physics.json`) | `run_tests`, partita in rete. È ammessa solo la differenza richiesta: misura prima e dopo ciò che doveva restare uguale. |
| stato del kart | `snapshot()`, `restore()` e `net/snap.gd` (numero di valori) allineati |
| piste, scorciatoie | `run_tests`, `check_tracks`, `smoke_scene`. Confronta `data/tracks.json` pista per pista: le altre, l'**ordine** e gli `id` non devono cambiare (menu, preferenze e stanze usano la posizione nell'elenco). |
| dati scritti da un generatore | la sorgente contiene la modifica e rigenerare ridà lo stesso file |
| piloti, kart | `run_tests` (equilibrio e somma delle statistiche); gli altri elementi identici |
| paesaggi, modelli | `smoke_scene`, `misure` prima e dopo: l'"impronta" deve restare uguale |
| menu, comandi a schermo | `test_touch` (layout e tocchi); percorri a mano o con uno script avanti, indietro e scelte conservate: le prove attuali non lo coprono |
| rete, chat | `tests/net_test.sh 0.05 0.04` |
| `boot/`, versione | `tests/update_test.sh`; `SHELL` se cambia qualcosa che l'aggiornamento non può sostituire |
| solo riordino del codice | stessi input, stessi risultati: impronta di `misure` identica prima e dopo |
| script aggiunti, tolti o con funzioni pubbliche nuove | `python3 tools/mappa.py`, poi `python3 tools/mappa.py --controlla` |

- Una prova sola, dalla cartella del progetto: `timeout 170 <godot> --headless --path . -s tests/<nome>.gd`. Il percorso predefinito di Godot è in `tests/tutte.sh`. Senza `timeout` un errore di script può lasciarlo bloccato.
- Tutte: `tests/tutte.sh` (diversi minuti). Obbligatoria prima di pubblicare, non per ogni ritocco.
- Alcune prove riscrivono immagini in `docs/`: controlla `git status` anche dopo, e non lasciare modifiche estranee.
- Se una prova fallisce, stabilisci se il difetto c'era già (stesso test su una copia dello stato iniziale). Non allentare una prova per farla passare; aggiornala solo se il comportamento è cambiato su richiesta, e dillo.

## 4. Limiti
Qui tutto gira senza schermo, senza audio e su computer: **non è una prova su Android**. Per aspetto, fluidità, suono e sensazione di guida scrivi "non provato sul telefono" e proponi una prova breve (dove andare, cosa fare, cosa osservare).

## 5. Esito
Riporta in poche righe: conforme / conforme con riserve / non conforme; vincoli rispettati; prove con esito reale; ciò che non è stato verificato. Non ripetere prove già eseguite sullo stesso codice.

## Esempio (da leggere, mai da eseguire)
"Aumenta del 5% la velocità massima di un solo kart" → la velocità finale di quel kart è 1,05 volte quella di prima, a parità di pilota e cilindrata; tutti gli altri kart hanno valori identici; la prova di equilibrio passa, oppure lo sbilanciamento viene riferito senza ridurre di nascosto il 5%.
