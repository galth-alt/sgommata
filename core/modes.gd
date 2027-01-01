class_name Modes
## Le modalita' di gioco e come si preparano le loro gare. Tutto qui e' puro calcolo: chi ospita prepara `info` e la spedisce, i conti della classifica tornano uguali su ogni telefono.
##
## Una partita e' una o piu' tappe. `info` descrive la tappa: {mode, track, arena, cc, bot_level, laps, grid, seed, twist, bots, watch, serie}.
## Ogni concorrente in grid ha un numero fisso `n` per tutta la partita; `forza` = quanto e' bravo, se e' un bot (0 = il migliore).

const LIST: Array[Dictionary] = [
	{"id": "gara", "nome": "GARA", "sotto": "Una pista, 8 kart", "nota": "La gara classica: vince chi taglia per primo il traguardo.", "solo": true, "amici": true},
	{"id": "granpremio", "nome": "GRAN PREMIO", "sotto": "Qualifica, poi la gara", "nota": "Prima la qualifica: giri a tempo senza urti, ognuno per conto suo. Poi la gara, con la griglia decisa dai tempi.", "solo": true, "amici": true},
	{"id": "torneo", "nome": "TORNEO", "sotto": "4 gare, una coppa", "nota": "Quattro piste di fila: ogni arrivo dà punti e chi ne ha di più alza la coppa.", "solo": true, "amici": true},
	{"id": "eliminazione", "nome": "ELIMINAZIONE", "sotto": "Da 20 a 1", "nota": "Si parte in 20. A ogni mappa gli ultimi 5 sono fuori: gli altri attraversano il portale e la gara continua.", "solo": true, "amici": true},
	{"id": "squadre", "nome": "SQUADRE", "sotto": "4 contro 4", "nota": "Rossi contro Blu: contano i punti di tutti e gli oggetti non colpiscono i compagni.", "solo": true, "amici": true},
	{"id": "battaglia", "nome": "BATTAGLIA", "sotto": "3 palloncini, un'arena", "nota": "Colpisci gli altri con gli oggetti: chi perde 3 palloncini è fuori. Vince l'ultimo rimasto.", "solo": true, "amici": true},
	{"id": "sorpresa", "nome": "A SORPRESA", "sotto": "Ogni gara una regola", "nota": "Pista al contrario, solo Gazzosa, tutti a 1000 cc... lo scopri al via.", "solo": true, "amici": true},
	{"id": "tempo", "nome": "CONTRO IL TEMPO", "sotto": "Quanto resisti?", "nota": "Il tempo scorre: ogni traguardo intermedio ne regala un po', sempre meno. Vai più lontano che puoi.", "solo": true, "amici": false},
	{"id": "allenamento", "nome": "ALLENAMENTO", "sotto": "Da solo, col fantasma", "nota": "Nessun rivale e giri liberi: conta solo il cronometro.", "solo": true, "amici": false},
]
const CUPS: Array[Dictionary] = [
	{"nome": "Coppa del Sole", "piste": ["corso_tramonto", "scogliera_azzurra", "canyon_rosso", "montecarlo"]},
	{"nome": "Coppa della Luna", "piste": ["bosco_lucciole", "fabbrica_neon", "shanghai", "vetta_cristallo"]},
	{"nome": "Coppa del Fuoco", "piste": ["rovine_perdute", "spa", "cuore_vulcano", "nastro_aurora"]},
]
const LEGS := 4 ## gare di un torneo
const POINTS: Array[int] = [15, 12, 10, 8, 6, 4, 2, 1]
const TEAMS: Array[String] = ["ROSSI", "BLU"]
const TEAM_COLORS: Array[Color] = [Color("ff4d57"), Color("3f9dff")]
const FIELD := 8
const CROWD := 20 ## kart al via dell'eliminazione
const KNOCKOUT_LAPS := 2

static func by_id(id: String) -> Dictionary:
	for m in LIST:
		if m.id == id:
			return m
	return LIST[0]

static func in_arena(id: String) -> bool:
	return id == "battaglia"

## Piu' tappe, una dopo l'altra.
static func staged(id: String) -> bool:
	return id in ["granpremio", "torneo", "eliminazione"]

## La prima fase del Gran Premio: giri a tempo, senza contatti.
static func qualifying(info: Dictionary) -> bool:
	return info.get("mode", "") == "granpremio" and int(info.serie.tappa) == 0

static func field(id: String) -> int:
	return CROWD if id == "eliminazione" else FIELD

## Quanti giri si corrono: quelli scelti, oppure quelli consigliati per la modalita' o la pista.
static func laps_of(id: String, track: Dictionary, choice: int) -> int:
	if choice <= 0 and id == "eliminazione":
		return KNOCKOUT_LAPS
	return RaceWorld.laps_for(track, choice)

