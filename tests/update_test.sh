#!/bin/bash
# Prova completa dell'aggiornamento: gioco esportato alla versione attuale + finta release 99.0.0 su un server locale.
# La release finta aggiunge una classe nuova e cambia classi esistenti: e' il caso che si rompe piu' facilmente.
set -e
cd "$(dirname "$0")/.."; G=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}
D=$(mktemp -d); trap 'kill $SRV 2>/dev/null; rm -rf "$D"' EXIT
export XDG_DATA_HOME=$D/dati
mkdir -p $D/web $D/nuovo
$G --headless --path . --export-pack Android $D/base.pck > $D/log 2>&1 || { cat $D/log; exit 1; }
tar c --exclude=*.apk --exclude=./docs . | tar x -C $D/nuovo
python3 - $D/nuovo <<'P'
import json, pathlib, sys
r = pathlib.Path(sys.argv[1]); f = r / 'data/patch_notes.json'; n = json.loads(f.read_text())
n.insert(0, {'versione': '99.0.0', 'data': '2099-01-01', 'titolo': 'Prova', 'novita': ['Solo una prova']}); f.write_text(json.dumps(n))
(r / 'game/classe_nuova.gd').write_text('class_name ClasseNuova\nstatic func ciao() -> String: return "nuova"\n')
s = r / 'game/menu_style.gd'; s.write_text(s.read_text() + '\nstatic func solo_nella_nuova() -> int: return 7\n')
m = r / 'game/main.gd'; m.write_text(m.read_text().replace('func _ready() -> void:\n', 'func _ready() -> void:\n\tset_meta("prova", ClasseNuova.ciao() + str(MenuStyle.solo_nella_nuova()))\n', 1))
P
$G --headless --path $D/nuovo --import > $D/log 2>&1 || true
$G --headless --path $D/nuovo --export-pack Android $D/web/gioco.pck > $D/log 2>&1 || { cat $D/log; exit 1; }
python3 $D/nuovo/tools/versione.py --manifest $D/web/gioco.pck $D/web/update.json
python3 -c "
import http.server, sys, functools
H = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1]); H.log_message = None
s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); open(sys.argv[1] + '/../porta', 'w').write(str(s.server_port)); s.serve_forever()" $D/web 2>/dev/null &
SRV=$!; until [ -s $D/porta ]; do sleep 0.1; done
cp tests/update_test.gd $D/; bad=0
fase() { timeout 90 $G --headless --main-pack $D/base.pck -s $D/update_test.gd -- $1 --fonte=http://127.0.0.1:$(cat $D/porta)/ 2>&1 | grep -E '  ok|FALLITA|SCRIPT ERROR|Parse Error|at: .*\.gd' ; [ ${PIPESTATUS[0]} = 0 ] || { echo "fase $1: errore"; bad=1; }; }
cp $D/web/gioco.pck $D/buono; echo rovinato >> $D/web/gioco.pck; fase rovinato
mv $D/buono $D/web/gioco.pck; fase aggiorna
fase riavvio
fase guasto
sed -i 's/"guscio": [0-9]*/"guscio": 999/' $D/web/update.json; fase apk
rm $D/web/update.json; fase offline
exit $bad
