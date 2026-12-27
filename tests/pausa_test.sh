#!/bin/bash
# Riduce a icona chi ospita una stanza online (processo congelato per 25 s, piu' di quanto il server aspetti) e poi un ospite: la stanza deve restare aperta. $1 = indirizzo di un server gia' acceso (facoltativo)
cd "$(dirname "$0")/.."; G=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}; D=$(mktemp -d); bad=0; P=41297
python3 -B server/stanze.py $P > $D/server.txt 2>&1 & S=$!; trap 'kill -CONT ${p[@]} 2>/dev/null; kill $S ${p[@]} 2>/dev/null; rm -rf $D' EXIT; sleep 1
for r in host amico1 amico2; do XDG_DATA_HOME=$D/$r $G --headless --path . -s tests/pausa_test.gd -- $r ${1:-ws://127.0.0.1:$P} $D > $D/$r.log 2>&1 & p[${#p[@]}]=$!; done
aspetta() { for i in $(seq 600); do [ -e $D/$1 ] && return; sleep 0.1; done; echo "FALLITA  mai arrivati a: $1"; bad=1; }
aspetta congela_host; kill -STOP ${p[0]}; sleep 20; touch $D/host_congelato; sleep 5; kill -CONT ${p[0]}
aspetta congela_amico1; kill -STOP ${p[1]}; sleep 25; kill -CONT ${p[1]}
( sleep 150; kill ${p[@]} 2>/dev/null ) & W=$!
for x in ${p[@]}; do wait $x || bad=1; done; kill $W 2>/dev/null
grep -hvE 'fontconfig|^$|Godot Engine' $D/*.log; grep -v "in ascolto" $D/server.txt && bad=1; exit $bad
