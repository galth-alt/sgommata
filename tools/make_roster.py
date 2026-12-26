"""Scrive data/characters.json e data/karts.json. Uso: python3 tools/make_roster.py (poi i JSON si possono ritoccare a mano)."""
import json, pathlib
D = pathlib.Path(__file__).resolve().parent.parent / 'data'
K = ['velocita', 'accelerazione', 'maneggevolezza', 'peso', 'miniturbo', 'trazione']
def row(s): return dict(zip(K, map(int, s.split())))
# id, nome, classe, statistiche, corpo, colori, tratto, frase vittoria, frase colpito
C = [
 ('pinolo','Pinolo','leggero','3 8 8 2 8 5','scoiattolo','#c8632b #ffe2b8 #2f6b4f','coda enorme che ondeggia in drift','Raccolto fatto!','Le mie noci!'),
 ('lumia','Lumia','leggero','4 8 7 2 9 4','lucciola','#ffd84a #3b2f63 #9bffcf','lanterna sul dorso che cambia colore col turbo','Accendo la notte!','Bzzt... buio!'),
 ('zefira','Zefira','leggero','5 7 8 1 8 5','rondine','#27408b #f5f7ff #ff6b5e','sciarpa lunga nel vento','Volata!','Ali piegate!'),
 ('biscotto','Biscotto','leggero','3 9 7 3 7 5','biscotto','#c98b4b #fff3dd #e0455a','perde briciole sullo sterrato','Croccante!','Mi sbriciolo!'),
 ('ricciolo','Ricciolo','leggero','4 7 7 3 6 7','riccio','#6b4a34 #f0d6b0 #5aa84f','gli aculei si alzano quando viene colpito','Pungente, eh?','Ahi, capovolto!'),
 ('gocciola','Gocciola','leggero','4 8 9 1 7 5','goccia','#45b8e8 #e6fbff #1f5fa8','corpo gelatinoso che si schiaccia nei salti','Splash!','Sono evaporata!'),
 ('tik','Tik','leggero','5 8 6 3 8 4','robottino','#e8e8ee #ff8a2a #2b3140','occhi LED con emoticon','Calcolo: vittoria.','Errore 404!'),
 ('mirto','Mirto','medio','6 6 6 5 6 5','fauno','#7a4fa3 #e8c79a #6fae4e','corna con foglie e flauto','Che melodia!','Nota stonata!'),
 ('rada','Rada','medio','6 6 7 5 5 5','pilota','#e23b4e #f3c9a5 #20242e','casco con visiera a specchio','Bandiera a scacchi!','Ai box!'),
 ('saetta','Saetta','medio','7 6 5 5 6 5','lepre','#f4c430 #ffffff #4a3a8c','orecchie piegate dalla velocita','Troppo lenti!','Ho inciampato!'),
 ('corallo','Corallo','medio','6 5 7 5 7 4','polpo','#ff6f61 #ffd3c9 #1c7c8c','tiene il volante con quattro tentacoli','Otto su otto!','Inchiostro ovunque!'),
 ('nebbia','Nebbia','medio','6 6 6 4 8 4','fantasma','#cfd8ff #6b74c9 #1d1f3a','diventa semitrasparente in scia','Buuu... prima!','Attraversata!'),
 ('sabbio','Sabbio','medio','6 5 5 6 5 7','fennec','#e3b878 #fff0d2 #b4552d','occhialoni da deserto','Come una duna!','Sabbia negli occhi!'),
 ('astro','Astro','medio','7 5 6 5 7 4','astronauta','#f2f4f8 #ff7a3d #27355e','tuta con zaino a razzi','Un grande balzo!','Houston...'),
 ('bruno','Bruno','pesante','8 4 4 8 4 6','orso','#5b3a26 #d9a86c #c43d2f','ruggisce al rocket start','Abbraccio vincente!','Grrr!'),
 ('magmo','Magmo','pesante','9 3 4 8 5 5','golem','#3a2b2b #ff5a1f #ffc04a','crepe di lava che brillano col turbo','Eruzione!','Raffreddato!'),
 ('regina_zolla','Regina Zolla','pesante','8 4 5 7 5 5','talpa','#4c3b52 #f2c6b4 #e6b422','corona storta e unghioni','Inchinatevi!','La corona!'),
 ('ferrone','Ferrone','pesante','9 3 3 10 4 5','robot','#7d8894 #f2b705 #b3261e','ciminiera che sbuffa in accelerazione','Pressione massima!','Bullone perso!'),
 ('tundra','Tundra','pesante','8 3 4 8 3 8','yeti','#dff1fb #6fa8c9 #35506b','lascia impronte di brina','Che fresco!','Valanga!'),
 ('capitan_scoglio','Capitan Scoglio','pesante','8 4 4 9 4 5','granchio','#c8402f #f7d9b0 #1e3a5f','chele al volante, cappello da marinaio','Terra in vista!','Uomo in mare!'),
]
# id, nome, categoria, statistiche, forma, colori, collider [largh, alt, lungh], ruote
V = [
 ('classico','Classico','equilibrato','6 6 6 5 6 5','kart','#e23b4e #ffffff','1.4 .9 2.1','medie'),
 ('vespino','Vespino','agile','4 8 8 2 7 5','scooter','#8fd3c1 #fff5e1','1.0 1.1 1.9','piccole'),
 ('freccia','Freccia','velocita','9 4 5 5 6 5','monoposto','#ffcc00 #1b1b1f','1.5 .7 2.5','slick'),
 ('dunaro','Dunaro','fuoristrada','6 5 5 6 4 8','buggy','#d98a3d #3b2a1e','1.6 1.1 2.2','tassellate'),
 ('slittone','Slittone','neve','6 5 6 5 4 8','slitta','#5fb7e5 #f4fbff','1.4 .9 2.3','chiodate'),
 ('barchetta','Barchetta','equilibrato','7 5 6 5 6 5','barca','#1f7a8c #f7e7c6','1.5 .8 2.3','medie'),
 ('trattorino','Trattorino','fuoristrada','5 6 4 8 3 8','trattore','#3f8f3a #f2c230','1.6 1.3 2.1','tassellate'),
 ('cometa','Cometa','velocita','8 4 6 4 8 4','razzo','#2c2f7a #ff7ad9','1.3 .8 2.5','slick'),
 ('guscio','Guscio','agile','4 8 7 4 7 4','noce','#a9713f #e9d3a8','1.3 .9 1.8','piccole'),
 ('bolide','Bolide','velocita','9 4 4 7 5 5','muscle','#b3261e #101014','1.6 .9 2.4','slick'),
 ('libellula','Libellula','agile','5 7 9 1 8 4','aliante','#7be0a5 #274060','1.2 .8 2.1','piccole'),
 ('carretto','Carretto','equilibrato','6 7 5 5 5 6','carretto','#f0b429 #c8402f','1.4 1.0 2.0','legno'),
 ('rinoceronte','Rinoceronte','pesante','8 3 3 10 4 6','blindato','#6b7280 #ffb000','1.7 1.2 2.3','tassellate'),
 ('neon','Neon','drift','6 6 7 4 9 2','cyber','#12e2f1 #ff2e97','1.4 .7 2.3','slick'),
 ('teiera','Teiera','agile','5 8 6 4 6 5','teiera','#f4f1ea #3d6fb4','1.3 1.1 1.8','piccole'),
 ('scarabeo','Scarabeo','fuoristrada','5 6 6 5 5 7','coleottero','#26734d #c5e063','1.5 1.0 2.0','tassellate'),
 ('forgia','Forgia','pesante','8 4 4 8 5 5','locomotiva','#33272a #ff6a1f','1.6 1.2 2.5','ferro'),
 ('onda','Onda','drift','7 5 7 3 8 4','surf','#ff8f5a #22b1c9','1.3 .7 2.3','medie'),
 ('orbita','Orbita','drift','6 6 6 5 8 3','rover','#e7eaf0 #ff7a3d','1.5 1.0 2.1','medie'),
 ('tamburo','Tamburo','pesante','7 5 4 8 4 6','tamburo','#8c2f39 #f6d28b','1.6 1.1 2.0','ferro'),
]
def cat(rows, f): (D / f).write_text(json.dumps(rows, ensure_ascii=False, indent=1) + '\n')
cat([dict(id=i, nome=n, classe=c, stats=row(s), corpo=b, colori=k.split(), tratto=t, voci=dict(vittoria=w, colpito=h), animazioni=['fermo','sterza','drift','salto','colpito','vittoria','sconfitta']) for i,n,c,s,b,k,t,w,h in C], 'characters.json')
cat([dict(id=i, nome=n, categoria=c, stats=row(s), forma=f, colori=k.split(), collider=[float(x) for x in z.split()], ruote=r) for i,n,c,s,f,k,z,r in V], 'karts.json')
for l, n in ((C, 3), (V, 3)):
    print(len(l), sorted({sum(map(int, r[n].split())) for r in l}))
