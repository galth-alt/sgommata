"""Scrive docs/MAPPA.md: per ogni script a cosa serve e quali funzioni offre. Uso: python3 tools/mappa.py [--controlla]"""
import pathlib, re, sys
R = pathlib.Path(__file__).resolve().parent.parent
out = ['# Mappa del codice', '', 'Generata da `python3 tools/mappa.py`: non modificarla a mano. Le funzioni che iniziano con `_` sono interne e non compaiono.', '']
for d, t in [('boot', 'Avvio, schermata iniziale, aggiornamenti'), ('core', 'Simulazione della gara, senza grafica'), ('game', 'Schermo, comandi, menu'), ('net', 'Multiplayer, vicino e online'), ('server', 'Server delle stanze online: gira su un computer, non nel gioco'), ('art', 'Modelli, shader, paesaggi, effetti'), ('tests', 'Prove'), ('tools', 'Strumenti')]:
    out += [f'## `{d}/` {t}', '']
    for f in sorted((R / d).glob('*.gd')) + sorted((R / d).glob('*.py')) + sorted((R / d).glob('*.sh')):
        s = f.read_text(encoding='utf-8'); name = re.search(r'^class_name (\w+)', s, re.M)
        if f.suffix == '.gd': m = re.search(r'^## (.+)', s, re.M); doc = m[1] if m else ''
        elif f.suffix == '.py': doc = re.match(r'"""(.+)', s)[1].rstrip('"')
        else: doc = re.search(r'^# (.+)', s, re.M)[1]
        if not doc: sys.exit(f'{f.relative_to(R)}: manca la riga ## che spiega a cosa serve')
        out.append(f'- **`{d}/{f.name}`**' + (f' (`{name[1]}`)' if name else '') + f': {doc}')
        fn = [x for x in re.findall(r'^(?:static )?func (\w+)', s, re.M) if not x.startswith('_')] if f.suffix == '.gd' and d not in ('tests', 'tools') else []
        if fn: out.append('  - ' + ', '.join(f'`{x}`' for x in fn))
    out.append('')
p = R / 'docs/MAPPA.md'; new = '\n'.join(out)
if '--controlla' in sys.argv:
    if not p.exists() or p.read_text(encoding='utf-8') != new: sys.exit('docs/MAPPA.md vecchia: esegui python3 tools/mappa.py')
else: p.write_text(new, encoding='utf-8')
