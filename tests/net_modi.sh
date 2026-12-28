#!/bin/bash
# Tre copie del gioco: eliminazione e battaglia. $1 = pacchetti persi (0..1), $2 = ritardo in secondi
cd "$(dirname "$0")/.."; G=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}; D=$(mktemp -d); bad=0
for r in host amico1 amico2; do XDG_DATA_HOME=$D/$r timeout 800 $G --headless --path . -s tests/net_modi.gd -- $r ${1:-0} ${2:-0} > $D/$r.txt 2>&1 & p[${#p[@]}]=$!; done
for x in ${p[@]}; do wait $x || bad=1; done
grep -hvE 'fontconfig|^$|Godot Engine' $D/*.txt
for r in amico1 amico2; do
	if [ "$(grep ^ORDINE $D/$r.txt)" = "$(grep ^ORDINE $D/host.txt)" ]; then echo "[$r] ok      stessi risultati di chi ospita"; else echo "[$r] FALLITA risultati diversi da chi ospita"; bad=1; fi
done
rm -r $D; exit $bad
