"""Porta la versione di data/patch_notes.json (prima voce) in project.godot ed export_presets.cfg.
Uso: python3 tools/versione.py            aggiorna i file e stampa la versione
     python3 tools/versione.py --controlla   fallisce se non sono allineati
     python3 tools/versione.py --note        stampa le novita' in Markdown (testo della release)
     python3 tools/versione.py --manifest gioco.pck update.json   crea il manifesto dell'aggiornamento"""
import hashlib, json, pathlib, re, sys
R = pathlib.Path(__file__).resolve().parent.parent
notes = json.loads((R / 'data/patch_notes.json').read_text(encoding='utf-8')); n = notes[0]; v = n['versione']
if not re.fullmatch(r'\d+\.\d{1,2}\.\d{1,2}', v): sys.exit(f'Versione non valida: {v} (serve X.Y.Z)')
num = lambda s: tuple(map(int, s.split('.')))
if len(notes) > 1 and num(v) <= num(notes[1]['versione']): sys.exit('La prima voce di patch_notes.json deve avere la versione piu alta')
if not n['titolo'].strip() or not n['novita']: sys.exit('Mancano titolo o novita nella prima voce di patch_notes.json')
a, b, c = num(v); code = a * 10000 + b * 100 + c
arg = sys.argv[1:]
if arg[:1] == ['--note']:
    print(f"## {n['titolo']}\n\n" + '\n'.join('- ' + x for x in n['novita']))
elif arg[:1] == ['--manifest']:
    d = pathlib.Path(arg[1]).read_bytes(); shell = int(re.search(r'const SHELL := (\d+)', (R / 'boot/updater.gd').read_text(encoding='utf-8'))[1])
    m = {'versione': v, 'guscio': shell, 'pck': pathlib.Path(arg[1]).name, 'sha256': hashlib.sha256(d).hexdigest(), 'byte': len(d), 'titolo': n['titolo'], 'novita': n['novita']}
    pathlib.Path(arg[2]).write_text(json.dumps(m, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
else:
    for f, subs in {'project.godot': [(r'config/version="[^"]*"', f'config/version="{v}"')], 'export_presets.cfg': [(r'version/name="[^"]*"', f'version/name="{v}"'), (r'version/code=\d+', f'version/code={code}')]}.items():
        old = (R / f).read_text(encoding='utf-8'); new = old
        for x, y in subs: new = re.sub(x, y, new)
        if new != old:
            if arg == ['--controlla']: sys.exit(f'{f} non allineato: esegui python3 tools/versione.py')
            (R / f).write_text(new, encoding='utf-8')
    print(v)