## Quanti passano il turno in ciascuna tappa prima della finale: 20 -> [15, 10, 5]. In pochi se ne va uno alla volta.
static func cuts(n: int) -> Array:
	var out := []
	var each := maxi(roundi(n / 4.0), 1)
	while out.size() < 3 and n - each >= maxi(each, 2):
		n -= each
		out.append(n)
	return out

## Le piste di una partita a tappe. picks = piste scelte a mano (possono essere meno di quelle che servono).
static func route(id: String, opt: Dictionary, legs: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	if id == "torneo":
		var cup := int(opt.get("cup", 0))
		if cup < CUPS.size():
			for t: String in CUPS[maxi(cup, 0)].piste:
				out.append(Catalog.tracks.find(Catalog.by_id(Catalog.tracks, t)))
			return out
		for t: int in opt.get("picks", []):
			if out.size() < legs and t >= 0 and t < Catalog.tracks.size() and not t in out:
				out.append(t)
	else:
		out.append(int(opt.track))
	var rest := range(Catalog.tracks.size()).filter(func(t: int) -> bool: return not t in out)
	while out.size() < legs:
		var t: int = rest[rng.randi_range(0, rest.size() - 1)]
		rest.erase(t)
		out.append(t)
	return out

## Prepara la prima tappa. people = giocatori veri {uid, nome, character, kart, team}; opt.bots = riempire con i bot.
static func plan(opt: Dictionary, people: Array, sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var id: String = by_id(str(opt.get("mode", "gara"))).id
	var grid := []
	var used := {}
	for p: Dictionary in people:
		used[int(p.character)] = true
	var want := field(id) - people.size() if opt.get("bots", true) else 0
	if id == "squadre" and (people.size() + want) % 2:
		want += 1 # squadre sempre pari
	if id != "gara" and people.size() + want < 2: # da soli non c'e' partita
		want = 2 - people.size()
	var first: Dictionary = people[0]
	var c := int(first.character) + 1
	for i in want:
		while used.size() < Catalog.characters.size() and used.has(c % 20):
			c += 3
		used[c % 20] = true
		grid.append({"uid": "", "nome": Catalog.characters[c % 20].nome, "character": c % 20, "kart": (int(first.kart) + 1 + i * 7) % 20, "forza": i})
		c += 3
	for p: Dictionary in people:
		grid.append(p.duplicate())
	for i in grid.size():
		grid[i].n = i
	var info := {"mode": id, "track": int(opt.track), "arena": clampi(int(opt.get("arena", 0)), 0, Catalog.arenas.size() - 1) if in_arena(id) else -1, "cc": str(opt.cc), "bot_level": int(opt.get("bot_level", 1)),
		"laps": int(opt.get("laps", 0)), "grid": grid, "seed": sd, "twist": "", "bots": want, "watch": [], "serie": {}}
	if in_arena(id) and float(Catalog.phys.cc[info.cc]) > 1.0:
		info.cc = "150" # in un'arena piu' veloci di cosi' si finisce solo contro i muri
	match id:
		"squadre":
			_teams(info, people)
		"granpremio": # due tappe sulla stessa pista
			info.serie = {"tappa": 0, "piste": [info.track, info.track], "punti": {}, "salvi": 0, "fuori": [], "turni": []}
		"torneo":
			info.serie = {"tappa": 0, "piste": route(id, opt, LEGS, rng), "punti": {}, "salvi": 0, "fuori": [], "turni": []}
			info.track = info.serie.piste[0]
		"eliminazione":
			var pass_ := cuts(grid.size())
			info.serie = {"tappa": 0, "piste": route(id, opt, pass_.size() + 1, rng), "punti": {}, "salvi": pass_[0] if not pass_.is_empty() else 0, "fuori": [], "turni": pass_}
			info.laps = laps_of(id, Catalog.tracks[info.track], info.laps)
		"sorpresa":
			Twists.choose(info, rng)
	return info

## Squadre pari: ognuno va dove ha chiesto finche' c'e' posto, i bot completano. In griglia si alternano.
static func _teams(info: Dictionary, people: Array) -> void:
	var half := int(info.grid.size() / 2)
	var side := [[], []]
	for g: Dictionary in info.grid.filter(func(x: Dictionary) -> bool: return x.uid != ""):
		var t := clampi(int(g.get("team", 0)), 0, 1)
		side[t if side[t].size() < half else 1 - t].append(g)
	for g: Dictionary in info.grid.filter(func(x: Dictionary) -> bool: return x.uid == ""): # i piu' bravi si dividono fra le due
		side[0 if side[0].size() < half and (g.forza % 2 == 0 or side[1].size() >= half) else 1].append(g)
	var grid := []
	for t in 2:
		for g: Dictionary in side[t]:
			g.team = t
		side[t].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n < b.n) # i giocatori veri in fondo, come nella gara classica
	for i in half:
		grid.append(side[0][i])
		grid.append(side[1][i])
	info.grid = grid

## Punti di squadra con quest'ordine d'arrivo. A parita' vince chi ha il primo classificato.
static func team_score(info: Dictionary, order: Array) -> Array:
	var out := [0, 0]
	for p in order.size():
		out[int(info.grid[order[p]].team)] += POINTS[p] if p < POINTS.size() else 0
	return out

static func team_winner(info: Dictionary, order: Array) -> int:
	var s := team_score(info, order)
	return int(info.grid[order[0]].team) if s[0] == s[1] else int(s[1] > s[0])

static func last_leg(info: Dictionary) -> bool:
	return info.serie.is_empty() or int(info.serie.tappa) >= info.serie.piste.size() - 1

## Classifica generale dopo una tappa: [{g, punti, preso, fuori}], dal primo all'ultimo. order = arrivo della tappa (posti in info.grid).
static func table(info: Dictionary, order: Array) -> Array:
	var rows := []
	var s: Dictionary = info.serie
	for p in order.size():
		var g: Dictionary = info.grid[order[p]]
		var won := POINTS[p] if p < POINTS.size() else 0
		rows.append({"g": g, "punti": int(s.punti.get(g.n, 0)) + won, "preso": won, "fuori": int(s.salvi) > 0 and p >= int(s.salvi), "arrivo": p})
	if info.mode == "torneo":
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.punti > b.punti if a.punti != b.punti else a.arrivo < b.arrivo)
	for g: Dictionary in s.fuori:
		rows.append({"g": g, "punti": 0, "preso": 0, "fuori": true, "arrivo": 99})
	return rows

