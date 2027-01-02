#!/bin/bash
# Prove automatiche. Uso: tests/tutte.sh [gruppo]   (senza gruppo: tutte in fila; GODOT=percorso di Godot 4.8, se non e' quello predefinito)
# Su GitHub i gruppi girano insieme, ognuno sul suo computer (.github/workflows): la durata e' quella del piu' lento. Una prova nuova va messa in un gruppo.
cd "$(dirname "$0")/.." || exit 1; export GODOT=${GODOT:-$HOME/.cache/kart-sdk/Godot_v4.8-stable_linux.x86_64}; bad=0
declare -A G=(
	[guida]="controlli run_tests test_salti test_strisce test_dislivelli test_limits check_tracks smoke_scene test_meraviglie"
	[gara]="test_items test_cubi_rete test_razzo test_allenamento test_annuncio test_fantasma test_view test_saltino test_griglia test_piloti test_cc test_motori test_diretto"
	[menu]="test_touch test_hud test_pad test_menu test_vetrina test_musica test_pianeta test_modi test_menu_modi test_portale pausa_test.sh update_test.sh"
	[amici]="net_test.sh online_test.sh"
	[modalita]="net_modi.sh"
)
FILA="guida gara menu amici modalita"
L=$(mktemp -d); trap 'rm -rf $L' EXIT; export XDG_DATA_HOME=$L/dati
esito() { if [ $1 = 0 ] && ! grep -qE 'SCRIPT ERROR|Parse Error|FALLITA' $L/log; then echo "ok       $2"; else echo "FALLITA  $2"; grep -E 'SCRIPT ERROR|Parse Error|FALLITA' $L/log | head -20; tail -40 $L/log; bad=1; fi; }

# Nessuna prova deve restare fuori in silenzio: ogni file sta in un gruppo e ogni gruppo e' nell'elenco di GitHub.
manca=""
for f in tests/test_*.gd tests/*.sh; do
	n=$(basename $f .gd); [ $n = tutte.sh ] && continue
	[[ " ${G[*]} " == *" $n "* ]] || manca="$manca $n"
done
for g in "${!G[@]}"; do
	[[ " $FILA " == *" $g "* ]] && grep -qE "gruppo:.*\b$g\b" .github/workflows/*.yml || manca="$manca gruppo:$g"
done
if [ -n "$manca" ]; then echo "FALLITA  prove che nessuno farebbe:$manca"; exit 1; fi
if [ -n "$1" ] && [ -z "${G[$1]}" ]; then echo "FALLITA  gruppo sconosciuto: $1 (ci sono: $FILA)"; exit 1; fi

prova() {
	case $1 in
		controlli)
			python3 tools/versione.py --controlla > $L/log 2>&1; esito $? "versione allineata"
			python3 tools/mappa.py --controlla > $L/log 2>&1; esito $? "docs/MAPPA.md aggiornata"
			python3 tests/check_generatori.py > $L/log 2>&1; esito $? "piste rigenerabili senza perdite";;
		net_test.sh|net_modi.sh) tests/$1 0.05 0.04 > $L/log 2>&1; esito $? $1;;
		online_test.sh) tests/$1 0.04 > $L/log 2>&1; esito $? $1;;
		*.sh) tests/$1 > $L/log 2>&1; esito $? $1;;
		*) timeout 900 $GODOT --headless --path . -s tests/$1.gd > $L/log 2>&1; esito $? $1;;
	esac
}
$GODOT --headless --path . --import > $L/log 2>&1; esito $? "importazione"
for g in ${1:-$FILA}; do for t in ${G[$g]}; do prova $t; done; done
exit $bad
