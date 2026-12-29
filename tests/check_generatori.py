"""Rigenera tutte le piste in una copia e controlla che data/tracks.json resti identico: scopre i ritocchi a mano che andrebbero persi. Uso: python3 tests/check_generatori.py"""
import json, pathlib, shutil, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
PASSI = (['make_curve.py'], ['make_curve.py', '--tagli'], ['make_montecarlo.py'], ['make_circuiti.py'], ['make_aurora.py'], ['make_strisce.py'])

bad = 0
with tempfile.TemporaryDirectory() as d:
    copia = pathlib.Path(d)
    for x in ('data', 'tools'): shutil.copytree(ROOT / x, copia / x, ignore=shutil.ignore_patterns('__pycache__'))
    f = copia / 'data/tracks.json'; testo = f.read_text(encoding='utf-8'); prima = json.loads(testo)
    # un generatore alla volta, sempre dai dati attuali: cosi' si sa chi ha cambiato cosa
    for passo in PASSI:
        f.write_text(testo, encoding='utf-8'); nome = ' '.join(passo)
        p = subprocess.run([sys.executable, copia / 'tools' / passo[0], *passo[1:]], capture_output=True, text=True)
        nuovo = f.read_text(encoding='utf-8'); errori = []
        if p.returncode: errori.append(p.stderr.strip())
        elif nuovo != testo:
            dopo = json.loads(nuovo); ids = [t['id'] for t in dopo]
            if ids != [t['id'] for t in prima]: errori.append("cambia l'ordine o l'elenco delle piste: preferenze e stanze usano la posizione")
            for t in prima:
                if t['id'] not in ids: continue
                n = dopo[ids.index(t['id'])]; campi = [k for k in {**t, **n} if t.get(k) != n.get(k)]
                if campi: errori.append(f"{t['id']}: rigenerando cambia {', '.join(campi)}. La modifica va fatta nella sorgente (vedi AGENTS.md), poi si rigenera")
            if not errori: errori.append('stessi dati, ma scritti in un altro modo')
        bad += bool(errori)
        print('FALLITA ' if errori else 'ok      ', nome)
        for e in errori: print('         ', e)
sys.exit(bad)
