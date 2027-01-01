#!/bin/bash
# Tutte le prove automatiche. Uso: tests/tutte.sh   (GODOT=percorso di Godot 4.8, se non e' quello predefinito)
cd "$(dirname "$0")/.."; export GODOT=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}; bad=0
L=$(mktemp -d); trap 'rm -rf $L' EXIT; export XDG_DATA_HOME=$L/dati
esito() { if [ $1 = 0 ] && ! grep -qE 'SCRIPT ERROR|Parse Error|FALLITA' $L/log; then echo "ok       $2"; else echo "FALLITA  $2"; tail -40 $L/log; bad=1; fi; }
python3 tools/versione.py --controlla > $L/log 2>&1; esito $? "versione allineata"
python3 tools/mappa.py --controlla > $L/log 2>&1; esito $? "docs/MAPPA.md aggiornata"
python3 tests/check_generatori.py > $L/log 2>&1; esito $? "piste rigenerabili senza perdite"
$GODOT --headless --path . --import > $L/log 2>&1; esito $? "importazione"
for t in run_tests test_salti test_strisce test_dislivelli test_items test_cubi_rete test_razzo test_allenamento test_annuncio test_fantasma test_limits test_view check_tracks smoke_scene test_touch test_pad test_menu test_modi test_menu_modi test_portale test_griglia test_piloti test_cc test_motori test_diretto; do timeout 900 $GODOT --headless --path . -s tests/$t.gd > $L/log 2>&1; esito $? $t; done
tests/net_test.sh 0.05 0.04 > $L/log 2>&1; esito $? "partita in rete"
tests/net_modi.sh 0.05 0.04 > $L/log 2>&1; esito $? "modalita' in rete"
tests/online_test.sh 0.04 > $L/log 2>&1; esito $? "partita online"
tests/pausa_test.sh > $L/log 2>&1; esito $? "stanza online con il gioco ridotto a icona"
tests/update_test.sh > $L/log 2>&1; esito $? "aggiornamento da GitHub (simulato)"
exit $bad
