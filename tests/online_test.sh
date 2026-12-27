#!/bin/bash
# Server delle stanze su una porta di prova, poi tre copie del gioco in gara attraverso di lui. $1 = ritardo in secondi, $2 = indirizzo di un server gia' acceso (facoltativo)
cd "$(dirname "$0")/.."; G=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}; D=$(mktemp -d); bad=0; P=41299
python3 -B server/stanze.py $P 4 > $D/server.txt 2>&1 & S=$!; trap 'kill $S 2>/dev/null; rm -rf $D' EXIT; sleep 1
[ -n "$2" ] || python3 -B tests/test_stanze.py $P || bad=1
kill $S; wait $S 2>/dev/null; python3 -B server/stanze.py $P > $D/server.txt 2>&1 & S=$!; sleep 1
for r in host amico1 amico2; do XDG_DATA_HOME=$D/$r timeout 200 $G --headless --path . -s tests/online_test.gd -- $r ${2:-ws://127.0.0.1:$P} $D/codice ${1:-0} > $D/$r.log 2>&1 & p[${#p[@]}]=$!; done
for x in ${p[@]}; do wait $x || bad=1; done
grep -hvE 'fontconfig|^$|Godot Engine' $D/*.log; grep -v "in ascolto" $D/server.txt && bad=1; exit $bad