## La tappa seguente; {} se la partita e' finita.
static func next(info: Dictionary, order: Array) -> Dictionary:
	if last_leg(info):
		return {}
	var out := info.duplicate(true)
	var s: Dictionary = out.serie
	var rows := table(info, order)
	s.tappa = int(s.tappa) + 1
	out.track = s.piste[s.tappa]
	out.seed = int(info.seed) + int(s.tappa) * 7919
	out.grid = []
	for p in order.size():
		if int(s.salvi) == 0 or p < int(s.salvi):
			out.grid.append(info.grid[order[p]].duplicate()) # chi e' arrivato prima parte davanti
	if info.mode == "torneo":
		for r: Dictionary in rows:
			s.punti[r.g.n] = r.punti
	else:
		s.fuori = rows.filter(func(r: Dictionary) -> bool: return r.fuori).map(func(r: Dictionary) -> Dictionary: return r.g)
		s.salvi = s.turni[s.tappa] if s.tappa < s.turni.size() else 0
		out.watch = s.fuori.map(func(g: Dictionary) -> String: return str(g.uid)).filter(func(u: String) -> bool: return u != "")
	return out

## Eliminazione: le mappe si susseguono senza fermarsi (game/relay.gd).
static func nonstop(info: Dictionary) -> bool:
	return info.get("mode", "") == "eliminazione" and info.serie.piste.size() > 1

## La mappa k di una partita senza pause, preparata prima di sapere chi ci arrivera': la griglia si riempie man mano.
static func leg(info: Dictionary, k: int) -> Dictionary:
	var out := info.duplicate(true)
	out.serie.tappa = k
	out.serie.salvi = out.serie.turni[k] if k < out.serie.turni.size() else 0
	out.track = out.serie.piste[k]
	out.seed = int(info.seed) + k * 7919
	out.grid = []
	return out

## Il posto di chi ha questo uid in griglia, -1 se non corre.
static func seat(info: Dictionary, uid: String) -> int:
	for i in info.get("grid", []).size():
		if uid != "" and info.grid[i].uid == uid:
			return i
	return -1

## Il tracciato di questa tappa: pista, arena o pista al contrario.
static func course(info: Dictionary) -> Dictionary:
	if int(info.get("arena", -1)) >= 0:
		return Catalog.arenas[clampi(int(info.arena), 0, Catalog.arenas.size() - 1)]
	var t: Dictionary = Catalog.tracks[clampi(int(info.track), 0, Catalog.tracks.size() - 1)]
	return Twists.backwards(t) if info.get("twist", "") == "contrario" else t

## Mette nel mondo le regole della modalita'. Da chiamare quando i kart ci sono gia'.
static func rule(world: RaceWorld, info: Dictionary) -> void:
	var id: String = info.get("mode", "gara")
	if id == "squadre":
		for g: Dictionary in info.grid:
			world.teams.append(int(g.team))
	elif id == "tempo":
		world.rules = ClockRules.new(world)
	elif qualifying(info):
		world.rules = QualyRules.new(world)
	elif in_arena(id):
		world.rules = ArenaRules.new(world)
	Twists.apply(world, str(info.get("twist", "")))
